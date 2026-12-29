import 'package:flutter/material.dart';

import '../utils/effort.dart';

/// "How long?" and "Energy" choices. Nothing selected means unknown.
class EffortPicker extends StatelessWidget {
  final Object? timeVal;
  final String? energy;
  final ValueChanged<String> onTime;
  final ValueChanged<String?> onEnergy;
  final TextStyle labelStyle;
  final WrapAlignment alignment;

  const EffortPicker({
    super.key,
    required this.timeVal,
    required this.energy,
    required this.onTime,
    required this.onEnergy,
    required this.labelStyle,
    this.alignment = WrapAlignment.center,
  });

  Widget _group(String label, List<(String, String, bool, VoidCallback)> chips) => Column(
        crossAxisAlignment:
            alignment == WrapAlignment.center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(label, style: labelStyle),
          const SizedBox(height: 8),
          Wrap(alignment: alignment, spacing: 8, runSpacing: 8, children: [
            for (final (key, text, selected, pick) in chips)
              ChoiceChip(
                  key: Key(key),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  label: Text(text),
                  selected: selected,
                  onSelected: (_) => pick()),
          ]),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final minutes = Effort.minutes(timeVal);
    return Column(
      crossAxisAlignment:
          alignment == WrapAlignment.center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        _group('How long?', [
          for (final t in Effort.times)
            (
              'time_$t',
              Effort.timeLabel(t),
              minutes == Effort.minutes(t),
              () => onTime(minutes == Effort.minutes(t) ? Effort.unknown : t)
            ),
        ]),
        const SizedBox(height: 14),
        _group('Energy it needs', [
          for (final e in Effort.energies.entries)
            ('energy_${e.key}', e.value, energy == e.key, () => onEnergy(energy == e.key ? null : e.key)),
        ]),
      ],
    );
  }
}
