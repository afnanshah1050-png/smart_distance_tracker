import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../main.dart';
import 'units.dart';

/// Distance for the last 7 days and the current active-day streak.
class WeeklyChart extends StatelessWidget {
  const WeeklyChart({super.key});

  Future<(List<(DateTime, double)>, int)> _load() async {
    final now = DateTime.now();
    final days = <(DateTime, double)>[];
    var streak = 0;

    for (var i = 0; i < 365; i++) {
      final day = DateTime(now.year, now.month, now.day - i);
      final km = await DatabaseHelper.instance.distanceForDay(
        day.toIso8601String().substring(0, 10),
      );
      if (i < 7) days.insert(0, (day, km));
      if (km > 0) {
        streak++;
      } else if (i >= 7) {
        break;
      } else if (i > 0) {
        // The streak has ended, but the chart still needs 7 days.
        for (var j = i + 1; j < 7; j++) {
          final older = DateTime(now.year, now.month, now.day - j);
          final olderKm = await DatabaseHelper.instance.distanceForDay(
            older.toIso8601String().substring(0, 10),
          );
          days.insert(0, (older, olderKm));
        }
        break;
      }
    }
    return (days, streak);
  }

  @override
  Widget build(BuildContext context) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return FutureBuilder(
      future: _load(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox(height: 180);
        final (days, streak) = snapshot.data!;
        final max = days.fold(0.0, (m, d) => d.$2 > m ? d.$2 : m);

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Last 7 days (${Units.label})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                Text('Active streak: $streak ${streak == 1 ? 'day' : 'days'}'),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (day, km) in days)
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              Units.convert(km).toStringAsFixed(1),
                              style: const TextStyle(fontSize: 11),
                            ),
                            Container(
                              height: max == 0 ? 2 : 2 + 90 * km / max,
                              margin: const EdgeInsets.all(5),
                              color: AppColors.primary,
                            ),
                            Text(
                              names[day.weekday - 1],
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
