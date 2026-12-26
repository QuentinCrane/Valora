import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  testWidgets('keyboard animation keeps the app and covered pages stable', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    tester.view.padding = tester.view.viewPadding;
    addTearDown(tester.view.reset);
    final asset = Asset.fromMap({
      'id': 'camera',
      'name': 'Camera',
      'price': 100,
      'purchaseDateYmd': '2026-01-10',
    });
    final seed = AppStore()
      ..assets.add(asset)
      ..settings = const AppSettings(
        language: AppLanguageSetting.zhHans,
        welcomeCompleted: true,
        onboardingCompleted: true,
      );
    var data = seed.exportJson();
    seed.dispose();
    const storage = MethodChannel('valora/local_store');
    const native = MethodChannel('valora/native');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(native, (_) async => null);
    messenger.setMockMethodCallHandler(storage, (call) async {
      if (call.method == 'saveJson') data = call.arguments['json'] as String;
      if (call.method == 'loadJson') return data;
      return true;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(storage, null);
      messenger.setMockMethodCallHandler(native, null);
    });

    Future<void> settleRoute() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
    }

    await tester.pumpWidget(const ValoraApp());
    await settleRoute();
    final dock = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is TutorialTargetAnchor && w.id == 'shell.dock',
      ),
    );
    final add = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is TutorialTargetAnchor && w.id == 'shell.addButton',
      ),
    );
    expect(dock.height, 64);
    expect(dock.bottom, 844 - 24 - 8);
    expect(add.center.dy, dock.center.dy);
    final navigator = Navigator.of(tester.element(find.byType(ShellPage)));
    navigator.push(softRoute(AssetDetailPage(assetId: asset.id)));
    await settleRoute();
    await tester.tap(find.byIcon(Icons.edit_rounded).first);
    await settleRoute();
    final name = find.byType(TextFormField).first;
    await tester.enterText(name, 'Draft');
    await tester.pump(const Duration(milliseconds: 300));

    final counts = <Type, int>{};
    final previous = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, _) {
      counts.update(
        element.widget.runtimeType,
        (n) => n + 1,
        ifAbsent: () => 1,
      );
    };
    addTearDown(() => debugOnRebuildDirtyWidget = previous);
    for (final height in [40, 110, 185, 255, 310, 330, 270, 170, 70, 0]) {
      tester.view.padding = FakeViewPadding(
        top: 24,
        bottom: height == 0 ? 24 : 0,
      );
      tester.view.viewInsets = FakeViewPadding(bottom: height.toDouble());
      await tester.pump(const Duration(milliseconds: 16));
      final save = find.byType(ValoraGlassSaveContent);
      expect(tester.getBottomRight(save).dy, lessThanOrEqualTo(844 - height));
    }
    debugOnRebuildDirtyWidget = previous;
    for (final type in [
      MaterialApp,
      ShellPage,
      AssetDetailPage,
      AssetGridCard,
    ]) {
      expect(counts[type] ?? 0, 0, reason: '$type rebuilt on keyboard resize');
    }
    expect(find.text('Draft'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
