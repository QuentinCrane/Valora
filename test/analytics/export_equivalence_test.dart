import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

import '../../tooling/export_fixture.dart';

String referenceCsv(AppStore store) {
  String cell(String value) {
    var safe = value.replaceAll('"', '""');
    if (RegExp(r'^\s*[=+\-@]').hasMatch(safe)) safe = "'$safe";
    return '"$safe"';
  }

  final rows = <List<String>>[
    [
      tr('csv.name'),
      tr('csv.category'),
      tr('csv.price'),
      tr('csv.currentValue'),
      tr('csv.date'),
      tr('csv.status'),
      tr('csv.dailyCost'),
      tr('csv.tags'),
      tr('csv.note'),
    ],
    ...store.assets.map(
      (a) => [
        a.name,
        store.categoryName(a.categoryId),
        a.isPriceless ? '∞' : a.price.toStringAsFixed(2),
        a.isPriceless ? '∞' : a.assetValue.toStringAsFixed(2),
        dateText(a.purchaseDate),
        a.statusLabel,
        a.isPriceless
            ? tr('common.noDailyCost')
            : a.dailyCost.toStringAsFixed(2),
        a.tagIds.map(store.tagName).join('/'),
        a.note,
      ],
    ),
  ];
  return rows.map((r) => r.map(cell).join(',')).join('\n');
}

String referenceInline(String value) => value
    .replaceAll('\\', '\\\\')
    .replaceAll('|', '\\|')
    .replaceAll('`', '\\`')
    .replaceAll('*', '\\*')
    .replaceAll('_', '\\_')
    .replaceAll('[', '\\[')
    .replaceAll(']', '\\]')
    .replaceAll('\r', ' ')
    .replaceAll('\n', ' ');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('CSV bytes preserve local status labels, formula, quote and linebreak rules', () {
    for (final n in [0, 1, 5, 24, 80, 240, 1000]) {
      for (final mode in ['plain', 'heavy', 'security', 'fuzz']) {
        final s = makeExportFixture(
          n,
          mode,
          decimals: n % 3,
          thousands: n.isEven,
        );
        try {
          expect(buildAssetsCsv(s), referenceCsv(s), reason: '$n $mode');
        } finally {
          s.dispose();
        }
      }
    }
  });
  test(
    'Markdown inline encoding is identical for randomized Unicode and controls',
    () {
      final r = math.Random(1225);
      for (var i = 0; i < 12000; i++) {
        final text = randomValue(r, i % 103);
        expect(
          markdownInlineText(text),
          referenceInline(text),
          reason: 'case $i',
        );
      }
    },
  );
}
