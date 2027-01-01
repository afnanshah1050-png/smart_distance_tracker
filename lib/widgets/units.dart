import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// KM/Miles choice and body weight, with the calculations that use them.
class Units {
  static final ValueNotifier<bool> miles = ValueNotifier(false);
  static int weightKg = 70;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    miles.value = prefs.getBool('use_miles') ?? false;
    weightKg = prefs.getInt('weight_kg') ?? 70;
  }

  static Future<void> setMiles(bool value) async {
    miles.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('use_miles', value);
  }

  static Future<void> setWeight(int value) async {
    weightKg = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('weight_kg', value);
  }

  static double convert(num km) => miles.value ? km * 0.621371 : km.toDouble();

  static String get label => miles.value ? 'mi' : 'km';

  static String distance(num km, [int digits = 2]) =>
      '${convert(km).toStringAsFixed(digits)} $label';

  static String speed(num kmh) =>
      '${convert(kmh).toStringAsFixed(1)} ${miles.value ? 'mph' : 'km/h'}';

  /// A rough estimate. Returns null for motor vehicles.
  static int? calories(String mode, num km) {
    final factor = switch (mode) {
      'Walking' => 0.75,
      'Running' => 1.0,
      'Bicycle' || 'Cycle' || 'Cycling' => 0.3,
      _ => null,
    };
    return factor == null ? null : (km * weightKg * factor).round();
  }
}
