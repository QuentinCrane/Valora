import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('settings slider commits only after the drag ends', (
    tester,
  ) async {
    final committed = <double>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingSliderRow(
            icon: Icons.blur_on_rounded,
            iconBg: Colors.blue,
            label: 'Glass softness',
            description: 'Test value',
            value: .5,
            onChangeEnd: committed.add,
          ),
        ),
      ),
    );

    expect(find.text('50%'), findsOneWidget);
    final slider = find.byType(Slider);
    final theme = tester.widget<SliderTheme>(
      find.ancestor(of: slider, matching: find.byType(SliderTheme)).first,
    );
    expect(theme.data.thumbShape, isA<RoundSliderThumbShape>());
    expect(theme.data.activeTrackColor, kBrand);
    expect(theme.data.trackHeight, 8);
    expect(theme.data.tickMarkShape, SliderTickMarkShape.noTickMark);
    expect(tester.getSize(slider).height, greaterThanOrEqualTo(48));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(Slider)),
    );
    await gesture.moveBy(const Offset(80, 0));
    await tester.pump();
    expect(committed, isEmpty);
    final preview = tester.widget<Slider>(slider).value;
    expect(preview, greaterThan(.5));
    expect(find.text('${(preview * 100).round()}%'), findsOneWidget);

    await gesture.up();
    await tester.pump();
    expect(committed, hasLength(1));
    expect(committed.single, greaterThan(.5));
  });

  testWidgets('settings slider adjusts by one percent from the keyboard', (
    tester,
  ) async {
    final committed = <double>[];
    var value = .56;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setValue) => SettingSliderRow(
              icon: Icons.blur_on_rounded,
              iconBg: Colors.blue,
              label: 'Glass softness',
              description: 'Test value',
              value: value,
              onChangeEnd: (next) {
                committed.add(next);
                setValue(() => value = next);
              },
            ),
          ),
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('57%'), findsOneWidget);
    expect(committed, [.57]);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(find.text('56%'), findsOneWidget);
    expect(committed, [.57, .56]);
  });

  test('settings widget targets exclude unrelated display changes', () {
    const base = AppSettings();
    final themeTargets = widgetRefreshTargetsForSettings(
      base,
      base.copyWith(theme: ThemeSetting.dark),
    );
    expect(themeTargets, isEmpty);

    final currencyTargets = widgetRefreshTargetsForSettings(
      base,
      base.copyWith(currencyUnit: '\$'),
    );
    expect(
      currencyTargets,
      containsAll(const [
        WidgetRefreshTarget.total,
        WidgetRefreshTarget.daily,
        WidgetRefreshTarget.mini,
      ]),
    );
    expect(currencyTargets, hasLength(3));

    final retiredTargets = widgetRefreshTargetsForSettings(
      base,
      base.copyWith(includeRetiredInTotal: false),
    );
    expect(
      retiredTargets,
      containsAll(const [WidgetRefreshTarget.total, WidgetRefreshTarget.mini]),
    );
    expect(retiredTargets, hasLength(2));
  });
}
