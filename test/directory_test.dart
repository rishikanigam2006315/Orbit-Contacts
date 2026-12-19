import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/domain/contact.dart';
import 'package:orbit/presentation/book.dart';
import 'package:orbit/presentation/screens.dart';

class DemoDirectory implements DirectoryRepository {
  final records = <Entry>[
    const Entry(
      Contact(
        '1',
        'Isha Jain',
        'isha@example.org',
        '+91 9876543210',
        city: 'Delhi',
      ),
    ),
    const Entry(
      Contact(
        '2',
        'Aditi Rao',
        'aditi@example.org',
        '+91 9876543211',
        city: 'Agra',
      ),
      action: ActionType.update,
    ),
    const Entry(
      Contact(
        '3',
        'Dev Sharma',
        'dev@example.org',
        '+91 9876543212',
        city: 'Noida',
      ),
      action: ActionType.remove,
      deleted: true,
      attempts: 2,
    ),
  ];
  final events = StreamController<void>.broadcast();
  @override
  List<Entry> get all => List.unmodifiable(records);
  @override
  bool online = false;
  @override
  Stream<void> get changes => events.stream;
  @override
  Future<bool> fetch(String query, int skip) async => false;
  @override
  Future<void> save(Contact contact) async {}
  @override
  Future<void> remove(String id) async {}
  @override
  Future<void> flush({bool force = false}) async {}
}

void main() {
  test('sorting uses cached contacts and excludes tombstones', () async {
    final repo = DemoDirectory();
    final book = Book(repo);
    expect(book.state.rows.map((e) => e.person.name), [
      'Aditi Rao',
      'Isha Jain',
    ]);
    book.chooseSort(ContactSort.reverseName);
    expect(book.state.rows.map((e) => e.person.name), [
      'Isha Jain',
      'Aditi Rao',
    ]);
    book.chooseSort(ContactSort.city);
    expect(book.state.rows.map((e) => e.person.city), ['Agra', 'Delhi']);
    expect(book.state.pending, 2);
    expect(book.state.failed, 1);
    await book.close();
    await repo.events.close();
  });

  testWidgets(
    'dark preference applies and sync center exposes deleted failures',
    (t) async {
      final repo = DemoDirectory();
      ThemeMode? saved;
      await t.pumpWidget(
        Orbit(
          repo,
          initialTheme: ThemeMode.light,
          saveTheme: (mode) async => saved = mode,
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Settings'));
      await t.pumpAndSettle();
      await t.tap(find.text('Dark'));
      await t.pumpAndSettle();
      expect(saved, ThemeMode.dark);
      expect(
        Theme.of(t.element(find.text('Appearance'))).brightness,
        Brightness.dark,
      );
      await t.tap(find.text('Sync center'));
      await t.pumpAndSettle();
      expect(find.text('Dev Sharma'), findsOneWidget);
      expect(find.textContaining('2 attempts'), findsOneWidget);
      expect(find.text('Sync now'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await repo.events.close();
    },
  );

  testWidgets('debounced cached search, clear, and sort work in directory', (
    t,
  ) async {
    final repo = DemoDirectory();
    await t.pumpWidget(Orbit(repo));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'isha');
    await t.pump(const Duration(milliseconds: 360));
    await t.pumpAndSettle();
    expect(find.text('Isha Jain'), findsOneWidget);
    expect(find.text('Aditi Rao'), findsNothing);
    await t.tap(find.byTooltip('Clear search'));
    await t.pump(const Duration(milliseconds: 360));
    await t.pumpAndSettle();
    expect(find.text('Aditi Rao'), findsOneWidget);
    await t.tap(find.byTooltip('Sort contacts'));
    await t.pumpAndSettle();
    await t.tap(find.text('Name Z–A'));
    await t.pumpAndSettle();
    expect(
      t.getTopLeft(find.text('Isha Jain')).dy,
      lessThan(t.getTopLeft(find.text('Aditi Rao')).dy),
    );
    await t.pumpWidget(const SizedBox());
    await repo.events.close();
  });
  testWidgets('small screen and large text do not overflow', (t) async {
    final repo = DemoDirectory();
    t.view.physicalSize = const Size(320, 600);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(Orbit(repo, initialTheme: ThemeMode.dark));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await repo.events.close();
  });
}
