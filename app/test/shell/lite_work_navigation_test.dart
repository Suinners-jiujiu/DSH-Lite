import 'package:dsh_app/l10n/l10n.dart';
import 'package:dsh_app/runtime/runtime_bridge.dart';
import 'package:dsh_app/runtime/runtime_state.dart';
import 'package:dsh_app/state/chat_state.dart';
import 'package:dsh_app/state/connection_state.dart';
import 'package:dsh_app/state/hosts_state.dart';
import 'package:dsh_app/state/sessions_state.dart';
import 'package:dsh_app/state/terminal_state.dart';
import 'package:dsh_app/ui/chat/chat_screen.dart';
import 'package:dsh_app/ui/common/list_page_row.dart';
import 'package:dsh_app/ui/features/work_area_page.dart';
import 'package:dsh_app/ui/features/skills_page.dart';
import 'package:dsh_app/ui/files/files_page.dart';
import 'package:dsh_app/ui/settings/settings_screen.dart';
import 'package:dsh_app/ui/web/dsh_web_launcher.dart';
import 'package:dsh_app/ui/web/web_target.dart';
import 'package:dsh_remote/dsh_remote.dart' show RemoteHostSession;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chat/support/harness.dart';
import '../remote_web/support.dart' show WebCarrier, WebRpc;
import '../terminal/support.dart' show FakeTerminalBackend;
import 'adaptive/support.dart';

Future<void> _home(
  WidgetTester tester, {
  String? session = 's1',
  Brightness brightness = Brightness.light,
  ValueChanged<DshWebTarget>? onWeb,
}) async {
  useWindow(tester, const Size(360, 780));
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  mockClipboard(tester);
  final home = homeApp(
    brightness: brightness,
    session: session,
    chat: (_) => const ChatState(loading: false),
  );
  await tester.pumpWidget(onWeb == null ? home : DshWebOpenScope(onOpen: onWeb, child: home));
  await pumpFrames(tester, 8);
}

Future<void> _drawer(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('chat-menu')));
  await pumpFrames(tester, 8);
}

Future<void> _open(WidgetTester tester, String label) async {
  final button = find.bySemanticsLabel(label).hitTestable();
  expect(button, findsOneWidget, reason: 'The drawer must expose an accessible $label destination');
  await tester.tap(button);
  await pumpFrames(tester, 8);
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await pumpFrames(tester, 8);
}

Finder _row(String title) => find.widgetWithText(ListPageRow, title);

class _Host extends ActiveHostController {
  _Host(this.host);
  final HostRef host;

  @override
  HostRef build() => host;
}

class _StoppedRuntime extends LocalRuntimeController {
  @override
  LocalRuntimeState build() =>
      const LocalRuntimeState(loaded: true, status: RuntimeStatus(phase: RuntimePhase.installed));
}

Future<void> _area(
  WidgetTester tester,
  WorkArea area, {
  required HostRef host,
  required List<Override> overrides,
  ValueChanged<DshWebTarget>? onWeb,
}) async {
  useWindow(tester, const Size(360, 780));
  final page = testApp(
    WorkAreaPage(area),
    overrides: [
      activeHostProvider.overrideWith(() => _Host(host)),
      hostNameProvider.overrideWith((ref, h) => h.name ?? h.id),
      currentSessionProvider.overrideWith(() => FixedSession('s2')),
      ...overrides,
    ],
  );
  await tester.pumpWidget(onWeb == null ? page : DshWebOpenScope(onOpen: onWeb, child: page));
  await pumpFrames(tester, 8);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('360dp English drawer keeps each full-size work label on one line', (tester) async {
    AppLocale.use(const Locale('en'));
    addTearDown(() => AppLocale.use(AppLocale.zhCN));
    await _home(tester);
    await _drawer(tester);
    for (final label in ['Chat', 'Workspaces', 'Extensions']) {
      final button = find.widgetWithText(TextButton, label).hitTestable();
      expect(button, findsOneWidget);
      final text = find.descendant(of: button, matching: find.byType(RichText));
      final paragraph = tester.renderObject<RenderParagraph>(text);
      final first = paragraph.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 1)).single;
      final last = paragraph.getBoxesForSelection(TextSelection(baseOffset: label.length - 1, extentOffset: label.length)).single;
      expect(last.top, first.top, reason: '$label wraps inside a word');
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
    }
    expect(find.bySemanticsLabel('Settings').hitTestable(), findsOneWidget);
  });

  testWidgets('workspace files and extension skills use the open chat and preserve its draft', (tester) async {
    await _home(tester);
    final field = find.byType(EditableText);
    expect(find.byType(ChatScreen), findsOneWidget);
    await tester.enterText(field, '未发送的工作草稿');
    tester.testTextInput.hide();
    await tester.pump();

    await _drawer(tester);
    await _open(tester, '工作区');
    for (final title in ['工作区', '文件', '产出的文件', '后台任务', '终端', '自动化任务']) {
      expect(_row(title), findsOneWidget);
    }
    await tester.tap(_row('文件'));
    await pumpFrames(tester, 8);
    expect(tester.widget<WorkspaceFilesPage>(find.byType(WorkspaceFilesPage)).sessionId, 's1');
    await _back(tester);
    await _back(tester);

    await _drawer(tester);
    await _open(tester, '扩展');
    expect(_row('插件'), findsOneWidget);
    expect(_row('MCP'), findsOneWidget);
    await tester.tap(_row('技能'));
    await pumpFrames(tester, 8);
    expect(tester.widget<SkillsPage>(find.byType(SkillsPage)).sessionId, 's1');
    await _back(tester);
    await _back(tester);
    await _drawer(tester);
    await _open(tester, '设置');
    expect(find.byType(SettingsScreen), findsOneWidget);
    await _back(tester);
    await _drawer(tester);
    await _open(tester, '对话');
    expect(tester.widget<EditableText>(field).controller.text, '未发送的工作草稿');
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a conversation only session-bound tools ask to open a chat', (tester) async {
    await _home(tester, session: null, brightness: Brightness.dark);
    await _drawer(tester);
    await _open(tester, '工作区');
    expect(tester.widget<ListPageRow>(_row('文件')).onTap, isNull);
    expect(tester.widget<ListPageRow>(_row('工作区')).onTap, isNotNull);
    expect(tester.widget<ListPageRow>(_row('自动化任务')).onTap, isNotNull);
    await _back(tester);
    await _drawer(tester);
    await _open(tester, '扩展');
    expect(tester.widget<ListPageRow>(_row('技能')).onTap, isNull);
    expect(tester.widget<ListPageRow>(_row('插件')).onTap, isNotNull);
    expect(find.text('先打开一个对话'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MCP opens the official plugin panel in the selected conversation', (tester) async {
    final opened = <DshWebTarget>[];
    await _home(tester, session: 's2', onWeb: opened.add);
    await _drawer(tester);
    await _open(tester, '扩展');
    await tester.tap(_row('MCP'));
    await tester.pump();
    final target = opened.single;
    expect(target.sessionId, 's2');
    expect(target.panel, DshWebPanel.plugins);
    expect(target.newSession, isFalse);
  });

  testWidgets('Relay opens its home and tells the user how to reach plugins manually', (tester) async {
    final rpc = WebRpc();
    final session = RemoteHostSession(rpc: rpc, capabilities: const ['dsh.web.v1']);
    final carrier = WebCarrier(session);
    addTearDown(carrier.close);
    addTearDown(rpc.close);
    final opened = <DshWebTarget>[];
    await _area(tester, WorkArea.extensions, host: const HostRef.relay('host', name: 'Relay fixture'), overrides: [
      dshWebAccessProvider.overrideWithValue(RelayDshWeb(carrier, session)),
    ], onWeb: opened.add);
    final hint = tester.widget<ListPageRow>(_row('MCP')).subtitle!;
    expect(hint, contains('首页'));
    expect(hint, contains('插件'));
    await tester.tap(_row('MCP'));
    await tester.pump();
    expect(opened.single.isHome, isTrue);
    expect(rpc.calls, isEmpty);
  });

  testWidgets('unavailable SSH shows its reason and cannot open an MCP page', (tester) async {
    const reason = '还没连上「SSH fixture」，连上后再打开网页版';
    final opened = <DshWebTarget>[];
    await _area(tester, WorkArea.extensions, host: const HostRef.ssh('fixture'), overrides: [
      dshWebAccessProvider.overrideWithValue(const NoDshWeb(reason)),
    ], onWeb: opened.add);
    expect(find.text(reason), findsOneWidget);
    expect(tester.widget<ListPageRow>(_row('MCP')).onTap, isNull);
    await tester.tap(_row('MCP'));
    expect(opened, isEmpty);
  });

  testWidgets('connected SSH can open the selected chat in the plugin panel', (tester) async {
    final opened = <DshWebTarget>[];
    await _area(tester, WorkArea.extensions, host: const HostRef.ssh('fixture'), overrides: [
      dshWebAccessProvider.overrideWithValue(SshDshWeb(Uri.parse('http://127.0.0.1:1'), 'SSH fixture')),
    ], onWeb: opened.add);
    expect(tester.widget<ListPageRow>(_row('MCP')).subtitle, contains('插件面板'));
    await tester.tap(_row('MCP'));
    expect(opened.single.panel, DshWebPanel.plugins);
    expect(opened.single.sessionId, 's2');
  });

  testWidgets('the stopped local engine explains startup and keeps its recovery route', (tester) async {
    final opened = <DshWebTarget>[];
    await _area(tester, WorkArea.extensions, host: HostRef.local, overrides: [
      localRuntimeProvider.overrideWith(_StoppedRuntime.new),
    ], onWeb: opened.add);
    expect(tester.widget<ListPageRow>(_row('MCP')).subtitle, contains('启动'));
    await tester.tap(_row('MCP'));
    expect(opened.single.panel, DshWebPanel.plugins);
    expect(opened.single.sessionId, 's2');
  });

  testWidgets('a selected chat cannot start a terminal the host does not support', (tester) async {
    final backend = FakeTerminalBackend(supported: false);
    await _area(tester, WorkArea.workspace, host: HostRef.local, overrides: [
      terminalBackendProvider.overrideWith((ref, id) => backend),
    ]);
    final terminal = tester.widget<ListPageRow>(_row('终端'));
    expect(terminal.onTap, isNull);
    expect(terminal.subtitle, '这个连接用不了终端');
    expect(tester.widget<ListPageRow>(_row('文件')).onTap, isNotNull);
    expect(backend.calls, isEmpty);
  });

  testWidgets('a keyboard-up draft survives rotation and a landscape work-area visit', (tester) async {
    await _home(tester);
    final field = find.byType(EditableText);
    await tester.enterText(field, '横屏草稿');
    tester.view.viewInsets = const FakeViewPadding(bottom: 512);
    await tester.pump();
    tester.view.physicalSize = const Size(1560, 720);
    tester.view.viewInsets = const FakeViewPadding(bottom: 272);
    await pumpFrames(tester, 8);
    expect(field.hitTestable(), findsOneWidget);
    // On a short screen the keyboard deliberately takes the header's space.
    // Dismissing the IME brings the navigation key back without sending.
    tester.testTextInput.hide();
    tester.view.resetViewInsets();
    await pumpFrames(tester, 8);
    await _drawer(tester);
    await _open(tester, '工作区');
    expect(_row('文件'), findsOneWidget);
    await _back(tester);
    expect(tester.widget<EditableText>(field).controller.text, '横屏草稿');
    expect(tester.takeException(), isNull);
  });
}
