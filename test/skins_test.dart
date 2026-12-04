import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
void main(){
 test('cosmetic and diamond package never affect rents or income',(){
  final g=Game()..tick();g.gold=500;g.seed('a',owner:'me',level:6);
  final before=g.gold;final rate=g.hourlyIncome;
  expect(g.buySkin('Royal'),true);expect(g.buyExtra('building','Glas'),true);expect(g.buyExtra('building','Glas'),false);
  expect(g.simulateDiamondPurchase(50),true);expect(g.simulateDiamondPurchase(999),false);
  expect(g.gold,before-Rules.masterPrice);expect(g.hourlyIncome,rate);expect(g.cell('a').rent,200);
  final restored=Game.fromJson(g.toJson());expect(restored.cosmetic('building'),'Glas');expect(restored.territorySkin,'Royal');
 });
 test('legacy migration preserves property and currency',(){
  final old={'gold':1234,'diamonds':50,'remoteUsed':true,'territories':{'a':{'owner':'me','level':5,'fort':10,'buildings':[1,2,3]}},'attacks':[{'cell':'a'}]};
  final g=Game.fromJson(old);expect(g.own,1);expect(g.cell('a').level,5);expect(g.gold,1234);expect(g.remoteCount,1);expect(g.duels,isEmpty);
 });
}
