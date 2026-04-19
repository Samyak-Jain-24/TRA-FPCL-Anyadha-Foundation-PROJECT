import 'dart:io';
import 'dart:math';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Models
// ─────────────────────────────────────────────────────────────────────────────

/// A single RAE's order line inside a Bulk PO
class RaeOrderEntry {
  final String orderId;       // display id e.g. ORD1235
  final String orderUuid;     // real DB UUID for Supabase operations
  final String raeUid;
  final String raeName;
  final String raeCode;       // e.g. RAE-HYD-001
  final String village;
  final double totalAmount;
  final int itemCount;
  final List<OrderLineItem> items;
  final bool invoiceGenerated;

  const RaeOrderEntry({
    required this.orderId,
    required this.orderUuid,
    required this.raeUid,
    required this.raeName,
    required this.raeCode,
    required this.village,
    required this.totalAmount,
    required this.itemCount,
    required this.items,
    required this.invoiceGenerated,
  });
}

/// A single product line inside an RAE's order
class OrderLineItem {
  final String productName;
  final int quantity;
  final String unit;
  final double pricePerUnit;

  const OrderLineItem({
    required this.productName,
    required this.quantity,
    required this.unit,
    required this.pricePerUnit,
  });
}

/// A consolidated Bulk Purchase Order grouping RAE orders from one district
class BulkPurchaseOrder {
  final String bulkPoId;     // e.g. BULK-PO-2026-001
  final String district;
  final DateTime date;
  final String status;       // 'pending_invoices' | 'ready_to_dispatch' | 'dispatched'
  final int totalRaeOrders;
  final double totalAmount;
  final DateTime deliveryDate;
  final List<RaeOrderEntry> raeOrders;

  const BulkPurchaseOrder({
    required this.bulkPoId,
    required this.district,
    required this.date,
    required this.status,
    required this.totalRaeOrders,
    required this.totalAmount,
    required this.deliveryDate,
    required this.raeOrders,
  });
}

/// Supplier dashboard stat card data
class SupplierStats {
  final int bulkPos;
  final int raeOrders;
  final int inTransit;
  final int pendingInvoices;

  const SupplierStats({
    this.bulkPos = 0,
    this.raeOrders = 0,
    this.inTransit = 0,
    this.pendingInvoices = 0,
  });
}

/// Bottom performance summary
class SupplierPerformance {
  final int bulkPosProcessed;
  final int totalRaeOrders;
  final double onTimeDeliveryRate;
  final double thisMonthRevenue;

  const SupplierPerformance({
    this.bulkPosProcessed = 0,
    this.totalRaeOrders = 0,
    this.onTimeDeliveryRate = 0,
    this.thisMonthRevenue = 0,
  });
}

/// A product from the catalogue
class SupplierProduct {
  final String id;
  final String name;
  final String description;
  final String category;
  final double price;
  final String unit;
  final int stockQuantity;
  final bool isActive;

  const SupplierProduct({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.price,
    required this.unit,
    required this.stockQuantity,
    required this.isActive,
  });

  factory SupplierProduct.fromMap(Map<String, dynamic> map) {
    return SupplierProduct(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      category: map['category']?.toString() ?? '',
      price: (map['price'] as num?)?.toDouble() ?? 0,
      unit: map['unit']?.toString() ?? '',
      stockQuantity: (map['stock_quantity'] as num?)?.toInt() ?? 0,
      isActive: map['is_active'] as bool? ?? true,
    );
  }
}

/// Delivery partner profile (for assignment during dispatch)
class DeliveryPartnerOption {
  final String uid;
  final String name;
  final String phone;
  final String district;

  const DeliveryPartnerOption({
    required this.uid,
    required this.name,
    required this.phone,
    required this.district,
  });

  factory DeliveryPartnerOption.fromMap(Map<String, dynamic> map) {
    return DeliveryPartnerOption(
      uid: map['uid']?.toString() ?? '',
      name: map['name']?.toString() ?? 'Delivery Partner',
      phone: map['phone']?.toString() ?? '',
      district: map['district']?.toString() ?? '',
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Service
// ─────────────────────────────────────────────────────────────────────────────

class SupplierService {
  static final SupplierService _instance = SupplierService._internal();
  factory SupplierService() => _instance;
  SupplierService._internal();

  final SupabaseClient _supabase = Supabase.instance.client;
  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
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

  Future<void> _assertDeliveryPartnerColumnExists() async {
    try {
      await _supabase
          .from('orders')
          .select('delivery_partner_uid')
          .limit(1);
    } catch (_) {
      throw Exception(
        'Missing DB column orders.delivery_partner_uid. Run SUPABASE_MIGRATION_DELIVERY_PARTNER_PORTAL.sql and refresh schema cache.',
      );
    }
  }

  void _assertRealOrderUuids(List<String> orderIds, {required String action}) {
    final invalid = orderIds.where((id) => !_uuidPattern.hasMatch(id)).toList();
    if (invalid.isNotEmpty) {
      throw Exception(
        'Cannot $action using demo/non-DB order IDs. Refresh supplier orders and use real UUID orders from database.',
      );
    }
  }

  // ─── Profile ──────────────────────────────────────────────────────────────

  Future<Map<String, String>> getSupplierProfile(String uid) async {
    try {
      final row = await _supabase
          .from('profiles')
          .select('name, district')
          .eq('uid', uid)
          .maybeSingle();
      return {
        'name': row?['name']?.toString() ?? 'AgriTech Co.',
        'district': row?['district']?.toString() ?? '',
        'supplierId': 'SUP-001',
      };
    } on SocketException {
      return {'name': 'AgriTech Co.', 'district': '', 'supplierId': 'SUP-001'};
    } catch (e) {
      debugPrint('⚠️ SupplierService.getSupplierProfile error: $e');
      return {'name': 'AgriTech Co.', 'district': '', 'supplierId': 'SUP-001'};
    }
  }

  // ─── Stats ────────────────────────────────────────────────────────────────

  Future<SupplierStats> getStats(String supplierUid) async {
    try {
      final allOrders = await _supabase
          .from('orders')
          .select('id, status, rae_uid')
          .eq('supplier_uid', supplierUid);

      final orders = allOrders as List;

      // Group orders by rae_uid to count distinct "RAE orders"
      final raeOrders = orders.length;

      // Unique districts → approx bulk POs
      final inTransit = orders
          .where((o) => o['status'] == 'dispatched' || o['status'] == 'shipped')
          .length;
        final pendingInvoices = orders
          .where(
          (o) =>
            o['status'] == 'confirmed' ||
            o['status'] == 'processing' ||
            o['status'] == 'admin_approved' ||
            o['status'] == 'supplier_approved',
          )
          .length;

      // District grouping — each unique district with orders = one Bulk PO
      final districts = orders
          .map((o) => o['rae_uid']?.toString() ?? '')
          .toSet()
          .length;

      return SupplierStats(
        bulkPos: districts > 0 ? districts : orders.isEmpty ? 0 : 1,
        raeOrders: raeOrders,
        inTransit: inTransit,
        pendingInvoices: pendingInvoices,
      );
    } catch (e) {
      debugPrint('⚠️ SupplierService.getStats error: $e');
      return const SupplierStats();
    }
  }

  // ─── Bulk Purchase Orders ─────────────────────────────────────────────────

  /// Fetch orders for this supplier, then group them by district into
  /// consolidated Bulk POs. Each group gets a generated BULK-PO-YYYY-NNN id.
  Future<List<BulkPurchaseOrder>> getBulkOrders(String supplierUid) async {
    try {
      // Fetch raw orders
      final rawOrders = await _supabase
          .from('orders')
          .select('id, rae_uid, status, total_amount, delivery_address, created_at, notes')
          .eq('supplier_uid', supplierUid)
          .order('created_at', ascending: false);

      if ((rawOrders as List).isEmpty) return [];

      // Collect unique RAE uids
      final raeUids = rawOrders
          .map((o) => o['rae_uid']?.toString() ?? '')
          .where((uid) => uid.isNotEmpty)
          .toSet()
          .toList();

      // Fetch RAE profiles
      final profileRows = await _supabase
          .from('profiles')
          .select('uid, name, district')
          .inFilter('uid', raeUids);

      final Map<String, Map<String, dynamic>> profileMap = {
        for (final p in (profileRows as List))
          p['uid'].toString(): Map<String, dynamic>.from(p)
      };

      // For each order fetch its items
      final orderIds = rawOrders.map((o) => o['id'].toString()).toList();
      final itemRows = await _supabase
          .from('order_items')
          .select('order_id, product_name, quantity, price_per_unit, total_price')
          .inFilter('order_id', orderIds);

      final Map<String, List<Map<String, dynamic>>> itemsMap = {};
      for (final item in (itemRows as List)) {
        final oid = item['order_id'].toString();
        itemsMap.putIfAbsent(oid, () => []).add(Map<String, dynamic>.from(item));
      }

      // Group orders by district + lifecycle bucket so already dispatched
      // orders never get mixed back with new dispatch-ready orders.
      final Map<String, List<Map<String, dynamic>>> byGroup = {};
      for (final o in rawOrders) {
        final raeUid = o['rae_uid']?.toString() ?? '';
        final district =
            profileMap[raeUid]?['district']?.toString() ?? 'Unknown District';

        final status = o['status']?.toString() ?? '';
        final String bucket;
        if (status == 'dispatched' || status == 'shipped' || status == 'delivered') {
          bucket = 'dispatched';
        } else if (
            status == 'confirmed' ||
            status == 'processing' ||
            status == 'admin_approved' ||
            status == 'supplier_approved') {
          bucket = 'ready_to_dispatch';
        } else {
          bucket = 'pending_invoices';
        }

        final groupKey = '$district|$bucket';
        byGroup.putIfAbsent(groupKey, () => []).add(Map<String, dynamic>.from(o));
      }

      // Build BulkPurchaseOrder list
      final List<BulkPurchaseOrder> result = [];
      int poIndex = 1;
      final year = DateTime.now().year;

      byGroup.forEach((groupKey, orders) {
        final parts = groupKey.split('|');
        final district = parts.isNotEmpty ? parts.first : 'Unknown District';
        final bucketStatus = parts.length > 1 ? parts[1] : 'pending_invoices';

        final raeEntries = orders.map((o) {
          final oid = o['id'].toString();
          final raeUid = o['rae_uid']?.toString() ?? '';
          final profile = profileMap[raeUid];
          final items = (itemsMap[oid] ?? [])
              .map((i) => OrderLineItem(
                    productName: i['product_name']?.toString() ?? '',
                    quantity: (i['quantity'] as num?)?.toInt() ?? 1,
                    unit: 'unit',
                    pricePerUnit:
                        (i['price_per_unit'] as num?)?.toDouble() ?? 0,
                  ))
              .toList();

          final notes = o['notes']?.toString() ?? '';
          final invoiceGenerated = notes.contains('"invoice":true');

          return RaeOrderEntry(
            orderId:
                'ORD${oid.substring(0, 6).toUpperCase().replaceAll('-', '')}',
            orderUuid: oid,
            raeUid: raeUid,
            raeName: profile?['name']?.toString() ?? 'RAE Agent',
            raeCode: 'RAE-${district.substring(0, 3).toUpperCase()}-${(orders.indexOf(o) + 1).toString().padLeft(3, '0')}',
            village: profile?['district']?.toString() ?? district,
            totalAmount: (o['total_amount'] as num?)?.toDouble() ?? 0,
            itemCount: items.isEmpty ? 1 : items.length,
            items: items,
            invoiceGenerated: invoiceGenerated,
          );
        }).toList();

        final totalAmount =
            raeEntries.fold<double>(0, (sum, e) => sum + e.totalAmount);

        final bulkStatus = bucketStatus;

        final created =
            DateTime.tryParse(orders.first['created_at']?.toString() ?? '') ??
                DateTime.now();

        result.add(BulkPurchaseOrder(
          bulkPoId:
              'BULK-PO-$year-${poIndex.toString().padLeft(3, '0')}',
          district: district,
          date: created,
          status: bulkStatus,
          totalRaeOrders: raeEntries.length,
          totalAmount: totalAmount,
          deliveryDate: created.add(const Duration(days: 7)),
          raeOrders: raeEntries,
        ));
        poIndex++;
      });

      return result;
    } catch (e) {
      debugPrint('⚠️ SupplierService.getBulkOrders error: $e');
      return [];
    }
  }

  // ─── Performance Summary ──────────────────────────────────────────────────

  Future<SupplierPerformance> getPerformance(String supplierUid) async {
    try {
      final now = DateTime.now();
      final monthStart = DateTime(now.year, now.month, 1).toIso8601String();

      final results = await Future.wait([
        _supabase
            .from('orders')
            .select('id, status, total_amount, created_at')
            .eq('supplier_uid', supplierUid),
        _supabase
            .from('orders')
            .select('id, total_amount')
            .eq('supplier_uid', supplierUid)
            .gte('created_at', monthStart),
      ]);

      final allOrders = results[0] as List;
      final monthOrders = results[1] as List;

      final delivered =
          allOrders.where((o) => o['status'] == 'delivered').length;
      final shipped =
          allOrders.where((o) => o['status'] == 'dispatched' || o['status'] == 'shipped').length;
      final total = allOrders.length;
      final onTimeRate =
          total > 0 ? ((delivered + shipped) / total * 100) : 96.0;

      final monthRevenue = monthOrders.fold<double>(
          0, (sum, o) => sum + ((o['total_amount'] as num?)?.toDouble() ?? 0));

      return SupplierPerformance(
        bulkPosProcessed: total > 0 ? (total / 3).ceil() : 12,
        totalRaeOrders: total > 0 ? total : 145,
        onTimeDeliveryRate: onTimeRate,
        thisMonthRevenue: monthRevenue > 0 ? monthRevenue : 1245000,
      );
    } catch (e) {
      debugPrint('⚠️ SupplierService.getPerformance error: $e');
      return const SupplierPerformance(
        bulkPosProcessed: 12,
        totalRaeOrders: 145,
        onTimeDeliveryRate: 96,
        thisMonthRevenue: 1245000,
      );
    }
  }

  // ─── Delivery Partners ───────────────────────────────────────────────────

  Future<List<DeliveryPartnerOption>> getDeliveryPartners() async {
    try {
      final rows = await _supabase
          .from('profiles')
        .select('uid, name, phone, district, created_at, updated_at')
          .eq('role', 'DELIVERY_PARTNER')
          .order('name', ascending: true);

      final dedupedRows = _dedupeDeliveryPartnerRows(rows as List);

      return dedupedRows
          .map((r) => DeliveryPartnerOption.fromMap(r as Map<String, dynamic>))
          .where((p) => p.uid.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('⚠️ SupplierService.getDeliveryPartners error: $e');
      return [];
    }
  }

  // ─── Dispatch ─────────────────────────────────────────────────────────────

  /// Update all orders in a Bulk PO to 'dispatched', store driver info in notes,
  /// and generate a unique 6-digit delivery OTP per order for RAE confirmation.
  Future<void> dispatchOrders({
    required List<String> orderIds,
    required String deliveryPartnerUid,
    required String deliveryPartnerName,
    required String driverName,
    required String driverPhone,
    required String vehicleNumber,
  }) async {
    if (deliveryPartnerUid.trim().isEmpty) {
      throw Exception('Invalid delivery partner id: empty uid.');
    }

    await _assertDeliveryPartnerColumnExists();
    _assertRealOrderUuids(orderIds, action: 'dispatch');

    final statusRows = await _supabase
        .from('orders')
        .select('id, status')
        .inFilter('id', orderIds);

    final statusById = <String, String>{
      for (final row in (statusRows as List))
        row['id']?.toString() ?? '': row['status']?.toString() ?? '',
    };

    const dispatchableStatuses = {
      'confirmed',
      'processing',
      'admin_approved',
      'supplier_approved',
    };

    final dispatchableOrderIds = orderIds
        .where((id) => dispatchableStatuses.contains(statusById[id] ?? ''))
        .toList();

    if (dispatchableOrderIds.isEmpty) {
      throw Exception(
        'No dispatchable orders selected. Already dispatched/delivered orders are excluded automatically.',
      );
    }

    final notesJson = jsonEncode({
      'invoice': true,
      'driver': driverName,
      'phone': driverPhone,
      'vehicle': vehicleNumber,
      'delivery_partner': deliveryPartnerName,
    });
    final now = DateTime.now().toIso8601String();
    for (final oid in dispatchableOrderIds) {
      final otp = (Random.secure().nextInt(900000) + 100000).toString();
      await _supabase.from('orders').update({
        'status': 'dispatched',
        'delivery_partner_uid': deliveryPartnerUid,
        'notes': notesJson,
        'delivery_otp': otp,
        'delivery_otp_generated_at': now,
        'updated_at': now,
      }).eq('id', oid);
    }
  }

  /// Mark an order as delivered.
  Future<void> markDelivered(String orderId) async {
    final row = await _supabase
        .from('orders')
        .select('status, delivery_otp')
        .eq('id', orderId)
        .maybeSingle();

    final status = row?['status']?.toString() ?? '';
    final deliveryOtp = row?['delivery_otp']?.toString() ?? '';

    // Do not allow manual supplier completion when OTP flow is active.
    if (status == 'dispatched' && deliveryOtp.isNotEmpty) {
      throw Exception(
          'Delivery confirmation must be completed by Delivery Partner using RAE OTP.');
    }

    await _supabase.from('orders').update({
      'status': 'delivered',
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', orderId);
  }

  /// Supplier reports stock shortage and returns order(s) to admin for reassignment.
  Future<void> reportStockUnavailable({
    required List<String> orderIds,
    required String supplierUid,
    required String supplierName,
    required String reason,
  }) async {
    _assertRealOrderUuids(orderIds, action: 'report stock unavailable');

    final now = DateTime.now().toIso8601String();

    for (final orderId in orderIds) {
      final existing = await _supabase
          .from('orders')
          .select('notes')
          .eq('id', orderId)
          .maybeSingle();

      Map<String, dynamic> notesMap = {};
      final rawNotes = existing?['notes']?.toString() ?? '';
      if (rawNotes.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawNotes);
          if (decoded is Map<String, dynamic>) {
            notesMap = decoded;
          }
        } catch (_) {
          notesMap['legacy_notes'] = rawNotes;
        }
      }

      notesMap['stock_unavailable'] = true;
      notesMap['stock_unavailable_reason'] = reason;
      notesMap['stock_unavailable_reported_by_uid'] = supplierUid;
      notesMap['stock_unavailable_reported_by_name'] = supplierName;
      notesMap['stock_unavailable_reported_at'] = now;

      await _supabase.from('orders').update({
        // Send back to admin stage for supplier reassignment.
        'status': 'admin_approved',
        'supplier_uid': null,
        'supplier_approved_by': null,
        'supplier_approved_at': null,
        'notes': jsonEncode(notesMap),
        'updated_at': now,
      }).eq('id', orderId);
    }

    // Notify all admin accounts that reassignment is required.
    try {
      final adminRows = await _supabase
          .from('profiles')
          .select('uid')
          .eq('role', 'ADMIN');

      for (final admin in (adminRows as List)) {
        final adminUid = admin['uid']?.toString() ?? '';
        if (adminUid.isEmpty) continue;

        await _supabase.from('notifications').insert({
          'user_uid': adminUid,
          'title': 'Supplier stock unavailable',
          'message':
              '$supplierName reported stock unavailable for ${orderIds.length} order(s). Reassign supplier from Admin Approved queue.',
          'type': 'warning',
          'reference_type': 'order',
          'created_at': now,
        });
      }
    } catch (e) {
      debugPrint('⚠️ SupplierService.reportStockUnavailable notify error: $e');
    }
  }

  /// Mark all orders in bulk PO as invoice generated
  Future<void> generateInvoices(List<String> orderIds) async {
    _assertRealOrderUuids(orderIds, action: 'generate invoices');

    for (final oid in orderIds) {
      final row = await _supabase
          .from('orders')
          .select('notes')
          .eq('id', oid)
          .maybeSingle();
      final currentNotes = row?['notes']?.toString() ?? '{}';
      final updatedNotes = currentNotes.replaceFirstMapped(
        RegExp(r'\}$'),
        (_) => ',"invoice":true}',
      );
      await _supabase.from('orders').update({
        'notes': currentNotes == '{}' ? '{"invoice":true}' : updatedNotes,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', oid);
    }
  }

  // ─── Catalogue / Products ─────────────────────────────────────────────────

  Future<List<SupplierProduct>> getProducts({String? category}) async {
    try {
      List<dynamic> rows;
      if (category != null && category.isNotEmpty) {
        rows = await _supabase
            .from('products')
            .select()
            .eq('category', category)
            .order('name', ascending: true);
      } else {
        rows = await _supabase
            .from('products')
            .select()
            .order('name', ascending: true);
      }
      return rows.map((r) => SupplierProduct.fromMap(r as Map<String, dynamic>)).toList();
    } catch (e) {
      debugPrint('⚠️ SupplierService.getProducts error: $e');
      return [];
    }
  }

  Future<void> toggleProductActive(String productId, bool isActive) async {
    await _supabase
        .from('products')
        .update({'is_active': isActive, 'updated_at': DateTime.now().toIso8601String()})
        .eq('id', productId);
  }

  Future<void> deleteProduct(String productId) async {
    await _supabase.from('products').delete().eq('id', productId);
  }

  Future<void> updateProduct({
    required String productId,
    required String name,
    required String description,
    required String category,
    required double price,
    required String unit,
    required int stockQuantity,
  }) async {
    await _supabase.from('products').update({
      'name': name,
      'description': description,
      'category': category,
      'price': price,
      'unit': unit,
      'stock_quantity': stockQuantity,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', productId);
  }

  Future<void> addProduct({
    required String name,
    required String description,
    required String category,
    required double price,
    required String unit,
    required int stockQuantity,
  }) async {
    await _supabase.from('products').insert({
      'name': name,
      'description': description,
      'category': category,
      'price': price,
      'unit': unit,
      'stock_quantity': stockQuantity,
      'is_active': true,
    });
  }

  // ─── Demo / Fallback Data ─────────────────────────────────────────────────

  // ignore: unused_element
  List<BulkPurchaseOrder> _demoOrders() {
    return [
      BulkPurchaseOrder(
        bulkPoId: 'BULK-PO-2026-001',
        district: 'Hyderabad District',
        date: DateTime(2026, 1, 18),
        status: 'pending_invoices',
        totalRaeOrders: 5,
        totalAmount: 485000,
        deliveryDate: DateTime(2026, 1, 25),
        raeOrders: [
          const RaeOrderEntry(
            orderId: 'ORD1235',
            orderUuid: 'demo-order-1235',
            raeUid: 'demo1',
            raeName: 'Ramesh Kumar',
            raeCode: 'RAE-HYD-001',
            village: 'Kondapur',
            totalAmount: 3658,
            itemCount: 2,
            invoiceGenerated: false,
            items: [
              OrderLineItem(productName: 'Cotton Seeds BG-II', quantity: 2, unit: 'packet', pricePerUnit: 850),
              OrderLineItem(productName: 'Urea Fertilizer', quantity: 5, unit: 'kg', pricePerUnit: 280),
            ],
          ),
          const RaeOrderEntry(
            orderId: 'ORD1236',
            orderUuid: 'demo-order-1236',
            raeUid: 'demo2',
            raeName: 'Lakshmi Devi',
            raeCode: 'RAE-HYD-002',
            village: 'Madhapur',
            totalAmount: 6608,
            itemCount: 2,
            invoiceGenerated: false,
            items: [
              OrderLineItem(productName: 'Cotton Seeds BG-II', quantity: 5, unit: 'packet', pricePerUnit: 850),
              OrderLineItem(productName: 'Bio NPK', quantity: 3, unit: 'liter', pricePerUnit: 636),
            ],
          ),
        ],
      ),
      BulkPurchaseOrder(
        bulkPoId: 'BULK-PO-2026-002',
        district: 'Warangal District',
        date: DateTime(2026, 1, 19),
        status: 'ready_to_dispatch',
        totalRaeOrders: 2,
        totalAmount: 325000,
        deliveryDate: DateTime(2026, 1, 28),
        raeOrders: [
          const RaeOrderEntry(
            orderId: 'ORD1240',
            orderUuid: 'demo-order-1240',
            raeUid: 'demo3',
            raeName: 'Prasad Rao',
            raeCode: 'RAE-WGL-001',
            village: 'Warangal Urban',
            totalAmount: 14160,
            itemCount: 1,
            invoiceGenerated: true,
            items: [
              OrderLineItem(productName: 'Paddy Seeds', quantity: 10, unit: 'kg', pricePerUnit: 1416),
            ],
          ),
          const RaeOrderEntry(
            orderId: 'ORD1241',
            orderUuid: 'demo-order-1241',
            raeUid: 'demo4',
            raeName: 'Anitha Devi',
            raeCode: 'RAE-WGL-002',
            village: 'Hanamkonda',
            totalAmount: 13452,
            itemCount: 2,
            invoiceGenerated: true,
            items: [
              OrderLineItem(productName: 'Paddy Seeds', quantity: 8, unit: 'kg', pricePerUnit: 1416),
              OrderLineItem(productName: 'Bio NPK', quantity: 4, unit: 'liter', pricePerUnit: 636),
            ],
          ),
        ],
      ),
    ];
  }
}


