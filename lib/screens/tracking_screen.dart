import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../widgets/units.dart';
import 'package:geolocator/geolocator.dart';

import '../main.dart';
import '../database/database_helper.dart';
import '../services/tracking_service.dart';
import '../services/journey_draft.dart';
import '../widgets/live_map.dart';

class TrackingScreen extends StatefulWidget {
  final String mode;
  final String? vehicle;

  const TrackingScreen({super.key, required this.mode, this.vehicle});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  bool isRunning = false;
  bool hasStarted = false;
  bool isSaving = false;
  bool isActive = false;

  Duration elapsed = Duration.zero;

  double distanceMeters = 0;
  double currentSpeedKmh = 0;
  double maxSpeedKmh = 0;

  int journeySteps = 0;

  Completer<void>? _stopCompleter;

  double get distanceKm => distanceMeters / 1000;

  bool get isWalkingOrRunning =>
      widget.mode == 'Walking' || widget.mode == 'Running';

  @override
  void initState() {
    super.initState();

    TrackingService.initialize();
    TrackingService.trackingData.addListener(_onTrackingUpdate);

    _onTrackingUpdate();
  }

  void _onTrackingUpdate() {
    final data = TrackingService.trackingData.value;

    if (!mounted) return;

    setState(() {
      distanceMeters = (data['distance'] as num?)?.toDouble() ?? 0;
      journeySteps = (data['steps'] as num?)?.toInt() ?? 0;

      elapsed = Duration(seconds: (data['duration'] as num?)?.toInt() ?? 0);

      currentSpeedKmh = (data['speed'] as num?)?.toDouble() ?? 0;
      maxSpeedKmh = (data['maxSpeed'] as num?)?.toDouble() ?? 0;

      isRunning = data['isRunning'] == true;
      isActive = data['isActive'] == true;

      hasStarted = hasStarted || isActive;
    });

    if (!isActive && _stopCompleter != null) {
      if (!_stopCompleter!.isCompleted) {
        _stopCompleter!.complete();
      }
    }
  }

  String formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    final seconds = d.inSeconds % 60;

    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  Future<bool> checkGPSPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      _showMessage('Please turn on your device GPS.');
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _showMessage('Location permission is required.');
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

    if (!isActive) {
      final permission = await checkGPSPermission();

      if (!permission) return;

      try {
        await TrackingService.start(widget.mode, vehicle: widget.vehicle);

        if (!mounted) return;

        setState(() {
          hasStarted = true;
        });
      } catch (e) {
        _showMessage('Could not start tracking: $e');
      }
    } else {
      TrackingService.resume();
    }
  }

  void pauseTracking() {
    if (!isRunning || isSaving) return;

    TrackingService.pause();
  }

  Future<void> stopTracking() async {
    if (isSaving || !isActive) return;

    setState(() {
      isSaving = true;
    });

    _stopCompleter = Completer<void>();

    await TrackingService.stop();

    try {
      await _stopCompleter!.future.timeout(const Duration(seconds: 5));
    } catch (_) {
      // Latest available tracking data use hogi.
    }

    final data = TrackingService.trackingData.value;

    final finalDistance =
        (data['distance'] as num?)?.toDouble() ?? distanceMeters;

    final finalSteps = (data['steps'] as num?)?.toInt() ?? journeySteps;

    final finalDuration = Duration(
      seconds: (data['duration'] as num?)?.toInt() ?? elapsed.inSeconds,
    );

    final finalMaxSpeed = (data['maxSpeed'] as num?)?.toDouble() ?? maxSpeedKmh;

    final finalDistanceKm = finalDistance / 1000;

    final endTime = DateTime.now();
    final startTime =
        DateTime.tryParse(data['startTime'] as String? ?? '') ?? endTime;

    final savedSteps = isWalkingOrRunning ? finalSteps : 0;

    bool savedSuccessfully = false;

    if (finalDuration.inSeconds > 0) {
      try {
        final averageSpeed = finalDistanceKm / (finalDuration.inSeconds / 3600);

        await DatabaseHelper.instance.saveJourney({
          'startLocation': '-',
          'destination': '-',
          'travelMode': widget.vehicle ?? widget.mode,
          'outboundDistance': finalDistanceKm,
          'returnDistance': 0.0,
          'totalDistance': finalDistanceKm,
          'duration': finalDuration.inSeconds,
          'averageSpeed': averageSpeed,
          'maxSpeed': finalMaxSpeed,
          'startTime': startTime.toIso8601String(),
          'endTime': endTime.toIso8601String(),
          'steps': savedSteps,
          'route': jsonEncode(data['route'] ?? []),
        });

        savedSuccessfully = true;
        await JourneyDraft.clear();
      } catch (e) {
        _showMessage('Could not save journey: $e');
      }
    }

    if (!mounted) return;

    setState(() {
      isSaving = false;
      isRunning = false;
      isActive = false;
    });

    _stopCompleter = null;

    if (savedSuccessfully) {
      _showMessage('Journey saved successfully!');
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Journey Completed'),
        content: Text(
          'Distance: ${Units.distance(finalDistanceKm, 2)}\n'
          'Duration: ${formatDuration(finalDuration)}\n'
          'Maximum Speed: ${Units.speed(finalMaxSpeed)}'
          '${isWalkingOrRunning ? '\nSteps: $savedSteps' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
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
    TrackingService.trackingData.removeListener(_onTrackingUpdate);

    // Background service ko yahan stop nahi karna.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !isActive,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && isActive) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Distance Tracking')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  widget.vehicle ?? widget.mode,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                Text(
                  Units.distance(distanceKm),
                  style: const TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                if (isWalkingOrRunning)
                  Text(
                    '$journeySteps steps',
                    style: const TextStyle(
                      fontSize: 16,
                      color: AppColors.muted,
                    ),
                  ),

                const SizedBox(height: 14),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildMetric(
                      'Duration',
                      formatDuration(elapsed),
                      Icons.timer,
                    ),
                    _buildMetric(
                      'Speed',
                      Units.speed(currentSpeedKmh),
                      Icons.speed,
                    ),
                    _buildMetric(
                      'Max speed',
                      Units.speed(maxSpeedKmh),
                      Icons.trending_up,
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                const Expanded(child: LiveMap()),

                const SizedBox(height: 14),

                if (!hasStarted)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: startTracking,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Start Tracking'),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: isSaving
                              ? null
                              : isRunning
                              ? pauseTracking
                              : startTracking,
                          icon: Icon(
                            isRunning ? Icons.pause : Icons.play_arrow,
                          ),
                          label: Text(isRunning ? 'Pause' : 'Resume'),
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: isSaving || !isActive
                              ? null
                              : stopTracking,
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
      ),
    );
  }

  Widget _buildMetric(String title, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 22),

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
