import 'package:dsh_app/state/android_features.dart';
import 'package:dsh_app/state/update_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('internal Android build never opens the upstream APK feed or installer', () async {
    final container = ProviderContainer(overrides: [
      operatingSystemProvider.overrideWithValue('android'),
      updateHttpProvider.overrideWith((_) => fail('App update network accessed')),
      updateInstallerProvider.overrideWith((_) => fail('APK installer accessed')),
      privilegedInstallerProvider.overrideWith((_) => fail('Privileged installer accessed')),
    ]);
    addTearDown(container.dispose);
    final controller = container.read(appUpdateProvider.notifier);
    await controller.ready;
    expect(container.read(appUpdateProvider).checkable, isFalse);
    expect(await controller.autoCheckIfDue(), isFalse);
    expect(await controller.check(), UpdateCheckPhase.idle);
    await controller.startDownload();
    await controller.reconcileSelfUpdate();
    expect(container.read(appUpdateProvider).hasUpdate, isFalse);
  });
}
