import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The daily step goal, shared by Home and Settings.
class DailyGoal {
  static final ValueNotifier<int> value = ValueNotifier(5000);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    value.value = prefs.getInt('daily_goal') ?? 5000;
  }

  static Future<void> edit(BuildContext context) async {
    var input = '${value.value}';

    final goal = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Daily step goal'),
        content: TextFormField(
          initialValue: input,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            helperText: 'Between 500 and 100000 steps',
          ),
          onChanged: (text) => input = text,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final number = int.tryParse(input.trim());
              if (number != null && number >= 500 && number <= 100000) {
                Navigator.pop(dialogContext, number);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (goal == null) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('daily_goal', goal);
    value.value = goal;
  }
}
