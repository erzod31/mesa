import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesa/models.dart';
import 'package:mesa/pages.dart';
import 'package:mesa/store.dart';

Future<void> settleDb(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 40));
  }
  await tester.pumpAndSettle();
}

Future<void> tapAsync(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 120));
  });
  await settleDb(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('idea links require https and a title', () {
    validateEntryData('link', {
      'title': 'Tarta',
      'url': 'https://example.org/tarta',
      'tags': <String>[],
      'category_ids': <String>[],
    });
    expect(
      () => validateEntryData('link', {
        'title': 'Tarta',
        'url': 'http://example.org/tarta',
      }),
      throwsException,
    );
    expect(
      () => validateEntryData('link', {'title': '', 'url': 'https://example.org'}),
      throwsException,
    );
    expect(
      () => validateEntryData('link', {
        'title': 'Tarta',
        'url': 'https://example.org',
        'status': 'otro',
      }),
      throwsException,
    );
  });

  testWidgets('ideas keep, classify and open external links', (tester) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final opened = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('mesa/native'),
      (call) async {
        if (call.method == 'openUrl') opened.add('${call.arguments}');
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('mesa/native'),
        null,
      ),
    );
    final store = Cookbook(LocalDb(NativeDatabase.memory()));
    await tester.runAsync(() => store.load(readSecrets: false));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: IdeasPage(store: store)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Guarda enlaces para inspirarte'), findsOneWidget);

    await tester.tap(find.text('Guardar el primer enlace'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Enlace'),
      'https://example.org/tarta',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Título (opcional)'),
      'Tarta de la abuela',
    );
    await tapAsync(tester, find.text('Guardar'));
    expect(store.of('link').single.title, 'Tarta de la abuela');
    expect(store.of('link').single.data['status'], 'idea');
    expect(find.text('Tarta de la abuela'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(IdeaStatusPill),
        matching: find.text('Idea'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Más acciones'));
    await tester.pumpAndSettle();
    await tapAsync(tester, find.text('Marcar como probada'));
    expect(store.of('link').single.data['status'], 'probada');

    await tester.tap(find.text('Tarta de la abuela'));
    await tester.pumpAndSettle();
    expect(opened, ['https://example.org/tarta']);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });
}
