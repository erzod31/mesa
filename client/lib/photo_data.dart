/// Photos belong to the recipe itself: base64 JPEG data stored with the record.
/// That keeps the personal recipe book self-contained: it syncs, exports and
/// restores together with its text, without depending on any external link.
library;

import 'dart:convert';
import 'dart:typed_data';

/// Base64 characters accepted by the bundled server for one photo.
const maxPhotoChars = 800000;

/// Decoded bytes accepted by the bundled server for one photo.
const maxPhotoBytes = 600000;

const maxRecipePhotos = 8;

Uint8List? photoBytes(String image) {
  if (image.isEmpty || image.length > maxPhotoChars || _urlSafe.hasMatch(image)) {
    return null;
  }
  try {
    final raw = base64Decode(image);
    return raw.isEmpty || raw.length > maxPhotoBytes ? null : raw;
  } catch (_) {
    return null;
  }
}

final _urlSafe = RegExp(r'[-_]');

bool validPhoto(String image) => photoBytes(image) != null;

List<Map<String, dynamic>> recipePhotos(Map<String, dynamic> data) {
  final raw = data['photos'];
  if (raw is! List) return const [];
  final result = <Map<String, dynamic>>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final image = item['image'];
    if (image is! String || photoBytes(image) == null) continue;
    final caption = item['caption'];
    result.add({
      'image': image,
      if (caption is String && caption.trim().isNotEmpty)
        'caption': caption.trim(),
    });
    if (result.length >= maxRecipePhotos) break;
  }
  return result;
}

int coverIndex(Map<String, dynamic> data) {
  final photos = recipePhotos(data);
  if (photos.isEmpty) return -1;
  final cover = data['cover'];
  return cover is int && cover >= 0 && cover < photos.length ? cover : 0;
}

/// Base64 data of the cover photo, or an empty string when there is none.
String coverImage(Map<String, dynamic> data) {
  final index = coverIndex(data);
  return index < 0 ? '' : recipePhotos(data)[index]['image'] as String;
}

/// Keeps only what this personal book owns: local photos and their cover.
Map<String, dynamic> cleanRecipeData(Map<String, dynamic> data) {
  final result = Map<String, dynamic>.from(data)
    ..remove('image')
    ..remove('image_url')
    ..remove('origin')
    ..remove('original')
    ..remove('translation');
  final photos = recipePhotos(data);
  if (photos.isEmpty) {
    result.remove('photos');
    result.remove('cover');
  } else {
    result['photos'] = photos;
    final cover = data['cover'];
    result['cover'] = cover is int && cover >= 0 && cover < photos.length
        ? cover
        : 0;
  }
  return result;
}

bool _looksLikeRecipe(Map data) =>
    data.containsKey('ingredients') ||
    data.containsKey('image') ||
    data.containsKey('image_url') ||
    data.containsKey('photos') ||
    data.containsKey('cover') ||
    data.containsKey('origin') ||
    data.containsKey('original') ||
    data.containsKey('translation');

/// Applies [cleanRecipeData] anywhere a recipe (or draft/conflict) is stored.
dynamic cleanPhotoTree(dynamic value) {
  if (value is List) return value.map(cleanPhotoTree).toList();
  if (value is! Map) return value;
  final data = <String, dynamic>{
    for (final entry in value.entries) '${entry.key}': cleanPhotoTree(entry.value),
  };
  if (_looksLikeRecipe(value)) return cleanRecipeData(data);
  return data;
}
