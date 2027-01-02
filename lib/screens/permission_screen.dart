import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import 'main_navigation_screen.dart';

/// Shown once, to explain each permission before Android asks for it.
class PermissionScreen extends StatefulWidget {
  const PermissionScreen({super.key});

  static Future<bool> wasShown() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('permissions_shown') ?? false;
  }

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> {
  bool _busy = false;

  Future<void> _continue({required bool ask}) async {
    setState(() => _busy = true);

    if (ask) {
      await Permission.locationWhenInUse.request();
      await Permission.activityRecognition.request();
      await Permission.notification.request();
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('permissions_shown', true);
    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
    );
  }

  Widget _item(IconData icon, String title, String text) => ListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 6),
    leading: Icon(icon, color: AppColors.primary, size: 32),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
    subtitle: Text(text),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  children: [
                    const SizedBox(height: 30),
                    const Text(
                      'Before you start',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('Smart Distance needs these permissions:'),
                    const SizedBox(height: 20),
                    _item(
                      Icons.location_on_rounded,
                      'Location',
                      'Used to measure distance, speed and your route. During '
                          'an active session, it is also collected when the app '
                          'is closed or the screen is off.',
                    ),
                    _item(
                      Icons.directions_walk_rounded,
                      'Physical activity',
                      'Used to count your steps.',
                    ),
                    _item(
                      Icons.notifications_rounded,
                      'Notifications',
                      'Used to show your active session.',
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : () => _continue(ask: true),
                  child: const Text('Continue'),
                ),
              ),
              TextButton(
                onPressed: _busy ? null : () => _continue(ask: false),
                child: const Text('Not now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
