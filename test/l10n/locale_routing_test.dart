import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/l10n/generated/valora_localizations.dart';
import 'package:valora_assets/main.dart';

const _supportedLocales = <Locale>[
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  Locale('en'),
];

void main() {
  tearDown(() {
    setActiveLocale(
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    );
  });

  test('system locales resolve to the matching generated locale', () {
    final zhCn = resolveAppLocale(const Locale('zh', 'CN'), _supportedLocales);
    expect(zhCn.scriptCode, 'Hans');
    expect(tr('app.name'), '值谱');
    expect(tr('language.zhHant'), '繁体中文');

    final zhTw = resolveAppLocale(const Locale('zh', 'TW'), _supportedLocales);
    expect(zhTw.scriptCode, 'Hant');
    expect(tr('language.zhHant'), '繁體中文');

    final english = resolveAppLocale(
      const Locale('en', 'US'),
      _supportedLocales,
    );
    expect(english.languageCode, 'en');
    expect(tr('app.name'), 'Valora');
    expect(tr('language.zhHans'), 'Simplified Chinese');
    expect(tl('千位分隔'), 'Thousands separator');
  });

  test('explicit language settings persist stable locale codes', () {
    expect(AppLanguageSetting.zhHans.locale?.scriptCode, 'Hans');
    expect(AppLanguageSetting.zhHant.locale?.scriptCode, 'Hant');
    expect(AppLanguageSetting.en.locale, const Locale('en'));
    expect(AppLanguageSettingX.fromValue('zhHans'), AppLanguageSetting.zhHans);
    expect(AppLanguageSettingX.fromValue('unknown'), AppLanguageSetting.system);
  });

  test('application name follows its requested locale independently', () {
    setActiveLocale(const Locale('en'));
    expect(localizedAppName(const Locale('zh', 'CN')), '值谱');
    expect(localizedAppName(const Locale('zh', 'TW')), '值譜');
    expect(localizedAppName(const Locale('en')), 'Valora');
  });

  test('generated localization classes expose all three locale variants', () {
    final hans = lookupValoraLocalizations(
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    );
    final hant = lookupValoraLocalizations(
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    );
    final english = lookupValoraLocalizations(const Locale('en'));

    expect(hans.message_app_name, '值谱');
    expect(hant.message_app_name, '值譜');
    expect(english.message_app_name, 'Valora');
    expect(hans.message_time_day, isNotEmpty);
    expect(hant.message_time_day, isNotEmpty);
    expect(english.message_time_day, isNotEmpty);
  });

  test(
    'date and user-configured currency formatting stay stable by locale',
    () {
      final settings = AppSettings(
        currencyUnit: '¥',
        decimalPlaces: 2,
        useThousandsSeparator: true,
      );
      for (final locale in _supportedLocales) {
        setActiveLocale(locale);
        expect(dateText(DateTime(2026, 8, 13)), '2026-08-13');
        expect(money(1234567.8, settings), '¥1,234,567.80');
        expect(tr('time.day'), isNotEmpty);
      }
    },
  );

  testWidgets('three-language selector fits a 320dp width', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    final store = AppStore();
    store.settings = store.settings.copyWith(
      language: AppLanguageSetting.zhHans,
      motionMode: MotionMode.off,
    );
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(home: const Scaffold(body: SettingsHomePage())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('settings.appearanceInteraction')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('settings.language')));
    await tester.pumpAndSettle();

    final options = find.byType(PopupMenuItem<AppLanguageSetting>);
    expect(options, findsNWidgets(AppLanguageSetting.values.length));
    for (final element in options.evaluate()) {
      final rect = tester.getRect(find.byWidget(element.widget));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320));
    }

    await tester.tap(
      find.widgetWithText(
        PopupMenuItem<AppLanguageSetting>,
        AppLanguageSetting.zhHant.label,
      ),
    );
    await tester.pumpAndSettle();
    expect(store.settings.language, AppLanguageSetting.zhHant);
    expect(options, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
