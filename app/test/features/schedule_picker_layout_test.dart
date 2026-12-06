import 'package:dsh_app/l10n/l10n.dart';
import 'package:dsh_app/ui/features/schedule_editor/schedule_pickers.dart';
import 'package:flutter/cupertino.dart' show CupertinoDatePicker;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chat/support/harness.dart';

void main() {
  for (final clock in [false, true]) {
    for (final size in [const Size(800, 600), const Size(640, 320)]) {
      testWidgets('${clock ? 'Clock' : 'Date'} selection can be confirmed at ${size.width} × ${size.height}', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        Object? picked;
        final date = DateTime.utc(2026, 12, 5);
        await tester.pumpWidget(testApp(Builder(builder: (context) => Scaffold(body: TextButton(
          onPressed: () async {
            picked = clock
                ? await showClockSheet(context, hour: 14, minute: 26)
                : await showDaySheet(context, date: date, first: date);
          },
          child: const Text('Open'),
        )))));
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(CupertinoDatePicker), findsOneWidget);
        final confirm = find.widgetWithText(FilledButton, appL10n.commonDone);
        expect(confirm.hitTestable(), findsOneWidget);
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(picked, clock ? (14, 26) : date);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
