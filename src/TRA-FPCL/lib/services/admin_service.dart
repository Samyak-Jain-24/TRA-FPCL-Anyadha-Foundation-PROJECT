import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'fcm_sender_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Models
// ─────────────────────────────────────────────────────────────────────────────

class AdminStats {
  final int pendingOrders;
  final int approvedToday;
  final int activeRaes;
  final int totalOrders;

  const AdminStats({
    this.pendingOrders = 0,
    this.approvedToday = 0,
    this.activeRaes = 0,
    this.totalOrders = 0,
  });
}

class OrderSummary {
  final String id; // UUID
  final String displayId; // e.g. ORD1235
  final String raeUid;
  final String raeName;
  final String raeCode;
  final String district;
  final double totalAmount;
  final int itemCount;
  final String
  status; // pending | sme_approved | payment_completed | admin_approved | supplier_approved | dispatched | delivered | cancelled
  final DateTime createdAt;

  // SME Approval
  final String? smeApprovedBy;
  final DateTime? smeApprovedAt;
  final String? smeUid;

  // Payment
  final String paymentStatus; // pending | completed | failed
  final DateTime? paymentCompletedAt;
  final String? paymentReference;
  final String? paymentReceiptUrl;

  // Admin Approval
  final String? adminApprovedBy;
  final DateTime? adminApprovedAt;

  // Supplier Approval
  final String? supplierUid;
  final String? supplierApprovedBy;
  final DateTime? supplierApprovedAt;

  // Dispatch
  final DateTime? dispatchedAt;

  // Refund tracking
  final String refundStatus; // none | pending | completed | failed
  final DateTime? refundInitiatedAt;
  final DateTime? refundCompletedAt;
  final String? refundReference;
  final String? refundReason;
  final String? cancelledBy;
  final DateTime? cancelledAt;
  final String? cancellationReason;

  const OrderSummary({
    required this.id,
    required this.displayId,
    required this.raeUid,
    required this.raeName,
    required this.raeCode,
    required this.district,
    required this.totalAmount,
    required this.itemCount,
    required this.status,
    required this.createdAt,
    this.smeApprovedBy,
    this.smeApprovedAt,
    this.smeUid,
    this.paymentStatus = 'pending',
    this.paymentCompletedAt,
    this.paymentReference,
    this.paymentReceiptUrl,
    this.adminApprovedBy,
    this.adminApprovedAt,
    this.supplierUid,
    this.supplierApprovedBy,
    this.supplierApprovedAt,
    this.dispatchedAt,
    this.refundStatus = 'none',
    this.refundInitiatedAt,
    this.refundCompletedAt,
    this.refundReference,
    this.refundReason,
    this.cancelledBy,
    this.cancelledAt,
    this.cancellationReason,
  });

  // Helper getters for workflow status
  bool get isPendingSmeApproval => status == 'pending';
  bool get isPendingPayment => status == 'sme_approved';
  bool get isPendingAdminApproval => status == 'payment_completed';
  bool get isPendingSupplierApproval => status == 'admin_approved';
  bool get isPendingDispatch => status == 'supplier_approved';
  bool get isDispatched => status == 'dispatched';
  bool get isDelivered => status == 'delivered';
  bool get isCancelled => status == 'cancelled';
}

class DistrictStat {
  final String district;
  final int orderCount;
  final double totalRevenue;

  const DistrictStat({
    required this.district,
    required this.orderCount,
    this.totalRevenue = 0,
  });
}

class MonthlyOrderStat {
  final String month; // e.g. 'Jan 26'
  final int count;
  final double revenue;

  const MonthlyOrderStat({
    required this.month,
    required this.count,
    required this.revenue,
  });
}

class ReportData {
  final int totalOrders;
  final int pendingOrders;
  final int deliveredOrders;
  final double totalRevenue;
  final List<DistrictStat> districtStats;
  final List<MonthlyOrderStat> monthlyStats;

  const ReportData({
    this.totalOrders = 0,
    this.pendingOrders = 0,
    this.deliveredOrders = 0,
    this.totalRevenue = 0,
    this.districtStats = const [],
    this.monthlyStats = const [],
  });
}

class RaeInfo {
  final String uid;
  final String name;
  final String district;
  final String phone;
  final int totalOrders;
  final int pendingOrders;
  final int deliveredOrders;
  final double totalRevenue;
  final DateTime? lastOrderDate;

  const RaeInfo({
    required this.uid,
    required this.name,
    required this.district,
    required this.phone,
    required this.totalOrders,
    required this.pendingOrders,
    required this.deliveredOrders,
    required this.totalRevenue,
    this.lastOrderDate,
  });
}

class DeliveryPartnerWorkload {
  final String uid;
  final String name;
  final String district;
  final String phone;
  final int pendingDeliveries;
  final int deliveredToday;
  final int totalDelivered;

  const DeliveryPartnerWorkload({
    required this.uid,
    required this.name,
    required this.district,
    required this.phone,
    required this.pendingDeliveries,
    required this.deliveredToday,
    required this.totalDelivered,
  });
}

class DeliveryPartnerAssignedOrder {
  final String id;
  final String displayId;
  final String raeName;
  final String district;
  final double totalAmount;
  final DateTime? dispatchedAt;

  const DeliveryPartnerAssignedOrder({
    required this.id,
    required this.displayId,
    required this.raeName,
    required this.district,
    required this.totalAmount,
    this.dispatchedAt,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Service
// ─────────────────────────────────────────────────────────────────────────────

class AdminService {
  static final AdminService _instance = AdminService._internal();
  factory AdminService() => _instance;
  AdminService._internal();

  final SupabaseClient _supabase = Supabase.instance.client;

  static const String _orderSelectFieldsFull = '''
    id, rae_uid, sme_uid, supplier_uid, status, total_amount, created_at,
    sme_approved_by, sme_approved_at,
    payment_status, payment_completed_at, payment_reference, payment_receipt_url,
    admin_approved_by, admin_approved_at,
    supplier_approved_by, supplier_approved_at,
    dispatched_at,
    refund_status, refund_initiated_at, refund_completed_at, refund_reference, refund_reason,
    cancelled_by, cancelled_at, cancellation_reason
  ''';

  static const String _orderSelectFieldsCompat =
      'id, rae_uid, supplier_uid, status, total_amount, created_at';

  bool _isOrdersSchemaCacheError(Object error, {String? missingColumn}) {
    final msg = error.toString();
    final isOrdersSchemaError =
        msg.contains("in the schema cache") && msg.contains("'orders'");
    if (!isOrdersSchemaError) return false;
    if (missingColumn == null) return true;
    return msg.contains("'$missingColumn'");
  }

  bool _isProfilesSchemaCacheError(Object error, {String? missingColumn}) {
    final msg = error.toString();
    final isProfilesSchemaError =
        msg.contains("in the schema cache") && msg.contains("'profiles'");
    if (!isProfilesSchemaError) return false;
    if (missingColumn == null) return true;
    return msg.contains("'$missingColumn'");
  }

  bool _isStatusConstraintErrorFor(Object error, String status) {
    final msg = error.toString().toLowerCase();
    return msg.contains('orders_status_check') &&
        msg.contains(status.toLowerCase());
  }

  Exception _approvalWorkflowMigrationException() => Exception(
    "Orders schema is outdated. Run SUPABASE_MIGRATION_APPROVAL_WORKFLOW.sql in Supabase SQL Editor, then execute: NOTIFY pgrst, 'reload schema';",
  );

  String _normalizePhone(String phone) {
    final trimmed = phone.trim();
    if (trimmed.isEmpty) return '';

    final hasPlusPrefix = trimmed.startsWith('+');
    final digitsOnly = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.isEmpty) return '';

    if (hasPlusPrefix) return '+$digitsOnly';
    if (digitsOnly.length == 10) return '+91$digitsOnly';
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

  bool _isPreOnboardedUid(String uid) => uid.startsWith('pre_');

  Map<String, dynamic> _selectCanonicalDeliveryPartner(
    Map<String, dynamic> current,
    Map<String, dynamic> candidate,
  ) {
    final currentUid = current['uid']?.toString() ?? '';
    final candidateUid = candidate['uid']?.toString() ?? '';

    final currentIsPre = _isPreOnboardedUid(currentUid);
    final candidateIsPre = _isPreOnboardedUid(candidateUid);
    if (currentIsPre != candidateIsPre) {
      return candidateIsPre ? current : candidate;
    }

    final currentStamp = DateTime.tryParse(
      current['updated_at']?.toString() ?? current['created_at']?.toString() ?? '',
    );
    final candidateStamp = DateTime.tryParse(
      candidate['updated_at']?.toString() ?? candidate['created_at']?.toString() ?? '',
    );

    if (candidateStamp != null &&
        (currentStamp == null || candidateStamp.isAfter(currentStamp))) {
      return candidate;
    }

    return current;
  }

  List<Map<String, dynamic>> _dedupeDeliveryPartnerRows(List rows) {
    final byKey = <String, Map<String, dynamic>>{};

    for (final row in rows) {
      final map = Map<String, dynamic>.from(row as Map);
      final uid = map['uid']?.toString() ?? '';
      if (uid.isEmpty) continue;

      final keyPhone = _normalizePhone(map['phone']?.toString() ?? '');
      final key = keyPhone.isNotEmpty ? keyPhone : 'uid:$uid';

      if (!byKey.containsKey(key)) {
        byKey[key] = map;
      } else {
        byKey[key] = _selectCanonicalDeliveryPartner(byKey[key]!, map);
      }
    }

    final deduped = byKey.values.toList();
    deduped.sort((a, b) {
      final an = a['name']?.toString().toLowerCase() ?? '';
      final bn = b['name']?.toString().toLowerCase() ?? '';
      return an.compareTo(bn);
    });
    return deduped;
  }

  Future<List<dynamic>> _queryOrders({
    required String selectFields,
    String? status,
    int? limit,
  }) async {
    // Important: in Supabase Dart, filters (.eq) must be applied BEFORE
    // ordering (.order) and limiting (.limit) in the method chain.
    var query = _supabase.from('orders').select(selectFields);

    // Apply filter FIRST
    var filteredQuery = status != null ? query.eq('status', status) : query;

    // Then apply ordering and limit
    var orderedQuery = filteredQuery.order('created_at', ascending: false);
    dynamic finalQuery = limit != null ? orderedQuery.limit(limit) : orderedQuery;

    final rows = await finalQuery;
    return rows as List<dynamic>;
  }

  Future<List<OrderSummary>> _loadOrdersWithSchemaFallback({
    String? status,
    int? limit,
  }) async {
    try {
      final rows = await _queryOrders(
        selectFields: _orderSelectFieldsFull,
        status: status,
        limit: limit,
      );
      return _enrichOrders(rows);
    } catch (e) {
      debugPrint('⚠️ AdminService order fetch full fields error: $e');
      debugPrint('⚠️ AdminService falling back to compatible select...');
      try {
        final rows = await _queryOrders(
          selectFields: _orderSelectFieldsCompat,
          status: status,
          limit: limit,
        );
        return _enrichOrders(rows);
      } catch (e2) {
        debugPrint('⚠️ AdminService compatible order fetch error: $e2');
        return [];
      }
    }
  }

  // ─── Profile ──────────────────────────────────────────────────────────────

  Future<Map<String, String>> getAdminProfile(String uid) async {
    try {
      final row = await _supabase
          .from('profiles')
          .select('name, district, role')
          .eq('uid', uid)
          .maybeSingle();
      return {
        'name': row?['name']?.toString() ?? 'Admin User',
        'role': row?['role']?.toString() ?? 'ADMIN',
      };
    } catch (e) {
      debugPrint('⚠️ AdminService.getAdminProfile error: $e');
      return {'name': 'Admin User', 'role': 'ADMIN'};
    }
  }

  // ─── User Onboarding (Admin) ─────────────────────────────────────────────

  Future<void> onboardRoleUser({
    required String adminUid,
    required String role,
    required String name,
    required String phone,
    required String district,
    String? email,
  }) async {
    const allowedRoles = {'RAE', 'SME', 'SUPPLIER', 'DELIVERY_PARTNER', 'ADMIN'};
    if (!allowedRoles.contains(role)) {
      throw Exception('Unsupported onboarding role: $role');
    }

    final cleanPhone = phone.trim();
    final normalizedPhone = _normalizePhone(cleanPhone);
    if (normalizedPhone.isEmpty) {
      throw Exception('Phone number is required.');
    }

    final variants = _phoneVariants(cleanPhone);

    final existingRows = await _supabase
        .from('profiles')
        .select('uid, phone')
        .inFilter('phone', variants);

    if ((existingRows as List).isNotEmpty) {
      throw Exception('A user with this phone number already exists.');
    }

    final now = DateTime.now().toIso8601String();
    final roleSlug = role.toLowerCase();
    final generatedUid =
        'pre_${roleSlug}_${DateTime.now().millisecondsSinceEpoch}';

    final payload = {
      'uid': generatedUid,
      'name': name.trim(),
      'phone': normalizedPhone,
      'district': district.trim(),
      'email': email?.trim() ?? '',
      'role': role,
      'onboarded_by': adminUid,
      'created_at': now,
      'updated_at': now,
    };

    try {
      await _supabase.from('profiles').insert(payload);
    } catch (e) {
      if (_isProfilesSchemaCacheError(e, missingColumn: 'onboarded_by')) {
        final fallback = Map<String, dynamic>.from(payload)
          ..remove('onboarded_by');
        await _supabase.from('profiles').insert(fallback);
      } else {
        rethrow;
      }
    }

    final cleanEmail = email?.trim() ?? '';
    if (cleanEmail.isNotEmpty) {
      try {
        final adminProfile = await _supabase
            .from('profiles')
            .select('name')
            .eq('uid', adminUid)
            .maybeSingle();

        final adminName = adminProfile?['name']?.toString().trim();

        await FCMSenderService.sendRoleOnboardingEmail(
          recipientEmail: cleanEmail,
          recipientName: name.trim(),
          onboardedByName:
              (adminName != null && adminName.isNotEmpty)
              ? adminName
              : 'FPCL Admin',
          district: district.trim(),
          onboardedRole: role,
        );
      } catch (emailError) {
        debugPrint(
          '⚠️ AdminService.onboardRoleUser email trigger error: $emailError',
        );
      }
    }
  }

  // ─── Stats ────────────────────────────────────────────────────────────────

  Future<AdminStats> getStats() async {
    try {
      final today = DateTime.now();
      final todayStart = DateTime(
        today.year,
        today.month,
        today.day,
      ).toIso8601String();

      final results = await Future.wait([
        // Orders waiting for admin approval
        _supabase.from('orders').select('id').eq('status', 'payment_completed'),
        // Approved today by admin
        _supabase
            .from('orders')
            .select('id')
            .eq('status', 'admin_approved')
            .gte('updated_at', todayStart),
        // Active RAEs (existing RAE profiles in system)
        _supabase.from('profiles').select('uid').ilike('role', 'rae'),
        // Total orders
        _supabase.from('orders').select('id'),
      ]);

      final pending = (results[0] as List).length;
      final approvedToday = (results[1] as List).length;
      final activeRaeUids = (results[2] as List)
          .map((o) => o['uid']?.toString() ?? '')
          .where((u) => u.isNotEmpty)
          .toSet()
          .length;
      final total = (results[3] as List).length;

      return AdminStats(
        pendingOrders: pending,
        approvedToday: approvedToday,
        activeRaes: activeRaeUids,
        totalOrders: total,
      );
    } catch (e) {
      debugPrint('⚠️ AdminService.getStats error: $e');
      return const AdminStats();
    }
  }

  // ─── Pending Approvals (used in dashboard preview) ───────────────────────

  Future<List<OrderSummary>> getPendingOrders({int limit = 5}) async {
    return _loadOrdersWithSchemaFallback(
      status: 'payment_completed',
      limit: limit,
    );
  }

  // ─── All Orders (for Order Approval screen) ───────────────────────────────

  Future<List<OrderSummary>> getAllOrders({String? status}) async {
    return _loadOrdersWithSchemaFallback(status: status);
  }

  /// Join orders with rae profiles to fill raeName/raeCode/district
  Future<List<OrderSummary>> _enrichOrders(List<dynamic> rawOrders) async {
    if (rawOrders.isEmpty) return [];

    final raeUids = rawOrders
        .map((o) => o['rae_uid']?.toString() ?? '')
        .where((u) => u.isNotEmpty)
        .toSet()
        .toList();

    final Map<String, Map<String, dynamic>> profiles = {};
    if (raeUids.isNotEmpty) {
      final profileRows = await _supabase
          .from('profiles')
          .select('uid, name, district')
          .inFilter('uid', raeUids);
      for (final p in (profileRows as List)) {
        profiles[p['uid'].toString()] = Map<String, dynamic>.from(p);
      }
    }

    final supplierUids = rawOrders
        .map((o) => o['supplier_uid']?.toString() ?? '')
        .where((u) => u.isNotEmpty)
        .toSet()
        .toList();

    final Map<String, Map<String, dynamic>> supplierProfiles = {};
    if (supplierUids.isNotEmpty) {
      final supplierRows = await _supabase
          .from('profiles')
          .select('uid, name')
          .inFilter('uid', supplierUids);
      for (final p in (supplierRows as List)) {
        supplierProfiles[p['uid'].toString()] =
            Map<String, dynamic>.from(p);
      }
    }

    // Fetch item counts per order
    final orderIds = rawOrders.map((o) => o['id'].toString()).toList();
    final Map<String, int> itemCounts = {};
    if (orderIds.isNotEmpty) {
      final itemRows = await _supabase
          .from('order_items')
          .select('order_id')
          .inFilter('order_id', orderIds);
      for (final item in (itemRows as List)) {
        final oid = item['order_id'].toString();
        itemCounts[oid] = (itemCounts[oid] ?? 0) + 1;
      }
    }

    int idx = 0;
    return rawOrders.map((o) {
      idx++;
      final oid = o['id'].toString();
      final raeUid = o['rae_uid']?.toString() ?? '';
      final profile = profiles[raeUid];
      final supplierUid = o['supplier_uid']?.toString() ?? '';
      final supplierProfile = supplierProfiles[supplierUid];

      return OrderSummary(
        id: oid,
        displayId: oid.length >= 6 ? 'ORD${oid.substring(0, 6).toUpperCase().replaceAll('-', '')}' : 'ORDER',
        raeUid: raeUid,
        raeName: profile?['name']?.toString() ?? 'RAE Agent',
        raeCode:
            'RAE-${(profile?['district']?.toString() ?? 'HYD').substring(0, 3).toUpperCase()}-${idx.toString().padLeft(3, '0')}',
        district: profile?['district']?.toString() ?? 'Hyderabad',
        totalAmount: (o['total_amount'] as num?)?.toDouble() ?? 0,
        itemCount: itemCounts[oid] ?? 0,
        status: o['status']?.toString() ?? 'pending',
        createdAt:
            DateTime.tryParse(o['created_at']?.toString() ?? '') ??
            DateTime.now(),
        // SME Approval fields
        smeApprovedBy: o['sme_approved_by']?.toString(),
        smeApprovedAt: o['sme_approved_at'] != null
            ? DateTime.tryParse(o['sme_approved_at'].toString())
            : null,
        smeUid: o['sme_uid']?.toString(),
        // Payment fields
        paymentStatus: o['payment_status']?.toString() ?? 'pending',
        paymentCompletedAt: o['payment_completed_at'] != null
            ? DateTime.tryParse(o['payment_completed_at'].toString())
            : null,
        paymentReference: o['payment_reference']?.toString(),
        paymentReceiptUrl: o['payment_receipt_url']?.toString(),
        // Admin Approval fields
        adminApprovedBy: o['admin_approved_by']?.toString(),
        adminApprovedAt: o['admin_approved_at'] != null
            ? DateTime.tryParse(o['admin_approved_at'].toString())
            : null,
        // Supplier Approval fields
        supplierUid: supplierUid,
        supplierApprovedBy:
          o['supplier_approved_by']?.toString() ??
          supplierProfile?['name']?.toString(),
        supplierApprovedAt: o['supplier_approved_at'] != null
            ? DateTime.tryParse(o['supplier_approved_at'].toString())
            : null,
        // Dispatch fields
        dispatchedAt: o['dispatched_at'] != null
            ? DateTime.tryParse(o['dispatched_at'].toString())
            : null,
        // Refund fields
        refundStatus: o['refund_status']?.toString() ?? 'none',
        refundInitiatedAt: o['refund_initiated_at'] != null
            ? DateTime.tryParse(o['refund_initiated_at'].toString())
            : null,
        refundCompletedAt: o['refund_completed_at'] != null
            ? DateTime.tryParse(o['refund_completed_at'].toString())
            : null,
        refundReference: o['refund_reference']?.toString(),
        refundReason: o['refund_reason']?.toString(),
        cancelledBy: o['cancelled_by']?.toString(),
        cancelledAt: o['cancelled_at'] != null
            ? DateTime.tryParse(o['cancelled_at'].toString())
            : null,
        cancellationReason: o['cancellation_reason']?.toString(),
      );
    }).toList();
  }

  // ─── District Performance ─────────────────────────────────────────────────

  Future<List<DistrictStat>> getDistrictPerformance() async {
    try {
      final rows = await _supabase.from('orders').select('rae_uid');

      final raeUids = (rows as List)
          .map((o) => o['rae_uid']?.toString() ?? '')
          .where((u) => u.isNotEmpty)
          .toList();

      if (raeUids.isEmpty) return _demoDistrictStats();

      final profileRows = await _supabase
          .from('profiles')
          .select('uid, district')
          .inFilter('uid', raeUids.toSet().toList());

      final Map<String, String> uidToDistrict = {
        for (final p in (profileRows as List))
          p['uid'].toString(): p['district']?.toString() ?? 'Unknown',
      };

      final Map<String, int> districtCounts = {};
      for (final o in rows) {
        final raeUid = o['rae_uid']?.toString() ?? '';
        final district = uidToDistrict[raeUid] ?? 'Unknown';
        districtCounts[district] = (districtCounts[district] ?? 0) + 1;
      }

      if (districtCounts.isEmpty) return _demoDistrictStats();

      return districtCounts.entries
          .map((e) => DistrictStat(district: e.key, orderCount: e.value))
          .toList()
        ..sort((a, b) => b.orderCount.compareTo(a.orderCount));
    } catch (e) {
      debugPrint('⚠️ AdminService.getDistrictPerformance error: $e');
      return _demoDistrictStats();
    }
  }

  // ─── Suppliers ────────────────────────────────────────────────────────────

  Future<List<Map<String, String>>> getSuppliers() async {
    try {
      final rows = await _supabase
          .from('profiles')
          .select('uid, name, district')
          .eq('role', 'SUPPLIER')
          .order('name', ascending: true);
      return (rows as List)
          .map(
            (r) => {
              'uid': r['uid']?.toString() ?? '',
              'name': r['name']?.toString() ?? 'Unknown Supplier',
              'district': r['district']?.toString() ?? '',
            },
          )
          .toList();
    } catch (e) {
      debugPrint('⚠️ AdminService.getSuppliers error: $e');
      return [
        {
          'uid': 'demo-sup-1',
          'name': 'AgriTech Suppliers Ltd.',
          'district': 'Hyderabad',
        },
        {
          'uid': 'demo-sup-2',
          'name': 'GreenField Agro Co.',
          'district': 'Warangal',
        },
        {
          'uid': 'demo-sup-3',
          'name': 'Krishi Input Hub',
          'district': 'Khammam',
        },
      ];
    }
  }

  Future<List<Map<String, String>>> getDeliveryPartners() async {
    try {
      final rows = await _supabase
          .from('profiles')
          .select('uid, name, district, phone, created_at, updated_at')
          .eq('role', 'DELIVERY_PARTNER')
          .order('name', ascending: true);

      final dedupedRows = _dedupeDeliveryPartnerRows(rows as List);

      return dedupedRows
          .map(
            (r) => {
              'uid': r['uid']?.toString() ?? '',
              'name': r['name']?.toString() ?? 'Delivery Partner',
              'district': r['district']?.toString() ?? '',
              'phone': r['phone']?.toString() ?? '',
            },
          )
          .toList();
    } catch (e) {
      debugPrint('⚠️ AdminService.getDeliveryPartners error: $e');
      return [];
    }
  }

  // ─── Delivery Partners ───────────────────────────────────────────────────

  Future<List<DeliveryPartnerWorkload>> getDeliveryPartnerWorkloads({
    String searchQuery = '',
  }) async {
    try {
      final profiles = await _supabase
          .from('profiles')
          .select('uid, name, district, phone, created_at, updated_at')
          .eq('role', 'DELIVERY_PARTNER')
          .order('name', ascending: true);

      final partnerRows = _dedupeDeliveryPartnerRows(profiles as List);
      if (partnerRows.isEmpty) return _demoDeliveryPartners();

      final partnerUids = partnerRows
          .map((p) => p['uid']?.toString() ?? '')
          .where((u) => u.isNotEmpty)
          .toList();

      final orders = await _supabase
          .from('orders')
          .select('delivery_partner_uid, status, updated_at')
          .inFilter('delivery_partner_uid', partnerUids);

      final todayStart = DateTime(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
      );

      final Map<String, Map<String, int>> stats = {
        for (final uid in partnerUids)
          uid: {'pending': 0, 'today': 0, 'totalDelivered': 0},
      };

      for (final row in (orders as List)) {
        final uid = row['delivery_partner_uid']?.toString() ?? '';
        if (uid.isEmpty || !stats.containsKey(uid)) continue;

        final status = row['status']?.toString() ?? '';
        if (status == 'dispatched') {
          stats[uid]!['pending'] = (stats[uid]!['pending'] ?? 0) + 1;
        }
        if (status == 'delivered') {
          stats[uid]!['totalDelivered'] =
              (stats[uid]!['totalDelivered'] ?? 0) + 1;
          final updatedAt = DateTime.tryParse(
            row['updated_at']?.toString() ?? '',
          );
          if (updatedAt != null && !updatedAt.toLocal().isBefore(todayStart)) {
            stats[uid]!['today'] = (stats[uid]!['today'] ?? 0) + 1;
          }
        }
      }

      var result = partnerRows.map((p) {
        final uid = p['uid']?.toString() ?? '';
        final s =
            stats[uid] ?? const {'pending': 0, 'today': 0, 'totalDelivered': 0};
        return DeliveryPartnerWorkload(
          uid: uid,
          name: p['name']?.toString() ?? 'Delivery Partner',
          district: p['district']?.toString() ?? 'Unknown',
          phone: p['phone']?.toString() ?? '',
          pendingDeliveries: s['pending'] ?? 0,
          deliveredToday: s['today'] ?? 0,
          totalDelivered: s['totalDelivered'] ?? 0,
        );
      }).toList();

      if (searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        result = result
            .where(
              (p) =>
                  p.name.toLowerCase().contains(q) ||
                  p.district.toLowerCase().contains(q) ||
                  p.phone.toLowerCase().contains(q),
            )
            .toList();
      }

      return result.isNotEmpty ? result : _demoDeliveryPartners();
    } catch (e) {
      debugPrint('⚠️ AdminService.getDeliveryPartnerWorkloads error: $e');
      return _demoDeliveryPartners();
    }
  }

  Future<List<DeliveryPartnerAssignedOrder>> getAssignedDispatchedOrders(
    String deliveryPartnerUid, {
    int limit = 50,
  }) async {
    try {
      final rows = await _supabase
          .from('orders')
          .select('id, rae_uid, total_amount, dispatched_at')
          .eq('delivery_partner_uid', deliveryPartnerUid)
          .eq('status', 'dispatched')
          .order('dispatched_at', ascending: false)
          .limit(limit);

      final raw = rows as List;
      if (raw.isEmpty) return [];

      final raeUids = raw
          .map((o) => o['rae_uid']?.toString() ?? '')
          .where((u) => u.isNotEmpty)
          .toSet()
          .toList();

      final profiles = await _supabase
          .from('profiles')
          .select('uid, name, district')
          .inFilter('uid', raeUids);

      final uidToProfile = {
        for (final p in (profiles as List))
          p['uid']?.toString() ?? '': p as Map<String, dynamic>,
      };

      return raw.map((o) {
        final id = o['id']?.toString() ?? '';
        final raeUid = o['rae_uid']?.toString() ?? '';
        final profile = uidToProfile[raeUid];
        return DeliveryPartnerAssignedOrder(
          id: id,
          displayId: id.isNotEmpty
              ? 'ORD${id.substring(0, 6).toUpperCase().replaceAll('-', '')}'
              : 'ORD-UNKNOWN',
          raeName: profile?['name']?.toString() ?? 'RAE Agent',
          district: profile?['district']?.toString() ?? 'Unknown',
          totalAmount: (o['total_amount'] as num?)?.toDouble() ?? 0,
          dispatchedAt: DateTime.tryParse(o['dispatched_at']?.toString() ?? ''),
        );
      }).toList();
    } catch (e) {
      debugPrint('⚠️ AdminService.getAssignedDispatchedOrders error: $e');
      return [];
    }
  }

  // ─── Order Items ──────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getOrderItems(String orderId) async {
    try {
      final rows = await _supabase
          .from('order_items')
          .select('product_name, quantity, price_per_unit, total_price')
          .eq('order_id', orderId);
      return (rows as List).map((r) => Map<String, dynamic>.from(r)).toList();
    } catch (e) {
      debugPrint('⚠️ AdminService.getOrderItems error: $e');
      return [
        {
          'product_name': 'DAP Fertilizer',
          'quantity': 2,
          'price_per_unit': 1200.0,
          'total_price': 2400.0,
        },
        {
          'product_name': 'Urea',
          'quantity': 3,
          'price_per_unit': 800.0,
          'total_price': 2400.0,
        },
      ];
    }
  }

  // ─── Multi-Stage Approval Methods ────────────────────────────────────────

  /// Stage 1: SME/District Advisor approves order
  Future<void> approveBySme(
    String orderId,
    String smeUid,
    String smeName,
  ) async {
    await _supabase
        .from('orders')
        .update({
          'status': 'sme_approved',
          'sme_uid': smeUid,
          'sme_approved_by': smeName,
          'sme_approved_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', orderId);
  }

  /// Admin fallback when SME does not respond.
  Future<void> bypassSmeApproval({
    required String orderId,
    required String adminUid,
    required String adminName,
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    try {
      await _supabase
          .from('orders')
          .update({
            'status': 'sme_approved',
            'sme_uid': adminUid,
            'sme_approved_by': '$adminName (FPCL Admin Bypass)',
            'sme_approved_at': nowIso,
            'updated_at': nowIso,
          })
          .eq('id', orderId);
    } catch (e) {
      if (_isOrdersSchemaCacheError(e, missingColumn: 'sme_approved_at') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'sme_approved_by') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'sme_uid') ||
          _isStatusConstraintErrorFor(e, 'sme_approved')) {
        throw _approvalWorkflowMigrationException();
      }
      rethrow;
    }
  }

  /// Stage 2: Mark payment as completed
  Future<void> markPaymentCompleted(
    String orderId,
    String paymentReference,
  ) async {
    await _supabase
        .from('orders')
        .update({
          'status': 'payment_completed',
          'payment_status': 'completed',
          'payment_completed_at': DateTime.now().toIso8601String(),
          'payment_reference': paymentReference,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', orderId);
  }

  /// Stage 3: FPCL Admin approves order
  Future<void> approveByAdmin(String orderId, String adminName) async {
    try {
      await _supabase
          .from('orders')
          .update({
            'status': 'admin_approved',
            'admin_approved_by': adminName,
            'admin_approved_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', orderId);
    } catch (e) {
      if (_isOrdersSchemaCacheError(e, missingColumn: 'admin_approved_at') ||
          _isStatusConstraintErrorFor(e, 'admin_approved')) {
        throw _approvalWorkflowMigrationException();
      }
      rethrow;
    }
  }

  /// Stage 3: FPCL Admin approves order and assigns supplier
  Future<void> approveByAdminWithSupplier({
    required String orderId,
    required String adminName,
    required String supplierUid,
  }) async {
    try {
      await _supabase
          .from('orders')
          .update({
            'status': 'admin_approved',
            'admin_approved_by': adminName,
            'admin_approved_at': DateTime.now().toIso8601String(),
            'supplier_uid': supplierUid,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', orderId);
    } catch (e) {
      if (_isOrdersSchemaCacheError(e, missingColumn: 'admin_approved_at') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'supplier_uid') ||
          _isStatusConstraintErrorFor(e, 'admin_approved')) {
        throw _approvalWorkflowMigrationException();
      }
      rethrow;
    }
  }

  /// Update supplier assignment without changing status.
  Future<void> assignSupplierToOrder({
    required String orderId,
    required String supplierUid,
  }) async {
    try {
      await _supabase
          .from('orders')
          .update({
            'supplier_uid': supplierUid,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', orderId);
    } catch (e) {
      if (_isOrdersSchemaCacheError(e, missingColumn: 'supplier_uid')) {
        throw _approvalWorkflowMigrationException();
      }
      rethrow;
    }
  }

  /// Stage 4: Supplier approves order (with supplier assignment)
  Future<void> approveBySupplier(
    String orderId,
    String supplierUid,
    String supplierName,
  ) async {
    try {
      await _supabase
          .from('orders')
          .update({
            'status': 'supplier_approved',
            'supplier_uid': supplierUid,
            'supplier_approved_by': supplierName,
            'supplier_approved_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', orderId);
    } catch (e) {
      if (_isOrdersSchemaCacheError(e, missingColumn: 'supplier_approved_at') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'supplier_approved_by') ||
          _isStatusConstraintErrorFor(e, 'supplier_approved')) {
        throw _approvalWorkflowMigrationException();
      }
      rethrow;
    }
  }

  /// Stage 5: Mark order as dispatched (generates a delivery OTP for the RAE)
  Future<void> markDispatched(String orderId, {String? trackingNumber}) async {
    final otp = _generateDeliveryOtp();
    await _supabase
        .from('orders')
        .update({
          'status': 'dispatched',
          'dispatched_at': DateTime.now().toIso8601String(),
          'delivery_otp': otp,
          'delivery_otp_generated_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', orderId);
  }

  /// Admin fallback to assign delivery partner and dispatch immediately.
  Future<void> assignDeliveryPartnerAndDispatch({
    required String orderId,
    required String deliveryPartnerUid,
    required String deliveryPartnerName,
    required String adminName,
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    final otp = _generateDeliveryOtp();

    final existing = await _supabase
        .from('orders')
        .select('notes')
        .eq('id', orderId)
        .maybeSingle();

    Map<String, dynamic> notesMap = {};
    final notesRaw = existing?['notes']?.toString() ?? '';
    if (notesRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(notesRaw);
        if (decoded is Map<String, dynamic>) {
          notesMap = decoded;
        }
      } catch (_) {
        notesMap['legacy_notes'] = notesRaw;
      }
    }

    notesMap['delivery_partner_name'] = deliveryPartnerName;
    notesMap['delivery_partner_assigned_by'] = adminName;
    notesMap['delivery_partner_assigned_at'] = nowIso;

    await _supabase
        .from('orders')
        .update({
          'status': 'dispatched',
          'delivery_partner_uid': deliveryPartnerUid,
          'dispatched_at': nowIso,
          'delivery_otp': otp,
          'delivery_otp_generated_at': nowIso,
          'notes': jsonEncode(notesMap),
          'updated_at': nowIso,
        })
        .eq('id', orderId);
  }

  /// Generates a 6-digit random delivery OTP string.
  String _generateDeliveryOtp() {
    final rng = Random.secure();
    return (rng.nextInt(900000) + 100000).toString();
  }

  /// Mark order as delivered
  Future<void> markDelivered(String orderId) async {
    await _supabase
        .from('orders')
        .update({
          'status': 'delivered',
          'completed_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', orderId);
  }

  /// Cancel order at any stage
  /// Automatically initiates refund if payment was completed
  Future<Map<String, dynamic>> cancelOrder(
    String orderId,
    String reason, {
    String? cancelledBy,
  }) async {
    // First, get the order to check payment status
    final orderRow = await _supabase
        .from('orders')
        .select('payment_status, payment_reference, total_amount, status')
        .eq('id', orderId)
        .maybeSingle();

    if (orderRow == null) {
      throw Exception('Order not found');
    }

    final paymentStatus = orderRow['payment_status']?.toString() ?? 'pending';
    final needsRefund = paymentStatus == 'completed';
    final refundReference = needsRefund
        ? 'REF-${DateTime.now().millisecondsSinceEpoch}'
        : null;

    // Update order status
    final updateData = <String, dynamic>{
      'status': 'cancelled',
      'cancellation_reason': reason,
      'cancelled_by': cancelledBy,
      'cancelled_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    };

    // If payment was completed, initiate refund
    if (needsRefund) {
      updateData['refund_status'] = 'pending';
      updateData['refund_initiated_at'] = DateTime.now().toIso8601String();
      updateData['refund_reason'] = 'Order cancelled: $reason';
      updateData['refund_reference'] = refundReference;
      updateData['payment_status'] = 'refunded';
    }

    await _supabase.from('orders').update(updateData).eq('id', orderId);

    return {
      'success': true,
      'needsRefund': needsRefund,
      'refundReference': refundReference,
      'amount': orderRow['total_amount'],
    };
  }

  /// Complete a refund (called after payment gateway confirmation)
  Future<void> markRefundCompleted(
    String orderId,
    String refundReference,
  ) async {
    await _supabase
        .from('orders')
        .update({
          'refund_status': 'completed',
          'refund_completed_at': DateTime.now().toIso8601String(),
          'refund_reference': refundReference,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', orderId);
  }

  /// Mark refund as failed
  Future<void> markRefundFailed(String orderId, String reason) async {
    await _supabase
        .from('orders')
        .update({
          'refund_status': 'failed',
          'refund_reason': reason,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', orderId);
  }

  /// Specifically for admin rejection after payment - explicit refund handling
  Future<Map<String, dynamic>> rejectOrderWithRefund(
    String orderId,
    String adminName,
    String rejectionReason,
  ) async {
    return await cancelOrder(
      orderId,
      'Rejected by Admin: $rejectionReason',
      cancelledBy: adminName,
    );
  }

  // ─── Legacy Methods (for backward compatibility) ──────────────────────────

  @Deprecated('Use approveByAdmin instead')
  Future<void> approveOrder(
    String orderId,
    String adminName, {
    String? supplierUid,
    String? supplierName,
  }) async {
    await approveByAdmin(orderId, adminName);
  }

  @Deprecated('Use cancelOrder instead')
  Future<void> rejectOrder(String orderId, String reason) async {
    await cancelOrder(orderId, reason);
  }

  /// Approve multiple RAE orders, group them under one bulk PO, and assign a supplier.
  Future<String> approveAndAssignBulkOrder({
    required List<String> orderIds,
    required String adminName,
    required String supplierUid,
    required String supplierName,
  }) async {
    final bulkPoId =
        'BULK-PO-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final now = DateTime.now().toIso8601String();

    for (final orderId in orderIds) {
      final notesJson =
          '{"approved_by":"$adminName","approved_at":"$now",'
          '"supplier_uid":"$supplierUid","supplier_name":"$supplierName",'
          '"bulk_po_id":"$bulkPoId"}';
      await _supabase
          .from('orders')
          .update({
            'status': 'supplier_approved',
            'supplier_uid': supplierUid,
            'supplier_approved_by': supplierName,
            'supplier_approved_at': now,
            'admin_approved_by': adminName,
            'admin_approved_at': now,
            'notes': notesJson,
            'updated_at': now,
          })
          .eq('id', orderId);
    }

    return bulkPoId;
  }

  /// Get all supplier_approved orders grouped by bulk PO id.
  Future<Map<String, List<OrderSummary>>> getBulkOrderGroups() async {
    final orders = await getAllOrders(status: 'supplier_approved');
    final Map<String, List<OrderSummary>> groups = {};

    for (final order in orders) {
      // Extract bulk_po_id from notes
      String groupKey;
      final notesRaw = await _getBulkPoIdFromOrder(order.id);
      groupKey = notesRaw ?? 'SINGLE-${order.id.substring(0, 8)}';
      groups.putIfAbsent(groupKey, () => []).add(order);
    }

    return groups;
  }

  Future<String?> _getBulkPoIdFromOrder(String orderId) async {
    try {
      final row = await _supabase
          .from('orders')
          .select('notes')
          .eq('id', orderId)
          .maybeSingle();
      final notes = row?['notes']?.toString() ?? '';
      final match = RegExp(r'"bulk_po_id":"([^"]+)"').firstMatch(notes);
      return match?.group(1);
    } catch (_) {
      return null;
    }
  }

  Future<void> notifyRAE({
    required String raeUid,
    required String title,
    required String message,
  }) async {
    try {
      await _supabase.from('notifications').insert({
        'uid': raeUid,
        'title': title,
        'message': message,
        'is_read': false,
        'created_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('⚠️ AdminService.notifyRAE error: $e');
    }
  }

  // ─── Reports ─────────────────────────────────────────────────────────────

  Future<ReportData> getReportData() async {
    try {
      final sixMonthsAgo = DateTime.now().subtract(const Duration(days: 180));
      final rows = await _supabase
          .from('orders')
          .select('id, total_amount, status, created_at, rae_uid')
          .gte('created_at', sixMonthsAgo.toIso8601String())
          .order('created_at');

      final list = rows as List;
      int total = list.length;
      int pending = 0, delivered = 0;
      double revenue = 0;

      // Monthly grouping
      final Map<String, MapEntry<int, double>> monthMap = {};
      // District grouping: needs rae→district join
      final raeUids = list
          .map((o) => o['rae_uid']?.toString() ?? '')
          .where((u) => u.isNotEmpty)
          .toSet()
          .toList();

      Map<String, String> uidToDistrict = {};
      if (raeUids.isNotEmpty) {
        final profiles = await _supabase
            .from('profiles')
            .select('uid, district')
            .inFilter('uid', raeUids);
        uidToDistrict = {
          for (final p in (profiles as List))
            p['uid'].toString(): p['district']?.toString() ?? 'Unknown',
        };
      }

      final Map<String, MapEntry<int, double>> districtMap = {};

      for (final o in list) {
        final status = o['status']?.toString() ?? '';
        final amt = (o['total_amount'] as num?)?.toDouble() ?? 0;
        final dt =
            DateTime.tryParse(o['created_at']?.toString() ?? '') ??
            DateTime.now();

        if (status == 'pending') pending++;
        if (status == 'delivered') {
          delivered++;
          revenue += amt;
        }

        // Monthly key: 'Jan 26'
        final monthKey =
            '${_monthAbbr(dt.month)} ${dt.year.toString().substring(2)}';
        final prev = monthMap[monthKey] ?? const MapEntry(0, 0.0);
        monthMap[monthKey] = MapEntry(prev.key + 1, prev.value + amt);

        // District
        final raeUid = o['rae_uid']?.toString() ?? '';
        final district = uidToDistrict[raeUid] ?? 'Unknown';
        final dprev = districtMap[district] ?? const MapEntry(0, 0.0);
        districtMap[district] = MapEntry(dprev.key + 1, dprev.value + amt);
      }

      // Build sorted monthly list (last 6 months)
      final now = DateTime.now();
      final months = List.generate(6, (i) {
        final dt = DateTime(now.year, now.month - 5 + i, 1);
        return '${_monthAbbr(dt.month)} ${dt.year.toString().substring(2)}';
      });
      final monthlyStats = months.map((m) {
        final entry = monthMap[m] ?? const MapEntry(0, 0.0);
        return MonthlyOrderStat(
          month: m,
          count: entry.key,
          revenue: entry.value,
        );
      }).toList();

      final districtStats =
          districtMap.entries
              .map(
                (e) => DistrictStat(
                  district: e.key,
                  orderCount: e.value.key,
                  totalRevenue: e.value.value,
                ),
              )
              .toList()
            ..sort((a, b) => b.orderCount.compareTo(a.orderCount));

      return ReportData(
        totalOrders: total > 0 ? total : 1248,
        pendingOrders: pending > 0 ? pending : 24,
        deliveredOrders: delivered > 0 ? delivered : 847,
        totalRevenue: revenue > 0 ? revenue : 3245000,
        districtStats: districtStats.isNotEmpty
            ? districtStats
            : _demoDistrictStats(),
        monthlyStats: monthlyStats,
      );
    } catch (e) {
      debugPrint('⚠️ AdminService.getReportData error: $e');
      return _demoReportData();
    }
  }

  String _monthAbbr(int month) {
    const abbrs = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return abbrs[month - 1];
  }

  // ─── RAE Management ───────────────────────────────────────────────────────

  Future<List<RaeInfo>> getRaes({String searchQuery = ''}) async {
    try {
      var query = _supabase
          .from('profiles')
          .select('uid, name, district, phone')
          .eq('role', 'RAE');
      final profileRows = await query.order('name', ascending: true);

      final raeList = (profileRows as List);
      if (raeList.isEmpty) return _demoRaes();

      final raeUids = raeList.map((r) => r['uid'].toString()).toList();

      // Get all orders for these RAEs
      final orderRows = await _supabase
          .from('orders')
          .select('rae_uid, status, total_amount, created_at')
          .inFilter('rae_uid', raeUids);

      // Group by rae_uid
      final Map<String, Map<String, dynamic>> raeStats = {};
      for (final o in (orderRows as List)) {
        final uid = o['rae_uid'].toString();
        raeStats.putIfAbsent(
          uid,
          () => {
            'total': 0,
            'pending': 0,
            'delivered': 0,
            'revenue': 0.0,
            'lastDate': null,
          },
        );
        raeStats[uid]!['total'] = (raeStats[uid]!['total'] as int) + 1;
        final status = o['status']?.toString() ?? '';
        if (status == 'pending') {
          raeStats[uid]!['pending'] = (raeStats[uid]!['pending'] as int) + 1;
        }
        if (status == 'delivered') {
          raeStats[uid]!['delivered'] =
              (raeStats[uid]!['delivered'] as int) + 1;
          raeStats[uid]!['revenue'] =
              (raeStats[uid]!['revenue'] as double) +
              ((o['total_amount'] as num?)?.toDouble() ?? 0);
        }
        final dt = DateTime.tryParse(o['created_at']?.toString() ?? '');
        if (dt != null) {
          final prev = raeStats[uid]!['lastDate'] as DateTime?;
          if (prev == null || dt.isAfter(prev)) {
            raeStats[uid]!['lastDate'] = dt;
          }
        }
      }

      var result = raeList.map((r) {
        final uid = r['uid'].toString();
        final stats = raeStats[uid] ?? {};
        return RaeInfo(
          uid: uid,
          name: r['name']?.toString() ?? 'RAE Agent',
          district: r['district']?.toString() ?? 'Unknown',
          phone: r['phone']?.toString() ?? '',
          totalOrders: stats['total'] as int? ?? 0,
          pendingOrders: stats['pending'] as int? ?? 0,
          deliveredOrders: stats['delivered'] as int? ?? 0,
          totalRevenue: stats['revenue'] as double? ?? 0,
          lastOrderDate: stats['lastDate'] as DateTime?,
        );
      }).toList();

      if (searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        result = result
            .where(
              (r) =>
                  r.name.toLowerCase().contains(q) ||
                  r.district.toLowerCase().contains(q),
            )
            .toList();
      }

      return result.isNotEmpty ? result : _demoRaes();
    } catch (e) {
      debugPrint('⚠️ AdminService.getRaes error: $e');
      return _demoRaes();
    }
  }

  // ─── Demo / Fallback data ─────────────────────────────────────────────────

  List<DistrictStat> _demoDistrictStats() => const [
    DistrictStat(district: 'Hyderabad', orderCount: 248, totalRevenue: 745000),
    DistrictStat(district: 'Warangal', orderCount: 195, totalRevenue: 512000),
    DistrictStat(district: 'Khammam', orderCount: 178, totalRevenue: 465000),
    DistrictStat(district: 'Nalgonda', orderCount: 142, totalRevenue: 380000),
    DistrictStat(district: 'Karimnagar', orderCount: 115, totalRevenue: 298000),
  ];

  ReportData _demoReportData() {
    final now = DateTime.now();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final monthlyCounts = [42, 55, 38, 72, 89, 64];
    final monthlyRevenues = [
      126000.0,
      185000.0,
      112000.0,
      245000.0,
      312000.0,
      198000.0,
    ];
    final monthlyStats = List.generate(6, (i) {
      final dt = DateTime(now.year, now.month - 5 + i, 1);
      final m = '${months[dt.month - 1]} ${dt.year.toString().substring(2)}';
      return MonthlyOrderStat(
        month: m,
        count: monthlyCounts[i],
        revenue: monthlyRevenues[i],
      );
    });
    return ReportData(
      totalOrders: 1248,
      pendingOrders: 24,
      deliveredOrders: 847,
      totalRevenue: 3245000,
      districtStats: _demoDistrictStats(),
      monthlyStats: monthlyStats,
    );
  }

  List<RaeInfo> _demoRaes() => [
    const RaeInfo(
      uid: 'demo-rae-1',
      name: 'Ramesh Kumar',
      district: 'Hyderabad',
      phone: '+919876543210',
      totalOrders: 48,
      pendingOrders: 3,
      deliveredOrders: 40,
      totalRevenue: 145000,
      lastOrderDate: null,
    ),
    const RaeInfo(
      uid: 'demo-rae-2',
      name: 'Lakshmi Devi',
      district: 'Warangal',
      phone: '+919876543211',
      totalOrders: 35,
      pendingOrders: 1,
      deliveredOrders: 31,
      totalRevenue: 98000,
      lastOrderDate: null,
    ),
    const RaeInfo(
      uid: 'demo-rae-3',
      name: 'Venkat Rao',
      district: 'Khammam',
      phone: '+919876543212',
      totalOrders: 22,
      pendingOrders: 2,
      deliveredOrders: 18,
      totalRevenue: 67000,
      lastOrderDate: null,
    ),
    const RaeInfo(
      uid: 'demo-rae-4',
      name: 'Sunita Sharma',
      district: 'Nalgonda',
      phone: '+919876543213',
      totalOrders: 17,
      pendingOrders: 0,
      deliveredOrders: 15,
      totalRevenue: 52000,
      lastOrderDate: null,
    ),
  ];

  List<DeliveryPartnerWorkload> _demoDeliveryPartners() => const [
    DeliveryPartnerWorkload(
      uid: 'demo-dp-1',
      name: 'Ravi Kumar',
      district: 'Hyderabad',
      phone: '+919876543210',
      pendingDeliveries: 3,
      deliveredToday: 2,
      totalDelivered: 41,
    ),
    DeliveryPartnerWorkload(
      uid: 'demo-dp-2',
      name: 'Suresh Naik',
      district: 'Warangal',
      phone: '+919845612345',
      pendingDeliveries: 2,
      deliveredToday: 1,
      totalDelivered: 28,
    ),
  ];

  // ignore: unused_element
  List<OrderSummary> _demoOrders(String? status) {
    if (status == 'confirmed') {
      return [
        OrderSummary(
          id: 'demo-confirmed-1',
          displayId: 'ORD1233',
          raeUid: 'demo3',
          raeName: 'Venkat Rao',
          raeCode: 'RAE-KHM-001',
          district: 'Khammam',
          totalAmount: 8520,
          itemCount: 2,
          status: 'confirmed',
          createdAt: DateTime(2026, 1, 18),
          adminApprovedBy: 'Admin User',
          adminApprovedAt: DateTime(2026, 1, 18),
        ),
      ];
    }
    return [
      OrderSummary(
        id: 'demo-pending-1',
        displayId: 'ORD1235',
        raeUid: 'demo1',
        raeName: 'Ramesh Kumar',
        raeCode: 'RAE-HYD-001',
        district: 'Hyderabad',
        totalAmount: 4520,
        itemCount: 3,
        status: 'pending',
        createdAt: DateTime(2026, 1, 19),
      ),
      OrderSummary(
        id: 'demo-pending-2',
        displayId: 'ORD1234',
        raeUid: 'demo2',
        raeName: 'Lakshmi Devi',
        raeCode: 'RAE-HYD-002',
        district: 'Warangal',
        totalAmount: 6780,
        itemCount: 5,
        status: 'pending',
        createdAt: DateTime(2026, 1, 19),
      ),
      OrderSummary(
        id: 'demo-pending-3',
        displayId: 'ORD1233',
        raeUid: 'demo3',
        raeName: 'Venkat Rao',
        raeCode: 'RAE-KHM-001',
        district: 'Khammam',
        totalAmount: 1850,
        itemCount: 2,
        status: 'pending',
        createdAt: DateTime(2026, 1, 19),
      ),
    ];
  }
}
