import 'dart:convert';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/database_helper.dart';

/// Keeps a copy of the running journey on this phone, so it is not lost if
/// the service is killed or the phone switches off before Stop is pressed.
class JourneyDraft {
  static const _key = 'journey_draft';

  static Future<void> write(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(data));
  }

  static Future<Map<String, dynamic>?> read() async {
    final prefs = await SharedPreferences.getInstance();
    // The service writes from another isolate, so refresh the cache.
    await prefs.reload();
    final text = prefs.getString(_key);
    if (text == null) return null;
    return jsonDecode(text) as Map<String, dynamic>;
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// Moves an unfinished journey into History. Returns true if one was added.
  static Future<bool> recover() async {
    if (await FlutterForegroundTask.isRunningService) return false;

    final draft = await read();
    if (draft == null) return false;

    final startTime = draft['startTime'] as String?;
    final seconds = (draft['duration'] as num?)?.toInt() ?? 0;
    var added = false;

    if (startTime != null && seconds > 0) {
      final db = await DatabaseHelper.instance.database;
      final existing = await db.query(
        'journeys',
        where: 'startTime = ?',
        whereArgs: [startTime],
      );

      if (existing.isEmpty) {
        final km = ((draft['distance'] as num?)?.toDouble() ?? 0) / 1000;
        final mode = draft['mode'] as String;
        final onFoot = mode == 'Walking' || mode == 'Running';

        await DatabaseHelper.instance.saveJourney({
          'startLocation': '-',
          'destination': '-',
          'travelMode': draft['vehicle'] ?? mode,
          'outboundDistance': km,
          'returnDistance': 0.0,
          'totalDistance': km,
          'duration': seconds,
          'averageSpeed': km / (seconds / 3600),
          'maxSpeed': (draft['maxSpeed'] as num?)?.toDouble() ?? 0,
          'startTime': startTime,
          'endTime': draft['savedAt'] ?? startTime,
          'steps': onFoot ? (draft['steps'] ?? 0) : 0,
          'route': jsonEncode(draft['route'] ?? []),
        });
        added = true;
      }
    }

    await clear();
    return added;
  }
}
