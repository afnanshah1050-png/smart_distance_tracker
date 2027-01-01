import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/tracking_service.dart';
import '../services/journey_draft.dart';
import '../widgets/units.dart';
import 'home_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';
import '../widgets/live_tracking_banner.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int selectedIndex = 0;
  int historyRefreshKey = 0;

  void _onDestinationSelected(int index) {
    setState(() {
      selectedIndex = index;
      if (index == 1) {
        historyRefreshKey++;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    Units.miles.addListener(_onUnitsChanged);
    Units.load();
    _recoverJourney();
  }

  Future<void> _recoverJourney() async {
    final added = await JourneyDraft.recover();
    if (!added || !mounted) return;

    setState(() => historyRefreshKey++);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Unfinished journey saved to History.')),
    );
  }

  @override
  void dispose() {
    Units.miles.removeListener(_onUnitsChanged);
    super.dispose();
  }

  // History is rebuilt so it shows the new unit.
  void _onUnitsChanged() => setState(() => historyRefreshKey++);

  Future<void> _handleBack() async {
    // From History or Settings, back first returns to Home.
    if (selectedIndex != 0) {
      _onDestinationSelected(0);
      return;
    }

    final tracking = TrackingService.trackingData.value['isActive'] == true;

    final exit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Exit app?'),
        content: Text(
          tracking
              ? 'Your session is still active and will stay in the notification bar.'
              : 'Are you sure you want to exit?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Exit'),
          ),
        ],
      ),
    );

    if (exit == true) await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        body: IndexedStack(
          index: selectedIndex,
          children: [
            const HomeScreen(),
            HistoryScreen(key: ValueKey(historyRefreshKey)),
            const SettingsScreen(),
          ],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LiveTrackingBanner(
              // Reload History after returning from the tracking screen.
              onReturn: () => setState(() => historyRefreshKey++),
            ),
            NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: _onDestinationSelected,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.history_outlined),
                  selectedIcon: Icon(Icons.history_rounded),
                  label: 'History',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: 'Settings',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
