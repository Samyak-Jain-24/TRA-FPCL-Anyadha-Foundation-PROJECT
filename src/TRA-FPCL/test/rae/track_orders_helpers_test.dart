import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:tra_fpcl_app/screens/rae/order_helpers.dart';

void main() {
  // -------------------------------------------------------------------------
  // orderStatusLabel
  // -------------------------------------------------------------------------
  group('orderStatusLabel', () {
    test('returns SME Approved for sme_approved', () {
      expect(orderStatusLabel('sme_approved'), 'SME Approved');
    });
    test('returns Payment Done for payment_completed', () {
      expect(orderStatusLabel('payment_completed'), 'Payment Done');
    });
    test('returns Admin Approved for admin_approved', () {
      expect(orderStatusLabel('admin_approved'), 'Admin Approved');
    });
    test('returns Supplier Approved for supplier_approved', () {
      expect(orderStatusLabel('supplier_approved'), 'Supplier Approved');
    });
    test('returns Approved for confirmed', () {
      expect(orderStatusLabel('confirmed'), 'Approved');
    });
    test('returns Dispatched for dispatched', () {
      expect(orderStatusLabel('dispatched'), 'Dispatched');
    });
    test('returns Dispatched for shipped (alias)', () {
      expect(orderStatusLabel('shipped'), 'Dispatched');
    });
    test('returns Pending for pending', () {
      expect(orderStatusLabel('pending'), 'Pending');
    });
    test('returns Delivered for delivered', () {
      expect(orderStatusLabel('delivered'), 'Delivered');
    });
    test('returns Cancelled for cancelled', () {
      expect(orderStatusLabel('cancelled'), 'Cancelled');
    });
    test('returns raw status string for unknown status', () {
      expect(orderStatusLabel('some_unknown_status'), 'some_unknown_status');
    });
  });

  // -------------------------------------------------------------------------
  // orderProgress
  // -------------------------------------------------------------------------
  group('orderProgress', () {
    test('pending → 0.15', () => expect(orderProgress('pending'), 0.15));
    test('sme_approved → 0.30', () => expect(orderProgress('sme_approved'), 0.30));
    test('payment_completed → 0.45', () => expect(orderProgress('payment_completed'), 0.45));
    test('admin_approved → 0.60', () => expect(orderProgress('admin_approved'), 0.60));
    test('supplier_approved → 0.75', () => expect(orderProgress('supplier_approved'), 0.75));
    test('confirmed → 0.60', () => expect(orderProgress('confirmed'), 0.60));
    test('dispatched → 0.90', () => expect(orderProgress('dispatched'), 0.90));
    test('shipped → 0.90 (alias)', () => expect(orderProgress('shipped'), 0.90));
    test('delivered → 1.0', () => expect(orderProgress('delivered'), 1.0));
    test('cancelled → 0.0', () => expect(orderProgress('cancelled'), 0.0));
    test('unknown → 0.1 default', () => expect(orderProgress('unknown_xyz'), 0.1));

    test('progress is always within [0.0, 1.0]', () {
      const statuses = [
        'pending', 'sme_approved', 'payment_completed', 'admin_approved',
        'supplier_approved', 'confirmed', 'dispatched', 'shipped',
        'delivered', 'cancelled',
      ];
      for (final s in statuses) {
        final p = orderProgress(s);
        expect(p, greaterThanOrEqualTo(0.0),
            reason: '$s progress should be >= 0');
        expect(p, lessThanOrEqualTo(1.0),
            reason: '$s progress should be <= 1');
      }
    });
  });

  // -------------------------------------------------------------------------
  // orderStatusColor
  // -------------------------------------------------------------------------
  group('orderStatusColor', () {
    test('cancelled returns red', () {
      expect(orderStatusColor('cancelled'), const Color(0xFFD32F2F));
    });
    test('delivered returns green', () {
      expect(orderStatusColor('delivered'), const Color(0xFF2E9B33));
    });
    test('unknown status returns grey', () {
      expect(orderStatusColor(''), const Color(0xFF9E9E9E));
    });
    test('dispatched and shipped return same colour', () {
      expect(orderStatusColor('dispatched'), orderStatusColor('shipped'));
    });
  });

  // -------------------------------------------------------------------------
  // formatOrderDate
  // -------------------------------------------------------------------------
  group('formatOrderDate', () {
    test('formats valid ISO string to DD-MM-YYYY', () {
      expect(formatOrderDate('2024-03-07T00:00:00.000Z'), '07-03-2024');
    });
    test('pads single-digit day and month', () {
      expect(formatOrderDate('2024-01-05T10:30:00.000Z'), '05-01-2024');
    });
    test('returns raw string on invalid input without throwing', () {
      expect(formatOrderDate('not-a-date'), 'not-a-date');
    });
    test('returns raw string on empty input', () {
      expect(formatOrderDate(''), '');
    });
  });
}
