import 'package:flutter/material.dart';

import 'measurements.dart';
import 'models.dart';

List<String> presentedIngredients(
  Map<String, dynamic> data,
  double ratio, {
  bool originalMeasures = false,
}) => List<String>.from(data['ingredients'] ?? []).map((line) {
  final scaled = scaleIngredient(line, ratio);
  return originalMeasures
      ? scaled
      : practicalMetric(
          scaled,
          language: '${data['language'] ?? 'es'}',
          source: '${data['source'] ?? ''}',
        );
}).toList();

/// Secondary reading controls: measures, notes and source stay available
/// without interrupting ingredients and steps.
class RecipeOptions extends StatelessWidget {
  const RecipeOptions({
    super.key,
    required this.data,
    required this.originalMeasures,
    required this.onMeasuresChanged,
  });
  final Map<String, dynamic> data;
  final bool originalMeasures;
  final ValueChanged<bool> onMeasuresChanged;
  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: const Text('Medidas, notas y fuente'),
    children: [
      SwitchListTile(
        title: const Text('Medidas originales'),
        subtitle: const Text(
          'Por defecto: equivalencias prácticas en g, ml y °C',
        ),
        value: originalMeasures,
        onChanged: onMeasuresChanged,
      ),
      if ('${data['notes'] ?? ''}'.trim().isNotEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: SelectableText('${data['notes']}'),
        ),
      if ('${data['source'] ?? ''}'.isNotEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: SelectableText('${data['source']}'),
        ),
    ],
  );
}
