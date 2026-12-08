import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'input_files.dart';
import 'log.dart';
import 'measurements.dart';
import 'photos.dart';
import 'store.dart';
import 'organization_widgets.dart';
import 'ui.dart' show label, guard, message;

class RecipeEditor extends StatefulWidget {
  const RecipeEditor({
    super.key,
    required this.store,
    this.entry,
    this.initial,
  });
  final Cookbook store;
  final Entry? entry;
  final Map<String, dynamic>? initial;
  @override
  State<RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends State<RecipeEditor> {
  final fields = <String, TextEditingController>{};
  final form = GlobalKey<FormState>();
  int cover = 0;
  List<Map<String, dynamic>> photos = [];
  bool loadingPhotos = false;
  Map<String, dynamic> extra = {};
  Set<String> categories = {}, catalogs = {};
  int rating = 0;
  bool busy = false, saved = false;
  bool readingPhoto = false;
  Timer? debounce;
  String get draftKey => 'draft:${widget.entry?.id ?? 'new'}';
  @override
  void initState() {
    super.initState();
    var value = widget.initial ?? widget.entry?.data ?? <String, dynamic>{};
    final draft = widget.store.prefs[draftKey];
    if (widget.initial == null && draft != null && draft.isNotEmpty) {
      try {
        value = jsonDecode(draft);
      } catch (error) {
        logDiagnostic('Borrador dañado ignorado ($draftKey)', error);
      }
    }
    value = cleanRecipeData(Map<String, dynamic>.from(value));
    photos = recipePhotos(value);
    cover = coverIndex(value) < 0 ? 0 : coverIndex(value);
    extra = Map<String, dynamic>.from(value);
    categories = Set<String>.from(value['category_ids'] ?? []);
    catalogs = Set<String>.from(value['catalog_ids'] ?? []);
    rating = value['rating'] as int? ?? 0;
    for (final key in [
      'title',
      'ingredients',
      'steps',
      'servings',
      'minutes',
      'tags',
      'notes',
      'source',
    ]) {
      final raw = value[key];
      final text = raw is List
          ? raw.join(key == 'tags' ? ', ' : '\n')
          : key == 'servings' && raw is num && raw == raw.roundToDouble()
          ? '${raw.toInt()}'
          : '${raw ?? (key == 'servings'
                    ? 4
                    : key == 'minutes'
                    ? ''
                    : '')}';
      fields[key] = TextEditingController(text: text);
      fields[key]!.addListener(persistDraft);
    }
    fields['ingredients']!.addListener(() {
      if (mounted) setState(() {});
    });
  }

  String get recipeLanguage =>
      '${extra['original']?['language'] ?? extra['origin']?['language'] ?? extra['language'] ?? 'es'}';
  String get recipeSource => '${extra['source'] ?? ''}';

  Map<String, dynamic> data({bool metric = false}) {
    final ingredients = fields['ingredients']!.text
        .split('\n')
        .map((x) => x.trim())
        .where((x) => x.isNotEmpty)
        .toList();
    final steps = fields['steps']!.text
        .split('\n')
        .map((x) => x.trim())
        .where((x) => x.isNotEmpty)
        .toList();
    return {
      ...extra,
      'title': fields['title']!.text.trim(),
      'ingredients': metric
          ? metricLines(
              ingredients,
              language: recipeLanguage,
              source: recipeSource,
            )
          : ingredients,
      'steps': metric
          ? metricLines(steps, language: recipeLanguage, source: recipeSource)
          : steps,
      'servings': draftServings(),
      'minutes': int.tryParse(fields['minutes']!.text) ?? 0,
      'tags': fields['tags']!.text
          .split(',')
          .map((x) => x.trim())
          .where((x) => x.isNotEmpty)
          .toList(),
      'notes': fields['notes']!.text.trim(),
      'source': fields['source']!.text.trim(),
      'photos': photos,
      if (photos.isNotEmpty) 'cover': cover.clamp(0, photos.length - 1),
      'category_ids': categories.toList(),
      'catalog_ids': catalogs.toList(),
      'rating': rating,
    };
  }
  double draftServings() {
    final value = double.tryParse(
      fields['servings']!.text.replaceAll(',', '.'),
    );
    return value != null && value.isFinite ? value : 4;
  }

  Future<void> writeDraft() async {
    if (saved) return;
    try {
      await widget.store.preference(draftKey, jsonEncode(data()));
    } catch (_) {
      if (mounted) {
        message(
          context,
          'No se pudo guardar el borrador. Revisa el espacio disponible e intenta Guardar.',
        );
      }
    }
  }

  void persistDraft() {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 450), () {
      if (!saved) {
        unawaited(writeDraft());
      }
    });
  }

  @override
  void dispose() {
    debounce?.cancel();
    if (!saved) {
      unawaited(writeDraft());
    }
    for (final field in fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Widget input(String key, String title, {int lines = 1, String? hint}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextFormField(
          controller: fields[key],
          minLines: lines,
          maxLines: lines == 1 ? 1 : lines + 6,
          keyboardType: ['servings', 'minutes'].contains(key)
              ? TextInputType.number
              : TextInputType.multiline,
          validator: (text) {
            if (key == 'title' && (text == null || text.trim().isEmpty)) {
              return 'Ponle un nombre a tu receta.';
            }
            if (key == 'title' && text!.length > 250) {
              return 'Usa un título más corto.';
            }
            if (key == 'servings') {
              final n = double.tryParse((text ?? '').replaceAll(',', '.'));
              if (n == null || !n.isFinite || n <= 0 || n > 10000) {
                return 'Introduce raciones entre 1 y 10.000.';
              }
            }
            if (key == 'minutes' && (text ?? '').trim().isNotEmpty) {
              final n = int.tryParse(text!);
              if (n == null || n < 0 || n > 100000) {
                return 'Introduce minutos entre 0 y 100.000.';
              }
            }
            return null;
          },
          decoration: InputDecoration(
            labelText: title,
            hintText: hint,
            alignLabelWithHint: true,
          ),
        ),
      );

  Future<void> addPhoto({bool camera = false}) => guard(context, () async {
    if (photos.length >= maxRecipePhotos) {
      throw Exception('Puedes guardar hasta $maxRecipePhotos fotos por receta.');
    }
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
    } on PlatformException catch (error) {
      throw Exception(
        camera
            ? 'No se pudo abrir la cámara: ${error.message ?? error.code}'
            : 'No se pudo abrir la galería: ${error.message ?? error.code}',
      );
    }
    if (picked == null) return;
    final raw = await picked.readAsBytes();
    if (raw.isEmpty || raw.length > 12000000) {
      throw Exception('La foto no es válida o supera 12 MB.');
    }
    final encoded = encodeRecipePhoto(raw);
    if (!mounted) return;
    setState(() {
      photos.add({'image': encoded, 'caption': ''});
      if (photos.length == 1) cover = 0;
    });
    persistDraft();
  });

  Future<void> ocr(bool camera) => guard(context, () async {
    if (readingPhoto) return;
    if (widget.store.url.isEmpty || widget.store.token.isEmpty) {
      throw Exception(
        'Conecta con el ordenador de Mesa para leer fotos con Indra OCR.',
      );
    }
    setState(() => readingPhoto = true);
    Uint8List? bytes;
    XFile? capture;
    String? text;
    try {
      if (camera) {
        capture = await ImagePicker().pickImage(
          source: ImageSource.camera,
          maxWidth: 2400,
          maxHeight: 2400,
          imageQuality: 85,
        );
        if (capture != null) {
          if (await capture.length() > 10000000) {
            throw Exception('La foto supera 10 MB.');
          }
          bytes = await readLimitedBytes(
            capture.openRead(),
            maxBytes: 10000000,
          );
        }
      } else {
        final value = await FilePicker.pickFile(type: FileType.image);
        if (value != null) {
          if ((value.lengthSync() ?? 0) > 10000000) {
            throw Exception('La foto supera 10 MB.');
          }
          bytes = await readLimitedBytes(
            value.readAsByteStream(),
            maxBytes: 10000000,
          );
        }
      }
      if (bytes == null) return;
      if (bytes.length > 10000000) throw Exception('La foto supera 10 MB.');
      text = await widget.store.recognizeImage(bytes);
    } finally {
      bytes = null;
      if (mounted) setState(() => readingPhoto = false);
      if (capture != null) {
        final directory = await getTemporaryDirectory();
        final file = File(capture.path);
        // ImagePicker camera creates a temporary copy; never delete a user's
        // original image selected from files or an image outside app cache.
        if (path.isWithin(directory.path, file.path) && await file.exists()) {
          await file.delete();
        }
      }
    }
    if (!mounted) return;
    if (text.isNotEmpty) {
      fields['notes']!.text = '${fields['notes']!.text}\n$text'.trim();
      message(context, 'Texto añadido a las notas. La foto no se guarda.');
    } else {
      message(context, 'No se reconoció texto. Prueba una foto más nítida.');
    }
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.entry == null ? 'Nueva receta' : 'Editar receta'),
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: FilledButton(
            onPressed: busy
                ? null
                : () => guard(context, () async {
                    if (!form.currentState!.validate()) return;
                    setState(() => busy = true);
                    try {
                      await widget.store.save(
                        'recipe',
                        data(metric: true),
                        id: widget.entry?.id,
                      );
                      saved = true;
                      debounce?.cancel();
                      await widget.store.preference(draftKey, '');
                      if (context.mounted) Navigator.pop(context);
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  }),
            child: Text(busy ? 'Guardando…' : 'Guardar'),
          ),
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
            children: [
              input(
                'title',
                'Nombre de la receta',
                hint: 'Por ejemplo: la sopa de la abuela',
              ),
              PhotoGallery(
                photos: photos,
                cover: cover,
                onCover: (i) {
                  setState(() => cover = i);
                  persistDraft();
                },
                onRemove: (i) {
                  setState(() {
                    photos.removeAt(i);
                    if (photos.isEmpty) {
                      cover = 0;
                    } else if (cover >= photos.length) {
                      cover = photos.length - 1;
                    }
                  });
                  persistDraft();
                },
              ),
              if (missingQuantities(data()).isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cantidades por revisar: ${missingQuantities(data()).join(', ')}',
                        ),
                      ],
                    ),
                  ),
                ),
              input(
                'ingredients',
                'Ingredientes · uno por línea',
                lines: 4,
                hint: '200 g de arroz\n2 huevos\nSal al gusto',
              ),
              input(
                'steps',
                'Pasos · uno por línea',
                lines: 5,
                hint: 'Prepara los ingredientes.\nCocina a fuego suave.',
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: input(
                      'servings',
                      extra['servings_declared'] == false
                          ? 'Base de cantidades (revisar)'
                          : recipeYieldUnit(extra) == 'unidades'
                          ? 'Unidades'
                          : 'Raciones',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: input('minutes', 'Minutos')),
                ],
              ),
              ExpansionTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Fotos y lectura de texto'),
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Añade fotos propias de tu receta. Se guardan comprimidas dentro '
                        'de la receta y viajan con tu copia de seguridad.',
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: photos.length >= maxRecipePhotos
                                  ? null
                                  : () => addPhoto(),
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                              ),
                              label: const Text('Añadir foto'),
                            ),
                            if (Platform.isAndroid)
                              OutlinedButton.icon(
                                onPressed: photos.length >= maxRecipePhotos
                                    ? null
                                    : () => addPhoto(camera: true),
                                icon: const Icon(Icons.photo_camera_outlined),
                                label: const Text('Tomar foto'),
                              ),
                            if (Platform.isAndroid)
                              OutlinedButton.icon(
                                onPressed: readingPhoto ? null : () => ocr(true),
                                icon: const Icon(Icons.camera_alt_outlined),
                                label: const Text('Leer texto con cámara'),
                              ),
                            OutlinedButton.icon(
                              onPressed: readingPhoto ? null : () => ocr(false),
                              icon: const Icon(Icons.document_scanner_outlined),
                              label: Text(
                                readingPhoto
                                    ? 'Leyendo foto…'
                                    : 'Leer texto de una foto',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ExpansionTile(
                leading: const Icon(Icons.category_outlined),
                title: const Text('Organizar y valorar'),
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      input(
                        'tags',
                        'Etiquetas separadas por comas',
                        hint: 'Rápidas, En familia',
                      ),
                      GroupPicker(
                        store: widget.store,
                        type: 'category',
                        selected: categories,
                        onChanged: (v) {
                          setState(() => categories = v);
                          persistDraft();
                        },
                      ),
                      GroupPicker(
                        store: widget.store,
                        type: 'catalog',
                        selected: catalogs,
                        onChanged: (v) {
                          setState(() => catalogs = v);
                          persistDraft();
                        },
                      ),
                      label('Valoración familiar'),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          children: [
                            for (var i = 1; i <= 5; i++)
                              IconButton(
                                tooltip: '$i estrellas',
                                onPressed: () {
                                  setState(() => rating = rating == i ? 0 : i);
                                  persistDraft();
                                },
                                icon: Icon(
                                  i <= rating ? Icons.star : Icons.star_outline,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.primary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ExpansionTile(
                leading: const Icon(Icons.notes_outlined),
                title: const Text('Notas y fuente'),
                maintainState: true,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      input('notes', 'Notas y texto original', lines: 3),
                      input(
                        'source',
                        'Fuente o procedencia',
                        hint: 'Receta de la abuela, libro, cuaderno…',
                      ),
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          '¿Tienes la receta en un mensaje? Pega el texto en las notas y ordénala cuando quieras.',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}


/// Resizes and re-encodes a picked image as JPEG data suitable for syncing.
String encodeRecipePhoto(Uint8List raw) {
  final decoded = img.decodeImage(raw);
  if (decoded == null) throw Exception('La imagen no es válida.');
  var value = img.bakeOrientation(decoded);
  const maxSide = 1600;
  if (value.width > maxSide || value.height > maxSide) {
    final landscape = value.width >= value.height;
    value = img.copyResize(
      value,
      width: landscape ? maxSide : null,
      height: landscape ? null : maxSide,
      interpolation: img.Interpolation.average,
    );
  }
  for (final quality in const [82, 72, 62, 52, 42]) {
    final bytes = img.encodeJpg(value, quality: quality);
    if (bytes.length <= maxPhotoBytes) return base64Encode(bytes);
  }
  throw Exception('La foto sigue siendo demasiado grande; usa otra imagen.');
}
