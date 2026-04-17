// ignore_for_file: avoid_print
// Shared in-memory fixtures, fake services, and the InMemoryOrderStore
// used across all E2E integration workflow tests.
//
// All fake services read from and write to [InMemoryOrderStore] so the
// order's state advances across stages without touching Supabase or Firebase.

import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/services/sme_service.dart';
import 'package:tra_fpcl_app/services/admin_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// In-Memory Order Store
// ─────────────────────────────────────────────────────────────────────────────

/// A simple observable in-memory "database" shared across all fake services.
class InMemoryOrderStore {
  final Map<String, Map<String, dynamic>> orders = {};
  final List<String> callLog = [];

  String createOrder({
    required String id,
    required String raeUid,
    required double totalAmount,
  }) {
    orders[id] = {
      'id': id,
      'rae_uid': raeUid,
      'status': 'pending',
      'total_amount': totalAmount,
      'created_at': DateTime.now().toIso8601String(),
      'payment_status': 'pending',
    };
    callLog.add('createOrder:$id');
    return id;
  }

  void updateStatus(String orderId, String newStatus, {Map<String, dynamic>? extra}) {
    if (!orders.containsKey(orderId)) throw Exception('Order not found: $orderId');
    orders[orderId]!['status'] = newStatus;
    if (extra != null) orders[orderId]!.addAll(extra);
    callLog.add('updateStatus:$orderId->$newStatus');
  }

  String? getStatus(String orderId) => orders[orderId]?['status']?.toString();
}

// ─────────────────────────────────────────────────────────────────────────────
// Fake SME Service
// ─────────────────────────────────────────────────────────────────────────────

class FakeSmeService extends Fake implements SmeService {
  final InMemoryOrderStore store;
  final String district;

  bool approveCalled = false;
  bool rejectCalled = false;

  FakeSmeService(this.store, {this.district = 'Visakhapatnam'});

  @override
  Future<Map<String, String>> getSmeProfile(String uid) async =>
      {'name': 'Test SME Advisor', 'district': district};

  @override
  Future<Map<String, dynamic>?> getRaeProfile(String raeUid) async =>
      {'name': 'Test RAE', 'district': district};

  @override
  Future<int> getOrderItemsCount(String orderId) async => 3;

  @override
  Future<List<dynamic>> getPendingOrdersForDistrict(String smeDistrict) async {
    return store.orders.values
        .where((o) => o['status'] == 'pending')
        .toList();
  }

  @override
  Future<void> approveOrder(String orderId, String smeUid, String smeName) async {
    approveCalled = true;
    store.updateStatus(orderId, 'sme_approved', extra: {
      'sme_uid': smeUid,
      'sme_approved_by': smeName,
      'sme_approved_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<void> rejectOrder(String orderId, String reason) async {
    rejectCalled = true;
    store.updateStatus(orderId, 'cancelled', extra: {'cancellation_reason': reason});
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Fake Admin Service (subset of methods needed for tests)
// ─────────────────────────────────────────────────────────────────────────────

class FakeAdminService extends Fake implements AdminService {
  final InMemoryOrderStore store;

  bool paymentMarkedCalled = false;
  bool adminApproveCalled = false;
  bool supplierApproveCalled = false;
  bool dispatchCalled = false;
  bool deliverCalled = false;
  bool cancelCalled = false;

  FakeAdminService(this.store);

  @override
  Future<Map<String, String>> getAdminProfile(String uid) async =>
      {'name': 'Test FPCL Admin', 'district': 'Hyderabad'};

  @override
  Future<List<OrderSummary>> getAllOrders({String? status}) async {
    final filtered = store.orders.values.where((o) {
      if (status == null) return true;
      return o['status'] == status;
    }).toList();

    return filtered.asMap().entries.map((entry) {
      final o = entry.value;
      final oid = o['id'].toString();
      return OrderSummary(
        id: oid,
        displayId: oid.length >= 6
            ? 'ORD${oid.substring(0, 6).toUpperCase().replaceAll('-', '')}'
            : 'ORDER',
        raeUid: o['rae_uid']?.toString() ?? '',
        raeName: 'Test RAE',
        raeCode: 'RAE-TST-001',
        district: 'Visakhapatnam',
        totalAmount: (o['total_amount'] as num?)?.toDouble() ?? 0,
        itemCount: 3,
        status: o['status']?.toString() ?? 'pending',
        createdAt: DateTime.tryParse(o['created_at']?.toString() ?? '') ?? DateTime.now(),
      );
    }).toList();
  }

  @override
  Future<void> markPaymentCompleted(
    String orderId,
    String paymentReference, {
    String? receiptUrl,
  }) async {
    paymentMarkedCalled = true;
    store.updateStatus(orderId, 'payment_completed', extra: {
      'payment_status': 'completed',
      'payment_reference': paymentReference,
      'payment_completed_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<void> approveByAdmin(String orderId, String adminName) async {
    adminApproveCalled = true;
    store.updateStatus(orderId, 'admin_approved', extra: {
      'admin_approved_by': adminName,
      'admin_approved_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<void> approveBySupplier(
    String orderId,
    String supplierUid,
    String supplierName,
  ) async {
    supplierApproveCalled = true;
    store.updateStatus(orderId, 'supplier_approved', extra: {
      'supplier_uid': supplierUid,
      'supplier_approved_by': supplierName,
      'supplier_approved_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<void> markDispatched(String orderId, {String? trackingNumber}) async {
    dispatchCalled = true;
    store.updateStatus(orderId, 'dispatched', extra: {
      'dispatched_at': DateTime.now().toIso8601String(),
      if (trackingNumber != null) 'tracking_number': trackingNumber,
    });
  }

  @override
  Future<void> markDelivered(String orderId) async {
    deliverCalled = true;
    store.updateStatus(orderId, 'delivered');
  }

  @override
  Future<Map<String, dynamic>> cancelOrder(
    String orderId,
    String reason, {
    String? cancelledBy,
    bool initiateRefund = false,
  }) async {
    cancelCalled = true;
    store.updateStatus(orderId, 'cancelled', extra: {
      'cancellation_reason': reason,
      'cancelled_by': cancelledBy,
      'cancelled_at': DateTime.now().toIso8601String(),
    });
    return {'success': true};
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Test Helpers
// ─────────────────────────────────────────────────────────────────────────────

const String kTestOrderId = 'uuid-e2e-abc123-test-order';
const String kTestRaeUid  = 'rae-uid-test-001';
const String kTestSmeUid  = 'sme-uid-test-001';
const String kTestAdminUid = 'admin-uid-test-001';
const String kTestSupplierUid = 'supplier-uid-test-001';
const String kTestDeliveryPartnerUid = 'dp-uid-test-001';

/// Builds a fresh store with [kTestOrderId] in `pending` status, ready for Stage 1.
InMemoryOrderStore buildStoreWithPendingOrder() {
  final store = InMemoryOrderStore();
  store.createOrder(
    id: kTestOrderId,
    raeUid: kTestRaeUid,
    totalAmount: 3540.0,
  );
  return store;
}

/// Advances store state to a given status by calling all preceding stage fakes.
Future<InMemoryOrderStore> buildStoreAtStatus(String targetStatus) async {
  final store = buildStoreWithPendingOrder();
  final fakeAdmin = FakeAdminService(store);
  final fakeSme = FakeSmeService(store);

  if (targetStatus == 'pending') return store;

  await fakeSme.approveOrder(kTestOrderId, kTestSmeUid, 'Test SME');
  if (targetStatus == 'sme_approved') return store;

  await fakeAdmin.markPaymentCompleted(kTestOrderId, 'REF-TEST-001');
  if (targetStatus == 'payment_completed') return store;

  await fakeAdmin.approveByAdmin(kTestOrderId, 'Test Admin');
  if (targetStatus == 'admin_approved') return store;

  await fakeAdmin.approveBySupplier(kTestOrderId, kTestSupplierUid, 'Test Supplier');
  if (targetStatus == 'supplier_approved') return store;

  await fakeAdmin.markDispatched(kTestOrderId, trackingNumber: 'TRK-001');
  if (targetStatus == 'dispatched') return store;

  await fakeAdmin.markDelivered(kTestOrderId);
  return store;
}
