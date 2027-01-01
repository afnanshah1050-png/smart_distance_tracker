import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../main.dart';
import '../services/journey_draft.dart';
import '../services/tracking_service.dart';

/// Draws the route of the running journey as it happens.
class LiveMap extends StatefulWidget {
  const LiveMap({super.key});

  @override
  State<LiveMap> createState() => _LiveMapState();
}

class _LiveMapState extends State<LiveMap> {
  final MapController _controller = MapController();
  final List<LatLng> _points = [];
  String? _startTime;
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    TrackingService.trackingData.addListener(_onData);
    _onData();
  }

  @override
  void dispose() {
    TrackingService.trackingData.removeListener(_onData);
    _controller.dispose();
    super.dispose();
  }

  void _onData() {
    final data = TrackingService.trackingData.value;
    if (data['isActive'] != true) return;

    final start = data['startTime'] as String?;
    if (start != _startTime) {
      _startTime = start;
      _points.clear();
      _loadEarlierRoute(start);
    }

    final p = data['position'] as List?;
    if (p == null) return;

    final point = LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble());
    if (_points.isNotEmpty && _points.last == point) return;

    setState(() => _points.add(point));
    if (_mapReady) _controller.move(point, _controller.camera.zoom);
  }

  // The part walked before this screen was opened.
  Future<void> _loadEarlierRoute(String? start) async {
    final draft = await JourneyDraft.read();
    if (!mounted || draft == null || draft['startTime'] != start) return;

    final earlier = [
      for (final p in draft['route'] as List)
        LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()),
    ];
    if (earlier.isEmpty) return;

    setState(() {
      // Keep the live points that are not in the saved copy yet.
      final overlap = _points.lastIndexOf(earlier.last);
      final newer = _points.sublist(overlap + 1);
      _points
        ..clear()
        ..addAll(earlier)
        ..addAll(newer);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_points.isEmpty) {
      return const Center(
        child: Text(
          'The map appears once tracking starts and GPS is found.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: FlutterMap(
        mapController: _controller,
        options: MapOptions(
          initialCenter: _points.last,
          initialZoom: 17,
          onMapReady: () => _mapReady = true,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.smart_distance_tracker',
          ),
          PolylineLayer(
            polylines: [
              Polyline(
                points: List.of(_points),
                strokeWidth: 5,
                color: AppColors.primary,
              ),
            ],
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: _points.last,
                child: const Icon(
                  Icons.my_location,
                  color: AppColors.primary,
                  size: 26,
                ),
              ),
            ],
          ),
          const SimpleAttributionWidget(
            source: Text('OpenStreetMap contributors'),
          ),
        ],
      ),
    );
  }
}
