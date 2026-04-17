// Stage 3 — Admin marks payment complete and approves the order
//
// Tests that FakeAdminService correctly advances order state through:
//  pending → sme_approved (pre-requisite, set up by fixture)
//  → payment_completed (markPaymentCompleted)
//  → admin_approved (approveByAdmin)

import 'package:flutter_test/flutter_test.dart';

import '../shared/fixtures.dart';

void main() {
  group('Stage 3 — Admin Payment & Approval', () {
    late InMemoryOrderStore store;
    late FakeAdminService admin;

    setUp(() async {
      store = await buildStoreAtStatus('sme_approved');
      admin = FakeAdminService(store);
    });

    // ── Pre-conditions ────────────────────────────────────────────────────────

    test('order is in sme_approved state before admin acts', () {
      expect(store.getStatus(kTestOrderId), equals('sme_approved'));
    });

    // ── Payment Completion ────────────────────────────────────────────────────

    test('markPaymentCompleted advances status to payment_completed', () async {
      await admin.markPaymentCompleted(kTestOrderId, 'REF-2026-001');

      expect(store.getStatus(kTestOrderId), equals('payment_completed'));
      expect(admin.paymentMarkedCalled, isTrue);
    });

    test('payment reference is stored after markPaymentCompleted', () async {
      await admin.markPaymentCompleted(kTestOrderId, 'REF-ABC-999');

      expect(
        store.orders[kTestOrderId]?['payment_reference'],
        equals('REF-ABC-999'),
      );
    });

    test('payment_status is set to completed', () async {
      await admin.markPaymentCompleted(kTestOrderId, 'REF-001');

      expect(
        store.orders[kTestOrderId]?['payment_status'],
        equals('completed'),
      );
    });

    // ── Admin Approval ────────────────────────────────────────────────────────

    test('approveByAdmin advances status to admin_approved', () async {
      await admin.markPaymentCompleted(kTestOrderId, 'REF-001');
      await admin.approveByAdmin(kTestOrderId, 'FPCL Admin');

      expect(store.getStatus(kTestOrderId), equals('admin_approved'));
      expect(admin.adminApproveCalled, isTrue);
    });

    test('admin_approved_by is correctly stored', () async {
      await admin.markPaymentCompleted(kTestOrderId, 'REF-001');
      await admin.approveByAdmin(kTestOrderId, 'Admin Murali');

      expect(
        store.orders[kTestOrderId]?['admin_approved_by'],
        equals('Admin Murali'),
      );
    });

    // ── Cancel from admin stage ───────────────────────────────────────────────

    test('cancelOrder from admin stage sets cancelled status', () async {
      await admin.markPaymentCompleted(kTestOrderId, 'REF-001');
      await admin.cancelOrder(kTestOrderId, 'Supplier unavailable', cancelledBy: 'Admin');

      expect(store.getStatus(kTestOrderId), equals('cancelled'));
      expect(admin.cancelCalled, isTrue);
    });

    test('cancellation reason is stored', () async {
      await admin.cancelOrder(kTestOrderId, 'Wrong region delivery');

      expect(
        store.orders[kTestOrderId]?['cancellation_reason'],
        equals('Wrong region delivery'),
      );
    });

    // ── getAllOrders filtering ─────────────────────────────────────────────────

    test('getAllOrders with status filter returns only matching orders', () async {
      await admin.markPaymentCompleted(kTestOrderId, 'REF-001');

      final orders = await admin.getAllOrders(status: 'payment_completed');
      expect(orders, isNotEmpty);
      expect(orders.first.status, equals('payment_completed'));
    });

    test('getAllOrders with no filter returns all orders', () async {
      final orders = await admin.getAllOrders();
      expect(orders.length, equals(store.orders.length));
    });
  });
}
