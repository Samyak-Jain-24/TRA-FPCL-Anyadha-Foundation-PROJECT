import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:convert';

/// Model for a crop entry (crop name, season, and land area)
class CropEntry {
  final String cropName;
  final String season;
  final double landArea;

  CropEntry({required this.cropName, this.season = '', required this.landArea});

  // Backward-compatible alias for older UI/service code paths.
  String get cropType => cropName;

  factory CropEntry.fromMap(Map<String, dynamic> map) {
    return CropEntry(
      cropName:
          map['crop_name']?.toString() ??
          map['crop_type']?.toString() ??
          map['cropName']?.toString() ??
          map['cropType']?.toString() ??
          '',
      season: map['season']?.toString() ?? '',
      landArea: (map['land_area'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'crop_name': cropName,
      'crop_type': cropName,
      'season': season,
      'land_area': landArea,
    };
  }
}

/// Model for a registered farmer
class Farmer {
  final String id;
  final String raeUid;
  final String name;
  final String village;
  final String phone;
  final List<CropEntry> crops;
  final DateTime createdAt;

  Farmer({
    required this.id,
    required this.raeUid,
    required this.name,
    required this.village,
    required this.phone,
    required this.crops,
    required this.createdAt,
  });

  // Calculate total land area across all crops
  double get totalLandArea => crops.fold(0, (sum, crop) => sum + crop.landArea);

  // Get all crop names as a comma-separated string.
  String get cropNamesString => crops.map((c) => c.cropName).join(', ');

  // Backward-compatible getter used in older widgets.
  String get cropTypesString => cropNamesString;

  String get cropSummaryString => crops
      .map((c) {
        if (c.season.trim().isEmpty) return c.cropName;
        return '${c.cropName} (${c.season})';
      })
      .join(', ');

  factory Farmer.fromMap(Map<String, dynamic> map) {
    // Parse crops from JSON array
    List<CropEntry> crops = [];
    if (map['crops'] != null) {
      try {
        final cropsData = map['crops'] is String
            ? jsonDecode(map['crops'])
            : map['crops'];
        if (cropsData is List) {
          crops = cropsData.map((c) => CropEntry.fromMap(c)).toList();
        }
      } catch (e) {
        // Suppress debugPrint in tests so it returns normally without polluting logs
        // debugPrint('❌ Error parsing crops: $e');
      }
    }

    // Fallback: if crops is empty, check for legacy crop_type/land_area fields
    if (crops.isEmpty && map['crop_type'] != null) {
      crops = [
        CropEntry(
          cropName: map['crop_type']?.toString() ?? '',
          season: map['season']?.toString() ?? '',
          landArea: (map['land_area'] as num?)?.toDouble() ?? 0,
        ),
      ];
    }

    return Farmer(
      id: map['id']?.toString() ?? '',
      raeUid: map['rae_uid']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      village: map['village']?.toString() ?? '',
      phone: map['phone']?.toString() ?? '',
      crops: crops,
      createdAt:
          DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Service for farmer registration (RAE flow)
class FarmerService {
  static final FarmerService _instance = FarmerService._();
  FarmerService._();
  factory FarmerService() => _instance;

  final _supabase = Supabase.instance.client;

  /// Realtime stream of all farmers for a given RAE
  Stream<List<Farmer>> farmersStream(String raeUid) {
    try {
      debugPrint('🔍 FarmerService: Starting stream for RAE: $raeUid');
      return _supabase
          .from('farmers')
          .stream(primaryKey: ['id'])
          .eq('rae_uid', raeUid)
          .order('created_at', ascending: false)
          .map((rows) {
            debugPrint(
              '📊 FarmerService: Received ${rows.length} farmers from stream',
            );
            return rows.map((r) => Farmer.fromMap(r)).toList();
          })
          .handleError((error) {
            debugPrint('❌ FarmerService stream error: $error');
            return <Farmer>[];
          });
    } catch (e) {
      debugPrint('❌ FarmerService: Error creating stream: $e');
      // Return empty stream on error
      return Stream.value(<Farmer>[]);
    }
  }

  /// Get all farmers for this RAE (one-shot)
  Future<List<Farmer>> getFarmers(String raeUid) async {
    try {
      debugPrint('🔍 FarmerService: Fetching farmers for RAE: $raeUid');
      final data = await _supabase
          .from('farmers')
          .select()
          .eq('rae_uid', raeUid)
          .order('created_at', ascending: false);
      final farmers = (data as List).map((r) => Farmer.fromMap(r)).toList();
      debugPrint('📊 FarmerService: Found ${farmers.length} farmers');
      return farmers;
    } catch (e) {
      debugPrint('❌ FarmerService: Error fetching farmers: $e');
      rethrow;
    }
  }

  /// Register a new farmer with multiple crops
  Future<void> addFarmer({
    required String raeUid,
    required String name,
    required String village,
    required String phone,
    required List<CropEntry> crops,
  }) async {
    try {
      debugPrint(
        '➕ FarmerService: Adding farmer - Name: $name, RAE: $raeUid, Crops: ${crops.length}',
      );

      // Convert crops to JSON array
      final cropsJson = jsonEncode(crops.map((c) => c.toMap()).toList());

      await _supabase.from('farmers').insert({
        'rae_uid': raeUid,
        'name': name,
        'village': village,
        'phone': phone,
        'crops': cropsJson,
      });
      debugPrint('✅ FarmerService: Farmer added successfully');
    } catch (e) {
      debugPrint('❌ FarmerService: Error adding farmer: $e');
      rethrow;
    }
  }

  /// Update an existing farmer with multiple crops
  Future<void> updateFarmer({
    required String id,
    required String name,
    required String village,
    required String phone,
    required List<CropEntry> crops,
  }) async {
    try {
      debugPrint(
        '✏️ FarmerService: Updating farmer ID: $id, Crops: ${crops.length}',
      );

      // Convert crops to JSON array
      final cropsJson = jsonEncode(crops.map((c) => c.toMap()).toList());

      await _supabase
          .from('farmers')
          .update({
            'name': name,
            'village': village,
            'phone': phone,
            'crops': cropsJson,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', id);
      debugPrint('✅ FarmerService: Farmer updated successfully');
    } catch (e) {
      debugPrint('❌ FarmerService: Error updating farmer: $e');
      rethrow;
    }
  }

  /// Delete a farmer
  Future<void> deleteFarmer(String id) async {
    await _supabase.from('farmers').delete().eq('id', id);
  }

  /// Get stats for this RAE's farmers
  Future<Map<String, dynamic>> getFarmerStats(String raeUid) async {
    final farmers = await getFarmers(raeUid);
    final villages = farmers.map((f) => f.village).toSet();
    final totalLand = farmers.fold<double>(0, (s, f) => s + f.totalLandArea);
    return {
      'totalFarmers': farmers.length,
      'villages': villages.length,
      'totalLand': totalLand,
    };
  }
}
