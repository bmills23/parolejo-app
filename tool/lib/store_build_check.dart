// What must not be in a build that goes to a store.
import 'dart:io';

/// The stand-in for the privacy policy date until the page is published.
const publishDateMarker = 'TODO-PUBLISH-DATE';

/// Why the tree at [root] must not be built for a store; empty when it may.
List<String> storeBuildBlockers(String root) {
  const shipped = 'assets/privacy-policy.md';
  final blockers = <String>[];
  for (final path in [shipped, 'docs/privacy-policy.md']) {
    final file = File('$root/$path');
    if (!file.existsSync()) {
      // The public source mirror has no docs/.
      if (path == shipped) blockers.add('$path is missing');
    } else if (file.readAsStringSync().contains(publishDateMarker)) {
      blockers.add(
        '$path still says $publishDateMarker: put in the day the policy '
        'page is published',
      );
    }
  }
  return blockers;
}
