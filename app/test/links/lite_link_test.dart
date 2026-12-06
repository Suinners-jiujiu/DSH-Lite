import 'package:dsh_app/forum/forum_config.dart';
import 'package:dsh_app/links/page_links.dart';
import 'package:dsh_app/links/plugin_links.dart';
import 'package:dsh_app/share_code/share_link.dart';
import 'package:dsh_app/share_code/share_models.dart';
import 'package:dsh_app/state/access_state.dart';
import 'package:dsh_app/ui/pets/pet_stage.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('work mode bypasses pet state and offers core Android permissions', () {
    const body = SizedBox();
    expect(PetStage.whenEnabled(child: body), same(body));
    expect(accessFeaturesFor('android'), containsAll([AccessFeature.files, AccessFeature.phone]));
    expect(accessFeaturesFor('android'), isNot(contains(AccessFeature.pet)));
    expect(accessWalk([AccessFeature.pet], 'xiaomi'), isEmpty);
  });

  test('Lite exports plugin and profile codes to its own installed handler', () {
    final market = Uri.parse(marketPluginAppLink('@scope/example'));
    expect(market.scheme, 'dshlite');
    expect(marketPluginLinkName(market), '@scope/example');
    for (final kind in [ShareKind.plugin, ShareKind.profile]) {
      final link = ShareLink.inline(kind, 'payload.checksum');
      final decoded = ShareLink.parse(Uri.parse(link.webLink))!;
      expect(decoded.kind, kind);
      expect(decoded.code, link.code);
      expect(Uri.parse(link.webLink).scheme, 'dshlite');
    }
  });

  test('Lite routes workspaces on its own scheme and omits entertainment destinations', () {
    expect(pageLinkId(Uri.parse('dshlite://open/workspaces')), 'workspaces');
    expect(pageLinkId(Uri.parse('dshgo://open/workspaces')), isNull);
    for (final id in ['companion', 'tavern', 'pets', 'workshop', 'wallpaper']) {
      expect(pageLinkId(Uri.parse('dshlite://open/$id')), isNull, reason: id);
    }
    expect(Uri.parse(forumAuthRedirect).scheme, 'dshlite');
  });
}
