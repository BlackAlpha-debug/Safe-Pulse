import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roadsos_app/main.dart';

void main() {
  testWidgets('RoadSoS app smoke test', (WidgetTester tester) async {
    // Build the app without Firebase for testing
    await tester.pumpWidget(const RoadSoSApp());

    // Verify the app title is visible
    expect(find.text('RoadSoS'), findsOneWidget);

    // Verify the emergency icon is present
    expect(find.byIcon(Icons.emergency), findsOneWidget);

    // Verify the Start Monitoring button exists
    expect(find.text('Start Monitoring'), findsOneWidget);
  });
}
