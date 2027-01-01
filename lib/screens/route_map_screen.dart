import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../main.dart';

class RouteMapScreen extends StatelessWidget {
  final List<LatLng> points;

  const RouteMapScreen({super.key, required this.points});

  Marker _marker(LatLng point, Color color) => Marker(
    point: point,
    child: Icon(Icons.circle, color: color, size: 18),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Journey Route')),
      body: FlutterMap(
        options: MapOptions(
          initialCameraFit: CameraFit.coordinates(
            coordinates: points,
            padding: const EdgeInsets.all(40),
            maxZoom: 17,
          ),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.smart_distance_tracker',
          ),
          PolylineLayer(
            polylines: [
              Polyline(
                points: points,
                strokeWidth: 5,
                color: AppColors.primary,
              ),
            ],
          ),
          MarkerLayer(
            markers: [
              _marker(points.first, Colors.green),
              _marker(points.last, Colors.red),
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
