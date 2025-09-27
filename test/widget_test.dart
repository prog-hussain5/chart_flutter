// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:chart_flutter/main.dart';

void main() {
  testWidgets('Mood tracker app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MoodApp());

    // Verify that the mood selection question appears
    expect(find.text('كيف تشعر اليوم؟'), findsOneWidget);

    // Verify that mood options are present
    expect(find.text('جيد جداً'), findsOneWidget);
    expect(find.text('جيد'), findsOneWidget);
    expect(find.text('متوسط'), findsOneWidget);
    expect(find.text('سيء'), findsOneWidget);
    expect(find.text('سيء جداً'), findsOneWidget);
  });
}
