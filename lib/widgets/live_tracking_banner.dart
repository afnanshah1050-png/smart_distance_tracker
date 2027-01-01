import 'package:flutter/material.dart';

import '../main.dart';
import '../screens/tracking_screen.dart';
import '../services/tracking_service.dart';
import 'units.dart';

/// Shown above the bottom navigation only while a session is active.
class LiveTrackingBanner extends StatefulWidget {
  final VoidCallback? onReturn;

  const LiveTrackingBanner({super.key, this.onReturn});

  @override
  State<LiveTrackingBanner> createState() => _LiveTrackingBannerState();
}

class _LiveTrackingBannerState extends State<LiveTrackingBanner> {
  @override
  void initState() {
    super.initState();
    // Also reconnects to a running service after the app is reopened.
    TrackingService.initialize();
  }

  String _time(int seconds) {
    final d = Duration(seconds: seconds);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, dynamic>>(
      valueListenable: TrackingService.trackingData,
      builder: (context, data, _) {
        if (data['isActive'] != true) return const SizedBox.shrink();

        final mode = data['mode'] as String;
        final vehicle = data['vehicle'] as String?;
        final running = data['isRunning'] == true;
        final km = ((data['distance'] as num?) ?? 0) / 1000;
        final seconds = (data['duration'] as num?)?.toInt() ?? 0;
        final onFoot = mode == 'Walking' || mode == 'Running';

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: Material(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(18),
            child: ListTile(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        TrackingScreen(mode: mode, vehicle: vehicle),
                  ),
                );
                widget.onReturn?.call();
              },
              leading: Icon(
                !running
                    ? Icons.pause_circle_filled_rounded
                    : mode == 'Running'
                    ? Icons.directions_run_rounded
                    : mode == 'Walking'
                    ? Icons.directions_walk_rounded
                    : Icons.commute_rounded,
                color: Colors.white,
              ),
              title: Text(
                '${vehicle ?? mode} ${!running
                    ? 'paused'
                    : data['autoPaused'] == true
                    ? 'auto-paused'
                    : 'in progress'}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Text(
                '${Units.distance(km)}  •  ${_time(seconds)}'
                '${onFoot ? '  •  ${data['steps']} steps' : ''}',
                style: const TextStyle(color: Colors.white),
              ),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white,
              ),
            ),
          ),
        );
      },
    );
  }
}
