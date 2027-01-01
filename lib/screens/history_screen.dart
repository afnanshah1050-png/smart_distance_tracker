import 'dart:convert';

import 'package:flutter/material.dart';
import '../widgets/units.dart';
import 'package:latlong2/latlong.dart';

import 'route_map_screen.dart';
import 'share_card_screen.dart';
import '../main.dart';
import '../database/database_helper.dart';
import '../widgets/native_ad_widget.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Map<String, dynamic>> records = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadHistory();
  }

  Future<void> loadHistory() async {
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
      _showMessage('History loading failed: $e');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> deleteHistory(int id) async {
    try {
      await DatabaseHelper.instance.deleteJourney(id);

      if (!mounted) return;

      setState(() {
        records.removeWhere((record) => record['id'] == id);
      });

      _showMessage('Journey deleted.');
    } catch (e) {
      _showMessage('Delete failed: $e');
      await loadHistory();
    }
  }

  Future<bool> confirmDelete() async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete journey?'),
            content: const Text(
              'This journey will be permanently removed from your history.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton.tonal(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _deleteWithConfirmation(int id) async {
    final confirmed = await confirmDelete();

    if (confirmed && mounted) {
      await deleteHistory(id);
    }
  }

  // Long press options
  Future<void> _showJourneyActions(int id) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Journey options',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 15),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.red,
                ),
                title: const Text('Delete journey'),
                subtitle: const Text('Remove this journey from history'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await _deleteWithConfirmation(id);
                },
              ),
              ListTile(
                leading: const Icon(Icons.close_rounded),
                title: const Text('Cancel'),
                onTap: () => Navigator.pop(sheetContext),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Single tap journey details
  void _showJourneyDetails(Map<String, dynamic> record) {
    final mode = record['travelMode']?.toString() ?? 'Other';

    final distance = (record['totalDistance'] as num?)?.toDouble() ?? 0;

    final duration = (record['duration'] as num?)?.toInt() ?? 0;

    final averageSpeed = (record['averageSpeed'] as num?)?.toDouble() ?? 0;

    final maxSpeed = (record['maxSpeed'] as num?)?.toDouble() ?? 0;

    final startDate = formatDateTime(record['startTime']?.toString());

    final endDate = formatDateTime(record['endTime']?.toString());

    final points = [
      for (final p in jsonDecode(record['route']?.toString() ?? '[]') as List)
        LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()),
    ];

    final calories = Units.calories(mode, distance);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Journey Details',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),

              Center(
                child: Icon(iconFor(mode), size: 45, color: AppColors.primary),
              ),

              const SizedBox(height: 8),

              Center(
                child: Text(
                  mode,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              const SizedBox(height: 22),

              _detailRow(
                'Distance',
                '${Units.distance(distance, 2)}',
                Icons.route_rounded,
              ),

              _detailRow(
                'Duration',
                formatDuration(duration),
                Icons.timer_rounded,
              ),

              _detailRow(
                'Average Speed',
                '${Units.speed(averageSpeed)}',
                Icons.speed_rounded,
              ),

              _detailRow(
                'Maximum Speed',
                '${Units.speed(maxSpeed)}',
                Icons.trending_up_rounded,
              ),

              if (calories != null)
                _detailRow(
                  'Calories (estimate)',
                  '$calories kcal',
                  Icons.local_fire_department_rounded,
                ),

              _detailRow('Start Time', startDate, Icons.play_circle_outline),

              _detailRow('End Time', endDate, Icons.stop_circle_outlined),

              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('Share Journey'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ShareCardScreen(
                        mode: mode,
                        distance: Units.distance(distance),
                        duration: formatDuration(duration),
                        date: startDate,
                        points: points,
                      ),
                    ),
                  ),
                ),
              ),

              if (points.length <= 1)
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text('Route map is not available for this journey.'),
                ),

              if (points.length > 1)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.map_rounded),
                    label: const Text('View Route'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RouteMapScreen(points: points),
                      ),
                    ),
                  ),
                ),

              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String title, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 21),
          const SizedBox(width: 12),
          Expanded(child: Text(title)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  String formatDuration(int seconds) {
    final duration = Duration(seconds: seconds);

    return '${duration.inHours}h ${duration.inMinutes % 60}m';
  }

  String formatDate(String? date) {
    if (date == null) return '-';

    final parsed = DateTime.tryParse(date);

    if (parsed == null) return '-';

    return '${parsed.day}/${parsed.month}/${parsed.year}';
  }

  String formatDateTime(String? date) {
    if (date == null) return '-';

    final parsed = DateTime.tryParse(date);

    if (parsed == null) return '-';

    final time =
        '${parsed.hour.toString().padLeft(2, '0')}:'
        '${parsed.minute.toString().padLeft(2, '0')}';

    return '${formatDate(date)} at $time';
  }

  IconData iconFor(String mode) {
    switch (mode.toLowerCase()) {
      case 'walking':
        return Icons.directions_walk_rounded;

      case 'running':
        return Icons.directions_run_rounded;

      case 'vehicle':
      case 'car':
      case 'motorcycle':
      case 'bus':
        return Icons.directions_car_rounded;

      case 'bicycle':
        return Icons.directions_bike_rounded;

      default:
        return Icons.route_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Journey history'),
        actions: [
          IconButton(
            onPressed: loadHistory,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh history',
          ),
        ],
      ),

      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : records.isEmpty
          ? _buildEmptyState()
          : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: records.length + (records.length ~/ 3),
              itemBuilder: (context, index) {
                // Har 3 journeys ke baad Native Ad
                if ((index + 1) % 4 == 0) {
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: NativeAdWidget(),
                  );
                }

                // Ad ki wajah se index adjust karna
                final recordIndex = index - ((index + 1) ~/ 4);

                final record = records[recordIndex];

                final id = (record['id'] as num).toInt();

                final mode = record['travelMode']?.toString() ?? 'Other';

                final distance =
                    (record['totalDistance'] as num?)?.toDouble() ?? 0;

                final duration = (record['duration'] as num?)?.toInt() ?? 0;

                return Dismissible(
                  key: ValueKey(id),
                  direction: DismissDirection.endToStart,

                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 22),
                    decoration: BoxDecoration(
                      color: AppColors.red,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.delete_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),

                  confirmDismiss: (_) => confirmDelete(),

                  onDismissed: (_) => deleteHistory(id),

                  child: Material(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),

                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),

                      // Single tap = Details
                      onTap: () => _showJourneyDetails(record),

                      // Long press = Delete options
                      onLongPress: () => _showJourneyActions(id),

                      child: Padding(
                        padding: const EdgeInsets.all(16),

                        child: Row(
                          children: [
                            Container(
                              height: 50,
                              width: 50,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: .13),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Icon(
                                iconFor(mode),
                                color: AppColors.primary,
                              ),
                            ),

                            const SizedBox(width: 13),

                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    mode,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),

                                  const SizedBox(height: 5),

                                  Text(
                                    '${formatDate(record['startTime']?.toString())}  •  ${formatDuration(duration)}',
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 11,
                                    ),
                                  ),

                                  const SizedBox(height: 4),

                                  const Text(
                                    'Tap for details • Hold for options',
                                    style: TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(width: 8),

                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${Units.distance(distance, 2)}',
                                  style: const TextStyle(
                                    color: AppColors.green,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),

                                PopupMenuButton<String>(
                                  tooltip: 'More options',
                                  padding: EdgeInsets.zero,

                                  icon: const Icon(
                                    Icons.more_vert_rounded,
                                    size: 20,
                                  ),

                                  onSelected: (value) {
                                    if (value == 'delete') {
                                      _deleteWithConfirmation(id);
                                    }
                                  },

                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.delete_outline,
                                            color: AppColors.red,
                                          ),
                                          SizedBox(width: 8),
                                          Text('Delete'),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.route_rounded,
                size: 48,
                color: AppColors.primary,
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'No journeys yet',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),

            const SizedBox(height: 8),

            const Text(
              'Your completed activities will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
