import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LocationService {
  LocationService._();
  static final LocationService _instance = LocationService._();
  factory LocationService() => _instance;

  final SupabaseClient _supabase = Supabase.instance.client;

  StreamSubscription<Position>? _positionSubscription;
  String? _activeSessionId;
  DateTime? _lastSentAt;
  Position? _lastSentPosition;

  Future<String> ensureSessionForOrder({
    required String orderId,
    required String deliveryPartnerId,
  }) async {
    final existing = await _supabase
        .from('delivery_tracking_sessions')
        .select('id, status')
        .eq('order_id', orderId)
        .eq('delivery_partner_id', deliveryPartnerId)
        .neq('status', 'completed')
        .order('last_updated_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (existing != null) {
      return existing['id'].toString();
    }

    final inserted = await _supabase.from('delivery_tracking_sessions').insert({
      'order_id': orderId,
      'delivery_partner_id': deliveryPartnerId,
      'status': 'created',
      'last_updated_at': DateTime.now().toIso8601String(),
    }).select('id').single();

    return inserted['id'].toString();
  }

  Future<bool> startTrip(String sessionId) async {
    final hasPermission = await _requestLocationPermission();
    if (!hasPermission) return false;

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    await _positionSubscription?.cancel();
    _positionSubscription = null;

    _activeSessionId = sessionId;
    _lastSentAt = null;
    _lastSentPosition = null;

    await _supabase.from('delivery_tracking_sessions').update({
      'status': 'in_transit',
      'last_updated_at': DateTime.now().toIso8601String(),
    }).eq('id', sessionId);

    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 0,
    );

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen(
      (position) => _handlePositionUpdate(sessionId, position),
      onError: (error) {
        debugPrint('Location stream error: $error');
      },
    );

    return true;
  }

  Future<void> stopTrip(String sessionId) async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;

    if (_activeSessionId == sessionId) {
      _activeSessionId = null;
      _lastSentAt = null;
      _lastSentPosition = null;
    }

    await _supabase.from('delivery_tracking_sessions').update({
      'status': 'completed',
      'last_updated_at': DateTime.now().toIso8601String(),
    }).eq('id', sessionId);
  }

  Future<void> dispose() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _activeSessionId = null;
    _lastSentAt = null;
    _lastSentPosition = null;
  }

  Future<void> _handlePositionUpdate(String sessionId, Position position) async {
    if (_activeSessionId != sessionId) return;

    final now = DateTime.now();
    final shouldSend = _shouldSendUpdate(now, position);
    if (!shouldSend) return;

    await _supabase.from('delivery_tracking_sessions').update({
      'last_lat': position.latitude,
      'last_lng': position.longitude,
      'last_updated_at': now.toIso8601String(),
    }).eq('id', sessionId);

    _lastSentAt = now;
    _lastSentPosition = position;
  }

  bool _shouldSendUpdate(DateTime now, Position currentPosition) {
    if (_lastSentAt == null || _lastSentPosition == null) {
      return true;
    }

    final elapsedSeconds = now.difference(_lastSentAt!).inSeconds;
    final movedMeters = Geolocator.distanceBetween(
      _lastSentPosition!.latitude,
      _lastSentPosition!.longitude,
      currentPosition.latitude,
      currentPosition.longitude,
    );

    return elapsedSeconds >= 10 || movedMeters >= 50;
  }

  Future<bool> _requestLocationPermission() async {
    final status = await Permission.locationWhenInUse.request();

    if (status.isPermanentlyDenied) {
      await openAppSettings();
      return false;
    }

    if (!status.isGranted) {
      return false;
    }

    var geolocatorPermission = await Geolocator.checkPermission();
    if (geolocatorPermission == LocationPermission.denied) {
      geolocatorPermission = await Geolocator.requestPermission();
    }

    if (geolocatorPermission == LocationPermission.denied ||
        geolocatorPermission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }
}
