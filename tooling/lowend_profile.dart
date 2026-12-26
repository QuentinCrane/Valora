// Standalone Android profile target, synthetic records only. No native storage or credentials.
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:valora_assets/main.dart';
Asset fixtureAsset(int i, DateTime day) => Asset(
      id: 'asset-$i', name: 'Synthetic asset $i', iconValue: 'asset',
      price: 1200 + i * 13.0, purchaseDate: day.subtract(Duration(days: 360 - i % 120)),
      categoryId: null, tagIds: const [], addons: const [], note: '',
      status: AssetStatus.serving, valueMode: i % 13 == 0 ? AssetValueMode.priceless : AssetValueMode.priced,
      includeInTotal: true, includeInDailyCost: i % 17 != 0, retiredAt: null,
      soldAt: null, soldPrice: null, targetMode: TargetMode.none, targetDailyCost: null,
      targetDate: null, targetCustomDays: null, expiresAt: null, remindBeforeDays: null,
      createdAt: day, updatedAt: day);

AppStore fixture(int n, int records) {
  final day = DateTime.now();
  return AppStore()
    ..assets.addAll(List.generate(n, (i) => fixtureAsset(i, day)))
    ..recoveryRecords.addAll(List.generate(records, (i) => ValueRecoveryRecord(
      id: 'recovery-$i', title: 'Synthetic recovery',
      assetIds: i % 11 == 0 ? const [] : ['asset-${i % n}', 'asset-${(i*5+3)%n}', 'asset-${(i*5+3)%n}', 'unknown-id'],
      amount: i % 19 == 0 ? -25 : (13.2 + i % 30),
      date: day.subtract(Duration(days: 350 - i % 400)), note: '',
      createdAt: day, updatedAt: day)));
}


int percentile(List<int> values, double q) {
  final sorted = [...values]..sort();
  return sorted.isEmpty ? 0 : sorted[((sorted.length-1)*q).ceil()];
}
Iterable<Element> walk(Element root) sync* {
  yield root;
  final children = <Element>[];
  root.visitChildren(children.add);
  for (final child in children) { yield* walk(child); }
}
void log(Map<String,Object> result) {
  debugPrint('VALORA_LOWEND ${jsonEncode(result)}');
}
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const phase = String.fromEnvironment('VALORA_LOWEND_PHASE', defaultValue:'unlabeled');
  final now = DateTime.now();
  for (final n in [32,80]) {
    final s=fixture(n,n~/2);
    s.dailyCostTrend(); s.getLifecycleNetConsumption();
    final trend=<int>[], net=<int>[], snapshot=<int>[];
    var checksum=0.0;
    for(var i=0;i<5;i++) {
      var sw=Stopwatch()..start();
      checksum+=s.dailyCostTrend().last.value;
      sw.stop(); trend.add(sw.elapsedMicroseconds);
      sw=Stopwatch()..start();
      checksum+=s.getLifecycleNetConsumption();
      sw.stop(); net.add(sw.elapsedMicroseconds);
      final fresh=fixture(n,n~/2);
      sw=Stopwatch()..start();
      checksum+=fresh.analyticsSnapshot.dailyCostTrend.last.value;
      sw.stop(); snapshot.add(sw.elapsedMicroseconds);
    }
    log({'phase':phase,'scenario':'cpu','assets':n,'recovery':n~/2,'samples':5,'trendUs':trend,'netUs':net,'snapshotUs':snapshot,'rssBytes':ProcessInfo.currentRss,'checksum':checksum});
  }
  final frames=<FrameTiming>[];
  void capture(List<FrameTiming> batch)=>frames.addAll(batch);
  Future<void> mount(bool analytics) async {
    final s=fixture(32,16);
    s.settings=s.settings.copyWith(onboardingCompleted:true,glassEffectMode:GlassEffectMode.classic,language:AppLanguageSetting.zhHant);
    configureRuntimeSettings(s.settings);
    runApp(AppScope(key:UniqueKey(),store:s,child:MaterialApp(theme:buildAppTheme(Brightness.light),
      localizationsDelegates:const [AppLocalizationsDelegate(),GlobalMaterialLocalizations.delegate,GlobalWidgetsLocalizations.delegate,GlobalCupertinoLocalizations.delegate],
      supportedLocales:const [Locale('zh'),Locale('en')],
      home:Scaffold(body:analytics?const AnalyticsHomePage():const AssetHomePage()))));
  }
  for(final analytics in [false,true]){
    await Future<void>.delayed(const Duration(seconds:2));
    final rssStart=ProcessInfo.currentRss;
    frames.clear();
    WidgetsBinding.instance.addTimingsCallback(capture);
    final clock=Stopwatch()..start();
    await mount(analytics);
    await WidgetsBinding.instance.endOfFrame;
    final first=clock.elapsedMicroseconds;
    await Future<void>.delayed(const Duration(seconds:2));
    final root=WidgetsBinding.instance.rootElement!;
    final positions=walk(root).whereType<StatefulElement>().map((x)=>x.state)
      .whereType<ScrollableState>().map((x)=>x.position)
      .where((p)=>p.hasContentDimensions&&axisDirectionToAxis(p.axisDirection)==Axis.vertical&&p.maxScrollExtent>=100).toList();
    for(final p in positions.take(1)) {
      final distance=p.maxScrollExtent.clamp(100,320).toDouble();
      for(var i=0;i<8;i++){
        await p.animateTo(distance, duration:const Duration(milliseconds:300),curve:Curves.linear);
        await p.animateTo(0,duration:const Duration(milliseconds:300),curve:Curves.linear);
      }
    }
    await Future<void>.delayed(const Duration(seconds:2));
    WidgetsBinding.instance.removeTimingsCallback(capture);
    final ui=frames.map((f)=>f.buildDuration.inMicroseconds).toList(),ras=frames.map((f)=>f.rasterDuration.inMicroseconds).toList();
    log({'phase':phase,'scenario':analytics?'analytics_entry_and_scroll':'home_entry_and_scroll','firstFrameUs':first,'scrollPositions':positions.length,'frames':frames.length,'uiP95Us':percentile(ui,.95),'rasterP95Us':percentile(ras,.95),'over60':frames.where((f)=>f.buildDuration.inMicroseconds>16667||f.rasterDuration.inMicroseconds>16667).length,'rssDeltaBytes':ProcessInfo.currentRss-rssStart});
  }
  frames.clear();
  WidgetsBinding.instance.addTimingsCallback(capture);
  await Future<void>.delayed(const Duration(seconds:5));
  WidgetsBinding.instance.removeTimingsCallback(capture);
  log({'phase':phase,'scenario':'idle5s','frameCount':frames.length,'rssBytes':ProcessInfo.currentRss,'date':now.toIso8601String()});
  log({'phase':phase,'scenario':'complete'});
}
