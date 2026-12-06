import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../runtime/runtime_state.dart';
import '../../state/connection_state.dart';
import '../../state/hosts_state.dart';
import '../../state/sessions_state.dart';
import '../../state/terminal_state.dart';
import '../common/list_page_row.dart';
import '../shell/page_frame.dart';
import '../theme/app_icons.dart';
import '../web/dsh_web_launcher.dart';
import '../web/web_target.dart';
import 'feature_catalog.dart';
import 'feature_widgets.dart';

enum WorkArea { workspace, extensions }

// Use the same pages, session requirements and names as All features.
List<FeatureItem> _items(List<String> ids) {
  final catalog = featureSections.expand((section) => section.items);
  return [for (final id in ids) catalog.firstWhere((item) => item.id == id)];
}

final _workspace = _items(['workspaces', 'files', 'artifacts', 'jobs', 'terminal', 'schedules']);
final _extensions = _items(['skills', 'plugins', 'permission']);

class WorkAreaPage extends ConsumerWidget {
  const WorkAreaPage(this.area, {super.key});

  final WorkArea area;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final session = ref.watch(currentSessionProvider);
    final host = ref.watch(activeHostProvider);
    final hostName = ref.watch(hostNameProvider(host)) ?? (host.isLocal ? l10n.commonThisPhone : l10n.commonRemoteHost);
    final extensions = area == WorkArea.extensions;

    Widget row(FeatureItem item) {
      final String? unavailable;
      if (item.needsSession && session == null) {
        unavailable = l10n.catalogOpenChatFirst;
      } else if (item.id == 'terminal' && session != null &&
          ref.watch(terminalBackendProvider(session).select((backend) => backend?.supported)) == false) {
        unavailable = l10n.botsTerminalUnsupported;
      } else {
        unavailable = null;
      }
      return ListPageRow(
        icon: item.icon,
        title: item.titleIn(l10n),
        subtitle: unavailable ?? item.summary,
        subtitleMaxLines: 2,
        onTap: unavailable == null
            ? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => item.native!(session)))
            : null,
      );
    }

    return AppPage.list(
      title: extensions ? l10n.catalogExtensions : l10n.catalogWorkspaces,
      subtitle: Text(hostName),
      children: [
        ListPageCard(
          children: [
            for (final item in extensions ? _extensions : _workspace) row(item),
            if (extensions) _McpRow(session),
          ],
        ),
        if (extensions) FeatureNote(l10n.catalogExtensionTrust),
      ],
    );
  }
}

class _McpRow extends ConsumerWidget {
  const _McpRow(this.session);

  final String? session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final access = ref.watch(dshWebAccessProvider);
    final hint = switch (access) {
      NoDshWeb(:final reason) => reason,
      RelayDshWeb() => l10n.catalogMcpRelayHint,
      LocalDshWeb() when !ref.watch(localRuntimeProvider.select((s) => s.status.isRunning)) =>
        l10n.catalogMcpLocalStartup,
      LocalDshWeb() || SshDshWeb() => l10n.catalogMcpWebHint,
    };
    return ListPageRow(
      icon: AppIcons.webApp,
      title: 'MCP',
      subtitle: hint,
      subtitleMaxLines: 4,
      onTap: access is NoDshWeb
          ? null
          : () => openDshWeb(
              context,
              ref,
              target: access is RelayDshWeb
                  ? const DshWebTarget()
                  : DshWebTarget(sessionId: session, panel: DshWebPanel.plugins),
            ),
    );
  }
}
