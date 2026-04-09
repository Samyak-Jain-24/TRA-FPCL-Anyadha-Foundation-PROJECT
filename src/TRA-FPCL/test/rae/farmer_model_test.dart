// ignore_for_file: avoid_print
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/services/farmer_service.dart';

void main() {
  // -------------------------------------------------------------------------
  // CropEntry tests
  // -------------------------------------------------------------------------
  group('CropEntry', () {
    test('fromMap parses crop_type and land_area correctly', () {
      final entry = CropEntry.fromMap({'crop_type': 'Cotton', 'land_area': 2.5});
      expect(entry.cropType, 'Cotton');
      expect(entry.landArea, 2.5);
    });

    test('fromMap handles null values with defaults', () {
      final entry = CropEntry.fromMap({});
      expect(entry.cropType, '');
      expect(entry.landArea, 0.0);
    });

    test('fromMap handles integer land_area', () {
      final entry = CropEntry.fromMap({'crop_type': 'Rice', 'land_area': 3});
      expect(entry.landArea, 3.0);
    });

    test('toMap round-trips correctly', () {
      final original = CropEntry(cropName: 'Wheat', landArea: 1.5);
      final map = original.toMap();
      final restored = CropEntry.fromMap(map);
      expect(restored.cropType, original.cropType);
      expect(restored.landArea, original.landArea);
    });
  });

  // -------------------------------------------------------------------------
  // Farmer model tests
  // -------------------------------------------------------------------------
  group('Farmer', () {
    Map<String, dynamic> _baseMap({List<Map<String, dynamic>>? crops}) => {
          'id': 'farmer-1',
          'rae_uid': 'rae-uid-abc',
          'name': 'Ravi Kumar',
          'village': 'Nandyal',
          'phone': '+919876543210',
          'crops': crops != null ? jsonEncode(crops) : null,
          'created_at': '2024-01-15T10:00:00.000Z',
        };

    test('fromMap parses all basic fields correctly', () {
      final f = Farmer.fromMap(_baseMap(crops: [
        {'crop_type': 'Cotton', 'land_area': 2.0},
      ]));
      expect(f.id, 'farmer-1');
      expect(f.raeUid, 'rae-uid-abc');
      expect(f.name, 'Ravi Kumar');
      expect(f.village, 'Nandyal');
      expect(f.phone, '+919876543210');
      expect(f.createdAt.year, 2024);
      expect(f.createdAt.month, 1);
    });

    test('fromMap parses multiple crops from JSON array', () {
      final f = Farmer.fromMap(_baseMap(crops: [
        {'crop_type': 'Cotton', 'land_area': 2.0},
        {'crop_type': 'Rice', 'land_area': 1.0},
      ]));
      expect(f.crops.length, 2);
      expect(f.crops[0].cropType, 'Cotton');
      expect(f.crops[1].cropType, 'Rice');
    });

    test('fromMap with null crops produces empty list', () {
      final f = Farmer.fromMap(_baseMap(crops: null));
      expect(f.crops, isEmpty);
    });

    test('fromMap with malformed crops JSON does not throw', () {
      final map = _baseMap()..['crops'] = 'NOT_VALID_JSON';
      expect(() => Farmer.fromMap(map), returnsNormally);
    });

    test('fromMap fallback: uses legacy crop_type/land_area fields', () {
      final map = {
        'id': 'f2',
        'rae_uid': 'r1',
        'name': 'Siva',
        'village': 'Kurnool',
        'phone': '',
        'crops': null,
        'crop_type': 'Groundnut',
        'land_area': 4.0,
        'created_at': null,
      };
      final f = Farmer.fromMap(map);
      expect(f.crops.length, 1);
      expect(f.crops[0].cropType, 'Groundnut');
      expect(f.crops[0].landArea, 4.0);
    });

    test('fromMap with empty created_at uses a non-throwing date', () {
      final map = _baseMap()..['created_at'] = '';
      expect(() => Farmer.fromMap(map), returnsNormally);
    });

    group('computed properties', () {
      late Farmer farmer;

      setUp(() {
        farmer = Farmer.fromMap(_baseMap(crops: [
          {'crop_type': 'Cotton', 'land_area': 2.5},
          {'crop_type': 'Rice', 'land_area': 1.5},
        ]));
      });

      test('totalLandArea sums all crop land areas', () {
        expect(farmer.totalLandArea, 4.0);
      });

      test('cropTypesString joins crop types with comma-space', () {
        expect(farmer.cropTypesString, 'Cotton, Rice');
      });

      test('totalLandArea is 0 when crops list is empty', () {
        final empty = Farmer.fromMap(_baseMap(crops: null));
        expect(empty.totalLandArea, 0.0);
      });

      test('cropTypesString is empty string when crops list is empty', () {
        final empty = Farmer.fromMap(_baseMap(crops: null));
        expect(empty.cropTypesString, '');
      });
    });
  });
}
