import 'package:supabase_flutter/supabase_flutter.dart';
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
    try {
      final rows = await _supabase
          .from('orders')
          .select()
          .eq('status', 'dispatched')
          .order('dispatched_at', ascending: true);

      // Enrich with RAE profile for display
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
      print('❌ DeliveryService.getPendingDeliveries error: $e');
      return [];
    }
  }

  /// Returns recently delivered orders (status = 'delivered'), up to [limit].
  Future<List<Map<String, dynamic>>> getRecentDeliveries({int limit = 10}) async {
    try {
      final rows = await _supabase
          .from('orders')
          .select()
          .eq('status', 'delivered')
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
      print('❌ DeliveryService.getRecentDeliveries error: $e');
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
    try {
      // Fetch the order to get the stored OTP
      final order = await _supabase
          .from('orders')
          .select('delivery_otp, status')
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

      final storedOtp = order['delivery_otp']?.toString() ?? '';
      if (storedOtp.isEmpty) {
        return DeliveryConfirmResult.failure(
            'No delivery OTP found for this order. Contact admin.');
      }

      if (enteredOtp.trim() != storedOtp) {
        return DeliveryConfirmResult.failure(
            'Invalid OTP. Please check with your RAE.');
      }

      // OTP matches — mark as delivered and clear OTP
      await _supabase.from('orders').update({
        'status': 'delivered',
        'delivery_otp': null,
        'delivery_otp_generated_at': null,
      }).eq('id', orderId);

      return DeliveryConfirmResult.success();
    } catch (e) {
      print('❌ DeliveryService.confirmDelivery error: $e');
      return DeliveryConfirmResult.failure('An error occurred: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Stats
  // ─────────────────────────────────────────────────────────────────────────

  Future<DeliveryStats> getStats() async {
    try {
      final dispatched = await _supabase
          .from('orders')
          .select('id')
          .eq('status', 'dispatched');

      // Count delivered today
      final todayStart = DateTime.now().copyWith(
          hour: 0, minute: 0, second: 0, millisecond: 0);
      final deliveredToday = await _supabase
          .from('orders')
          .select('id')
          .eq('status', 'delivered')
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
