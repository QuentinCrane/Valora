import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

import '../../tooling/average_fixture.dart';

double reference(Iterable<Asset> assets, DateTime now) {
  final vals = [
    for (final a in assets)
      if (!a.isPriceless && a.includeInDailyCost) a.dailyCostAt(now),
  ];
  if (vals.isEmpty) return 0;
  var sum = 0.0;
  bool allFinite = true;
  for (final v in vals) {
    sum += v;
    allFinite = allFinite && v.isFinite;
  }
  if (sum.isFinite || !allFinite) return sum / vals.length;
  var scaled = 0.0;
  for (final v in vals) {
    scaled += v / vals.length;
  }
  return scaled;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('average retains original finite/nonfinite/overflow and eligibility semantics', () {
    final now = DateTime.now();
    for (final n in [0, 1, 2, 5, 24, 80, 240, 1000]) {
      for (final mode in ['mixed', 'ineligible', 'overflow', 'nonFinite']) {
        final s = AppStore();
        s.assets.addAll(averageFixture(n, now, mode));
        try {
          final expected = reference(s.assets, now),
              actual = s.getAverageDailyCost();
          if (expected.isNaN) {
            expect(actual.isNaN, isTrue);
          } else {
            expect(actual, expected, reason: '$n $mode');
          }
          if (n == 2 && mode == 'overflow') expect(actual.isFinite, isTrue);
        } finally {
          s.dispose();
        }
      }
    }
  });
}
