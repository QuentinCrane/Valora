import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

import '../../tooling/asset_search_fixture.dart';

List<Asset> reference(AppStore store) {
  final q = store.query.trim().toLowerCase();
  final list = store.assets.where((asset) {
    if (store.categoryFilter == 'uncategorized') {
      if (asset.categoryId != null) return false;
    } else if (store.categoryFilter != 'all' &&
        asset.categoryId != store.categoryFilter) {
      return false;
    }
    if (store.statusFilter != 'all' &&
        asset.status.name != store.statusFilter &&
        (asset.customStatus.isEmpty ||
            'custom:' + asset.customStatus != store.statusFilter))
      return false;
    if (store.taggedOnly && asset.tagIds.isEmpty) return false;
    if (store.targetedOnly && asset.targetMode == TargetMode.none) return false;
    if (q.isEmpty) return true;
    return [
      asset.name,
      asset.customStatus,
      for (final addon in asset.addons) addon.name,
      asset.note,
      store.categoryName(asset.categoryId),
      if (asset.isPriceless) tr('store.pricelessKeywords'),
      ...asset.tagIds.map(store.tagName),
    ].join(' ').toLowerCase().contains(q);
  }).toList();
  list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  return list;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('search preserves original joined matching and order after edits', () {
    for (final scale in [(5, 8), (24, 8), (80, 24), (240, 80)]) {
      final store = makeSearchStore(scale.$1, scale.$2);
      try {
        for (final query in queries) {
          store.query = query;
          for (final filter in [false, true]) {
            store.statusFilter = filter ? 'serving' : 'all';
            store.categoryFilter = filter ? 'c1' : 'all';
            store.taggedOnly = filter;
            store.targetedOnly = filter;
            expect(
              store.filteredAssets,
              orderedEquals(reference(store)),
              reason: 'size=${scale.$1} query=$query filter=$filter',
            );
          }
        }
        store.statusFilter = 'all';
        store.categoryFilter = 'all';
        store.taggedOnly = false;
        store.targetedOnly = false;
        store.statusFilter = 'custom:Custom Stage X';
        store.query = '备用键盘';
        expect(store.filteredAssets, orderedEquals(reference(store)));
        store.statusFilter = 'all';
        store.query = 'Rename-token';
        expect(store.filteredAssets, isEmpty);
        store.tags[0] = tag('t0', 'Rename-token', 0);
        store.categories[1] = cat('c0', 'Rename-token', 1);
        expect(store.filteredAssets, orderedEquals(reference(store)));
        if (scale.$1 >= 24) expect(store.filteredAssets, isNotEmpty);
      } finally {
        store.dispose();
      }
    }
  });
}
