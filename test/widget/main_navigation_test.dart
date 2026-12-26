import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  testWidgets(
    'quick add expands from the phone dock and returns to its anchor',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 820);
      addTearDown(tester.view.reset);
      const native = MethodChannel('valora/native');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(native, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(native, null));
      final store = AppStore()
        ..settings = const AppSettings(
          motionMode: MotionMode.full,
          glassEffectMode: GlassEffectMode.classic,
          onboardingCompleted: true,
        );
      addTearDown(store.dispose);
      await tester.pumpWidget(
        AppScope(
          store: store,
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light),
            home: const ShellPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      const tag = ValoraMotionTag('compose', 'quick-add');
      final hero = find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == tag,
      );
      final flight = find.byKey(const ValueKey<Object>(tag));
      final start = tester.getRect(hero);
      final dock = tester.getRect(find.byType(LiquidDock));
      expect(dock.height, 64);
      expect(dock.bottom, 820 - 8);
      expect(start.center.dy, dock.center.dy);
      await tester.tap(find.byType(GlassAddButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 95));
      expect(flight, findsOneWidget);
      final midway = tester.getCenter(flight);
      expect(midway.dy, lessThan(start.center.dy));

      await tester.pumpAndSettle();
      expect(find.byType(ComposePage), findsOneWidget);
      final end = tester.getRect(hero);
      expect(midway.dy, greaterThan(end.center.dy));
      expect(flight, findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 95));
      expect(flight, findsOneWidget);
      await tester.pumpAndSettle();
      expect(tester.getRect(hero), start);
      expect(flight, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('wide navigation opens the wish composer from either entry', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 820);
    addTearDown(tester.view.reset);
    const native = MethodChannel('valora/native');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(native, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(native, null));

    final store = AppStore()
      ..settings = const AppSettings(
        motionMode: MotionMode.off,
        onboardingCompleted: true,
      );
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.dark),
          home: const ShellPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rail = find.byType(NavigationRail);
    expect(rail, findsOneWidget);
    await tester.tap(
      find.descendant(of: rail, matching: find.text(tr('dock.wishes'))),
    );
    await tester.pump();
    expect(tester.widget<PageView>(find.byType(PageView)).controller!.page, 1);
    await tester.tap(find.text(tr('wish.archived')));
    await tester.pumpAndSettle();
    expect(find.text(tr('wish.emptyArchive')), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, tr('wish.active')));
    await tester.pumpAndSettle();
    expect(store.wishShowArchived, isFalse);
    for (final trigger in [
      find.widgetWithText(FilledButton, tr('wish.add')),
      find.descendant(of: rail, matching: find.byTooltip(tr('common.add'))),
    ]) {
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(
        tester.widget<ComposePage>(find.byType(ComposePage)).initialTab,
        ComposeTab.wish,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    for (final width in [390.0, 1000.0]) {
      tester.view.physicalSize = Size(width, 820);
      await tester.pumpAndSettle();
      final controller = tester
          .widget<PageView>(find.byType(PageView))
          .controller!;
      expect(controller.page, 1, reason: 'Wish tab at width $width');
      expect(
        find.widgetWithText(FilledButton, tr('wish.add')).hitTestable(),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);
  });
}
