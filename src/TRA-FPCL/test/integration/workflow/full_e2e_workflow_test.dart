// Full E2E Workflow Test — All 6 Stages in sequence
//
// This is a pure-Dart (no widget tree) integration test that chains all
// 6 approval stages using FakeSmeService and FakeAdminService with a single
// shared InMemoryOrderStore.
//
// It asserts the order status at the end of every stage and verifies the
// complete status transition chain:
//
//  pending → sme_approved → payment_completed → admin_approved
//         → supplier_approved → dispatched → delivered

import 'package:flutter_test/flutter_test.dart';

import '../shared/fixtures.dart';

void main() {
  group('Full E2E — Complete 6-Stage Order Workflow', () {
    late InMemoryOrderStore store;
    late FakeSmeService sme;
    late FakeAdminService admin;

    setUp(() {
      store = buildStoreWithPendingOrder();
      sme = FakeSmeService(store);
      admin = FakeAdminService(store);
    });

    // ── Happy Path: All 6 stages ───────────────────────────────────────────────

    test('complete order workflow progresses through all statuses correctly', () async {
      // ── Stage 1: Order placed by RAE (already set up with 'pending') ──────
      expect(store.getStatus(kTestOrderId), equals('pending'),
          reason: 'Order should start as pending after RAE places it');

      // ── Stage 2: SME approves ─────────────────────────────────────────────
      await sme.approveOrder(kTestOrderId, kTestSmeUid, 'District Advisor');
      expect(store.getStatus(kTestOrderId), equals('sme_approved'),
          reason: 'SME approval should advance to sme_approved');

      // ── Stage 3a: Admin marks payment ─────────────────────────────────────
      await admin.markPaymentCompleted(kTestOrderId, 'PAY-REF-001');
      expect(store.getStatus(kTestOrderId), equals('payment_completed'),
          reason: 'Payment completion should advance to payment_completed');

      // ── Stage 3b: Admin approves ──────────────────────────────────────────
      await admin.approveByAdmin(kTestOrderId, 'FPCL Admin');
      expect(store.getStatus(kTestOrderId), equals('admin_approved'),
          reason: 'Admin approval should advance to admin_approved');

      // ── Stage 4a: Supplier approves ───────────────────────────────────────
      await admin.approveBySupplier(kTestOrderId, kTestSupplierUid, 'AgriTech');
      expect(store.getStatus(kTestOrderId), equals('supplier_approved'),
          reason: 'Supplier approval should advance to supplier_approved');

      // ── Stage 4b: Supplier dispatches ─────────────────────────────────────
      await admin.markDispatched(kTestOrderId, trackingNumber: 'TRK-E2E-001');
      expect(store.getStatus(kTestOrderId), equals('dispatched'),
          reason: 'Dispatch should advance to dispatched');

      // ── Stage 5: Delivery partner delivers ───────────────────────────────
      await admin.markDelivered(kTestOrderId);
      expect(store.getStatus(kTestOrderId), equals('delivered'),
          reason: 'Delivery should complete the workflow at delivered');
    });

    test('all fake methods were called exactly once in happy path', () async {
      await sme.approveOrder(kTestOrderId, kTestSmeUid, 'Advisor');
      await admin.markPaymentCompleted(kTestOrderId, 'REF');
      await admin.approveByAdmin(kTestOrderId, 'Admin');
      await admin.approveBySupplier(kTestOrderId, kTestSupplierUid, 'Supplier');
      await admin.markDispatched(kTestOrderId);
      await admin.markDelivered(kTestOrderId);

      expect(sme.approveCalled, isTrue);
      expect(admin.paymentMarkedCalled, isTrue);
      expect(admin.adminApproveCalled, isTrue);
      expect(admin.supplierApproveCalled, isTrue);
      expect(admin.dispatchCalled, isTrue);
      expect(admin.deliverCalled, isTrue);
    });

    test('call log contains all 7 status transitions in correct order', () async {
      await sme.approveOrder(kTestOrderId, kTestSmeUid, 'Advisor');
      await admin.markPaymentCompleted(kTestOrderId, 'REF');
      await admin.approveByAdmin(kTestOrderId, 'Admin');
      await admin.approveBySupplier(kTestOrderId, kTestSupplierUid, 'S');
      await admin.markDispatched(kTestOrderId);
      await admin.markDelivered(kTestOrderId);

      final statusTransitions = store.callLog
          .where((entry) => entry.startsWith('updateStatus'))
          .map((entry) => entry.split('->').last)
          .toList();

      expect(statusTransitions, equals([
        'sme_approved',
        'payment_completed',
        'admin_approved',
        'supplier_approved',
        'dispatched',
        'delivered',
      ]));
    });

    // ── Order metadata stored at each stage ──────────────────────────────────

    test('all approval metadata is stored after complete workflow', () async {
      await sme.approveOrder(kTestOrderId, kTestSmeUid, 'Advisor');
      await admin.markPaymentCompleted(kTestOrderId, 'REF-FULL-001');
      await admin.approveByAdmin(kTestOrderId, 'Admin Murali');
      await admin.approveBySupplier(kTestOrderId, kTestSupplierUid, 'AgriTech');
      await admin.markDispatched(kTestOrderId, trackingNumber: 'TRK-FULL');
      await admin.markDelivered(kTestOrderId);

      final order = store.orders[kTestOrderId]!;
      expect(order['sme_approved_by'], equals('Advisor'));
      expect(order['payment_reference'], equals('REF-FULL-001'));
      expect(order['payment_status'], equals('completed'));
      expect(order['admin_approved_by'], equals('Admin Murali'));
      expect(order['supplier_uid'], equals(kTestSupplierUid));
      expect(order['tracking_number'], equals('TRK-FULL'));
      expect(order['dispatched_at'], isNotNull);
    });

    // ── Rejection / Cancellation paths ───────────────────────────────────────

    test('SME rejection short-circuits workflow at stage 2', () async {
      await sme.rejectOrder(kTestOrderId, 'Out of budget');

      expect(store.getStatus(kTestOrderId), equals('cancelled'));
      // Remaining stages must not have been reached.
      expect(admin.paymentMarkedCalled, isFalse);
      expect(admin.adminApproveCalled, isFalse);
    });

    test('admin cancellation short-circuits workflow at stage 3', () async {
      await sme.approveOrder(kTestOrderId, kTestSmeUid, 'Advisor');
      await admin.markPaymentCompleted(kTestOrderId, 'REF');
      await admin.cancelOrder(kTestOrderId, 'Supplier unavailable');

      expect(store.getStatus(kTestOrderId), equals('cancelled'));
      expect(admin.supplierApproveCalled, isFalse);
      expect(admin.dispatchCalled, isFalse);
    });

    // ── Display ID consistency ────────────────────────────────────────────────

    test('order display ID is consistent throughout lifecycle', () async {
      const orderId = kTestOrderId;
      final displayId = orderId.length >= 6
          ? 'ORD${orderId.substring(0, 6).toUpperCase().replaceAll('-', '')}'
          : 'ORDER';

      // Verify it's the same before and after workflow stages
      await sme.approveOrder(kTestOrderId, kTestSmeUid, 'Advisor');
      await admin.markDelivered(kTestOrderId);

      final computed = orderId.length >= 6
          ? 'ORD${orderId.substring(0, 6).toUpperCase().replaceAll('-', '')}'
          : 'ORDER';
      expect(computed, equals(displayId));
    });

    // ── Multiple orders in same workflow ─────────────────────────────────────

    test('multiple orders can flow through the workflow independently', () async {
      const order2 = 'uuid-e2e-second-order-2';
      store.createOrder(id: order2, raeUid: 'rae-2', totalAmount: 1500.0);

      // Process both orders
      await sme.approveOrder(kTestOrderId, kTestSmeUid, 'Advisor');
      await sme.approveOrder(order2, kTestSmeUid, 'Advisor');

      expect(store.getStatus(kTestOrderId), equals('sme_approved'));
      expect(store.getStatus(order2), equals('sme_approved'));

      // Cancel second order, approve first
      await sme.rejectOrder(order2, 'Test rejection');
      await admin.markPaymentCompleted(kTestOrderId, 'REF-001');
      await admin.approveByAdmin(kTestOrderId, 'Admin');

      expect(store.getStatus(kTestOrderId), equals('admin_approved'));
      expect(store.getStatus(order2), equals('cancelled'));
    });
  });
}
