import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  testWidgets('wide navigation opens the wish composer from either entry',
      (tester) async {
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
    await tester.pumpWidget(AppScope(
      store: store,
      child: MaterialApp(
          theme: buildAppTheme(Brightness.dark), home: const ShellPage()),
    ));
    await tester.pumpAndSettle();
    final rail = find.byType(NavigationRail);
    expect(rail, findsOneWidget);
    await tester
        .tap(find.descendant(of: rail, matching: find.text(tr('dock.wishes'))));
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
      expect(tester.widget<ComposePage>(find.byType(ComposePage)).initialTab,
          ComposeTab.wish);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    for (final width in [390.0, 1000.0]) {
      tester.view.physicalSize = Size(width, 820);
      await tester.pumpAndSettle();
      final controller =
          tester.widget<PageView>(find.byType(PageView)).controller!;
      expect(controller.page, 1, reason: 'Wish tab at width $width');
      expect(find.widgetWithText(FilledButton, tr('wish.add')).hitTestable(),
          findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}
