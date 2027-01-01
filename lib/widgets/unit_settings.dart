import 'package:flutter/material.dart';

import 'units.dart';

class UnitSettings extends StatefulWidget {
  const UnitSettings({super.key});

  @override
  State<UnitSettings> createState() => _UnitSettingsState();
}

class _UnitSettingsState extends State<UnitSettings> {
  Future<void> _editWeight() async {
    var input = '${Units.weightKg}';
    final weight = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Your weight (kg)'),
        content: TextFormField(
          initialValue: input,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(helperText: 'Between 20 and 300'),
          onChanged: (text) => input = text,
        ),
        actions: [
          TextButton(
            onPressed: () {
              final number = int.tryParse(input.trim());
              if (number != null && number >= 20 && number <= 300) {
                Navigator.pop(dialogContext, number);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (weight == null) return;
    await Units.setWeight(weight);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: Units.miles,
            builder: (context, miles, _) => SwitchListTile(
              title: const Text('Use miles'),
              value: miles,
              onChanged: Units.setMiles,
            ),
          ),
          ListTile(
            title: const Text('Body weight'),
            subtitle: Text('${Units.weightKg} kg (used for calories)'),
            trailing: const Icon(Icons.edit_rounded),
            onTap: _editWeight,
          ),
        ],
      ),
    );
  }
}
