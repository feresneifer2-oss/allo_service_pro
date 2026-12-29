import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:allo_service_pro/features/requests/presentation/widgets/slot_picker.dart';

void main() {
  final now = DateTime(2026, 12, 25, 18, 30);

  Future<void> pump(WidgetTester t, {DateTime? date}) => t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SlotPicker(
              date: date,
              time: null,
              now: now,
              onDate: (_) {},
              onTime: (_) {},
              onOtherDate: () {},
            ),
          ),
        ),
      );

  testWidgets('today only offers hours at least one hour ahead', (t) async {
    await pump(t, date: DateTime(2026, 12, 25));
    expect(find.text('19:00'), findsNothing);
    expect(find.text('20:00'), findsOneWidget);
  });

  testWidgets('another day offers every slot', (t) async {
    await pump(t, date: DateTime(2026, 12, 26));
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('20:00'), findsOneWidget);
  });

  test('a day whose last slot is over is closed', () {
    expect(
        SlotPicker.isOpen(DateTime(2026, 12, 25), 20,
            DateTime(2026, 12, 25, 19, 30)),
        isFalse);
  });
}
