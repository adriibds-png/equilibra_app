import 'package:equilibra_app/screens/login_screen.dart';
import 'package:equilibra_app/screens/role_selection_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> openRoleSelection(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(420, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(const MaterialApp(home: RoleSelectionScreen()));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('La pantalla inicial muestra los dos perfiles y el aviso', (
    WidgetTester tester,
  ) async {
    await openRoleSelection(tester);
    expect(find.text('Paciente'), findsOneWidget);
    expect(find.text('Médico'), findsOneWidget);
    expect(find.text('Aviso de privacidad'), findsOneWidget);
  });

  for (final role in ['Médico', 'Paciente']) {
    testWidgets('El perfil $role abre un login sin credenciales previas', (
      WidgetTester tester,
    ) async {
      await openRoleSelection(tester);
      await tester.ensureVisible(find.text(role));
      await tester.tap(find.text(role));
      await tester.pumpAndSettle();

      final login = find.byType(LoginScreen);
      expect(login, findsOneWidget);
      expect(tester.widget<LoginScreen>(login).role, role);
      final fields = find.descendant(of: login, matching: find.byType(TextField));
      expect(fields, findsNWidgets(2));
      for (final field in tester.widgetList<TextField>(fields)) {
        expect(field.controller, isNotNull);
        expect(field.controller!.text, isEmpty);
      }
    });
  }
}
