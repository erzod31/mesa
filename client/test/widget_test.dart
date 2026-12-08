import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesa/store.dart';
import 'package:mesa/library.dart';
import 'package:mesa/timers.dart';
import 'package:mesa/ui.dart';

import 'store_test.dart' show recipe;

void main() {
  setUpAll(() async {
    final font = FontLoader('Segoe UI');
    font.addFont(
      File('C:/Windows/Fonts/segoeui.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)),
    );
    await font.load();
    final icons = FontLoader('MaterialIcons');
    icons.addFont(
      File(
        '../.tools/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
      ).readAsBytes().then((b) => ByteData.sublistView(b)),
    );
    await icons.load();
  });
  testWidgets(
    'Phone can create a recipe, search it and navigate shared lists',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final s = await tester.runAsync(() async {
        final v = Cookbook(LocalDb(NativeDatabase.memory()));
        await v.load(readSecrets: false);
        return v;
      });
      final timers = KitchenTimers(s!);
      await tester.pumpWidget(MesaApp(store: s, timers: timers));
      await tester.pumpAndSettle();
      expect(find.text('Tu cocina empieza aquí'), findsOneWidget);
      final create = find.byTooltip('Nueva receta');
      await tester.ensureVisible(create);
      await tester.pumpAndSettle();
      await tester.tap(create);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'Sopa de la abuela',
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('Guardar'));
        await Future<void>.delayed(const Duration(milliseconds: 180));
      });
      await tester.pumpAndSettle();
      expect(s.of('recipe').single.title, 'Sopa de la abuela');
      await tester.scrollUntilVisible(
        find.text('Sopa de la abuela'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Sopa de la abuela'), findsOneWidget);
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, 800),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'ABUELA');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Sopa de la abuela'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Sopa de la abuela'), findsOneWidget);
      await tester.tap(find.text('Semana').last);
      await tester.pumpAndSettle();
      expect(find.text('Menú semanal'), findsOneWidget);
      await tester.tap(find.text('Compra').last);
      await tester.pumpAndSettle();
      expect(find.text('Lista de compra'), findsOneWidget);
      expect(tester.takeException(), null);
      await tester.pumpWidget(const SizedBox());
      timers.dispose();
      s.dispose();
    },
  );
  testWidgets('Library supports a narrow phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final s = await tester.runAsync(() async {
      final v = Cookbook(LocalDb(NativeDatabase.memory()));
      await v.load(readSecrets: false);
      await v.save('recipe', recipe('Sopa familiar'));
      return v;
    });
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 800),
            textScaler: TextScaler.linear(1.5),
          ),
          child: Scaffold(
            body: RecipeLibrary(
              store: s!,
              wide: false,
              onOpen: (_) {},
              onEdit: ({entry, initial}) async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Sopa familiar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), null);
    await tester.pumpWidget(const SizedBox());
    s.dispose();
  });
  for (final size in [const Size(1360, 900), const Size(390, 844)]) {
    testWidgets('Responsive recipe screen at ${size.width} px and preview', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final s = await tester.runAsync(() async {
        final v = Cookbook(LocalDb(NativeDatabase.memory()));
        await v.load(readSecrets: false);
        for (final title in [
          'Tortilla de patatas',
          'Pasta con tomate y albahaca',
          'Ensalada de garbanzos',
        ]) {
          await v.save('recipe', recipe(title));
        }
        return v;
      });
      final timers = KitchenTimers(s!);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MesaApp(store: s, timers: timers),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), null);
      await tester.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        final directory = Directory('../output/screenshots');
        await directory.create(recursive: true);
        await File(
          '${directory.path}/mesa-${size.width > 1000 ? 'windows' : 'android'}.png',
        ).writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
      {
        await tester.scrollUntilVisible(
          find.text('Tortilla de patatas'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Tortilla de patatas'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Tortilla de patatas'));
      await tester.pumpAndSettle();
      expect(find.text('Ingredientes'), findsOneWidget);
      expect(tester.takeException(), null);
      await tester.pumpWidget(const SizedBox());
      timers.dispose();
      s.dispose();
    });
  }
}
