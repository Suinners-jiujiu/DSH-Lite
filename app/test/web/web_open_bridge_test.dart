// The open bridge's conversation hop (assets/web/dsh_web_open.js), run in a
// minimal page under node (test/web/support/open_bridge_harness.mjs).
// location.reload() with a fragment in the URL is a same-document jump in
// the WebView: nothing loads, and a fresh profile hung on its first 「打开
// 对话」. The hop loads the page again with a one-off query instead, at most
// once, and takes the query back out of the address. Needs `node` on PATH;
// skipped without it.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String? _node() {
  for (final dir in (Platform.environment['PATH'] ?? '').split(':')) {
    if (dir.isNotEmpty && File('$dir/node').existsSync()) return '$dir/node';
  }
  return null;
}

void main() {
  final node = _node();
  final skip = node == null ? 'node is not installed' : null;

  Future<Map<String, Object?>> page(Map<String, Object?> scenario) async {
    final result = await Process.run(node!, [
      'test/web/support/open_bridge_harness.mjs',
      'assets/web/dsh_web_open.js',
      jsonEncode(scenario),
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return jsonDecode(result.stdout as String) as Map<String, Object?>;
  }

  const withFragment = 'http://127.0.0.1:3080/?token=t#/chat';

  test('an unsuccessful hop never reports its speculative stored ID to native', () async {
    final first = await page({
      'href': withFragment, 'stored': 'B', 'shownId': 'B', 'open': {'session': 'A'}, 'trackState': true,
    });
    expect(first['states'], [{'session': 'B'}]);
    expect(first['replaced'], hasLength(1));
    final next = await page({
      'href': (first['replaced'] as List).single,
      'stored': (jsonDecode(first['stored'] as String) as Map)['sessionId'],
      'pending': jsonDecode(first['pending'] as String),
      'shownId': 'B', 'trackState': true,
    });
    expect(next['reports'], [{'ok': false, 'step': 'session'}]);
    expect(next['states'], [{'session': 'B'}]);
  }, skip: skip);

  test('a fresh host sharing an origin reports only mounted conversations and an explicit blank', () async {
    final out = await page({
      'href': withFragment, 'stored': 'old-host', 'trackState': true,
      'renders': [
        {'phase': 'settling'}, {'id': 'B', 'phase': 'active'}, {}, {'phase': 'hero'},
        {'id': 'C', 'phase': 'hero'}, {'id': 'C', 'phase': 'active'},
      ],
    });
    expect(out['states'], [{'session': 'B'}, {'session': null}, {'session': 'C'}]);
  }, skip: skip);

  test('a cold page opens the exact sidebar row once and waits for its conversation', () async {
    final out = await page({
      'href': withFragment,
      'open': {'session': 's2'},
      'shownId': 'blank',
      'row': 's2',
      'rowDelay': 6,
      'bodyDelay': 12,
    });
    expect(out['rowClicks'], ['s2']);
    expect(out['replaced'], isEmpty);
    expect(out['reports'], [{'ok': true, 'step': null}]);
  }, skip: skip);

  test('a different conversation on screen does not confirm a stale stored selection', () async {
    final out = await page({
      'href': withFragment,
      'stored': 's2',
      'pending': {'session': 's2', 'hopped': true},
      'shownId': 'other',
    });
    expect(out['rowClicks'], isEmpty);
    expect(out['replaced'], isEmpty);
    expect(out['reports'], [{'ok': false, 'step': 'session'}]);
  }, skip: skip);

  test('a local session opens after the web plugin splash outlasts the sidebar wait', () async {
    final out = await page({
      'href': withFragment,
      'open': {'session': 's2'},
      'pluginBootMs': 45000,
      'row': 's2',
      'ungrouped': true,
    });
    expect(out['rowClicks'], ['s2']);
    expect(out['replaced'], isEmpty);
    expect(out['reports'], [{'ok': true, 'step': null}]);
  }, skip: skip);

  test('an initially blank page still opens the requested conversation after a long reconnect', () async {
    final out = await page({
      'href': withFragment,
      'open': {'session': 'today'},
      'sidebarReadyMs': 80000,
      'stored': 'yesterday',
      'shownId': 'yesterday',
      'row': 'today',
    });
    expect(out['rowClicks'], ['today']);
    expect(out['replaced'], isEmpty);
    expect(out['reports'], [{'ok': true, 'step': null}]);
  }, skip: skip);

  test('touching a live composer before the sidebar mounts cancels the pending navigation', () async {
    final out = await page({
      'href': withFragment,
      'open': {'session': 'today'},
      'sidebarReadyMs': 4000,
      'shownId': 'yesterday',
      'row': 'today',
      'touchComposer': true,
    });
    expect(out['rowClicks'], isEmpty);
    expect(out['replaced'], isEmpty);
    expect(out['reports'], isEmpty);
  }, skip: skip);

  test('a page that stays blank releases the requested conversation without navigating', () async {
    final out = await page({
      'href': withFragment,
      'open': {'session': 'today'},
      'sidebarReadyMs': 200000,
      'row': 'today',
    });
    expect(out['rowClicks'], isEmpty);
    expect(out['replaced'], isEmpty);
    expect(out['reports'], [{'ok': false, 'step': 'boot'}]);
  }, skip: skip);

  test('a stalled plugin splash releases the pending session without navigating', () async {
    final out = await page({
      'href': withFragment,
      'open': {'session': 's2'},
      'pluginBootMs': 200000,
      'row': 's2',
    });
    expect(out['rowClicks'], isEmpty);
    expect(out['replaced'], isEmpty);
    expect(out['reports'], [{'ok': false, 'step': 'boot'}]);
  }, skip: skip);

  test('a native session in collapsed Ungrouped opens without creating a workspace or reloading', () async {
    final out = await page({
      'href': withFragment,
      'open': {'session': 's2'},
      'row': 's2',
      'ungrouped': true,
      'shownId': 'workspace-blank',
      'noticePolls': 170,
    });
    expect(out['clickedDuringNotice'], isNull);
    expect(out['groupClicks'], 1);
    expect(out['rowClicks'], ['s2']);
    expect(out['replaced'], isEmpty);
    expect(out['reports'], [{'ok': true, 'step': null}]);
  }, skip: skip);

  test('opening another conversation loads the page again, fragment or not', () async {
    final out = await page({
      'href': withFragment,
      'stored': 's1',
      'open': {'session': 's2'},
    });
    expect(out['reloaded'], 0);
    final replaced = out['replaced'] as List;
    expect(replaced, hasLength(1));
    final url = Uri.parse(replaced.single as String);
    expect(url.queryParameters['token'], 't');
    expect(url.queryParameters['dsh-go-hop'], isNotNull);
    expect(url.fragment, '/chat');
    // The selection the client restores at boot, and the rest for the next load.
    expect(jsonDecode(out['stored'] as String), {'sessionId': 's2'});
    expect(jsonDecode(out['pending'] as String), {'session': 's2', 'hopped': true});
  }, skip: skip);

  test('back from the hop: the query leaves the address and the conversation is reported', () async {
    final out = await page({
      'href': 'http://127.0.0.1:3080/?token=t&dsh-go-hop=123#/chat',
      'stored': 's2',
      'pending': {'session': 's2', 'hopped': true},
      'shown': true,
    });
    expect(out['historyReplaced'], [withFragment]);
    expect(out['replaced'], isEmpty);
    expect(out['pending'], isNull);
    expect(out['reports'], [
      {'ok': true, 'step': null},
    ]);
  }, skip: skip);

  test('at most one hop: still not on screen after it, it says so and stays', () async {
    final out = await page({
      'href': 'http://127.0.0.1:3080/?token=t&dsh-go-hop=123#/chat',
      'stored': 's2',
      'pending': {'session': 's2', 'hopped': true},
      'shown': false,
    });
    expect(out['replaced'], isEmpty);
    expect(out['reloaded'], 0);
    expect(out['reports'], [
      {'ok': false, 'step': 'session'},
    ]);
  }, skip: skip);

  test('the conversation already selected: no hop at all', () async {
    final out = await page({
      'href': withFragment,
      'stored': 's2',
      'open': {'session': 's2'},
      'shown': true,
    });
    expect(out['replaced'], isEmpty);
    expect(out['historyReplaced'], isEmpty);
    expect(out['reports'], [
      {'ok': true, 'step': null},
    ]);
  }, skip: skip);
}
