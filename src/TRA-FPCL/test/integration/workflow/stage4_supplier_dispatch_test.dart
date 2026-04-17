// Stage 4 — Supplier approves the order and dispatches it
//
// Tests that FakeAdminService correctly advances:
//  admin_approved (pre-requisite, set up by fixture)
//  → supplier_approved (approveBySupplier)
//  → dispatched (markDispatched)

import 'package:flutter_test/flutter_test.dart';

import '../shared/fixtures.dart';

void main() {
  group('Stage 4 — Supplier Approval & Dispatch', () {
    late InMemoryOrderStore store;
    late FakeAdminService admin;

    setUp(() async {
      store = await buildStoreAtStatus('admin_approved');
      admin = FakeAdminService(store);
    });

    // ── Pre-conditions ────────────────────────────────────────────────────────

    test('order is in admin_approved before supplier acts', () {
      expect(store.getStatus(kTestOrderId), equals('admin_approved'));
    });

    // ── Supplier Approval ─────────────────────────────────────────────────────

    test('approveBySupplier advances status to supplier_approved', () async {
      await admin.approveBySupplier(
        kTestOrderId,
        kTestSupplierUid,
        'AgriTech Co.',
      );

      expect(store.getStatus(kTestOrderId), equals('supplier_approved'));
      expect(admin.supplierApproveCalled, isTrue);
    });

    test('supplier uid is stored on approval', () async {
      await admin.approveBySupplier(
        kTestOrderId,
        kTestSupplierUid,
        'AgriTech Co.',
      );

      expect(
        store.orders[kTestOrderId]?['supplier_uid'],
        equals(kTestSupplierUid),
      );
    });

    test('supplier_approved_by name is stored', () async {
      await admin.approveBySupplier(kTestOrderId, kTestSupplierUid, 'AgriTech Ltd.');

      expect(
        store.orders[kTestOrderId]?['supplier_approved_by'],
        equals('AgriTech Ltd.'),
      );
    });

    // ── Dispatch ──────────────────────────────────────────────────────────────

    test('markDispatched advances status to dispatched', () async {
      await admin.approveBySupplier(kTestOrderId, kTestSupplierUid, 'AgriTech');
      await admin.markDispatched(kTestOrderId, trackingNumber: 'TRK-2026-001');

      expect(store.getStatus(kTestOrderId), equals('dispatched'));
      expect(admin.dispatchCalled, isTrue);
    });

    test('dispatched_at timestamp is stored', () async {
      await admin.approveBySupplier(kTestOrderId, kTestSupplierUid, 'Supplier');
      await admin.markDispatched(kTestOrderId);

      expect(store.orders[kTestOrderId]?['dispatched_at'], isNotNull);
    });

    test('tracking number is stored when provided', () async {
      await admin.approveBySupplier(kTestOrderId, kTestSupplierUid, 'Supplier');
      await admin.markDispatched(kTestOrderId, trackingNumber: 'TRK-9999');

      expect(
        store.orders[kTestOrderId]?['tracking_number'],
        equals('TRK-9999'),
      );
    });

    test('markDispatched without tracking number still advances status', () async {
      await admin.approveBySupplier(kTestOrderId, kTestSupplierUid, 'Supplier');
      await admin.markDispatched(kTestOrderId);

      expect(store.getStatus(kTestOrderId), equals('dispatched'));
    });

    // ── Call Log ──────────────────────────────────────────────────────────────

    test('all three transitions are logged in call log', () async {
      await admin.approveBySupplier(kTestOrderId, kTestSupplierUid, 'Supplier');
      await admin.markDispatched(kTestOrderId);

      final log = store.callLog;
      expect(log.any((e) => e.contains('supplier_approved')), isTrue);
      expect(log.any((e) => e.contains('dispatched')), isTrue);
    });
  });
}
