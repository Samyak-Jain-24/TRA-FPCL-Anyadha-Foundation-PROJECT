import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/screens/rae/order_helpers.dart';

void main() {
  group('fmtAmount', () {
    // -- Below 1,000 --------------------------------------------------------
    test('formats zero as "0"', () {
      expect(fmtAmount(0), '0');
    });

    test('formats 500 as "500"', () {
      expect(fmtAmount(500), '500');
    });

    test('formats 999 as "999"', () {
      expect(fmtAmount(999), '999');
    });

    test('formats 999.9 as "1000" after rounding (toStringAsFixed(0))', () {
      // 999.9 is still < 1000 so should use integer path
      expect(fmtAmount(999.9), '1000');
    });

    // -- 1,000 – 99,999 (K range) -------------------------------------------
    test('formats exactly 1000 as "1.0K"', () {
      expect(fmtAmount(1000), '1.0K');
    });

    test('formats 8420 as "8.4K"', () {
      expect(fmtAmount(8420), '8.4K');
    });

    test('formats 11350 as "11.4K"', () {
      expect(fmtAmount(11350), '11.4K');
    });

    test('formats 99999 as "100.0K"', () {
      // 99999 / 1000 = 99.999 → toStringAsFixed(1) = "100.0"
      expect(fmtAmount(99999), '100.0K');
    });

    // -- 1,00,000+ (L range) -------------------------------------------------
    test('formats exactly 100000 as "1.0L"', () {
      expect(fmtAmount(100000), '1.0L');
    });

    test('formats 250000 as "2.5L"', () {
      expect(fmtAmount(250000), '2.5L');
    });

    test('formats 1000000 as "10.0L"', () {
      expect(fmtAmount(1000000), '10.0L');
    });

    // -- Boundary: exactly at 1000 and 100000 --------------------------------
    test('boundary: values just below 1000 use integer format', () {
      // 999.99 should NOT use the K format
      expect(fmtAmount(999.0), '999');
    });

    test('boundary: values at 100000 use L format', () {
      expect(fmtAmount(100000), '1.0L');
    });
  });
}
