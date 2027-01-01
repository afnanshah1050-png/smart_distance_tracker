import 'package:flutter/material.dart';
import '../main.dart';
import '../services/tracking_service.dart';
import 'tracking_screen.dart';

class ModeScreen extends StatelessWidget {
  final String mode;
  const ModeScreen({super.key, required this.mode});

  static const List<_VehicleOption> vehicles = [
    _VehicleOption('Motorcycle', Icons.two_wheeler_rounded),
    _VehicleOption('Car', Icons.directions_car_rounded),
    _VehicleOption('Bus', Icons.directions_bus_rounded),
    _VehicleOption('Bicycle', Icons.directions_bike_rounded),
    _VehicleOption('Truck', Icons.local_shipping_rounded),
    _VehicleOption('Other', Icons.commute_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final isVehicle = mode == 'Vehicle';
    return Scaffold(
      appBar: AppBar(
        title: Text(isVehicle ? 'Choose vehicle' : '$mode tracking'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isVehicle
                    ? 'What are you travelling by?'
                    : 'Your journey starts here',
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isVehicle
                    ? 'Select the vehicle you will use.'
                    : 'Start your $mode session and keep track of your time.',
                style: const TextStyle(color: AppColors.muted, height: 1.4),
              ),
              const SizedBox(height: 24),
              if (isVehicle)
                Expanded(
                  child: GridView.builder(
                    itemCount: vehicles.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 1.35,
                        ),
                    itemBuilder: (context, index) {
                      final item = vehicles[index];
                      return _ChoiceCard(
                        title: item.name,
                        icon: item.icon,
                        onTap: () => _openTracking(context, item.name),
                      );
                    },
                  ),
                )
              else ...[
                Expanded(
                  child: Center(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            mode == 'Running'
                                ? Icons.directions_run_rounded
                                : Icons.directions_walk_rounded,
                            size: 76,
                            color: mode == 'Running'
                                ? AppColors.orange
                                : AppColors.green,
                          ),
                          const SizedBox(height: 18),
                          Text(
                            mode,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Find a comfortable pace and get ready to begin.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.muted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _openTracking(context, null),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text('START $mode'.toUpperCase()),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openTracking(BuildContext context, String? vehicle) {
    var sessionMode = mode;
    var sessionVehicle = vehicle;

    // Only one session can run at a time: open the active one instead.
    final data = TrackingService.trackingData.value;
    if (data['isActive'] == true) {
      sessionMode = data['mode'] as String;
      sessionVehicle = data['vehicle'] as String?;

      if (sessionMode != mode || sessionVehicle != vehicle) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'A ${sessionVehicle ?? sessionMode} session is already active. Stop it first.',
            ),
          ),
        );
      }
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TrackingScreen(mode: sessionMode, vehicle: sessionVehicle),
      ),
    );
  }
}

class _VehicleOption {
  final String name;
  final IconData icon;
  const _VehicleOption(this.name, this.icon);
}

class _ChoiceCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;
  const _ChoiceCard({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(21),
      child: InkWell(
        borderRadius: BorderRadius.circular(21),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.primary, size: 36),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
