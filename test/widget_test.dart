import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('El entorno de widgets funciona', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Text('Equilibra RV'),
        ),
      ),
    );

    expect(find.text('Equilibra RV'), findsOneWidget);
  });
}
