import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../main.dart';
import '../database/database_helper.dart';

class TrackingRecord {
  final String mode;
  final String? vehicle;
  final double distance;
  final Duration duration;
  final DateTime date;

  TrackingRecord({
    required this.mode,
    this.vehicle,
    required this.distance,
    required this.duration,
    required this.date,
  });
}

class TrackingScreen extends StatefulWidget {
  final String mode;
  final String? vehicle;

  const TrackingScreen({super.key, required this.mode, this.vehicle});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  final Stopwatch stopwatch = Stopwatch();

  Timer? timer;
  StreamSubscription<Position>? positionSubscription;

  bool isRunning = false;
  bool hasStarted = false;
  bool isSaving = false;

  Duration elapsed = Duration.zero;

  DateTime? journeyStartTime;

  Position? lastPosition;

  double distanceMeters = 0;
  double currentSpeedKmh = 0;
  double maxSpeedKmh = 0;

  double get distanceKm => distanceMeters / 1000;

  String formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    final seconds = d.inSeconds % 60;

    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  Future<bool> checkGPSPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      _showMessage('Please turn on your device GPS.');
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      _showMessage('Location permission denied.');
      return false;
    }

    if (permission == LocationPermission.deniedForever) {
      _showMessage(
        'Location permission permanently denied. '
        'Please enable it in app settings.',
      );

      await Geolocator.openAppSettings();
      return false;
    }

    return true;
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> startTracking() async {
    if (isRunning || isSaving) return;

    final hasPermission = await checkGPSPermission();

    if (!hasPermission) return;

    if (!mounted) return;

    lastPosition = null;

    journeyStartTime ??= DateTime.now();

    stopwatch.start();

    timer?.cancel();

    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;

      setState(() {
        elapsed = stopwatch.elapsed;
      });
    });

    setState(() {
      isRunning = true;
      hasStarted = true;
    });

    positionSubscription?.cancel();

    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 3,
    );

    positionSubscription =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          (Position position) {
            if (!mounted || !isRunning) return;

            // Ignore inaccurate GPS locations.
            if (position.accuracy > 25) return;

            if (lastPosition != null) {
              final distance = Geolocator.distanceBetween(
                lastPosition!.latitude,
                lastPosition!.longitude,
                position.latitude,
                position.longitude,
              );

              // Ignore unusually large GPS jumps.
              if (distance > 100) {
                lastPosition = position;
                return;
              }

              // Ignore very small GPS movements.
              if (distance >= 1) {
                distanceMeters += distance;
              }
            }

            lastPosition = position;

            final speed = position.speed * 3.6;

            if (speed >= 0 && speed < 250) {
              currentSpeedKmh = speed;

              if (speed > maxSpeedKmh) {
                maxSpeedKmh = speed;
              }
            }

            setState(() {});
          },
          onError: (error) {
            _showMessage('GPS error: $error');
          },
        );
  }

  void pauseTracking() {
    if (!isRunning || isSaving) return;

    stopwatch.stop();
    timer?.cancel();
    positionSubscription?.cancel();

    lastPosition = null;

    setState(() {
      isRunning = false;
      elapsed = stopwatch.elapsed;
      currentSpeedKmh = 0;
    });
  }

  Future<void> stopTracking() async {
    if (isSaving) return;

    stopwatch.stop();
    timer?.cancel();

    await positionSubscription?.cancel();

    lastPosition = null;

    final duration = stopwatch.elapsed;
    final endTime = DateTime.now();
    final startTime = journeyStartTime ?? endTime;

    setState(() {
      isRunning = false;
      isSaving = true;
      elapsed = duration;
    });

    if (duration.inSeconds > 0) {
      try {
        final averageSpeed = duration.inSeconds > 0
            ? distanceKm / (duration.inSeconds / 3600)
            : 0.0;

        await DatabaseHelper.instance.saveJourney({
          'startLocation': '-',
          'destination': '-',
          'travelMode': widget.vehicle ?? widget.mode,
          'outboundDistance': distanceKm,
          'returnDistance': 0.0,
          'totalDistance': distanceKm,
          'duration': duration.inSeconds,
          'averageSpeed': averageSpeed,
          'maxSpeed': maxSpeedKmh,
          'startTime': startTime.toIso8601String(),
          'endTime': endTime.toIso8601String(),
        });

        _showMessage('Journey saved successfully!');
      } catch (e) {
        _showMessage('Could not save journey: $e');
      }
    }

    if (!mounted) return;

    setState(() {
      isSaving = false;
    });

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Journey Completed'),
        content: Text(
          'Distance: ${distanceKm.toStringAsFixed(2)} km\n'
          'Duration: ${formatDuration(duration)}\n'
          'Maximum Speed: ${maxSpeedKmh.toStringAsFixed(1)} km/h',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    positionSubscription?.cancel();
    stopwatch.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Distance Tracking')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const SizedBox(height: 20),

              Text(
                widget.vehicle ?? widget.mode,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 35),

              const Text('Distance Travelled', style: TextStyle(fontSize: 17)),

              const SizedBox(height: 10),

              Text(
                distanceKm.toStringAsFixed(2),
                style: const TextStyle(
                  fontSize: 55,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const Text('Kilometers', style: TextStyle(fontSize: 17)),

              const SizedBox(height: 35),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildMetric(
                    'Duration',
                    formatDuration(elapsed),
                    Icons.timer,
                  ),
                  _buildMetric(
                    'Current Speed',
                    '${currentSpeedKmh.toStringAsFixed(1)} km/h',
                    Icons.speed,
                  ),
                ],
              ),

              const SizedBox(height: 25),

              _buildMetric(
                'Maximum Speed',
                '${maxSpeedKmh.toStringAsFixed(1)} km/h',
                Icons.trending_up,
              ),

              const Spacer(),

              if (!hasStarted)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: startTracking,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start Tracking'),
                  ),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: isSaving
                            ? null
                            : isRunning
                            ? pauseTracking
                            : startTracking,
                        icon: Icon(isRunning ? Icons.pause : Icons.play_arrow),
                        label: Text(isRunning ? 'Pause' : 'Resume'),
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: isSaving ? null : stopTracking,
                        icon: const Icon(Icons.stop),
                        label: const Text('Stop'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              if (isSaving)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(),
                ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetric(String title, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 30),
        const SizedBox(height: 8),
        Text(title, style: const TextStyle(fontSize: 14)),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
