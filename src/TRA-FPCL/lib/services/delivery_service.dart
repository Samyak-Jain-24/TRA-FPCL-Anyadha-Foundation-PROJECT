import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'dart:math';

/// Service for the Delivery Partner role.
///
/// Responsibilities:
/// - Fetch all orders that are currently in 'dispatched' status (pending
///   delivery confirmation).
/// - Confirm delivery by verifying the OTP entered by the delivery partner
///   against the OTP stored in the order record.
/// - Fetch recently delivered orders for the completion history.
class DeliveryService {
  DeliveryService._();
  static final DeliveryService _instance = DeliveryService._();
  factory DeliveryService() => _instance;

  final _supabase = Supabase.instance.client;
  static const Duration _otpValidityWindow = Duration(hours: 24);

  String? get _currentUid => firebase_auth.FirebaseAuth.instance.currentUser?.uid;

  String _normalizePhone(String phone) {
    final trimmed = phone.trim();
    if (trimmed.isEmpty) return '';

    final hasPlusPrefix = trimmed.startsWith('+');
    final digitsOnly = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.isEmpty) return '';

    if (hasPlusPrefix) {
      return '+$digitsOnly';
    }

    if (digitsOnly.length == 10) {
      return '+91$digitsOnly';
    }

    if (digitsOnly.length == 12 && digitsOnly.startsWith('91')) {
      return '+$digitsOnly';
    }

    return '+$digitsOnly';
  }

  List<String> _phoneVariants(String phone) {
    final trimmed = phone.trim();
    final normalized = _normalizePhone(trimmed);
    final digitsOnly = trimmed.replaceAll(RegExp(r'\D'), '');

    final variants = <String>{
      if (trimmed.isNotEmpty) trimmed,
      if (normalized.isNotEmpty) normalized,
      if (digitsOnly.isNotEmpty) digitsOnly,
      if (digitsOnly.length == 12 && digitsOnly.startsWith('91'))
        digitsOnly.substring(2),
      if (digitsOnly.length == 10) '+91$digitsOnly',
    };

    return variants.toList();
  }

  Future<List<String>> _resolveDeliveryPartnerUids() async {
    final partnerUid = _currentUid;
    if (partnerUid == null || partnerUid.isEmpty) return const [];

    final resolved = <String>{partnerUid};

    try {
      final currentProfile = await _supabase
          .from('profiles')
          .select('phone, role')
          .eq('uid', partnerUid)
          .maybeSingle();

      final role =
          currentProfile?['role']?.toString().trim().toUpperCase() ?? '';
      if (role != 'DELIVERY_PARTNER') {
        return resolved.toList();
      }

      final phone = currentProfile?['phone']?.toString() ?? '';
      final variants = _phoneVariants(phone);
      if (variants.isEmpty) {
        return resolved.toList();
      }

      final samePhoneRows = await _supabase
          .from('profiles')
          .select('uid')
          .eq('role', 'DELIVERY_PARTNER')
          .inFilter('phone', variants);

      for (final row in (samePhoneRows as List)) {
        final uid = row['uid']?.toString() ?? '';
        if (uid.isNotEmpty) {
          resolved.add(uid);
        }
      }
    } catch (_) {
      // Fall back to current signed-in UID only.
    }

    return resolved.toList();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // OTP Generation (called by supplier when dispatching)
  // ─────────────────────────────────────────────────────────────────────────

  /// Generates a cryptographically random 6-digit OTP string.
  static String generateOtp() {
    final rng = Random.secure();
    final otp = rng.nextInt(900000) + 100000; // Always 6 digits (100000–999999)
    return otp.toString();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Queries
  // ─────────────────────────────────────────────────────────────────────────

  /// Returns all orders with status = 'dispatched',
  /// enriched with RAE profile info (name, district).
  Future<List<Map<String, dynamic>>> getPendingDeliveries() async {
    final partnerUids = await _resolveDeliveryPartnerUids();
    if (partnerUids.isEmpty) return [];

    try {
      final rows = await _supabase
          .from('orders')
          .select()
          .eq('status', 'dispatched')
          .inFilter('delivery_partner_uid', partnerUids)
          .order('dispatched_at', ascending: true);

      final orderRows = (rows as List)
          .map((row) => Map<String, dynamic>.from(row))
          .toList();

      final orderIds = orderRows
          .map((row) => row['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();

      final Map<String, Map<String, dynamic>> latestTrackingByOrder = {};
      if (orderIds.isNotEmpty) {
        try {
          final trackingRows = await _supabase
              .from('delivery_tracking_sessions')
              .select('id, order_id, status, last_lat, last_lng, last_updated_at')
              .inFilter('order_id', orderIds)
              .order('last_updated_at', ascending: false);

          for (final row in (trackingRows as List)) {
            final tracking = Map<String, dynamic>.from(row);
            final orderId = tracking['order_id']?.toString() ?? '';
            if (orderId.isEmpty) continue;
            latestTrackingByOrder.putIfAbsent(orderId, () => tracking);
          }
        } catch (_) {
          // Keep delivery flow operational when migration isn't applied yet.
        }
      }

      // Enrich with RAE profile for display
      final enriched = <Map<String, dynamic>>[];
      for (final map in orderRows) {
        final orderId = map['id']?.toString() ?? '';
        final tracking = latestTrackingByOrder[orderId];
        if (tracking != null) {
          map['tracking_session_id'] = tracking['id'];
          map['tracking_status'] = tracking['status'];
          map['tracking_last_lat'] = tracking['last_lat'];
          map['tracking_last_lng'] = tracking['last_lng'];
          map['tracking_last_updated_at'] = tracking['last_updated_at'];
        }

        try {
          final profile = await _supabase
              .from('profiles')
              .select('name, district')
              .eq('uid', map['rae_uid']?.toString() ?? '')
              .maybeSingle();
          map['rae_name'] = profile?['name'] ?? 'Unknown RAE';
          map['rae_district'] = profile?['district'] ?? '';
        } catch (_) {
          map['rae_name'] = 'RAE';
          map['rae_district'] = '';
        }
        enriched.add(map);
      }
      return enriched;
    } catch (e) {
      debugPrint('❌ DeliveryService.getPendingDeliveries error: $e');
      return [];
    }
  }

  /// Returns recently delivered orders (status = 'delivered'), up to [limit].
  Future<List<Map<String, dynamic>>> getRecentDeliveries({int limit = 10}) async {
    final partnerUids = await _resolveDeliveryPartnerUids();
    if (partnerUids.isEmpty) return [];

    try {
      final rows = await _supabase
          .from('orders')
          .select()
          .eq('status', 'delivered')
          .inFilter('delivery_partner_uid', partnerUids)
          .order('updated_at', ascending: false)
          .limit(limit);

      final enriched = <Map<String, dynamic>>[];
      for (final row in (rows as List)) {
        final map = Map<String, dynamic>.from(row);
        try {
          final profile = await _supabase
              .from('profiles')
              .select('name, district')
              .eq('uid', map['rae_uid']?.toString() ?? '')
              .maybeSingle();
          map['rae_name'] = profile?['name'] ?? 'Unknown RAE';
          map['rae_district'] = profile?['district'] ?? '';
        } catch (_) {
          map['rae_name'] = 'RAE';
          map['rae_district'] = '';
        }
        enriched.add(map);
      }
      return enriched;
    } catch (e) {
      debugPrint('❌ DeliveryService.getRecentDeliveries error: $e');
      return [];
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // OTP Confirmation
  // ─────────────────────────────────────────────────────────────────────────

  /// Verifies [enteredOtp] against the stored delivery_otp for [orderId].
  ///
  /// Returns a [DeliveryConfirmResult]:
  ///   - success = true  → OTP matched, order marked 'delivered'
  ///   - success = false → OTP mismatch or order not found; [error] is set
  Future<DeliveryConfirmResult> confirmDelivery({
    required String orderId,
    required String enteredOtp,
  }) async {
    final partnerUids = await _resolveDeliveryPartnerUids();
    if (partnerUids.isEmpty) {
      return DeliveryConfirmResult.failure('No signed-in delivery partner found.');
    }

    try {
      // Fetch the order to get the stored OTP
      final order = await _supabase
          .from('orders')
          .select('delivery_otp, delivery_otp_generated_at, delivery_partner_uid, status')
          .eq('id', orderId)
          .maybeSingle();

      if (order == null) {
        return DeliveryConfirmResult.failure('Order not found.');
      }

      final status = order['status']?.toString() ?? '';
      if (status == 'delivered') {
        return DeliveryConfirmResult.failure(
            'This order has already been marked as delivered.');
      }
      if (status != 'dispatched') {
        return DeliveryConfirmResult.failure(
            'This order is not in dispatched state (current: $status).');
      }

      final assignedPartnerUid = order['delivery_partner_uid']?.toString() ?? '';
      if (assignedPartnerUid.isEmpty) {
        return DeliveryConfirmResult.failure(
            'No delivery partner assigned to this order. Contact supplier/admin.');
      }
      if (!partnerUids.contains(assignedPartnerUid)) {
        return DeliveryConfirmResult.failure(
            'This order is assigned to a different delivery partner.');
      }

      final storedOtp = order['delivery_otp']?.toString() ?? '';
      if (storedOtp.isEmpty) {
        return DeliveryConfirmResult.failure(
            'No delivery OTP found for this order. Contact admin.');
      }

      final generatedAtStr = order['delivery_otp_generated_at']?.toString();
      final generatedAt = generatedAtStr == null
          ? null
          : DateTime.tryParse(generatedAtStr)?.toUtc();
      if (generatedAt == null) {
        return DeliveryConfirmResult.failure(
            'Delivery OTP metadata is missing. Ask supplier/admin to redispatch.');
      }

      final nowUtc = DateTime.now().toUtc();
      if (nowUtc.difference(generatedAt) > _otpValidityWindow) {
        return DeliveryConfirmResult.failure(
            'OTP expired. Ask supplier/admin to generate a new dispatch OTP.');
      }

      if (enteredOtp.trim() != storedOtp) {
        return DeliveryConfirmResult.failure(
            'Invalid OTP. Please check with your RAE.');
      }

      // OTP matches — mark as delivered and clear OTP
      await _supabase.from('orders').update({
        'status': 'delivered',
        'completed_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'delivery_otp': null,
        'delivery_otp_generated_at': null,
      }).eq('id', orderId);

      return DeliveryConfirmResult.success();
    } catch (e) {
      debugPrint('❌ DeliveryService.confirmDelivery error: $e');
      return DeliveryConfirmResult.failure('An error occurred: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Stats
  // ─────────────────────────────────────────────────────────────────────────

  Future<DeliveryStats> getStats() async {
    final partnerUids = await _resolveDeliveryPartnerUids();
    if (partnerUids.isEmpty) {
      return const DeliveryStats(pendingDeliveries: 0, confirmedToday: 0);
    }

    try {
      final dispatched = await _supabase
          .from('orders')
          .select('id')
          .eq('status', 'dispatched')
          .inFilter('delivery_partner_uid', partnerUids);

      // Count delivered today
      final todayStart = DateTime.now().copyWith(
          hour: 0, minute: 0, second: 0, millisecond: 0);
      final deliveredToday = await _supabase
          .from('orders')
          .select('id')
          .eq('status', 'delivered')
          .inFilter('delivery_partner_uid', partnerUids)
          .gte('updated_at', todayStart.toIso8601String());

      return DeliveryStats(
        pendingDeliveries: (dispatched as List).length,
        confirmedToday: (deliveredToday as List).length,
      );
    } catch (e) {
      return const DeliveryStats(pendingDeliveries: 0, confirmedToday: 0);
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Models
// ─────────────────────────────────────────────────────────────────────────────

class DeliveryConfirmResult {
  final bool success;
  final String? error;

  const DeliveryConfirmResult._({required this.success, this.error});

  factory DeliveryConfirmResult.success() =>
      const DeliveryConfirmResult._(success: true);

  factory DeliveryConfirmResult.failure(String error) =>
      DeliveryConfirmResult._(success: false, error: error);
}

class DeliveryStats {
  final int pendingDeliveries;
  final int confirmedToday;

  const DeliveryStats({
    required this.pendingDeliveries,
    required this.confirmedToday,
  });
}
