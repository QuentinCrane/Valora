// Standalone Android profile target, synthetic records only. No native storage or credentials.
import 'dart:async';
import 'dart:convert';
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
  for (final mode in [GlassEffectMode.classic,GlassEffectMode.liquid]) {
    final s=fixture(32,16); s.settings=s.settings.copyWith(onboardingCompleted:true,glassEffectMode:mode,language:AppLanguageSetting.zhHant);
    configureRuntimeSettings(s.settings);
    runApp(AppScope(key:UniqueKey(),store:s,child:MaterialApp(theme:buildAppTheme(Brightness.light),localizationsDelegates:const [AppLocalizationsDelegate(),GlobalMaterialLocalizations.delegate,GlobalWidgetsLocalizations.delegate,GlobalCupertinoLocalizations.delegate],supportedLocales:const [Locale('zh'),Locale('en')],home:const Scaffold(body:AssetHomePage()))));
    await Future<void>.delayed(const Duration(seconds:2));
    final root=WidgetsBinding.instance.rootElement!;
    final p=walk(root).whereType<StatefulElement>().map((e)=>e.state).whereType<ScrollableState>().map((st)=>st.position).firstWhere((p)=>p.hasContentDimensions&&axisDirectionToAxis(p.axisDirection)==Axis.vertical&&p.maxScrollExtent>200);
    double? pillY() {
      final labels=walk(root).where((e)=> e.widget is IconButton && (e.widget as IconButton).icon is Icon && ((e.widget as IconButton).icon as Icon).icon==Icons.search_rounded);
      if(labels.isEmpty)return null; final b=labels.first.findRenderObject() as RenderBox?;
      return b!=null&&b.attached&&b.hasSize?b.localToGlobal(Offset(0,b.size.height/2)).dy:null;
    }
    for(final off in [false,true]){
       final span=48.0,lo=off?(p.maxScrollExtent-48).clamp(110,400).toDouble():0.0,hi=lo+span;
       p.jumpTo(lo); await Future<void>.delayed(const Duration(milliseconds:600)); final y0=pillY();
       await p.animateTo(hi,duration:const Duration(milliseconds:200),curve:Curves.linear); final y1=pillY();
       final frames=<FrameTiming>[];void cap(List<FrameTiming> f)=>frames.addAll(f);
       await Future<void>.delayed(const Duration(milliseconds:1200)); WidgetsBinding.instance.addTimingsCallback(cap);
       for(var i=0;i<8;i++){await p.animateTo(lo,duration:const Duration(milliseconds:250),curve:Curves.linear);await p.animateTo(hi,duration:const Duration(milliseconds:250),curve:Curves.linear);}
       await Future<void>.delayed(const Duration(milliseconds:1200)); WidgetsBinding.instance.removeTimingsCallback(cap);
       final ras=frames.map((f)=>f.rasterDuration.inMicroseconds).toList();
       print('VALORA_SEG '+jsonEncode({'mode':mode.name,'segment':off?'far':'near','offsets':[lo,hi],'pillY':[y0,y1],'n':ras.length,'rasterP50':percentile(ras,.5),'rasterP95':percentile(ras,.95),'uiP95':percentile(frames.map((f)=>f.buildDuration.inMicroseconds).toList(),.95),'over16':ras.where((v)=>v>16667).length}));
    }
  }
  print('VALORA_SEG finished');
}