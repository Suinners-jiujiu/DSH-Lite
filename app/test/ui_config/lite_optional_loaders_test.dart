import 'dart:io';

import 'package:dsh_app/feel/feel.dart';
import 'package:dsh_app/ui_config/ui_skill.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test('the default local install batch loads the four work skills', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final primary = await container.read(uiSkillBundleLoaderProvider)();
    final extras = await Future.wait([for (final load in container.read(extraSkillLoadersProvider)) load()]);
    expect([primary.name, for (final bundle in extras) bundle.name], [
      'dsh-go-ui', 'dsh-go-plugin', 'dsh-go-guide', 'dsh-go-support',
    ]);
  });

  test('sound startup caches and hands the platform only the fifteen work cues', () async {
    final cache = await Directory.systemTemp.createTemp('lite-work-cues-');
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    const feel = MethodChannel('dsh/feel');
    final messenger = binding.defaultBinaryMessenger;
    final batches = <List<String>>[];
    SharedPreferences.setMockInitialValues({});
    Feel.debugReset();
    addTearDown(() async {
      Feel.debugReset();
      messenger.setMockMethodCallHandler(paths, null);
      messenger.setMockMethodCallHandler(feel, null);
      await cache.delete(recursive: true);
    });
    messenger.setMockMethodCallHandler(paths, (call) async {
      expect(call.method, 'getApplicationCacheDirectory');
      return cache.path;
    });
    messenger.setMockMethodCallHandler(feel, (call) async {
      if (call.method == 'probe') return {'haptics': false, 'sounds': true};
      if (call.method == 'load') {
        final files = Map<String, String>.from(call.arguments as Map);
        for (final path in files.values) {
          expect(File(path).lengthSync(), greaterThan(0));
        }
        batches.add(files.keys.toList());
      }
      return null;
    });

    await Feel.load();
    expect(batches.first, ['launch']);
    const expected = {
      'launch', 'send', 'done', 'approval', 'question', 'error', 'mic_on', 'mic_off', 'mode_work',
      'switch_on', 'switch_off', 'press', 'thud', 'stopped', 'settle',
    };
    expect(batches.expand((batch) => batch), unorderedEquals(expected));
    final cached = Directory('${cache.path}/sounds').listSync();
    expect(cached.map((file) => file.uri.pathSegments.last.split('-').first), unorderedEquals(expected));
  });
}
