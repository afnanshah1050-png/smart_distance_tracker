import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import '../services/tracking_service.dart';
import '../widgets/daily_goal.dart';
import '../widgets/units.dart';
import 'main_navigation_screen.dart';

/// Shown once, on the first launch.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  final _name = TextEditingController();
  final _weight = TextEditingController(text: '70');
  final _goal = TextEditingController(text: '5000');
  bool _miles = false;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _loadCurrent();
  }

  // Users who update the app keep the values they already chose.
  Future<void> _loadCurrent() async {
    await Units.load();
    await DailyGoal.load();
    if (!mounted) return;
    setState(() {
      _miles = Units.miles.value;
      _weight.text = '${Units.weightKg}';
      _goal.text = '${DailyGoal.value.value}';
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    _name.dispose();
    _weight.dispose();
    _goal.dispose();
    super.dispose();
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _next() async {
    if (_page == 1) {
      final weight = int.tryParse(_weight.text.trim());
      final goal = int.tryParse(_goal.text.trim());
      if (weight == null || weight < 20 || weight > 300) {
        return _message('Enter a weight between 20 and 300 kg.');
      }
      if (goal == null || goal < 500 || goal > 100000) {
        return _message('Enter a goal between 500 and 100000 steps.');
      }
    }

    FocusScope.of(context).unfocus();

    if (_page < 2) {
      await _pages.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      return;
    }

    await _finish();
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', _name.text.trim());
    await prefs.setInt('daily_goal', int.parse(_goal.text.trim()));
    DailyGoal.value.value = int.parse(_goal.text.trim());
    await Units.setWeight(int.parse(_weight.text.trim()));
    await Units.setMiles(_miles);
    await prefs.setBool('onboarding_done', true);

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
    );
  }

  Future<void> _askLocation() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (!mounted) return;
    if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
    } else if (permission != LocationPermission.denied) {
      _message('Location allowed.');
    }
  }

  Future<void> _askActivity() async {
    final status = await Permission.activityRecognition.request();
    if (!mounted) return;
    if (status.isPermanentlyDenied) {
      await openAppSettings();
    } else if (status.isGranted) {
      _message('Step counting allowed.');
    }
  }

  Widget _screen(IconData icon, String title, String text, List<Widget> extra) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 24),
          Icon(icon, size: 72, color: AppColors.primary),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, height: 1.4),
          ),
          const SizedBox(height: 28),
          ...extra,
        ],
      ),
    );
  }

  Widget _permission(
    IconData icon,
    String title,
    String why,
    VoidCallback onTap,
  ) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(title),
        subtitle: Text(why),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pages,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (page) => setState(() => _page = page),
                children: [
                  _screen(
                    Icons.radar_rounded,
                    'Welcome to Smart Distance',
                    'Track your walks, runs and journeys.',
                    [
                      TextField(
                        controller: _name,
                        maxLength: 20,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Your name (optional)',
                        ),
                      ),
                    ],
                  ),
                  _screen(
                    Icons.tune_rounded,
                    'About you',
                    'Used for your goal and calorie estimates. '
                        'Saved on this phone.',
                    [
                      TextField(
                        controller: _weight,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Weight (kg)',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _goal,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Daily step goal',
                        ),
                      ),
                      const SizedBox(height: 14),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(
                            value: false,
                            label: Text('Kilometers'),
                          ),
                          ButtonSegment(value: true, label: Text('Miles')),
                        ],
                        selected: {_miles},
                        onSelectionChanged: (value) =>
                            setState(() => _miles = value.first),
                      ),
                    ],
                  ),
                  _screen(
                    Icons.verified_user_rounded,
                    'Permissions',
                    'Tap each one. You can also do this later.',
                    [
                      _permission(
                        Icons.location_on_rounded,
                        'Location',
                        'Measures distance and draws your route.',
                        _askLocation,
                      ),
                      _permission(
                        Icons.directions_walk_rounded,
                        'Physical activity',
                        'Counts your steps.',
                        _askActivity,
                      ),
                      _permission(
                        Icons.notifications_rounded,
                        'Notifications',
                        'Shows that tracking is running.',
                        TrackingService.requestPermissions,
                      ),
                      _permission(
                        Icons.battery_saver_rounded,
                        'Battery optimization',
                        'Find this app and choose not to optimize it.',
                        FlutterForegroundTask
                            .openIgnoreBatteryOptimizationSettings,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _next,
                  child: Text(_page == 2 ? 'Get started' : 'Next'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
