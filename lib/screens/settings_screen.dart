import '../widgets/reminder_settings.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart';
import '../widgets/daily_goal.dart';
import '../widgets/unit_settings.dart';
import 'paywall_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  // Replace these with your actual website links.
  static const String privacyPolicyUrl =
      'https://afnanshah1050-png.github.io/afnanshah1050-png/privacy_policy.html';

  static const String termsUrl =
      'https://afnanshah1050-png.github.io/afnanshah1050-png/terms.html';
  Future<void> _openLink(BuildContext context, String url) async {
    final uri = Uri.parse(url);

    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this link.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this link.')),
        );
      }
    }
  }

  void _openPaywall(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PaywallScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ValueListenableBuilder<ThemeMode>(
        valueListenable: ThemeController.mode,
        builder: (context, selected, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // PREMIUM / PAYWALL CARD
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _openPaywall(context),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF29205E), Color(0xFF6B42B8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.workspace_premium_rounded,
                      color: Color(0xFFFFD76A),
                      size: 42,
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Upgrade to Premium',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Unlock all premium features',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // DAILY STEP GOAL
            ValueListenableBuilder<int>(
              valueListenable: DailyGoal.value,
              builder: (context, goal, _) => Card(
                child: ListTile(
                  leading: const Icon(Icons.flag_rounded),
                  title: const Text('Daily step goal'),
                  subtitle: Text('$goal steps'),
                  trailing: const Icon(Icons.edit_rounded),
                  onTap: () => DailyGoal.edit(context),
                ),
              ),
            ),

            const UnitSettings(),
            const ReminderSettings(),

            const SizedBox(height: 28),

            const Text(
              'Appearance',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Choose how Smart Distance Tracker looks. '
              'System mode follows your phone settings.',
              style: TextStyle(color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 18),

            _ThemeTile(
              title: 'System mode',
              subtitle: 'Follow device appearance',
              icon: Icons.settings_suggest_rounded,
              value: ThemeMode.system,
              selected: selected,
            ),
            _ThemeTile(
              title: 'Light mode',
              subtitle: 'Bright and clean',
              icon: Icons.light_mode_rounded,
              value: ThemeMode.light,
              selected: selected,
            ),
            _ThemeTile(
              title: 'Dark mode',
              subtitle: 'Easy on the eyes',
              icon: Icons.dark_mode_rounded,
              value: ThemeMode.dark,
              selected: selected,
            ),

            const SizedBox(height: 25),

            // LARGE NATIVE AD PLACEHOLDER
            Container(
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.muted.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.ads_click_rounded,
                    size: 35,
                    color: AppColors.muted,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Advertisement',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Native Ad will appear here',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'About',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),

            Card(
              child: ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy Policy'),
                subtitle: const Text('How your data is used'),
                trailing: const Icon(Icons.open_in_new_rounded),
                onTap: () => _openLink(context, privacyPolicyUrl),
              ),
            ),

            Card(
              child: ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Terms & Conditions'),
                subtitle: const Text('Read our terms of use'),
                trailing: const Icon(Icons.open_in_new_rounded),
                onTap: () => _openLink(context, termsUrl),
              ),
            ),

            const SizedBox(height: 15),

            // APP VERSION AT THE VERY END
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('App version'),
                subtitle: const Text('1.0.0'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final ThemeMode value;
  final ThemeMode selected;

  const _ThemeTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.value,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final active = value == selected;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: Icon(icon, color: AppColors.primary, size: 27),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: Icon(
          active ? Icons.radio_button_checked : Icons.radio_button_off,
          color: active ? AppColors.primary : AppColors.muted,
        ),
        onTap: () => ThemeController.set(value),
      ),
    );
  }
}
