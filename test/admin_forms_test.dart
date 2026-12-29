import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:allo_service_pro/core/data/tunisian_locations.dart';
import 'package:allo_service_pro/features/admin/application/admin_store.dart';
import 'package:allo_service_pro/features/admin/application/uniform_management_store.dart';
import 'package:allo_service_pro/features/admin/domain/pending_pro_model.dart';
import 'package:allo_service_pro/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:allo_service_pro/features/admin/presentation/category_management_screen.dart';
import 'package:allo_service_pro/features/admin/presentation/uniform_management_screen.dart';

/// Closing one of these forms crashed the whole page: its fields were
/// disposed while the closing animation still showed them.
void main() {
  test('the region of an order is read from its address', () {
    String? region(String a) => TunisianLocations.fromAddress(a)?.governorateFr;
    expect(region('Sakiet Eddaier, Tunisia, Sfax'), 'Sfax');
    expect(region('12 rue X Ben Arous'), 'Ben Arous');
    expect(region('Gabes'), 'Gabès');
    expect(region('12 rue de Test, Tunisia'), isNull);
  });

  Future<void> show(WidgetTester tester, Widget page) =>
      tester.pumpWidget(MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: page,
      ));

  testWidgets('a uniform request can be added', (tester) async {
    final before = UniformManagementStore.uniformRequests.value;
    addTearDown(() => UniformManagementStore.uniformRequests.value = before);
    await show(tester, const UniformManagementScreen());
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Ahmed');
    await tester.enterText(find.byType(TextField).last, 'Ariana');
    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Ahmed'), findsOneWidget);
  });

  testWidgets('a pending professional is refused with a reason',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 3200);
    addTearDown(tester.view.reset);
    final before = AdminStore.pendingPros.value;
    addTearDown(() => AdminStore.pendingPros.value = before);
    AdminStore.pendingPros.value = const [
      PendingProModel(
        id: 'p1',
        name: 'Ahmed',
        phone: '+21620000001',
        professionFr: 'Plombier',
        professionAr: 'سبّاك',
        submittedAt: '01/01/2026',
        status: 'pending',
      ),
    ];
    await show(tester, const AdminDashboardScreen());
    await tester.tap(find.byType(Tab).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Refuser'));
    await tester.pumpAndSettle();

    // Nothing is sent without a reason.
    TextButton confirm() =>
        tester.widget(find.widgetWithText(TextButton, 'Refuser'));
    expect(confirm().onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, 'Photo illisible');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Refuser'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final pro = AdminStore.pendingPros.value.single;
    expect(pro.status, 'rejected');
    expect(pro.rejectionReason, 'Photo illisible');
  });

  testWidgets('the category form opens and closes', (tester) async {
    await show(tester, const CategoryManagementScreen());
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Test');
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(TextField), findsNothing);
  });
}
