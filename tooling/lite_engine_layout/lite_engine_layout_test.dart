import 'dart:ui' as ui;

import 'package:dsh_app/l10n/l10n.dart';
import 'package:dsh_app/runtime/runtime_bridge.dart';
import 'package:dsh_app/runtime/runtime_state.dart';
import 'package:dsh_app/state/settings_state.dart';
import 'package:dsh_app/ui/engine/engine_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../safe_mode/support.dart';
import '../shell/golden_harness.dart';

void main() {
  for (final locale in [AppLocale.en, AppLocale.zhCN]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('360dp engine failure and actions stay readable in $locale at $scale', (tester) async {
        await tester.runAsync(loadGoldenFonts);
        addTearDown(() => AppLocale.use(AppLocale.zhCN));
        AppLocale.use(locale);
        SharedPreferences.setMockInitialValues({});
        usePhoneSurface(tester);
        tester.view.physicalSize = const Size(720, 1560);
        final runtime = RecordingRuntime(const LocalRuntimeState(
          loaded: true,
          status: RuntimeStatus(
            phase: RuntimePhase.error,
            installedVersion: 'test',
            error: 'start failed: no startup token received within 180s',
          ),
        ));
        await tester.pumpWidget(goldenApp(
          brightness: Brightness.light,
          overrides: [
            localRuntimeProvider.overrideWith(() => runtime),
            runtimeBridgeProvider.overrideWithValue(FakeBridge()),
            localRuntimeLogsProvider.overrideWithBuild((ref, notifier) => const []),
            settingsProvider.overrideWith(() => FakeSettings(const AppSettings(loaded: true))),
          ],
          home: Builder(builder: (context) => Localizations.override(
            context: context,
            locale: locale,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: const EngineScreen(),
            ),
          )),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));

        final reason = appL10n.phoneStartupTokenTimeout;
        final status = find.text(reason);
        final paragraph = tester.renderObject<RenderParagraph>(status);
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(paragraph.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: reason.length)).length,
            greaterThan(1));
        expect(tester.getSemantics(status).getSemanticsData().label, contains(reason));

        final labels = [appL10n.phoneEngineStartAgain, appL10n.commonStop, appL10n.phoneEngineRestart];
        for (final label in labels) {
          final text = find.descendant(of: find.byType(EngineActions), matching: find.text(label));
          expect(tester.renderObject<RenderParagraph>(text).didExceedMaxLines, isFalse, reason: label);
          final target = find.ancestor(of: text, matching: find.byType(InkWell)).first;
          final rect = tester.getRect(target);
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(360));
          expect(rect.height, greaterThanOrEqualTo(48));
          final data = find.semantics.byLabel(label).evaluate().single.getSemanticsData();
          expect(data.label, label);
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.hasAction(ui.SemanticsAction.tap), label == labels.first);
        }
        tester.semantics.tap(find.semantics.byLabel(labels.first));
        await tester.pumpAndSettle();
        expect(runtime.starts, ['start']);

        runtime.emit(const LocalRuntimeState(loaded: true, status: RuntimeStatus(phase: RuntimePhase.running)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        tester.semantics.tap(find.semantics.byLabel(appL10n.phoneEngineRestart));
        await tester.pumpAndSettle();
        expect(runtime.stops, 1);
        expect(runtime.starts, ['start', 'start']);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
