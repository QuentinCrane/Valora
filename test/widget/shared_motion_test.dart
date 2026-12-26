import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';
import 'package:valora_assets/performance_dataset.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('cover zoom returns to the same asset without a native SDK', (
    tester,
  ) async {
    final store = _store();
    final asset = store.assets.first;
    await tester.pumpWidget(
      _pageHarness(store, AssetDetailPage(assetId: asset.id)),
    );
    await tester.pumpAndSettle();
    final source = find.byKey(const ValueKey('detail.coverZoom'));
    final start = tester.getRect(source);
    await tester.tap(source);
    await tester.pumpAndSettle();
    final preview = find.byKey(const ValueKey('detail.coverPreview'));
    expect(tester.getSize(preview).width, greaterThan(start.width));
    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(find.byType(AssetDetailPage), findsOneWidget);
    expect(tester.getRect(source), start);
  });

  for (final mode in HomeViewMode.values) {
    testWidgets('asset $mode opens and returns through its shared surface', (
      tester,
    ) async {
      final store = _store();
      final asset = store.assets.firstWhere((item) => !item.isPriceless);
      await tester.pumpWidget(_harness(store, _assetCard(mode, asset, store)));
      await tester.pump(const Duration(milliseconds: 400));

      final cover = find.byWidgetPredicate(
        (widget) =>
            widget is Hero && widget.tag == ValoraMotionTag('asset', asset.id),
      );
      final surface = _assetHero(asset.id, 'asset-surface');
      final surfaceFlight = find.byKey(
        ValueKey(ValoraMotionTag('asset-surface', asset.id)),
      );
      final surfaceStart = tester.getRect(surface);
      final start = tester.getRect(cover);
      final flight = find.byWidgetPredicate((widget) {
        if (widget is! ExcludeSemantics || widget.child is! FittedBox) {
          return false;
        }
        final child = (widget.child as FittedBox).child;
        return child is AssetIcon && child.asset.id == asset.id;
      });
      await tester.tapAt(
        tester.getTopLeft(find.byType(_assetType(mode))) + const Offset(30, 30),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final opening = tester.getRect(flight);
      expect(opening.width, greaterThan(start.width));
      expect(opening.width, lessThan(78));
      final surfaceOpening = tester.getRect(surfaceFlight);
      expect(surfaceOpening.width, greaterThan(surfaceStart.width));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(AssetDetailPage), findsOneWidget);
      expect(cover, findsOneWidget);
      final end = tester.getRect(cover);
      expect(end.width, 78);
      expect(flight, findsNothing);
      expect(surfaceFlight, findsNothing);
      final surfaceEnd = tester.getRect(surface);
      expect(surfaceOpening.width, lessThan(surfaceEnd.width));

      final route =
          ModalRoute.of(tester.element(find.byType(AssetDetailPage)))!
              as PageRoute<dynamic>;
      route.handleStartBackGesture(progress: 1);
      route.handleUpdateBackGestureProgress(progress: .55);
      await tester.pump();
      final returning = tester.getRect(flight);
      expect(returning.width, greaterThan(start.width));
      expect(returning.width, lessThan(end.width));
      final surfaceReturning = tester.getRect(surfaceFlight);
      expect(surfaceReturning.width, greaterThan(surfaceStart.width));
      expect(surfaceReturning.width, lessThan(surfaceEnd.width));
      route.handleCancelBackGesture();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(AssetDetailPage), findsOneWidget);
      expect(tester.getRect(cover), end);
      expect(tester.getRect(surface), surfaceEnd);

      route.handleStartBackGesture(progress: 1);
      route.handleUpdateBackGestureProgress(progress: .35);
      await tester.pump();
      route.handleCommitBackGesture();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(_assetType(mode)), findsOneWidget);
      expect(tester.getRect(cover), start);
      expect(tester.getRect(surface), surfaceStart);
      expect(flight, findsNothing);
      expect(surfaceFlight, findsNothing);
    });
  }

  testWidgets('sort page reveals the sticker-to-list motion on return', (
    tester,
  ) async {
    _sizeForHome(tester);
    final store = _store()..viewMode = HomeViewMode.sticker;
    addTearDown(store.dispose);
    await tester.pumpWidget(
      _pageHarness(store, const Scaffold(body: AssetHomePage())),
    );
    await tester.pumpAndSettle();

    final asset = store.filteredAssets.first;
    final cover = _assetHero(asset.id, 'asset');
    final secondCover = _assetHero(store.filteredAssets[1].id, 'asset');
    final surface = _assetHero(asset.id, 'asset-surface');
    final decoratedSurface = find.descendant(
      of: surface,
      matching: find.byType(DecoratedBox),
    );
    final stickerCover = tester.getRect(cover);
    final secondStickerCover = tester.getCenter(secondCover);
    final stickerSurface = tester.getCenter(decoratedSurface);
    final stickerWidth = _visualWidth(tester, decoratedSurface);
    await tester.tap(find.byTooltip(tr('home.sortAndDisplayStyle')));
    await tester.pumpAndSettle();
    final list = find.widgetWithText(ChoiceChip, tr('HomeViewMode.list'));
    await tester.tap(list);
    await tester.pumpAndSettle();
    expect(store.settings.defaultHomeViewMode, HomeViewMode.list);
    expect(tester.widget<ChoiceChip>(list).selected, isTrue);
    expect(find.byType(AssetListTileCard, skipOffstage: false), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, tr('common.done')));
    await tester.pump();
    // Skip the sheet's return and capture the first frame of the home reflow.
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(AssetListTileCard), findsWidgets);
    expect(tester.getRect(cover).center, stickerCover.center);
    expect(tester.getCenter(secondCover), secondStickerCover);
    expect(_visualWidth(tester, decoratedSurface), closeTo(stickerWidth, .01));

    await tester.pump(const Duration(milliseconds: 60));
    final movingCover = tester.getRect(cover);
    final movingWidth = _visualWidth(tester, decoratedSurface);
    expect(movingWidth, greaterThan(stickerWidth));
    expect(tester.getCenter(secondCover).dx, lessThan(secondStickerCover.dx));

    // Reverse while the new layout is still moving. The cover resumes at its
    // painted position rather than jumping to the end of the list layout.
    store.setViewMode(HomeViewMode.sticker);
    await tester.pump();
    expect(
      (tester.getRect(cover).center - movingCover.center).distance,
      lessThan(.01),
    );
    expect(_visualWidth(tester, decoratedSurface), closeTo(movingWidth, .01));
    await tester.pumpAndSettle();
    expect(tester.getRect(cover).center, stickerCover.center);
    expect(tester.getCenter(decoratedSurface), stickerSurface);
    expect(_visualWidth(tester, decoratedSurface), closeTo(stickerWidth, .01));
    expect(find.byType(AssetListTileCard), findsNothing);
  });

  testWidgets('home mode uses the final layout with system animations off', (
    tester,
  ) async {
    _sizeForHome(tester);
    final store = _store()..viewMode = HomeViewMode.sticker;
    addTearDown(store.dispose);
    await tester.pumpWidget(
      _pageHarness(
        store,
        const Scaffold(body: AssetHomePage()),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();
    final sticker = find.byType(AssetStickerChip).first;
    final stickerWidth = tester.getSize(sticker).width;

    store.setViewMode(HomeViewMode.list);
    await tester.pump();
    expect(find.byType(AssetStickerChip), findsNothing);
    final list = find.byType(AssetListTileCard).first;
    expect(tester.getSize(list).width, greaterThan(stickerWidth));
    expect(
      _assetHero(store.filteredAssets.first.id, 'asset-surface'),
      findsNothing,
    );
  });

  testWidgets('wish editing survives a cancelled shared return', (
    tester,
  ) async {
    final store = _store();
    final wish = store.wishes.first;
    await tester.pumpWidget(_harness(store, WishCard(wish: wish)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(
      tester.getTopLeft(find.byType(WishCard)) + const Offset(30, 30),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(WishEditorPage), findsOneWidget);

    final name = find.byType(TextFormField).first;
    await tester.enterText(name, 'changed without saving');
    final editableBefore = tester.state<EditableTextState>(
      find.descendant(of: name, matching: find.byType(EditableText)),
    );
    expect(editableBefore.widget.focusNode.hasFocus, isTrue);
    final route =
        ModalRoute.of(tester.element(find.byType(WishEditorPage)))!
            as PageRoute<dynamic>;
    route.handleStartBackGesture(progress: 1);
    route.handleUpdateBackGestureProgress(progress: .6);
    await tester.pump();
    route.handleCancelBackGesture();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('changed without saving'), findsOneWidget);
    final editableAfter = tester.state<EditableTextState>(
      find.descendant(of: name, matching: find.byType(EditableText)),
    );
    expect(identical(editableBefore, editableAfter), isTrue);
    expect(editableAfter.widget.focusNode.hasFocus, isTrue);

    route.handleStartBackGesture(progress: 1);
    route.handleUpdateBackGestureProgress(progress: .4);
    await tester.pump();
    route.handleCommitBackGesture();
    await tester.pumpAndSettle();
    expect(find.byType(WishEditorPage), findsNothing);
    expect(find.byType(WishCard), findsOneWidget);
    expect(store.wishes.first.name, wish.name);
  });

  testWidgets('asset editor opens and returns to the same detail', (
    tester,
  ) async {
    final store = _store();
    final asset = store.assets.firstWhere((item) => !item.isPriceless);
    await tester.pumpWidget(
      _harness(store, AssetGridCard(asset: asset, store: store)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(
      tester.getTopLeft(find.byType(AssetGridCard)) + const Offset(30, 30),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.byIcon(Icons.edit_rounded).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(AssetEditorPage), findsOneWidget);
    Navigator.of(tester.element(find.byType(AssetEditorPage))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(AssetDetailPage), findsOneWidget);
  });

  testWidgets('return remains usable if the source card disappears', (
    tester,
  ) async {
    final store = _store();
    final asset = store.assets.firstWhere((item) => !item.isPriceless);
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    await tester.pumpWidget(
      _harness(
        store,
        ValueListenableBuilder<bool>(
          valueListenable: visible,
          builder: (_, show, __) => show
              ? AssetGridCard(asset: asset, store: store)
              : const Text('Source removed'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(
      tester.getTopLeft(find.byType(AssetGridCard)) + const Offset(30, 30),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    visible.value = false;
    await tester.pump();
    Navigator.of(tester.element(find.byType(AssetDetailPage))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Source removed'), findsOneWidget);
  });

  testWidgets('quick return during the opening transition remains usable', (
    tester,
  ) async {
    final store = _store();
    final asset = store.assets.firstWhere((item) => !item.isPriceless);
    await tester.pumpWidget(
      _harness(store, AssetGridCard(asset: asset, store: store)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(
      tester.getTopLeft(find.byType(AssetGridCard)) + const Offset(30, 30),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    Navigator.of(tester.element(find.byType(AssetDetailPage))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(AssetGridCard), findsOneWidget);
  });

  testWidgets('chart opens its matching sheet and returns', (tester) async {
    final store = _store();
    var activated = false;
    await tester.pumpWidget(
      _harness(
        store,
        ChartPanel(
          title: 'Test trend',
          subtitle: 'Summary',
          onTap: (context) => appSheet(
            context,
            title: 'Trend details',
            subtitle: 'Details',
            child: TextButton(
              onPressed: () => activated = true,
              child: const Text('Chart explanation'),
            ),
          ),
          child: const SizedBox(height: 60),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Test trend'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    await tester.tap(find.text('Chart explanation'), warnIfMissed: false);
    expect(activated, isFalse);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Chart explanation'), findsOneWidget);
    await tester.tap(find.text('Chart explanation'));
    expect(activated, isTrue);
    Navigator.of(tester.element(find.text('Chart explanation'))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Test trend'), findsOneWidget);
  });

  for (final scenario in <String, void Function(BuildContext, AppStore)>{
    'service duration': showServiceDurationDetail,
    'daily cost ranking': showDailyCostRankingDetail,
    'value quadrant': showValueQuadrantDetail,
  }.entries) {
    testWidgets('${scenario.key} asset returns to the chart details', (
      tester,
    ) async {
      final store = _store();
      await tester.pumpWidget(
        _harness(
          store,
          ChartPanel(
            title: 'Source chart',
            subtitle: 'Summary',
            onTap: (context) => scenario.value(context, store),
            child: const SizedBox(height: 60),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Source chart'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      final row = find.byType(ListTile).first;
      expect(row, findsOneWidget);
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(AssetDetailPage), findsOneWidget);

      Navigator.of(tester.element(find.byType(AssetDetailPage))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(ListTile), findsWidgets);
      Navigator.of(tester.element(find.byType(ListTile).first)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Source chart'), findsOneWidget);
    });
  }

  testWidgets('asset metadata opens and returns without nesting Heroes', (
    tester,
  ) async {
    final store = _store();
    final asset = store.assets.firstWhere((item) => !item.isPriceless);
    await tester.pumpWidget(
      _harness(store, AssetGridCard(asset: asset, store: store)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final metadata = find.byType(HomeAssetMetaLine);
    final source = tester.widget<Hero>(
      find.descendant(of: metadata, matching: find.byType(Hero)),
    );
    expect(source.tag, isNot(ValoraMotionTag('asset', asset.id)));
    await tester.tap(metadata);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(tr('home.durationDetail')), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == source.tag,
      ),
      findsOneWidget,
    );
    Navigator.of(tester.element(find.text(tr('home.durationDetail')))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(AssetGridCard), findsOneWidget);
  });

  testWidgets('select field morphs into its options and applies a choice', (
    tester,
  ) async {
    final store = _store();
    var selected = 'first';
    await tester.pumpWidget(
      _harness(
        store,
        RoundedSelectField<String>(
          label: 'Choose value',
          value: selected,
          options: const [
            SelectOption(value: 'first', label: 'First option'),
            SelectOption(value: 'second', label: 'Second option'),
          ],
          onChanged: (value) => selected = value,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final source = find.ancestor(
      of: find.byType(RoundedSelectField<String>),
      matching: find.byType(Hero),
    );
    expect(source, findsNothing);
    final hero = find.descendant(
      of: find.byType(RoundedSelectField<String>),
      matching: find.byType(Hero),
    );
    final tag = tester.widget<Hero>(hero).tag;
    await tester.tap(find.byType(RoundedSelectField<String>));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      find.byWidgetPredicate((w) => w is Hero && w.tag == tag),
      findsOneWidget,
    );
    await tester.tap(find.text('Second option'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(selected, 'second');
    expect(find.byType(RoundedSelectField<String>), findsOneWidget);
  });

  testWidgets('home sort button opens its matching sheet and returns', (
    tester,
  ) async {
    final store = _store();
    await tester.pumpWidget(_harness(store, StatusAndViewRow(store: store)));
    await tester.pump(const Duration(milliseconds: 400));
    final button = find.byIcon(Icons.sort_rounded);
    final source = find.ancestor(of: button, matching: find.byType(Hero));
    final tag = tester.widget<Hero>(source).tag;
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(tr('home.sortAndDisplayStyle')), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is Hero && w.tag == tag),
      findsOneWidget,
    );
    Navigator.of(tester.element(find.text(tr('home.sortAndDisplayStyle'))))
        .pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byIcon(Icons.sort_rounded), findsOneWidget);
  });

  testWidgets('settings group and manager return to their tapped rows', (
    tester,
  ) async {
    final store = _store();
    setActiveLocale(
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    );
    await tester.pumpWidget(
      _pageHarness(store, const Scaffold(body: SettingsHomePage())),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final group = find.text(tr('settings.group.assets'));
    await tester.scrollUntilVisible(
      group,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(group);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      find.byWidgetPredicate((w) => w is SettingsHomePage && w.asSubPage),
      findsOneWidget,
    );
    final manager = find.text(tr('settings.categoryManage'));
    await tester.scrollUntilVisible(
      manager,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(manager);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(CategoryManager), findsOneWidget);
    final category = find.descendant(
      of: find.byType(CategoryManager),
      matching: find.text(store.categoryName(store.categories.first.id)),
    );
    await tester.scrollUntilVisible(
      category,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(category);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(tl('编辑分类')), findsWidgets);
    Navigator.of(tester.element(find.text(tl('编辑分类')).first)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(CategoryManager), findsOneWidget);
    Navigator.of(tester.element(find.text(tr('settings.categoryManage')).first))
        .pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      find.byWidgetPredicate((w) => w is SettingsHomePage && w.asSubPage),
      findsOneWidget,
    );
    Navigator.of(tester.element(find.byType(SettingsHomePage))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(tr('settings.dataBackup')), findsOneWidget);
  });

  testWidgets('compose category row opens and returns to the form', (
    tester,
  ) async {
    final store = _store();
    setActiveLocale(
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    );
    await tester.pumpWidget(
      _pageHarness(store, const ComposePage(initialTab: ComposeTab.asset)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextFormField).first, 'draft asset');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    final category = find.text(tr('compose.category'));
    await tester.scrollUntilVisible(
      category,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(category), alignment: .5);
    await tester.pump();
    await tester.tap(category);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(tr('compose.selectCategory')), findsOneWidget);
    Navigator.of(tester.element(find.text(tr('compose.selectCategory')))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(ComposePage), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('draft asset'),
      -180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('draft asset'), findsOneWidget);
  });

  for (final mode in [MotionMode.reduced, MotionMode.off]) {
    testWidgets('$mode does not create a shared flight', (tester) async {
      final store = _store();
      store.settings = store.settings.copyWith(motionMode: mode);
      final asset = store.assets.firstWhere((item) => !item.isPriceless);
      await tester.pumpWidget(
        _harness(store, AssetGridCard(asset: asset, store: store)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Hero &&
              widget.tag == ValoraMotionTag('asset', asset.id),
        ),
        findsNothing,
      );
      await tester.tapAt(
        tester.getTopLeft(find.byType(AssetGridCard)) + const Offset(30, 30),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(AssetDetailPage), findsOneWidget);
    });

    testWidgets('$mode keeps small selection controls usable', (tester) async {
      final store = _store();
      store.settings = store.settings.copyWith(motionMode: mode);
      var selected = 'first';
      await tester.pumpWidget(
        _harness(
          store,
          RoundedSelectField<String>(
            label: 'Choose value',
            value: selected,
            options: const [
              SelectOption(value: 'first', label: 'First option'),
              SelectOption(value: 'second', label: 'Second option'),
            ],
            onChanged: (value) => selected = value,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(Hero), findsNothing);
      await tester.tap(find.byType(RoundedSelectField<String>));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('Second option'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(selected, 'second');
    });
  }
}

AppStore _store() {
  final store = AppStore();
  store.importMap(
    ValoraPerformanceDataset(scale: ValoraBenchmarkScale.small)
        .toPersistedMap(),
  );
  store.settings = store.settings.copyWith(
    glassEffectMode: GlassEffectMode.classic,
    motionMode: MotionMode.full,
    onboardingCompleted: true,
  );
  return store;
}

Finder _assetHero(String id, String kind) => find.byWidgetPredicate(
  (widget) => widget is Hero && widget.tag == ValoraMotionTag(kind, id),
);

double _visualWidth(WidgetTester tester, Finder surface) =>
    (tester.getTopRight(surface) - tester.getTopLeft(surface)).distance;

void _sizeForHome(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(460, 1050);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Type _assetType(HomeViewMode mode) => switch (mode) {
  HomeViewMode.grid => AssetGridCard,
  HomeViewMode.list => AssetListTileCard,
  HomeViewMode.sticker => AssetStickerChip,
};

Widget _assetCard(HomeViewMode mode, Asset asset, AppStore store) =>
    switch (mode) {
      HomeViewMode.grid => AssetGridCard(asset: asset, store: store),
      HomeViewMode.list => AssetListTileCard(asset: asset, store: store),
      HomeViewMode.sticker => AssetStickerChip(asset: asset, store: store),
    };

Widget _harness(AppStore store, Widget child) => AppScope(
  store: store,
  child: MaterialApp(
    theme: buildAppTheme(Brightness.light),
    localizationsDelegates: const [
      AppLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('zh'), Locale('en')],
    home: Scaffold(
      body: Center(child: SizedBox(width: 320, height: 180, child: child)),
    ),
  ),
);

Widget _pageHarness(
  AppStore store,
  Widget child, {
  bool disableAnimations = false,
}) => AppScope(
  store: store,
  child: MaterialApp(
    locale: const Locale('zh'),
    theme: buildAppTheme(Brightness.light),
    localizationsDelegates: const [
      AppLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('zh'), Locale('en')],
    builder: disableAnimations
        ? (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          )
        : null,
    home: child,
  ),
);
