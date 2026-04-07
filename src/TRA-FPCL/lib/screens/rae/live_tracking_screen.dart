import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';

class LiveTrackingScreen extends StatefulWidget {
  final String orderId;

  const LiveTrackingScreen({
    super.key,
    required this.orderId,
  });

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  GoogleMapController? _mapController;
  RealtimeChannel? _trackingChannel;

  LatLng? _currentLatLng;
  bool _loading = true;

  static const CameraPosition _fallbackCamera = CameraPosition(
    target: LatLng(20.5937, 78.9629),
    zoom: 5,
  );

  @override
  void initState() {
    super.initState();
    _loadLatestTrackingPoint();
    _subscribeToTrackingUpdates();
  }

  Future<void> _loadLatestTrackingPoint() async {
    try {
      final row = await _supabase
          .from('delivery_tracking_sessions')
          .select('last_lat, last_lng')
          .eq('order_id', widget.orderId)
          .order('last_updated_at', ascending: false)
          .limit(1)
          .maybeSingle();

      final lat = (row?['last_lat'] as num?)?.toDouble();
      final lng = (row?['last_lng'] as num?)?.toDouble();

      if (lat != null && lng != null) {
        _updateMarkerPosition(lat, lng);
      }
    } catch (_) {
      // Keep screen usable even if initial fetch fails.
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _subscribeToTrackingUpdates() {
    _trackingChannel = _supabase
        .channel('delivery-tracking-${widget.orderId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'delivery_tracking_sessions',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'order_id',
            value: widget.orderId,
          ),
          callback: (payload) {
            final row = payload.newRecord;
            final lat = (row['last_lat'] as num?)?.toDouble();
            final lng = (row['last_lng'] as num?)?.toDouble();

            if (lat != null && lng != null) {
              _updateMarkerPosition(lat, lng);
            }
          },
        )
        .subscribe();
  }

  Future<void> _updateMarkerPosition(double lat, double lng) async {
    final next = LatLng(lat, lng);

    if (!mounted) return;

    setState(() {
      _currentLatLng = next;
    });

    if (_mapController != null) {
      await _mapController!
          .animateCamera(CameraUpdate.newLatLng(next));
    }
  }

  @override
  void dispose() {
    if (_trackingChannel != null) {
      _supabase.removeChannel(_trackingChannel!);
    }
    _mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = _currentLatLng;

    return Scaffold(
      appBar: AppBar(
        title: const TextLocalized('Live Tracking'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : GoogleMap(
              initialCameraPosition: CameraPosition(
                target: current ?? _fallbackCamera.target,
                zoom: current != null ? 16 : _fallbackCamera.zoom,
              ),
              onMapCreated: (controller) {
                _mapController = controller;
              },
              markers: current == null
                  ? const <Marker>{}
                  : {
                      Marker(
                        markerId: const MarkerId('delivery-partner'),
                        position: current,
                      ),
                    },
            ),
    );
  }
}
