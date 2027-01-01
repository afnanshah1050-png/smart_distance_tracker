import 'records_screen.dart';
import 'package:flutter/material.dart';
import '../widgets/units.dart';

import '../widgets/weekly_chart.dart';
import '../main.dart';
import '../database/database_helper.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  List<Map<String, dynamic>> records = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadStatistics();
  }

  Future<void> loadStatistics() async {
    try {
      final data = await DatabaseHelper.instance.getJourneys();

      if (!mounted) return;

      setState(() {
        records = data;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => isLoading = false);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Statistics loading failed: $e')));
    }
  }

  DateTime? journeyDate(Map<String, dynamic> record) {
    final value = record['startTime']?.toString();
    if (value == null) return null;
    return DateTime.tryParse(value);
  }

  double totalDistance(List<Map<String, dynamic>> data) {
    return data.fold<double>(
      0,
      (sum, record) =>
          sum + ((record['totalDistance'] as num?)?.toDouble() ?? 0),
    );
  }

  int totalSeconds(List<Map<String, dynamic>> data) {
    return data.fold<int>(
      0,
      (sum, record) => sum + ((record['duration'] as num?)?.toInt() ?? 0),
    );
  }

  String formatDuration(int seconds) {
    final duration = Duration(seconds: seconds);

    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    final remainingSeconds = duration.inSeconds % 60;

    return '${hours}h ${minutes}m ${remainingSeconds}s';
  }

  List<Map<String, dynamic>> filterByDate(DateTime start, DateTime end) {
    return records.where((record) {
      final date = journeyDate(record);
      return date != null && !date.isBefore(start) && date.isBefore(end);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    // Today
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrow = todayStart.add(const Duration(days: 1));

    // This week (Monday to Sunday)
    final weekStart = todayStart.subtract(
      Duration(days: todayStart.weekday - 1),
    );
    final nextWeek = weekStart.add(const Duration(days: 7));

    // This month
    final monthStart = DateTime(now.year, now.month, 1);
    final nextMonth = DateTime(now.year, now.month + 1, 1);

    final todayRecords = filterByDate(todayStart, tomorrow);
    final weekRecords = filterByDate(weekStart, nextWeek);
    final monthRecords = filterByDate(monthStart, nextMonth);

    final distance = totalDistance(records);
    final duration = totalSeconds(records);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Your statistics'),
        actions: [
          IconButton(
            tooltip: 'Records and badges',
            icon: const Icon(Icons.emoji_events_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RecordsScreen()),
            ),
          ),
          IconButton(
            onPressed: loadStatistics,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: loadStatistics,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  const WeeklyChart(),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3979F6), Color(0xFF7055E8)],
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.insights_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Your overall progress',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          '${Units.distance(distance, 2)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${records.length} completed journeys',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  _StatCard(
                    title: 'Total journeys',
                    value: records.length.toString(),
                    icon: Icons.route_rounded,
                    color: AppColors.primary,
                  ),

                  _StatCard(
                    title: 'Total distance',
                    value: '${Units.distance(distance, 2)}',
                    icon: Icons.straighten_rounded,
                    color: AppColors.green,
                  ),

                  _StatCard(
                    title: 'Total time',
                    value: formatDuration(duration),
                    icon: Icons.timer_rounded,
                    color: AppColors.orange,
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'Daily Statistics',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),

                  _PeriodCard(
                    title: 'Today',
                    journeys: todayRecords.length,
                    distance: totalDistance(todayRecords),
                    duration: formatDuration(totalSeconds(todayRecords)),
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'Weekly Statistics',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),

                  _PeriodCard(
                    title: 'This week',
                    journeys: weekRecords.length,
                    distance: totalDistance(weekRecords),
                    duration: formatDuration(totalSeconds(weekRecords)),
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'Monthly Statistics',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),

                  _PeriodCard(
                    title: 'This month',
                    journeys: monthRecords.length,
                    distance: totalDistance(monthRecords),
                    duration: formatDuration(totalSeconds(monthRecords)),
                  ),

                  const SizedBox(height: 15),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Text(
                      'Statistics are calculated from your locally stored SQLite journey history.',
                      style: TextStyle(color: AppColors.muted, height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  final String title;
  final int journeys;
  final double distance;
  final String duration;

  const _PeriodCard({
    required this.title,
    required this.journeys,
    required this.distance,
    required this.duration,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _PeriodValue(label: 'Journeys', value: journeys.toString()),
              _PeriodValue(
                label: 'Distance',
                value: '${Units.distance(distance, 2)}',
              ),
              _PeriodValue(label: 'Duration', value: duration),
            ],
          ),
        ],
      ),
    );
  }
}

class _PeriodValue extends StatelessWidget {
  final String label;
  final String value;

  const _PeriodValue({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.muted, fontSize: 11),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: color.withOpacity(.13),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
