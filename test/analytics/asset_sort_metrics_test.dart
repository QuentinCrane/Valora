import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

import '../../tooling/asset_sort_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('asset ordering preserves exact comparator including equal keys and filters', () {
    final now = DateTime.now();
    for (final size in [0, 1, 5, 24, 80, 240]) {
      final store = AppStore();
      store.assets.addAll(fixture(size, now));
      for (final mode in SortMode.values) {
        store.sortMode = mode;
        for (final filter in [false, true]) {
          store.query = filter ? 'asset 1' : '';
          store.categoryFilter = filter ? 'c1' : 'all';
          store.statusFilter = filter ? 'serving' : 'all';
          store.taggedOnly = filter;
          store.targetedOnly = filter;
          final expected = store.assets
              .where(
                (a) =>
                    !filter ||
                    (a.name.contains('asset 1') &&
                        a.categoryId == 'c1' &&
                        a.status == AssetStatus.serving &&
                        a.tagIds.isNotEmpty &&
                        a.targetMode != TargetMode.none),
              )
              .toList();
          expected.sort(
            (a, b) => switch (mode) {
              SortMode.dailyCost =>
                b.dailyCostAt(now).compareTo(a.dailyCostAt(now)),
              SortMode.price => b.totalDisplayValue.compareTo(
                a.totalDisplayValue,
              ),
              SortMode.days =>
                b.serviceDaysAt(now).compareTo(a.serviceDaysAt(now)),
              SortMode.recent => b.updatedAt.compareTo(a.updatedAt),
            },
          );
          expect(
            store.filteredAssets,
            orderedEquals(expected),
            reason: 'size=$size mode=$mode filter=$filter',
          );
        }
      }
    }
  });
}
