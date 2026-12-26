import 'package:valora_assets/main.dart';

Tag buildTag(String id, String value, int order) => Tag(
  id: id,
  name: value,
  color: '0',
  sortOrder: order,
  createdAt: '',
  updatedAt: '',
);
AppStore buildWidgetFixture(
  int size,
  String profile,
  DateTime now,
  bool includeRetired,
) {
  final tags = [
    buildTag('idle', '闲置', 0),
    buildTag('idle-en', 'Idle', 1),
    buildTag('work', '工作', 2),
    buildTag('duplicate', '闲置', 3),
    buildTag('duplicate', '工作', 4),
  ];
  final assets = <Asset>[];
  for (var i = 0; i < size; i++) {
    final sparse = profile == 'sparse';
    final dense = profile == 'dense';
    final purchase = sparse
        ? now.subtract(const Duration(days: 60))
        : now.subtract(Duration(days: i % 210 - 2));
    final statuses = sparse
        ? AssetStatus.serving
        : dense
        ? AssetStatus.retired
        : AssetStatus.values[i % AssetStatus.values.length];
    final expiry = sparse
        ? null
        : dense
        ? now.add(Duration(hours: i % 5 + 1))
        : i % 6 == 0
        ? null
        : now.add(
            Duration(
              hours: [-50, -25, -23, -1, 0, 1, 24, 167, 169, 192, 216][i % 11],
              minutes: 17,
            ),
          );
    final target = sparse ? TargetMode.none : TargetMode.values[i % 4];
    assets.add(
      Asset(
        id: 'asset-$i',
        name: 'asset $i',
        iconValue: 'x',
        valueMode: !sparse && i % 17 == 0
            ? AssetValueMode.priceless
            : AssetValueMode.priced,
        price: sparse ? 100 : ((i % 31) * 17.25 + 1),
        purchaseDate: purchase,
        categoryId: null,
        tagIds: sparse
            ? ['work']
            : i % 7 == 0
            ? ['duplicate', 'unknown-idle']
            : i % 3 == 0
            ? ['idle']
            : i % 5 == 0
            ? ['idle-en']
            : ['work'],
        addons: sparse
            ? []
            : [
                for (var j = 0; j < i % 3; j++)
                  AddonItem(
                    id: 'a$j',
                    name: 'add',
                    price: j * 5.5,
                    purchaseDate: purchase,
                    followParentPurchaseDate: j == 0,
                    includeInTotal: j != 1,
                    includeInDailyCost: j != 2,
                  ),
              ],
        note: '',
        status: statuses,
        includeInTotal: sparse || i % 11 != 0,
        includeInDailyCost: sparse || i % 13 != 0,
        retiredAt: statuses == AssetStatus.retired
            ? now.subtract(Duration(days: i % 9))
            : null,
        soldAt: statuses == AssetStatus.sold
            ? now.subtract(Duration(days: i % 13))
            : null,
        soldPrice: statuses == AssetStatus.sold ? (i % 17) * 11.0 : null,
        targetMode: target,
        targetDailyCost: i % 5 == 0 ? null : 3.0,
        targetDate: target == TargetMode.date
            ? now.add(Duration(days: i % 12 - 6))
            : null,
        targetCustomDays: i % 8 == 0 ? null : 30,
        expiresAt: expiry,
        remindBeforeDays: i % 5 == 0 ? null : [0, 1, 7, -1][i % 4],
        createdAt: purchase,
        updatedAt: purchase,
      ),
    );
  }
  final store = AppStore();
  store.assets.addAll(assets);
  store.tags.addAll(tags);
  store.settings = store.settings.copyWith(
    includeRetiredInTotal: includeRetired,
    currencyUnit: '¥',
  );
  store.wishes.addAll([
    for (var i = 0; i < size ~/ 17; i++)
      Wish(
        id: 'wish-$i',
        name: 'wish $i',
        iconValue: 'x',
        expectedPrice: 20,
        note: '',
        categoryId: null,
        tagIds: [],
        archived: i % 3 == 0,
        convertedAt: null,
        convertedAssetId: null,
        addons: [],
        createdAt: now,
        updatedAt: now,
      ),
  ]);
  store.snapshots.addAll([
    for (var i = 0; i < 3; i++)
      SnapshotRecord(
        id: 'snap-$i',
        label: 'test',
        payload: '{}',
        createdAt: now,
      ),
  ]);
  return store;
}
