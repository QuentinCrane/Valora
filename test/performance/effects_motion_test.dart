import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  group('motion tier resolution', () {
    test('keeps the three user-selected tiers distinct', () {
      expect(
        resolveValoraMotionTier(
          MotionMode.full,
          systemDisableAnimations: false,
        ),
        ValoraMotionTier.full,
      );
      expect(
        resolveValoraMotionTier(
          MotionMode.reduced,
          systemDisableAnimations: false,
        ),
        ValoraMotionTier.reduced,
      );
      expect(
        resolveValoraMotionTier(MotionMode.off, systemDisableAnimations: false),
        ValoraMotionTier.off,
      );
    });

    test('system reduced-motion preference has final say', () {
      expect(
        resolveValoraMotionTier(MotionMode.full, systemDisableAnimations: true),
        ValoraMotionTier.off,
      );
      expect(
        resolveValoraMotionTier(
          MotionMode.reduced,
          systemDisableAnimations: true,
        ),
        ValoraMotionTier.off,
      );
    });
  });

  test('motion setting survives persisted settings round trip', () {
    const settings = AppSettings(motionMode: MotionMode.reduced);
    final restored = AppSettings.fromMap(settings.toMap());
    expect(restored.motionMode, MotionMode.reduced);
  });

  testWidgets('motion off avoids scene glass and realtime capture', (
    tester,
  ) async {
    final store = AppStore()
      ..settings = const AppSettings(motionMode: MotionMode.off);
    await tester.pumpWidget(
      MaterialApp(
        home: AppScope(
          store: store,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: Builder(
              builder: (context) => Text(
                '${valoraUseSceneLiquidGlass(context)}|'
                '${valoraLiquidGlassRealtimeCapture(context)}',
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('false|false'), findsOneWidget);
  });

  testWidgets(
    'overview amounts retarget and settle immediately with system motion off',
    (tester) async {
      final store = AppStore();
      addTearDown(store.dispose);
      Widget app(double value, {bool disableAnimations = false}) => AppScope(
        store: store,
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: disableAnimations),
            child: Scaffold(
              body: RollingMoney(
                value: value,
                settings: store.settings,
                style: const TextStyle(fontSize: 20),
              ),
            ),
          ),
        ),
      );
      final number = find.descendant(
        of: find.byType(RollingMoney),
        matching: find.byType(Text),
      );

      await tester.pumpWidget(app(100));
      expect(tester.widget<Text>(number).data, money(100, store.settings));
      await tester.pumpWidget(app(300));
      await tester.pump(const Duration(milliseconds: 65));
      final partway = tester.widget<Text>(number).data;
      expect(
        partway,
        isNot(anyOf(money(100, store.settings), money(300, store.settings))),
      );

      await tester.pumpWidget(app(25));
      expect(tester.widget<Text>(number).data, partway);

      await tester.pumpWidget(app(25, disableAnimations: true));
      expect(tester.widget<Text>(number).data, money(25, store.settings));
    },
  );
}
