import 'package:flutter_test/flutter_test.dart';

import '../../tooling/widget_payload_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'widget capped count matches complete leak and expiry display lists',
    () {
      final now = DateTime.now();
      for (final n in [0, 1, 5, 24, 80, 240, 1000]) {
        for (final profile in ['sparse', 'mixed', 'dense']) {
          for (final include in [false, true]) {
            final s = buildWidgetFixture(n, profile, now, include);
            try {
              for (final limit in [0, 1, 4, 5, 8, 99, 1000]) {
                expect(
                  s.dueSoonAssetCount(limit: limit),
                  s.dueSoonAssets(limit: limit).length,
                  reason: 'due $n $profile $limit',
                );
                expect(
                  s.walletLeakCount(limit: limit),
                  s.walletLeaks(limit: limit).length,
                  reason: 'leak $n $profile $limit',
                );
                expect(
                  s.walletLeakCount(
                    limit: limit,
                    averageDailyCost: s.getAverageDailyCost(),
                  ),
                  s.walletLeaks(limit: limit).length,
                );
              }
              expect(() => s.walletLeakCount(limit: -1), throwsArgumentError);
              expect(() => s.dueSoonAssetCount(limit: -1), throwsArgumentError);
              if (n == 1000 && profile == 'dense') {
                expect(s.dueSoonAssetCount(), 5);
                expect(s.walletLeakCount(), 99);
              }
            } finally {
              s.dispose();
            }
          }
        }
      }
    },
  );
}
