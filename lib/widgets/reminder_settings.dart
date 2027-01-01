import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notification_service.dart';

class ReminderSettings extends StatefulWidget {
  const ReminderSettings({super.key});

  @override
  State<ReminderSettings> createState() => _ReminderSettingsState();
}

class _ReminderSettingsState extends State<ReminderSettings> {
  bool _on = false;
  TimeOfDay _time = const TimeOfDay(hour: 18, minute: 0);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _on = prefs.getBool('reminder_on') ?? false;
      _time = TimeOfDay(
        hour: prefs.getInt('reminder_hour') ?? 18,
        minute: prefs.getInt('reminder_minute') ?? 0,
      );
    });
  }

  Future<void> _save(bool on, TimeOfDay time) async {
    try {
      if (on) {
        if (!await NotificationService.requestPermission()) return;
        await NotificationService.scheduleReminder(time.hour, time.minute);
      } else {
        await NotificationService.cancelReminder();
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('reminder_on', on);
      await prefs.setInt('reminder_hour', time.hour);
      await prefs.setInt('reminder_minute', time.minute);
      if (mounted) {
        setState(() {
          _on = on;
          _time = time;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Reminder failed: $e')));
      }
    }
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: _time);
    if (time != null) await _save(true, time);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.notifications_active_rounded),
        title: const Text('Daily reminder'),
        subtitle: Text('${_time.format(context)}  •  Tap to change'),
        trailing: Switch(value: _on, onChanged: (on) => _save(on, _time)),
        onTap: _pickTime,
      ),
    );
  }
}
