import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import 'mode_screen.dart';
import 'statistics_screen.dart';
import 'route_screen.dart';
import 'paywall_screen.dart';
import '../widgets/crown_mark.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const int dailyGoal = 5000;

  StreamSubscription<StepCount>? _stepSubscription;

  int _todaySteps = 0;
  bool _stepsAvailable = true;
  bool _loadingSteps = true;

  @override
  void initState() {
    super.initState();
    _startStepCounter();
  }

  @override
  void dispose() {
    _stepSubscription?.cancel();
    super.dispose();
  }

  String get _todayKey {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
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

      final savedDate = prefs.getString('steps_saved_date');
      int baseline = prefs.getInt('steps_baseline') ?? event.steps;

      if (savedDate != _todayKey) {
        baseline = event.steps;

        await prefs.setString('steps_saved_date', _todayKey);
        await prefs.setInt('steps_baseline', baseline);
      }

      if (event.steps < baseline) {
        baseline = event.steps;
        await prefs.setInt('steps_baseline', baseline);
      }

      final steps = event.steps - baseline;

      if (mounted) {
        setState(() {
          _todaySteps = steps < 0 ? 0 : steps;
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
                'Good day 👋',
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
              _StepsCard(
                steps: _todaySteps,
                goal: dailyGoal,
                progress: progress,
                percentage: percentage,
                loading: _loadingSteps,
                available: _stepsAvailable,
              ),

              const SizedBox(height: 22),

              _MainImageCard(
                imagePath: 'assets/feature_image/main_card.png',
                onTap: () => openMode(context, 'Walking'),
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

              const _NativeAdPlaceholder(),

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

// Native Ad placeholder
class _NativeAdPlaceholder extends StatelessWidget {
  const _NativeAdPlaceholder();

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? AppColors.muted
        : Colors.black54;

    return Container(
      width: double.infinity,
      height: 105,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.muted.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 65,
            height: 65,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.ads_click_rounded,
              color: AppColors.primary,
              size: 30,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Advertisement',
                  style: TextStyle(fontSize: 10, color: muted),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Native Ad',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  'Sponsored content will appear here',
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ],
            ),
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
          child: Image.asset(
            imagePath,
            width: double.infinity,
            fit: BoxFit.fill,
            errorBuilder: (context, error, stackTrace) =>
                _imageError(imagePath),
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
