import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mesa/measurements.dart';
import 'package:mesa/photo_data.dart';
import 'package:mesa/recipe_presentation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Practical culinary equivalents preserve metric values and ambiguous measures', () {
    expect(practicalMetric('1 lb butter'), '450 g butter (aprox.)');
    expect(practicalMetric('Bake at 350 F for 20 minutes'), 'Bake at 180 °C for 20 minutes (aprox.)');
    expect(practicalMetric('400 °F'), '200 °C (aprox.)');
    expect(practicalMetric('1 cup flour', language: 'en'), '120 g flour (aprox.)');
    expect(practicalMetric('1/2 cup milk', language: 'en'), '120 ml milk (aprox.)');
    expect(practicalMetric('1 cucharadita de sal'), '5 ml de sal (aprox.)');
    expect(practicalMetric('1–2 tbsp oil'), '15–30 ml oil (aprox.)');
    expect(practicalMetric('9 x 13 inches'), '23 × 33 cm (aprox.)');
    expect(practicalMetric('1 cup almond flour', language: 'en'), '95 g almond flour (aprox.)');
    expect(practicalMetric('1 cup rice', language: 'en'), '185 g rice (aprox.)');
    expect(practicalMetric('1 cup oats', language: 'en'), '90 g oats (aprox.)');
    expect(practicalMetric('1 cup cocoa powder', language: 'en'), '85 g cocoa powder (aprox.)');
    expect(practicalMetric('1 cup breadcrumbs', language: 'en'), '100 g breadcrumbs (aprox.)');
    expect(practicalMetric('4 oz milk', language: 'en'), '120 ml milk (aprox.)');
    expect(practicalMetric('4 oz butter', language: 'en'), '115 g butter (aprox.)');
    expect(practicalMetric('1 pinch de sal'), '1 pinch de sal');
    expect(practicalMetric('250 g harina'), '250 g harina');
    expect(practicalMetric('Una pizca de sal'), 'Una pizca de sal');
    expect(practicalMetric('1 cucharada colmada de harina'), '1 cucharada colmada de harina');
    expect(practicalMetric('Bake at 350 F', language: 'en'), 'Bake at 180 °C (aprox.)');
    expect(culinaryNumber(''), isNull);
  });
  test('metricLines converts imported US lists and leaves metric lines untouched', () {
    expect(metricLines(['1 cup rice', '250 g harina'], language: 'en'),
        ['185 g rice (aprox.)', '250 g harina']);
    expect(metricLines(['2 tazas de harina'], language: 'es'),
        ['240 g de harina (aprox.)']);
  });
  test('presentedIngredients scales then converts and never mutates stored data', () {
    final data = <String, dynamic>{'ingredients': ['1 lb beef'], 'language': 'en'};
    expect(presentedIngredients(data, 2), ['910 g beef (aprox.)']);
    expect(presentedIngredients(data, 2, originalMeasures: true), ['2 lb beef']);
    expect(data['ingredients'], ['1 lb beef']);
  });
  test('Local photos live inside the recipe and drop legacy external references', () {
    final image = base64Encode(List<int>.filled(2400, 7));
    final data = <String, dynamic>{
      'title': 'Tarta de la abuela',
      'ingredients': ['1 cup flour'],
      'photos': [
        {'image': image, 'caption': 'Recién hecha'},
        {'url': 'https://example.org/old-photo.jpg'},
      ],
      'cover': 1,
      'image_url': 'https://example.org/old-cover.jpg',
      'origin': {'provider': 'wiki-es'},
      'original': {'title': 'Grandma cake'},
    };
    final photos = recipePhotos(data);
    expect(photos.length, 1);
    expect(photos.first['image'], image);
    expect(photos.first['caption'], 'Recién hecha');
    final clean = cleanRecipeData(data);
    expect(clean.containsKey('image_url'), false);
    expect(clean.containsKey('origin'), false);
    expect(clean.containsKey('original'), false);
    expect((clean['photos'] as List).length, 1);
    expect(clean['cover'], 0);
    expect(coverImage(clean), image);
    expect(coverImage(<String, dynamic>{}), '');
    expect(photoBytes('no-es-base64'), isNull);
    expect(validPhoto(image), true);
    expect(validPhoto(''), false);
  });
}
