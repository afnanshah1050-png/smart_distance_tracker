import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../main.dart';
import '../widgets/units.dart';

class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key});

  static double _km(Map<String, dynamic> r) =>
      (r['totalDistance'] as num?)?.toDouble() ?? 0;

  /// The longest journey of one mode.
  static String _longest(List<Map<String, dynamic>> all, String mode) {
    var best = 0.0;
    for (final r in all) {
      if (r['travelMode'] == mode && _km(r) > best) best = _km(r);
    }
    return best == 0 ? '-' : Units.distance(best);
  }

  /// Best average pace on foot, for journeys of at least 1 km.
  static String _bestPace(List<Map<String, dynamic>> all) {
    double? best;
    for (final r in all) {
      final mode = r['travelMode'];
      final seconds = (r['duration'] as num?)?.toInt() ?? 0;
      if ((mode != 'Walking' && mode != 'Running') || _km(r) < 1) continue;
      final pace = seconds / Units.convert(_km(r));
      if (pace > 0 && (best == null || pace < best)) best = pace;
    }
    if (best == null) return '-';
    final total = best.round();
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}'
        ' /${Units.label}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Records and badges')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: DatabaseHelper.instance.getJourneys(),
        builder: (context, snapshot) {
          final all = snapshot.data;
          if (all == null) {
            return const Center(child: CircularProgressIndicator());
          }

          // Vehicle trips do not earn badges.
          final active = all
              .where(
                (r) => const [
                  'Walking',
                  'Running',
                  'Bicycle',
                ].contains(r['travelMode']),
              )
              .toList();
          final total = active.fold<double>(0, (sum, r) => sum + _km(r));
          final longest = active.fold<double>(
            0,
            (max, r) => _km(r) > max ? _km(r) : max,
          );

          final badges = [
            ('First step', 'Finish 1 activity', active.isNotEmpty),
            ('5K', '5 km in one activity', longest >= 5),
            ('10K', '10 km in one activity', longest >= 10),
            ('Explorer', '50 km in total', total >= 50),
            ('Century', '100 km in total', total >= 100),
            ('Regular', '25 activities', active.length >= 25),
          ];

          Widget record(String title, String value) => Card(
            child: ListTile(
              title: Text(title),
              trailing: Text(
                value,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              record('Longest walk', _longest(all, 'Walking')),
              record('Longest run', _longest(all, 'Running')),
              record('Best average pace', _bestPace(all)),
              const SizedBox(height: 16),
              for (final (name, rule, earned) in badges)
                Card(
                  child: ListTile(
                    leading: Icon(
                      earned
                          ? Icons.emoji_events_rounded
                          : Icons.lock_outline_rounded,
                      color: earned ? AppColors.orange : AppColors.muted,
                    ),
                    title: Text(name),
                    subtitle: Text(rule),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
