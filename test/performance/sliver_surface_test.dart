import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sliver page builds only visible sections', (tester) async {
    final builtSections = <int>{};
    final sections = List<WidgetBuilder>.generate(
      100,
      (index) => (context) {
        builtSections.add(index);
        return SizedBox(height: 80, child: Text('section $index'));
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SliverPageFrame(
          scrollKey: const PageStorageKey<String>('sliver-test'),
          sections: sections,
        ),
      ),
    );

    expect(builtSections.length, lessThan(100));

    await tester.drag(find.byType(Scrollable), const Offset(0, -800));
    await tester.pump();

    expect(builtSections.length, lessThan(100));
    expect(find.text('section 99'), findsNothing);
  });

  testWidgets('sticker cards fit a narrow layout with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = AppStore();
    store.assets.addAll([
      for (var index = 0; index < 3; index++)
        Asset.fromMap({
          'id': 'long-name-$index',
          'name': 'Long equipment name with a second line',
          'price': 12345678,
          'purchaseDate': '2026-01-01',
        }),
    ]);
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: CustomScrollView(
              slivers: [AssetStickerGrid(assets: store.assets, store: store)],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final cards = find.byType(AssetStickerChip);
    expect(cards, findsAtLeastNWidgets(2));
    expect(tester.getSize(cards.first).width, greaterThan(250));
    expect(tester.takeException(), isNull);
  });
}
