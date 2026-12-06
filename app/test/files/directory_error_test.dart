import 'package:dsh_app/l10n/l10n.dart';
import 'package:dsh_app/ui/files/workspace_browser.dart';
import 'package:dsh_client/dsh_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('folder listing explains the Host access denial', () {
    const error = DshRemoteException('gateway/internal', 'cannot list "/workspace/private": permission denied');
    expect(workspaceErrorText(error), appL10n.stateForbidden);
  });

  test('unrelated internal failures do not disable browsing', () {
    const error = DshRemoteException('gateway/internal', 'cannot list "/permission denied": input/output error');
    expect(workspaceErrorText(error), appL10n.botsFolderReadFailed);
  });

  test('missing directories and genuinely unsupported methods keep distinct messages', () {
    expect(workspaceErrorText(const DshRemoteException('workspace-file/not-found', '')), appL10n.botsFolderGone);
    for (final code in ['gateway/method-not-found', 'gateway/not-found', 'METHOD_NOT_ALLOWED']) {
      expect(workspaceErrorText(DshRemoteException(code, '')), appL10n.botsBrowseUnsupported);
    }
  });
}
