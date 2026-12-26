import 'dart:math' as math;

import 'package:valora_assets/main.dart';

Category cat(String id, String name, int index) => Category(
  id: id,
  name: name,
  icon: 'x',
  color: '0',
  sortOrder: index,
  createdAt: '',
  updatedAt: '',
);
Tag tag(String id, String name, int index) => Tag(
  id: id,
  name: name,
  color: '0',
  sortOrder: index,
  createdAt: '',
  updatedAt: '',
);
AppStore makeSearchStore(int n, int catalogSize) {
  final now = DateTime(2025, 6, 1);
  final categories = [
    cat('cat_digital', '数字设备', 0),
    for (var i = 0; i < catalogSize ~/ 3 + 1; i++)
      cat('c$i', ['办公', '耳机配件', '旅行', 'Daily life', 'Σ', '乙 丙'][i % 6], i + 1),
  ];
  categories.add(cat('c1', 'Duplicate should not match', 101));
  final tags = [
    for (var i = 0; i < catalogSize; i++)
      tag('t$i', ['通勤', '收藏', 'Speaker', '运动', 'Ος', 'α  β', '键盘'][i % 7], i),
  ];
  tags.add(tag('t0', 'Duplicate tag false hit', tags.length));
  final assets = <Asset>[];
  for (var i = 0; i < n; i++) {
    final pname = [
      '蓝牙耳机',
      'SPEAKER',
      '电子设备',
      'foo',
      'Σ',
      'ΟΣ',
      'ΟΣ\u0301',
      'e\u0301',
      '🌟配件',
      '日常记录',
      '  a ',
      'prefix\tTabbed',
      '\uD800',
  'Custom Stage',
  'Stage',
  '备用键盘',
  'X 备用键盘',
    ][i % 13];
    final note = [
      'Note about sound',
      '周末',
      '通勤计划',
      'bar',
      'σ',
      'ς',
      'x\u00a0y',
      '键盘',
      '旅游',
      '收藏清单',
    ][i % 10];
    final catId = i % 9 == 0
        ? null
        : i % 11 == 0
        ? 'missing-category'
        : i % 10 == 0
        ? 'cat_digital'
        : 'c${i % math.max(1, catalogSize ~/ 3)}';
    final tagIds = [
      for (var j = 0; j < i % 5; j++)
        i % 12 == 0 ? 'unknown-$j' : 't${(i * 7 + j) % catalogSize}',
    ];
    final purchase = now.subtract(Duration(days: i % 143));
    assets.add(
      Asset(
        id: 'asset-$i',
        name: pname,
        iconValue: 'x',
        valueMode: i % 11 == 0
            ? AssetValueMode.priceless
            : AssetValueMode.priced,
        price: (i % 77) * 12.5,
        purchaseDate: purchase,
        categoryId: catId,
        tagIds: tagIds,
        addons: [AddonItem(id: "a-$i", name: i.isEven ? "备用键盘" : "travel adapter", price: 2)],
        customStatus: i % 7 == 0 ? "Custom Stage X" : "",
        note: note,
        status: AssetStatus.values[i % 3],
        includeInTotal: true,
        includeInDailyCost: i % 13 != 0,
        retiredAt: now,
        soldAt: now,
        soldPrice: 10,
        targetMode: TargetMode.values[i % 4],
        targetDailyCost: 10,
        targetDate: now,
        targetCustomDays: 10,
        expiresAt: null,
        remindBeforeDays: null,
        createdAt: purchase,
        updatedAt: now.subtract(Duration(hours: i % 53)),
      ),
    );
  }
  final store = AppStore();
  store.assets.addAll(assets);
  store.categories.addAll(categories);
  store.tags.addAll(tags);
  store.sortMode = SortMode.recent;
  return store;
}

const queries = [
  '',
  '   ',
  '耳机',
  'SPEAKER',
  'speaker note',
  '通勤',
  '收藏',
  'unknown-1',
  'missing-category',
  '未分类',
  '未分类 无价',
  '數碼',
  '数码',
  'Duplicate should not match',
  'Duplicate tag false hit',
  'foo bar',
  'foo',
  'bar',
  'Ος',
  'οσ',
  'ος',
  'σ',
  'ς',
  '\u0301',
  '🌟',
  '\u00a0',
  '\t',
  'a  prefix',
  'α  β',
  '乙 丙',
  'Priceless',
  'Commute',
  'Digital',
  'Uncategorized',
  'ZZZZZ',
  '\uD800',
  'Custom Stage',
  'Stage',
  '备用键盘',
  'X 备用键盘',
];
