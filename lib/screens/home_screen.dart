import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import 'mode_screen.dart';
import '../services/notification_service.dart';
import 'statistics_screen.dart';
import 'route_screen.dart';
import 'paywall_screen.dart';
import '../widgets/crown_mark.dart';
import '../widgets/daily_goal.dart';
import '../widgets/native_ad_widget.dart';
import '../widgets/today_distance_overlay.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int get dailyGoal => DailyGoal.value.value;

  StreamSubscription<StepCount>? _stepSubscription;

  int _todaySteps = 0;
  bool _stepsAvailable = true;
  bool _loadingSteps = true;
  String _userName = '';
  Timer? _greetingTimer;

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Good morning';
    if (hour >= 12 && hour < 13) return 'Good noon';
    if (hour >= 13 && hour < 17) return 'Good afternoon';
    if (hour >= 17 && hour < 21) return 'Good evening';
    return 'Good night';
  }

  @override
  void initState() {
    super.initState();
    DailyGoal.value.addListener(_onGoalChanged);
    DailyGoal.load();
    _loadSavedSteps();
    _startStepCounter();
    // Keeps the greeting correct while the app stays open.
    _greetingTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _onGoalChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    DailyGoal.value.removeListener(_onGoalChanged);
    _stepSubscription?.cancel();
    _greetingTimer?.cancel();
    super.dispose();
  }

  String get _todayKey {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  // Show the saved total at once; the sensor only reports when you walk.
  Future<void> _loadSavedSteps() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    final sameDay = prefs.getString('steps_saved_date') == _todayKey;

    setState(() {
      _todaySteps = sameDay ? prefs.getInt('steps_total') ?? 0 : 0;
      _loadingSteps = false;
      _userName = prefs.getString('user_name') ?? '';
    });
  }

  Future<void> _startStepCounter() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final permission = await Permission.activityRecognition.request();

        if (!permission.isGranted) {
          if (mounted) {
            setState(() {
              _stepsAvailable = false;
              _loadingSteps = false;
            });
          }
          return;
        }
      }

      _stepSubscription = Pedometer.stepCountStream.listen(
        _handleStepCount,
        onError: (error) {
          if (mounted) {
            setState(() {
              _stepsAvailable = false;
              _loadingSteps = false;
            });
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _stepsAvailable = false;
          _loadingSteps = false;
        });
      }
    }
  }

  Future<void> _handleStepCount(StepCount event) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final sameDay = prefs.getString('steps_saved_date') == _todayKey;
      var total = sameDay ? prefs.getInt('steps_total') ?? 0 : 0;

      if (sameDay) {
        final last = prefs.getInt('steps_last');

        if (last == null) {
          // First run after the update: carry over the old count.
          final baseline = prefs.getInt('steps_baseline') ?? event.steps;
          total = event.steps >= baseline ? event.steps - baseline : 0;
        } else if (event.steps >= last) {
          total += event.steps - last;
        } else {
          // The phone restarted, so the sensor began again from zero.
          total += event.steps;
        }
      }

      // No await before these writes, so two events cannot count twice.
      final writes = [
        prefs.setString('steps_saved_date', _todayKey),
        prefs.setInt('steps_total', total),
        prefs.setInt('steps_last', event.steps),
      ];
      await Future.wait(writes);

      // A notification problem must not stop step counting.
      NotificationService.checkGoal(total, dailyGoal).catchError((_) {});

      if (mounted) {
        setState(() {
          _todaySteps = total;
          _stepsAvailable = true;
          _loadingSteps = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _stepsAvailable = false;
          _loadingSteps = false;
        });
      }
    }
  }

  void openMode(BuildContext context, String mode) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ModeScreen(mode: mode)),
    );
  }

  Future<void> _chooseActivity() async {
    const options = [
      ('Walking', 'Walk', Icons.directions_walk_rounded),
      ('Running', 'Run', Icons.directions_run_rounded),
      ('Vehicle', 'Vehicle', Icons.directions_car_rounded),
    ];

    final mode = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Choose activity',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final (value, label, icon) in options)
              ListTile(
                leading: Icon(icon, color: AppColors.primary),
                title: Text(label),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.pop(sheet, value),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (mode != null && mounted) openMode(context, mode);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = Theme.of(context).colorScheme.onSurface;

    final progress = (_todaySteps / dailyGoal).clamp(0.0, 1.0);
    final percentage = (progress * 100).round();

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.radar_rounded, color: AppColors.primary, size: 27),
            SizedBox(width: 10),
            Text('Smart Distance'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Go Premium',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PaywallScreen()),
            ),
            icon: const CrownMark(size: 23),
          ),
          IconButton(
            tooltip: 'Statistics',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StatisticsScreen()),
            ),
            icon: const Icon(Icons.insights_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _userName.isEmpty
                    ? '$_greeting 👋'
                    : '$_greeting, $_userName 👋',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
              const SizedBox(height: 5),

              const Text(
                'Ready to make every journey count?',
                style: TextStyle(color: AppColors.muted, fontSize: 14),
              ),

              const SizedBox(height: 20),

              // Daily Qadam Counter
              // Tap the card to change the goal.
              GestureDetector(
                onTap: () => DailyGoal.edit(context),
                child: _StepsCard(
                  steps: _todaySteps,
                  goal: dailyGoal,
                  progress: progress,
                  percentage: percentage,
                  loading: _loadingSteps,
                  available: _stepsAvailable,
                ),
              ),

              const SizedBox(height: 22),

              _MainImageCard(
                imagePath: 'assets/feature_image/main_card.png',
                onTap: _chooseActivity,
              ),

              const SizedBox(height: 22),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RouteScreen()),
                  ),
                  icon: const Icon(Icons.alt_route_rounded),
                  label: const Text('PLAN A ROUTE  •  FIND DISTANCE'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 56),
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                  ),
                ),
              ),

              const SizedBox(height: 26),

              Text(
                'Choose activity',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),

              const SizedBox(height: 10),

              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.45,
                children: [
                  _ActivityImageCard(
                    title: 'Walking',
                    imagePath: 'assets/feature_image/walking_card.png',
                    onTap: () => openMode(context, 'Walking'),
                  ),
                  _ActivityImageCard(
                    title: 'Running',
                    imagePath: 'assets/feature_image/running_card.png',
                    onTap: () => openMode(context, 'Running'),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              const NativeAdWidget(),

              const SizedBox(height: 14),

              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.45,
                children: [
                  _ActivityImageCard(
                    title: 'Vehicle',
                    imagePath: 'assets/feature_image/vehcile_card.png',
                    onTap: () => openMode(context, 'Vehicle'),
                  ),
                  _ActivityImageCard(
                    title: 'Statistics',
                    imagePath: 'assets/feature_image/statistics_card.png',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const StatisticsScreen(),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lightbulb_outline,
                      color: AppColors.orange,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Route planning uses OpenStreetMap data. Internet and location permission are required.',
                        style: TextStyle(
                          color: isDark ? AppColors.muted : Colors.black54,
                          height: 1.4,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Qadam Counter Card
class _StepsCard extends StatelessWidget {
  final int steps;
  final int goal;
  final double progress;
  final int percentage;
  final bool loading;
  final bool available;

  const _StepsCard({
    required this.steps,
    required this.goal,
    required this.progress,
    required this.percentage,
    required this.loading,
    required this.available,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary,
            AppColors.primary.withValues(alpha: 0.75),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.directions_walk_rounded,
                color: Colors.white,
                size: 25,
              ),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  "Today's Qadam",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Icon(Icons.flag_rounded, color: Colors.white70),
            ],
          ),

          const SizedBox(height: 17),

          if (loading)
            const Text(
              'Loading steps...',
              style: TextStyle(color: Colors.white, fontSize: 16),
            )
          else if (!available)
            const Text(
              'Step counter unavailable. Check activity permission.',
              style: TextStyle(color: Colors.white, fontSize: 13),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  steps.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(left: 8, bottom: 6),
                  child: Text(
                    'steps today',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              ],
            ),

          const SizedBox(height: 15),

          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: available && !loading ? progress : 0,
              minHeight: 9,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),

          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Goal: $goal steps',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                available && !loading ? '$percentage%' : '--',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MainImageCard extends StatelessWidget {
  final String imagePath;
  final VoidCallback onTap;

  const _MainImageCard({required this.imagePath, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: 1.55,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                imagePath,
                fit: BoxFit.fill,
                errorBuilder: (context, error, stackTrace) =>
                    _imageError(imagePath),
              ),
              const TodayDistanceOverlay(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityImageCard extends StatelessWidget {
  final String title;
  final String imagePath;
  final VoidCallback onTap;

  const _ActivityImageCard({
    required this.title,
    required this.imagePath,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(21),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.expand(
          child: Image.asset(
            imagePath,
            fit: BoxFit.fill,
            semanticLabel: '$title activity',
            errorBuilder: (context, error, stackTrace) =>
                _imageError(imagePath),
          ),
        ),
      ),
    );
  }
}

Widget _imageError(String path) {
  return Container(
    color: const Color(0xFF172338),
    alignment: Alignment.center,
    padding: const EdgeInsets.all(12),
    child: Text(
      'Image not found:\n$path',
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.white70, fontSize: 11),
    ),
  );
}
