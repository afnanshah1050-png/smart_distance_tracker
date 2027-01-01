import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../widgets/units.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../main.dart';

class PlaceSuggestion {
  final String name;
  final String address;
  final LatLng position;

  PlaceSuggestion({
    required this.name,
    required this.address,
    required this.position,
  });
}

class RouteScreen extends StatefulWidget {
  const RouteScreen({super.key});

  @override
  State<RouteScreen> createState() => _RouteScreenState();
}

class _RouteScreenState extends State<RouteScreen> {
  final TextEditingController destinationController = TextEditingController();

  final MapController mapController = MapController();

  LatLng? origin;
  LatLng? destination;
  LatLng? livePosition;

  List<LatLng> routePoints = [];
  List<String> instructions = [];
  List<PlaceSuggestion> suggestions = [];

  StreamSubscription<Position>? gpsSubscription;
  Timer? searchTimer;

  double? distanceKm;
  double? durationMinutes;

  bool loading = false;
  bool searching = false;
  bool locationLoading = false;

  // Prevent older search responses from replacing newer results.
  int searchRequestId = 0;

  String? error;

  static const String tileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  @override
  void dispose() {
    searchTimer?.cancel();
    gpsSubscription?.cancel();
    destinationController.dispose();
    mapController.dispose();
    super.dispose();
  }

  void showError(String message) {
    if (!mounted) return;

    setState(() {
      error = message;
    });
  }

  Future<bool> checkPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      showError('Please turn on GPS / Location on your phone.');
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      showError('Location permission denied.');
      return false;
    }

    if (permission == LocationPermission.deniedForever) {
      showError('Please enable location permission in app settings.');
      await Geolocator.openAppSettings();
      return false;
    }

    return true;
  }

  Future<Position?> getCurrentPosition() async {
    final allowed = await checkPermission();

    if (!allowed) return null;

    // Pehle purani (last known) location pakar lein, backup ke taur par.
    final last = await Geolocator.getLastKnownPosition();

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 40),
        ),
      );
    } catch (e) {
      if (last != null) return last;

      showError('GPS error: $e');
      return null;
    }
  }

  void startLiveGPS() {
    gpsSubscription?.cancel();

    gpsSubscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 3,
          ),
        ).listen(
          (Position position) {
            if (!mounted || position.accuracy > 50) return;

            final newPosition = LatLng(position.latitude, position.longitude);

            setState(() {
              livePosition = newPosition;
            });
          },
          onError: (e) {
            showError('GPS update failed: $e');
          },
        );
  }

  // Destination search using Photon API.
  void onDestinationChanged(String value) {
    searchTimer?.cancel();
    searchRequestId++;

    setState(() {
      destination = null;
      suggestions = [];
      routePoints = [];
      instructions = [];
      distanceKm = null;
      durationMinutes = null;
      searching = value.trim().length >= 3;
      error = null;
    });

    final query = value.trim();
    if (query.length < 3) {
      return;
    }

    searchTimer = Timer(const Duration(milliseconds: 600), () {
      loadSuggestions(query);
    });
  }

  String cleanQuery(String q) {
    return q
        .replaceAll(
          RegExp(r'\b(city|district|tehsil|town)\b', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String formatRouteDuration(double minutes) {
    final totalMinutes = minutes.round();
    final hours = totalMinutes ~/ 60;
    final remainingMinutes = totalMinutes % 60;

    if (hours == 0) {
      return '$remainingMinutes min';
    }

    return '${hours}h ${remainingMinutes}m';
  }

  Future<List<PlaceSuggestion>> searchPlaces(String query) async {
    final q = cleanQuery(query);
    if (q.isEmpty) return [];

    // 1) Pehle sirf KPK mein dhoondein (min lon, min lat, max lon, max lat)
    final results = await _photon(q, '69.2,31.0,74.1,36.9');

    // 2) Agar kam nateeje milen to poore Pakistan mein bhi dhoondein
    if (results.length < 3) {
      final more = await _photon(q, '60.8,23.6,77.9,37.1');
      for (final m in more) {
        final duplicate = results.any(
          (r) =>
              (r.position.latitude - m.position.latitude).abs() < 0.002 &&
              (r.position.longitude - m.position.longitude).abs() < 0.002,
        );
        if (!duplicate) results.add(m);
      }
    }

    return results.take(8).toList();
  }

  Future<List<PlaceSuggestion>> _photon(String q, String bbox) async {
    try {
      final params = <String, String>{
        'q': q,
        'limit': '8',
        'lang': 'en',
        'bbox': bbox,
        'lat': (livePosition?.latitude ?? 32.99).toString(),
        'lon': (livePosition?.longitude ?? 70.60).toString(),
        'location_bias_scale': '0.6',
      };

      final uri = Uri.https('photon.komoot.io', '/api/', params);

      final response = await http
          .get(uri, headers: {'User-Agent': 'SmartDistanceTracker/1.0'})
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) return [];

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final out = <PlaceSuggestion>[];

      for (final f in json['features'] as List) {
        final p = f['properties'] as Map<String, dynamic>;
        final c = f['geometry']['coordinates'] as List;

        final name = (p['name'] ?? p['city'] ?? p['street'] ?? 'Unknown place')
            .toString();

        final address =
            [p['street'], p['district'], p['city'], p['state'], p['country']]
                .where((x) => x != null && x.toString().trim().isNotEmpty)
                .map((x) => x.toString())
                .toSet()
                .join(', ');

        out.add(
          PlaceSuggestion(
            name: name,
            address: address.isEmpty ? name : address,
            position: LatLng(
              (c[1] as num).toDouble(),
              (c[0] as num).toDouble(),
            ),
          ),
        );
      }
      return out;
    } catch (e) {
      return [];
    }
  }

  Future<void> loadSuggestions(String query) async {
    if (!mounted) return;

    final requestId = searchRequestId;

    setState(() {
      searching = true;
      error = null;
    });

    try {
      final results = await searchPlaces(query);

      if (!mounted || requestId != searchRequestId) return;
      if (destinationController.text.trim() != query) return;

      setState(() {
        suggestions = results;
        searching = false;
        error = results.isEmpty
            ? 'No places found. Try another spelling.'
            : null;
      });
    } catch (_) {
      if (!mounted || requestId != searchRequestId) return;

      setState(() {
        suggestions = [];
        searching = false;
        error = 'Search failed. Please check your internet connection.';
      });
    }
  }

  void selectDestination(PlaceSuggestion place) {
    searchTimer?.cancel();
    searchRequestId++;

    setState(() {
      destinationController.text = place.address;
      destination = place.position;
      suggestions = [];
      error = null;
    });

    FocusScope.of(context).unfocus();

    mapController.move(place.position, 12);
  }

  Future<void> findRoute() async {
    FocusScope.of(context).unfocus();

    final query = destinationController.text.trim();

    if (query.isEmpty) {
      showError('Please enter a destination.');
      return;
    }

    setState(() {
      loading = true;
      locationLoading = true;
      error = null;
      suggestions = [];
      routePoints = [];
      instructions = [];
      distanceKm = null;
      durationMinutes = null;
    });

    try {
      // Get current GPS position.
      final position = await getCurrentPosition();

      if (position == null) return;

      final start = LatLng(position.latitude, position.longitude);

      if (!mounted) return;

      setState(() {
        origin = start;
        livePosition = start;
        locationLoading = false;
      });

      // Start live GPS updates.
      startLiveGPS();

      // Use selected suggestion, otherwise search the typed place.
      LatLng end;

      if (destination != null) {
        end = destination!;
      } else {
        final results = await searchPlaces(query);

        if (results.isEmpty) {
          throw Exception('Destination not found. Please select a suggestion.');
        }

        end = results.first.position;

        if (!mounted) return;

        setState(() {
          destination = end;
          destinationController.text = results.first.address;
        });
      }

      // Get driving route from OSRM.
      final url = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${start.longitude},${start.latitude};'
        '${end.longitude},${end.latitude}'
        '?overview=full&geometries=geojson&steps=true',
      );

      final response = await http.get(url).timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception('Route service is unavailable.');
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;

      final routes = json['routes'] as List;

      if (json['code'] != 'Ok' || routes.isEmpty) {
        throw Exception('No driving route found.');
      }

      final route = routes.first as Map<String, dynamic>;

      final coordinates = route['geometry']['coordinates'] as List;

      final points = coordinates.map((coordinate) {
        return LatLng(
          (coordinate[1] as num).toDouble(),
          (coordinate[0] as num).toDouble(),
        );
      }).toList();

      // Build route instructions.
      final steps = <String>[];

      for (final leg in route['legs'] as List) {
        for (final step in leg['steps'] as List) {
          final maneuver = step['maneuver'] as Map<String, dynamic>;

          final type = (maneuver['type'] ?? 'Continue').toString().replaceAll(
            '_',
            ' ',
          );

          final modifier = (maneuver['modifier'] ?? '').toString();

          final road = (step['name'] ?? '').toString();

          final meters = (step['distance'] as num).toDouble();

          if (type == 'depart') {
            steps.add(
              'Start your journey${road.isNotEmpty ? ' on $road' : ''}.',
            );
          } else if (type == 'arrive') {
            steps.add('You have arrived at your destination.');
          } else {
            final distance = meters >= 1000
                ? '${Units.distance((meters / 1000), 1)}'
                : '${meters.round()} m';

            steps.add(
              '$type'
              '${modifier.isNotEmpty ? ' $modifier' : ''}'
              '${road.isNotEmpty ? ' onto $road' : ''}'
              ' · $distance',
            );
          }
        }
      }

      if (!mounted) return;

      setState(() {
        origin = start;
        destination = end;
        routePoints = points;
        distanceKm = (route['distance'] as num).toDouble() / 1000;
        durationMinutes = (route['duration'] as num).toDouble() / 60;
        instructions = steps;
      });

      // Show complete route on map.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || points.isEmpty) return;

        mapController.fitCamera(
          CameraFit.coordinates(
            coordinates: points,
            padding: const EdgeInsets.all(55),
          ),
        );
      });
    } catch (e) {
      if (mounted) {
        showError(e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
          locationLoading = false;
        });
      }
    }
  }

  void centerOnMyLocation() {
    if (livePosition == null) {
      showError('Current GPS location is not available yet.');
      return;
    }

    mapController.move(livePosition!, 16);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Plan a route')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Where do you want to go?',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                ),

                const SizedBox(height: 12),

                TextField(
                  controller: destinationController,
                  textInputAction: TextInputAction.search,
                  onChanged: onDestinationChanged,
                  onSubmitted: (_) => findRoute(),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: 'Search city or destination',
                    suffixIcon: destinationController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              destinationController.clear();

                              searchTimer?.cancel();
                              searchRequestId++;

                              setState(() {
                                destination = null;
                                suggestions = [];
                                routePoints = [];
                                instructions = [];
                                distanceKm = null;
                                durationMinutes = null;
                                searching = false;
                                error = null;
                              });
                            },
                          )
                        : null,
                  ),
                ),

                if (searching)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: LinearProgressIndicator(),
                  ),

                if (suggestions.isNotEmpty)
                  Container(
                    constraints: const BoxConstraints(maxHeight: 200),
                    margin: const EdgeInsets.only(top: 5),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: suggestions.length,
                      separatorBuilder: (_, i) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final place = suggestions[index];

                        return ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.location_on_outlined,
                            color: Colors.red,
                          ),
                          title: Text(
                            place.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            place.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () {
                            selectDestination(place);
                          },
                        );
                      },
                    ),
                  ),

                const SizedBox(height: 10),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: loading ? null : findRoute,
                    icon: loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.alt_route_rounded),
                    label: Text(
                      loading
                          ? 'Finding route...'
                          : 'USE MY LOCATION & FIND ROUTE',
                    ),
                  ),
                ),

                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Text(
                      error!,
                      style: const TextStyle(color: AppColors.red),
                    ),
                  ),

                if (distanceKm != null && durationMinutes != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        _Metric(
                          value: '${Units.distance(distanceKm!, 1)}',
                          label: 'Distance',
                          icon: Icons.route_rounded,
                        ),
                        const SizedBox(width: 10),
                        _Metric(
                          value: formatRouteDuration(durationMinutes!),
                          label: 'Est. driving time',
                          icon: Icons.schedule_rounded,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: mapController,
                  options: MapOptions(
                    initialCenter: origin ?? const LatLng(33.5833, 71.4333),
                    initialZoom: 7,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: tileUrl,
                      userAgentPackageName:
                          'com.example.smart_distance_tracker',
                    ),

                    if (routePoints.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: routePoints,
                            strokeWidth: 6,
                            color: AppColors.primary,
                          ),
                        ],
                      ),

                    MarkerLayer(
                      markers: [
                        if (origin != null)
                          Marker(
                            point: origin!,
                            width: 42,
                            height: 42,
                            child: const Icon(
                              Icons.trip_origin,
                              color: Colors.green,
                              size: 30,
                            ),
                          ),

                        if (livePosition != null)
                          Marker(
                            point: livePosition!,
                            width: 55,
                            height: 55,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Container(
                                  width: 19,
                                  height: 19,
                                  decoration: BoxDecoration(
                                    color: Colors.blue,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                        if (destination != null)
                          Marker(
                            point: destination!,
                            width: 45,
                            height: 45,
                            child: const Icon(
                              Icons.location_on,
                              color: Colors.red,
                              size: 40,
                            ),
                          ),
                      ],
                    ),

                    RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution(
                          '© OpenStreetMap contributors',
                          onTap: () {},
                        ),
                      ],
                    ),
                  ],
                ),

                Positioned(
                  right: 15,
                  bottom: 20,
                  child: FloatingActionButton.small(
                    heroTag: 'myLocationButton',
                    onPressed: centerOnMyLocation,
                    child: const Icon(Icons.my_location),
                  ),
                ),

                if (locationLoading)
                  const Positioned(
                    top: 10,
                    left: 10,
                    right: 10,
                    child: LinearProgressIndicator(),
                  ),
              ],
            ),
          ),

          if (instructions.isNotEmpty)
            SizedBox(
              height: 155,
              child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: instructions.length,
                separatorBuilder: (_, i) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  return ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 13,
                      child: Text(
                        '${index + 1}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    title: Text(
                      instructions[index],
                      style: const TextStyle(fontSize: 12),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;

  const _Metric({required this.value, required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
