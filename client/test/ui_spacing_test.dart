import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesa/store.dart';
import 'package:mesa/timers.dart';
import 'package:mesa/ui.dart';

/// Spacing and layout guards for the two real window sizes: a scaled desktop
/// (1360 physical at 125 %) and a narrow phone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('desktop and phone layouts keep every control inside', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1088, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = Cookbook(LocalDb(NativeDatabase.memory()));
    await tester.runAsync(() => store.load(readSecrets: false));
    final timers = KitchenTimers(store);
    await tester.pumpWidget(MesaApp(store: store, timers: timers));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Tu recetario'), findsOneWidget);
    expect(find.text('Filtros'), findsOneWidget);

    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Nueva receta').first);
    await tester.pumpAndSettle();
    for (final section in [
      'Fotos y lectura de texto',
      'Organizar y valorar',
      'Notas y fuente',
    ]) {
      expect(find.text(section), findsOneWidget);
    }
    final fields = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((e) => e.controller.text)
        .toList();
    expect(fields, contains('4'));
    expect(fields, isNot(contains('4.0')));
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Semana').last);
    await tester.pumpAndSettle();
    expect(find.text('Menú semanal'), findsOneWidget);
    expect(find.text('Añadir semana a la compra'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Compra').last);
    await tester.pumpAndSettle();
    expect(find.text('Lista de compra'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Mi espacio').last);
    await tester.pumpAndSettle();
    expect(find.text('Actualizar Mesa'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    timers.dispose();
    store.dispose();
  });
}
