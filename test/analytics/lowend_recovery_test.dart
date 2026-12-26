import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

Asset fixtureAsset(int i, DateTime day) => Asset(
  id: 'asset-$i',
  name: 'Synthetic asset $i',
  iconValue: 'asset',
  price: 1200 + i * 13.0,
  purchaseDate: day.subtract(Duration(days: 360 - i % 120)),
  categoryId: null,
  tagIds: const [],
  addons: const [],
  note: '',
  status: AssetStatus.serving,
  valueMode: i % 13 == 0 ? AssetValueMode.priceless : AssetValueMode.priced,
  includeInTotal: true,
  includeInDailyCost: i % 17 != 0,
  retiredAt: null,
  soldAt: null,
  soldPrice: null,
  targetMode: TargetMode.none,
  targetDailyCost: null,
  targetDate: null,
  targetCustomDays: null,
  expiresAt: null,
  remindBeforeDays: null,
  createdAt: day,
  updatedAt: day,
);

AppStore fixture(int n, int records) {
  final day = DateTime.now();
  return AppStore()
    ..assets.addAll(List.generate(n, (i) => fixtureAsset(i, day)))
    ..recoveryRecords.addAll(
      List.generate(
        records,
        (i) => ValueRecoveryRecord(
          id: 'recovery-$i',
          title: 'Synthetic recovery',
          assetIds: i % 11 == 0
              ? const []
              : [
                  'asset-${i % n}',
                  'asset-${(i * 5 + 3) % n}',
                  'asset-${(i * 5 + 3) % n}',
                  'unknown-id',
                ],
          amount: i % 19 == 0 ? -25 : (13.2 + i % 30),
          date: day.subtract(Duration(days: 350 - i % 400)),
          note: '',
          createdAt: day,
          updatedAt: day,
        ),
      ),
    );
}

double reference(AppStore store, String id, DateTime day) {
  var result = 0.0;
  for (final record in store.recoveryRecords) {
    if (dateOnly(record.date).isAfter(dateOnly(day))) continue;
    final eligible = record.assetIds
        .where((id) => store.assets.any((a) => a.id == id && !a.isPriceless))
        .toList();
    if (eligible.contains(id))
      result += math.max(record.amount, 0) / math.max(eligible.length, 1);
  }
  return result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'recovery and trend retain exact allocation, date and duplicate semantics',
    () {
      final s = fixture(50, 70);
      for (var d = 0; d <= 360; d += 40) {
        final day = DateTime.now().subtract(Duration(days: d));
        for (final asset in s.assets) {
          expect(
            s.getAssetRecoveryIncomeAt(asset.id, day),
            reference(s, asset.id, day),
          );
        }
      }
      final start = dateOnly(
        s.assets
            .where((a) => !a.isPriceless && a.includeInDailyCost)
            .map((a) => a.purchaseDate)
            .reduce((a, b) => a.isBefore(b) ? a : b),
      );
      final today = dateOnly(DateTime.now());
      final total = dateEpochDay(today) - dateEpochDay(start);
      final sorted =
          s.assets.where((a) => !a.isPriceless && a.includeInDailyCost).toList()
            ..sort((a, b) => a.purchaseDate.compareTo(b.purchaseDate));
      final segments = 8;
      final actual = s.dailyCostTrend(segments: segments);
      for (var i = 0; i < segments; i++) {
        final day = DateTime(
          start.year,
          start.month,
          start.day + (total * i / (segments - 1)).round(),
        );
        final eligible = sorted
            .where((a) => !dateOnly(a.purchaseDate).isAfter(day))
            .toList();
        final average =
            eligible.fold(
              0.0,
              (sum, a) =>
                  sum + a.dailyCostAt(day, recovered: reference(s, a.id, day)),
            ) /
            eligible.length;
        expect(actual[i].label, '${day.month}/${day.day}');
        expect(actual[i].value, average);
      }
      final first = s.assets.firstWhere((a) => !a.isPriceless);
      final before = s.getAssetRecoveryIncome(first.id);
      s.recoveryRecords.add(
        ValueRecoveryRecord(
          id: 'extra',
          title: 'extra',
          assetIds: [first.id],
          amount: 20,
          date: today,
          note: '',
          createdAt: today,
          updatedAt: today,
        ),
      );
      expect(s.getAssetRecoveryIncome(first.id), before + 20);
      s.assets.remove(first);
      expect(s.getAssetRecoveryIncome(first.id), 0);
    },
  );

  test('low-end CPU workload: same actual Dart API before and after', () {
    for (final size in [16, 32]) {
      final s = fixture(size, size ~/ 2);
      for (var i = 0; i < 2; i++) {
        s.dailyCostTrend();
        s.getLifecycleNetConsumption();
      }
      final trend = <int>[], totals = <int>[], snapshot = <int>[];
      var checksum = 0.0;
      for (var i = 0; i < 5; i++) {
        var sw = Stopwatch()..start();
        checksum += s.dailyCostTrend().last.value;
        sw.stop();
        trend.add(sw.elapsedMicroseconds);
        sw = Stopwatch()..start();
        checksum += s.getLifecycleNetConsumption();
        sw.stop();
        totals.add(sw.elapsedMicroseconds);
        final copy = fixture(size, size ~/ 2);
        sw = Stopwatch()..start();
        checksum += copy.analyticsSnapshot.dailyCostTrend.last.value;
        sw.stop();
        snapshot.add(sw.elapsedMicroseconds);
      }
      expect(checksum.isFinite, isTrue);
      print(
        'VALORA_CPU size=$size trend_us=$trend net_us=$totals cold_snapshot_us=$snapshot checksum=$checksum',
      );
    }
  });
}
