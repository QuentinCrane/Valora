import 'dart:math' as math;

import 'package:valora_assets/main.dart';

const securityCases = [
  '',
  '=1+1',
  '+SUM(A1)',
  '-2',
  '@HYPERLINK("url")',
  ' =42',
  '\t=42',
  '\n=42',
  '\r\n=42',
  '\u00a0=42',
  '\u2003=42',
  '\u200b=42',
  '\ufeff=42',
  '"=42',
  '  "=42',
  '\'=42',
  'normal',
  'a,b',
  'a"b',
  'a\nb',
  'a\r\nb',
  '反斜杠\\ | \x60 * _ [ ]',
  '嵌入中文和😀',
  '\uD800',
  '=1,2,"quoted"\nnext',
  '  \u202f@x',
  '   +1',
  '\u000b-9',
];
const atoms = [
  '',
  'a',
  'B',
  '中',
  '文',
  '😀',
  '\u0301',
  '\u00a0',
  '\u200b',
  '\ufeff',
  '\\',
  '|',
  '\x60',
  '*',
  '_',
  '[',
  ']',
  '\r',
  '\n',
  '\t',
  '"',
  ',',
  '=',
  '+',
  '-',
  '@',
  '\u0000',
  '\uD800',
  '\uDC00',
  ' ',
];
String randomValue(math.Random r, int count) =>
    [for (var j = 0; j < count; j++) atoms[r.nextInt(atoms.length)]].join();
Category makeCat(String id, String name, int index) => Category(
  id: id,
  name: name,
  icon: 'x',
  color: '0',
  sortOrder: index,
  createdAt: '',
  updatedAt: '',
);
Tag makeTag(String id, String name, int index) => Tag(
  id: id,
  name: name,
  color: '0',
  sortOrder: index,
  createdAt: '',
  updatedAt: '',
);
AppStore makeExportFixture(
  int count,
  String mode, {
  int decimals = 2,
  bool thousands = true,
}) {
  final now = DateTime.now();
  final assets = <Asset>[];
  final categories = [
    makeCat('cat_digital', '数码', 0),
    for (var i = 0; i < 24; i++)
      makeCat('c$i', mode == 'heavy' ? '类\\别 | [财务] _$i' : '类$i', i + 1),
    makeCat('c1', 'duplicate should not match', 25),
  ];
  final tags = [
    for (var i = 0; i < 45; i++)
      makeTag(
        't$i',
        i == 0
            ? '闲置'
            : mode == 'heavy'
            ? 'Tag\\|_[$i]'
            : 'tag$i',
        i,
      ),
    makeTag('t1', 'duplicate should not match', 46),
  ];
  final rng = math.Random(1234);
  for (var i = 0; i < count; i++) {
    final purchase = now.subtract(Duration(days: i % 300 - 6));
    final status = AssetStatus.values[i % AssetStatus.values.length];
    final security = mode == 'security';
    final fuzz = mode == 'fuzz';
    final heavy = mode == 'heavy';
    final wide = mode == 'wide';
    final name = security
        ? 'Case $i'
        : fuzz
        ? randomValue(rng, 1 + i % 34)
        : heavy
        ? '设备\\ | \x60*_[$i]'
        : '资产 $i';
    final note = security
        ? securityCases[i % securityCases.length]
        : fuzz
        ? randomValue(rng, 2 + i % 51)
        : wide
        ? List.filled(
            16,
            'Long note for asset $i, quote "x", line\nsecond, 中文',
          ).join(' ')
        : heavy
        ? '=Formula("quoted", $i)\\ | * [fragment] \n第二行'
        : i % 3 == 0
        ? 'short memo'
        : '';
    final icon = heavy ? 'icon\\_[$i]|' : '📦';
    final price = [0.0, 1250.25, 1e21, -12.5, 100.75, 0.001, 99882.45][i % 7];
    assets.add(
      Asset(
        id: 'asset-$i',
        name: name,
        iconValue: icon,
        valueMode: i % 13 == 0
            ? AssetValueMode.priceless
            : AssetValueMode.priced,
        price: price,
        purchaseDate: purchase,
        categoryId: i % 7 == 0
            ? null
            : i % 11 == 0
            ? 'missing'
            : i % 13 == 0
            ? 'cat_digital'
            : 'c${i % 24}',
        tagIds: i % 6 == 0 ? [] : ['t${i % 45}', 't${(i + 2) % 45}', 'unknown'],
        addons: [
          for (var j = 0; j < i % 3; j++)
            AddonItem(
              id: 'addon-$j',
              name: 'addon',
              price: j * 5.5,
              purchaseDate: purchase,
              followParentPurchaseDate: j == 0,
              includeInTotal: j != 1,
              includeInDailyCost: j != 2,
            ),
        ],
        note: note,
        status: status,
        customStatus: security
            ? (i % 5 == 0
                  ? "=status"
                  : i % 5 == 1
                  ? "@status"
                  : "")
            : i % 7 == 0
            ? "Custom | [state] "
            : "",
        includeInTotal: i % 19 != 0,
        includeInDailyCost: i % 17 != 0,
        retiredAt: status.usesEndDate
            ? now.subtract(Duration(days: i % 13))
            : null,
        soldAt: status == AssetStatus.sold
            ? now.subtract(Duration(days: i % 9))
            : null,
        soldPrice: status == AssetStatus.sold ? i % 21 * 6.5 : null,
        targetMode: TargetMode.values[i % 4],
        targetDailyCost: 5,
        targetDate: now.add(Duration(days: i % 19)),
        targetCustomDays: 30,
        expiresAt: i % 6 == 0 ? null : now.add(Duration(days: i % 10)),
        remindBeforeDays: 5,
        createdAt: purchase,
        updatedAt: purchase,
      ),
    );
  }
  final store = AppStore();
  store.assets.addAll(assets);
  store.categories.addAll(categories);
  store.tags.addAll(tags);
  store.settings = store.settings.copyWith(
    currencyUnit: '¥',
    decimalPlaces: decimals,
    useThousandsSeparator: thousands,
    includeRetiredInTotal: true,
  );
  store.wishes.addAll([
    for (var i = 0; i < count ~/ 19; i++)
      Wish(
        id: 'wish-' + i.toString(),
        name: 'wish',
        iconValue: 'x',
        expectedPrice: 20,
        note: '',
        categoryId: null,
        tagIds: [],
        archived: i % 2 == 0,
        convertedAt: null,
        convertedAssetId: null,
        addons: [],
        createdAt: now,
        updatedAt: now,
      ),
  ]);
  return store;
}
