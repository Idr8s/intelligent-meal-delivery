import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intelligent_meal_delivery_system/main.dart'; // Make sure this matches your folder name

void main() {
  testWidgets('Counter advancement smoke test fallback', (WidgetTester tester) async {
    // Build our intelligent delivery app and trigger a frame.
    await tester.pumpWidget(const MainDeliveryAppKernel());

    // Verify that our splash screen or initial authentication gateway loads
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}