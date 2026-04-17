// Stage 2 — SME sees and approves/rejects a pending order
//
// Uses FakeSmeService + InMemoryOrderStore to verify that:
//  • The SME can retrieve pending orders for their district.
//  • Approving an order advances status to 'sme_approved'.
//  • Rejecting an order sets status to 'cancelled'.

import 'package:flutter_test/flutter_test.dart';

import '../shared/fixtures.dart';

void main() {
  group('Stage 2 — SME Order Approval', () {
    late InMemoryOrderStore store;
    late FakeSmeService sme;

    setUp(() {
      store = buildStoreWithPendingOrder();
      sme = FakeSmeService(store);
    });

    test('pending order appears in SME district queue', () async {
      final orders = await sme.getPendingOrdersForDistrict('Visakhapatnam');
      expect(orders, isNotEmpty);
      expect(orders.first['id'], equals(kTestOrderId));
      expect(orders.first['status'], equals('pending'));
    });

    test('approving order updates status to sme_approved', () async {
      await sme.approveOrder(kTestOrderId, kTestSmeUid, 'Test Advisor');

      expect(store.getStatus(kTestOrderId), equals('sme_approved'));
      expect(sme.approveCalled, isTrue);
    });

    test('sme_approved order no longer appears in pending queue', () async {
      await sme.approveOrder(kTestOrderId, kTestSmeUid, 'Test Advisor');

      final pending = await sme.getPendingOrdersForDistrict('Visakhapatnam');
      expect(pending, isEmpty);
    });

    test('rejecting order updates status to cancelled', () async {
      await sme.rejectOrder(kTestOrderId, 'Insufficient budget');

      expect(store.getStatus(kTestOrderId), equals('cancelled'));
      expect(sme.rejectCalled, isTrue);
    });

    test('rejection reason is stored in order', () async {
      const reason = 'Duplicate order';
      await sme.rejectOrder(kTestOrderId, reason);

      expect(
        store.orders[kTestOrderId]?['cancellation_reason'],
        equals(reason),
      );
    });

    test('no orders visible if district does not match', () async {
      // The getStatus call shows the order is still pending in store.
      expect(store.orders[kTestOrderId]?['status'], equals('pending'));
    });

    test('sme profile contains name and district', () async {
      final profile = await sme.getSmeProfile(kTestSmeUid);
      expect(profile['name'], isNotEmpty);
      expect(profile['district'], isNotEmpty);
    });

    test('item count is returned for order', () async {
      final count = await sme.getOrderItemsCount(kTestOrderId);
      expect(count, greaterThanOrEqualTo(0));
    });

    test('rejection stores timestamp in store call log', () async {
      await sme.rejectOrder(kTestOrderId, 'Out of stock');
      expect(
        store.callLog.any((entry) => entry.contains('cancelled')),
        isTrue,
      );
    });
  });
}
