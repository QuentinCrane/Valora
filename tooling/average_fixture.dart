import 'package:valora_assets/main.dart';
import 'asset_sort_fixture.dart' as assets;
List<Asset> averageFixture(int n,DateTime now,String mode) {
 if(mode=='mixed')return assets.fixture(n,now);
 return [for(var i=0;i<n;i++)assets.makeAsset(i,now).copyWith(
  status:AssetStatus.serving,
  valueMode:AssetValueMode.priced,
  price:mode=='overflow'?double.maxFinite:mode=='nonFinite'?(i.isEven?double.infinity:double.negativeInfinity):1,
  purchaseDate:dateOnly(now),addons:[],includeInDailyCost:mode!='ineligible'
 )];
}
