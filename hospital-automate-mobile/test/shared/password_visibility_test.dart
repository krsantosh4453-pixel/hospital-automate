import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hms_mobile/core/localization/locale_controller.dart';

import '../support/test_app.dart';

/// Show/hide password on sign-in (idea from Keycloak's login theme,
/// themes/.../base/login/field.ftl). Mirrors the web PasswordInput.
void main() {
  EditableText passwordField(WidgetTester tester) => tester
      .widgetList<EditableText>(find.byType(EditableText))
      .firstWhere(
        (field) =>
            field.obscureText ||
            field.keyboardType == TextInputType.visiblePassword,
      );

  testWidgets('the staff password starts hidden and can be shown and hidden', (
    tester,
  ) async {
    await pumpApp(tester, testServices(), location: '/staff-login');

    expect(passwordField(tester).obscureText, isTrue);
    expect(find.byTooltip('Show password'), findsOneWidget);

    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(passwordField(tester).obscureText, isFalse);
    expect(find.byTooltip('Hide password'), findsOneWidget);

    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(passwordField(tester).obscureText, isTrue);
  });

  testWidgets('only the password field gets the toggle', (tester) async {
    await pumpApp(tester, testServices(), location: '/staff-login');

    // Username + password on the credentials step; one toggle.
    expect(find.byTooltip('Show password'), findsOneWidget);
  });

  testWidgets('the toggle is labelled in Hindi', (tester) async {
    await pumpApp(
      tester,
      testServices(language: AppLanguage.hi),
      location: '/staff-login',
    );

    expect(find.byTooltip('पासवर्ड दिखाएँ'), findsOneWidget);
    await tester.tap(find.byTooltip('पासवर्ड दिखाएँ'));
    await tester.pump();
    expect(find.byTooltip('पासवर्ड छिपाएँ'), findsOneWidget);
  });
}
