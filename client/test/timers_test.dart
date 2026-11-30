import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesa/store.dart';
import 'package:mesa/timers.dart';

Future<Cookbook> open() async {
  final store = Cookbook(LocalDb(NativeDatabase.memory()));
  await store.load(readSecrets: false);
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('add persists a timer and remaining counts down', () async {
    final store = await open();
    final timers = KitchenTimers(store);
    await timers.add('Arroz', 300);
    expect(timers.items, hasLength(1));
    expect(timers.items.first['name'], 'Arroz');
    expect(timers.remaining(timers.items.first), lessThanOrEqualTo(300));
    expect(timers.remaining(timers.items.first), greaterThan(290));
    final saved = jsonDecode(store.prefs['timers']!) as List;
    expect(saved, hasLength(1));
    timers.dispose();
    store.dispose();
  });

  test('toggle pauses and resumes preserving remaining time', () async {
    final store = await open();
    final timers = KitchenTimers(store);
    await timers.add('Huevos', 120);
    final item = timers.items.first;
    await timers.toggle(item); // pause
    expect(item['paused'], true);
    final frozen = item['remaining'] as int;
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    expect(item['remaining'], frozen); // paused keeps remaining unchanged
    await timers.toggle(item); // resume
    expect(item['paused'], false);
    timers.dispose();
    store.dispose();
  });

  test('minute adds 60 seconds to a paused timer', () async {
    final store = await open();
    final timers = KitchenTimers(store);
    await timers.add('Caldo', 60);
    final item = timers.items.first;
    await timers.toggle(item); // pause
    final before = item['remaining'] as int;
    await timers.minute(item);
    expect(item['remaining'], before + 60);
    timers.dispose();
    store.dispose();
  });

  test('remove deletes the timer and persists', () async {
    final store = await open();
    final timers = KitchenTimers(store);
    await timers.add('Pasta', 60);
    await timers.add('Salsa', 60);
    await timers.remove(timers.items.first);
    expect(timers.items, hasLength(1));
    final saved = jsonDecode(store.prefs['timers']!) as List;
    expect(saved, hasLength(1));
    timers.dispose();
    store.dispose();
  });

  test('add rejects invalid durations', () async {
    final store = await open();
    final timers = KitchenTimers(store);
    expect(() => timers.add('Malo', 0), throwsA(isA<Exception>()));
    expect(() => timers.add('Malo', 90000), throwsA(isA<Exception>()));
    timers.dispose();
    store.dispose();
  });

  test('init loads persisted timers and tolerates corrupted entries', () async {
    final store = await open();
    await store.preference(
      'timers',
      jsonEncode([
        {
          'id': 1,
          'name': 'Bueno',
          'end': DateTime.now().millisecondsSinceEpoch + 60000,
          'paused': false,
          'remaining': 60,
        },
        {'id': 'malo'}, // corrupted: id is not an int
      ]),
    );
    final timers = KitchenTimers(store);
    await timers.init(enableNotifications: false);
    expect(timers.items, hasLength(1));
    expect(timers.items.first['name'], 'Bueno');
    expect(timers.warning, contains('dañados'));
    timers.dispose();
    store.dispose();
  });
}
