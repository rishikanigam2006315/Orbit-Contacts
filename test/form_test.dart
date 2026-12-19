import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/presentation/screens.dart';

void main() {
  testWidgets('invalid values keep the form open and show inline help', (
    t,
  ) async {
    await t.pumpWidget(const MaterialApp(home: Editor()));
    await t.enterText(find.byType(TextFormField).at(1), 'bad@');
    await t.enterText(find.byType(TextFormField).last, '123');
    await t.tap(find.text('Save'));
    await t.pump();
    expect(find.text('Enter a name'), findsOneWidget);
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.textContaining('7–15'), findsOneWidget);
  });
}
