import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_track_india/main.dart'; // or india_state_game2 depending on your project name

void main() {
  testWidgets('App builds without errors', (WidgetTester tester) async {
    // Build the app
    await tester.pumpWidget(const MyApp());

    // Verify basic widget existence
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
