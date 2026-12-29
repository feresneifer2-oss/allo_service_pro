import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:allo_service_pro/core/navigation/client_shell.dart';
import 'package:allo_service_pro/core/navigation/pro_shell.dart';
import 'package:allo_service_pro/features/account/account_block.dart';

/// The administrator suspends from another phone: the shells must obey the
/// server's answer, not only what this phone knows.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => AccountBlock.blocked.value = false);

  Future<void> show(WidgetTester tester, Widget shell) =>
      tester.pumpWidget(MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: shell,
      ));

  testWidgets('a frozen professional leaves the dashboard', (tester) async {
    AccountBlock.blocked.value = true;
    await show(tester, const ProShell());
    expect(find.text('Compte désactivé'), findsOneWidget);
  });

  testWidgets('a page opened above the shell does not hide the lock',
      (tester) async {
    await show(tester, const ClientShell());
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => const Text('page')));
    // The home page animates for ever: pumpAndSettle would never return.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('page'), findsOneWidget);
    AccountBlock.blocked.value = true;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('page'), findsNothing);
    expect(find.text('Compte suspendu'), findsOneWidget);
  });

  testWidgets('a frozen client sees the locked page', (tester) async {
    AccountBlock.blocked.value = true;
    await show(tester, const ClientShell());
    expect(find.text('Compte suspendu'), findsOneWidget);
  });
}
