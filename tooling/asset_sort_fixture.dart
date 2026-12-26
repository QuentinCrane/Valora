import 'dart:math' as math;

import 'package:valora_assets/main.dart';

Asset makeAsset(int i, DateTime today) {
  final rand = math.Random(i * 73 + 11);
  final purchase = today.subtract(Duration(days: rand.nextInt(50) - 3));
  return Asset(
    id: 'id-$i',
    name: 'asset ${i % 13}',
    iconValue: 'x',
    valueMode: i % 17 == 0 ? AssetValueMode.priceless : AssetValueMode.priced,
    price: i % 11 == 0 ? 0 : rand.nextInt(70) * 11.25,
    purchaseDate: purchase,
    categoryId: i % 7 == 0 ? null : 'c${i % 3}',
    tagIds: i % 5 == 0 ? [] : ['t${i % 4}'],
    addons: [
      for (var j = 0; j < i % 8; j++)
        AddonItem(
          id: 'p-$j',
          name: 'addon',
          price: (i % 8 + j) * 3.75,
          purchaseDate: i % 2 == 0
              ? purchase
              : today.add(Duration(days: j - 3)),
          followParentPurchaseDate: j % 5 == 0,
          includeInDailyCost: j % 3 != 1,
          includeInTotal: j % 4 != 1,
        ),
    ],
    note: 'note ${i % 8}',
    status: AssetStatus.values[i % AssetStatus.values.length],
    includeInTotal: i % 9 != 0,
    includeInDailyCost: i % 13 != 0,
    retiredAt: today.subtract(Duration(days: i % 5)),
    soldAt: today.subtract(Duration(days: i % 5)),
    soldPrice: rand.nextInt(1100).toDouble(),
    targetMode: TargetMode.values[i % 4],
    targetDailyCost: 12,
    targetDate: today,
    targetCustomDays: 10,
    expiresAt: null,
    remindBeforeDays: null,
    createdAt: purchase,
    updatedAt: purchase,
  );
}

List<Asset> fixture(int n, DateTime today) {
  final assets = [for (var i = 0; i < n; i++) makeAsset(i, today)];
  if (n > 10) assets[n - 1] = assets[3];
  return assets;
}
