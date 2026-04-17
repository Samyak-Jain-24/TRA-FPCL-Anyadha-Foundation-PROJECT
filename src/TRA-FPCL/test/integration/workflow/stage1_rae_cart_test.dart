// Stage 1 — RAE places an order
//
// Tests the CartService logic and verifies the in-memory store creates an
// order in 'pending' status with the correct display ID format.

import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/services/cart_service.dart';

import '../shared/fixtures.dart';

void main() {
  group('Stage 1 — RAE Cart & Order Placement', () {
    late CartService cart;

    setUp(() {
      cart = CartService();
    });

    test('cart starts empty', () {
      expect(cart.isEmpty, isTrue);
      expect(cart.total, equals(0));
    });

    test('adding items populates the cart correctly', () {
      cart.addToCart(
        productId: 'prod-001',
        productName: 'Cotton Seeds BG-II',
        price: 850.0,
        unit: 'packet',
        quantity: 2,
      );
      cart.addToCart(
        productId: 'prod-002',
        productName: 'Urea Fertilizer',
        price: 280.0,
        unit: 'kg',
        quantity: 5,
      );

      expect(cart.items.length, equals(2));
      expect(cart.subtotal, closeTo(3100.0, 0.01)); // 2*850 + 5*280
    });

    test('GST is 18% of subtotal', () {
      cart.addToCart(
        productId: 'prod-001',
        productName: 'Test Product',
        price: 1000.0,
        unit: 'unit',
        quantity: 1,
      );

      expect(cart.gst, closeTo(180.0, 0.01));
      expect(cart.total, closeTo(1180.0, 0.01));
    });

    test('order placed in store gets pending status', () {
      // Simulate what ShoppingCartScreen does on successful submission.
      final store = InMemoryOrderStore();
      store.createOrder(
        id: kTestOrderId,
        raeUid: kTestRaeUid,
        totalAmount: 3540.0,
      );

      expect(store.getStatus(kTestOrderId), equals('pending'));
    });

    test('display ID is correctly generated from UUID', () {
      const orderId = 'uuid-e2e-abc123-test-order';
      const displayId =
          'ORDUUIDE'; // first 6 chars of 'uuid-e' upper no dashes
      final computed = orderId.length >= 6
          ? 'ORD${orderId.substring(0, 6).toUpperCase().replaceAll('-', '')}'
          : 'ORDER';
      expect(computed, equals(displayId));
    });

    test('duplicate product updates quantity instead of adding new entry', () {
      cart.addToCart(
        productId: 'prod-001',
        productName: 'Cotton Seeds',
        price: 850.0,
        unit: 'packet',
        quantity: 2,
      );
      cart.addToCart(
        productId: 'prod-001',
        productName: 'Cotton Seeds',
        price: 850.0,
        unit: 'packet',
        quantity: 3,
      );

      expect(cart.items.length, equals(1));
      expect(cart.items.first.quantity, equals(5));
    });

    test('removing item from cart works', () {
      cart.addToCart(
        productId: 'prod-001',
        productName: 'Cotton Seeds',
        price: 850.0,
        unit: 'packet',
      );
      cart.removeFromCart('prod-001');

      expect(cart.isEmpty, isTrue);
    });

    test('clearing cart empties all items', () {
      cart
        ..addToCart(productId: 'p1', productName: 'A', price: 100, unit: 'u')
        ..addToCart(productId: 'p2', productName: 'B', price: 200, unit: 'u');

      cart.clearCart();
      expect(cart.isEmpty, isTrue);
      expect(cart.total, equals(0));
    });
  });
}
