import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/locations.dart';
import 'package:latlong2/latlong.dart';
void main(){
 test('tutorial revision survives saves without touching economy',(){final g=Game.fromJson({'schema':6,'tutorialSeen':true,'gold':444,'diamonds':50});expect(g.needsTutorial,true);g.completeTutorial();final restored=Game.fromJson(g.toJson());expect(restored.needsTutorial,false);expect(restored.gold,444);expect(restored.diamonds,50);});
 test('exact fractional mining at all six building levels and no duplicate accrual',(){
  for(var level=1;level<=6;level++){
   var now=DateTime.utc(2026,2,2,0).millisecondsSinceEpoch;
   var g=Game(clock:()=>now)..tick();g.seed('a',owner:'me',level:level);
   final before=g.gold;final expected=Rules.income[level-1]*20;
   now+=7*Rules.hourMs;g.tick();
   g=Game.fromJson(g.toJson(),clock:()=>now);
   now+=13*Rules.hourMs;g.tick();
   expect(g.gold-before,expected.floor());expect(g.uncreditedGold,closeTo(expected-expected.floor(),.000001));
   final current=g.gold;g.tick();expect(g.gold,current);
  }
 });
 test('schema 5 fractional balance migrates without changing owned items',(){
  final g=Game.fromJson({'schema':5,'gold':123,'remainder':Rules.dayMs~/2,'territories':{'a':{'owner':'me','level':6}},'tutorialSeen':true});
  expect(g.gold,123);expect(g.uncreditedGold,.5);expect(g.cell('a').level,6);expect(g.tutorialSeen,true);expect(g.hourlyIncome,3);
 });
 test('location tiers influence quote and valuation; held land keeps purchase basis',(){
  final g=Game()..tick();g.gold=30000;
  g.setPlotZone('a','Sehenswürdigkeit');g.setPlotZone('b','Land');
  expect(g.plotPrice('a'),inInclusiveRange(15000,20000));expect(g.plotPrice('b'),inInclusiveRange(300,750));
  final price=g.plotPrice('a');expect(g.purchaseFreePlot('a',confirmedPrice:price),true);
  expect(g.cell('a').value,price);expect(g.cell('a').minimumPrice,(price*1.25).ceil());
  expect(g.upgrade('a'),true);expect(g.cell('a').value,price+100);
  g.setPlotZone('a','Land');expect(g.cell('a').value,price+100);
  final restored=Game.fromJson(g.toJson());expect(restored.cell('a').zone,'Sehenswürdigkeit');expect(restored.cell('a').value,price+100);
  expect(PlotLocation.zone(const LatLng(48.8584,2.2945)),'Sehenswürdigkeit');
  expect(PlotLocation.zone(const LatLng(0,0)),'Land');
 });
 test('weekly missions award once and reset; monthly competition uses actual points',(){
  var now=DateTime.utc(2026,2,2,12).millisecondsSinceEpoch;
  var g=Game(clock:()=>now)..tick();g.gold=10000;
  for(final id in ['a','b','c','d'])expect(g.claim(id,verified:true),true);
  expect(g.activityCount('claim','Woche'),4);expect(g.competitionPoints('Woche'),40);
  expect(g.history.where((t)=>t.kind=='weeklyMission'&&t.detail=='claim').length,1);
  g=Game.fromJson(g.toJson(),clock:()=>now);now+=7*Rules.dayMs;g.tick();
  expect(g.activityCount('claim','Woche'),0);expect(g.competitionPoints('Monat'),40);
  for(final id in ['e','f','g'])expect(g.claim(id,verified:true),true);
  expect(g.history.where((t)=>t.kind=='weeklyMission'&&t.detail=='claim').length,2);
  expect(g.competitionPoints('Monat'),70);expect(g.competitionPoints('Woche'),30);
 });
 test('per plot cosmetics require ownership and entitlement and do not change economics',(){
  final g=Game()..tick();g.gold=1000;g.seed('a',owner:'me',level:2);g.seed('b',owner:'me',level:2);g.seed('c');
  expect(g.equipPlot('a','roof','Copper'),false);expect(g.buyExtra('roof','Copper',equip:false),true);
  final income=g.hourlyIncome;expect(g.equipPlot('a','roof','Copper'),true);
  expect(g.plotCosmetic('b','roof'),'');expect(g.equipPlot('c','roof','Copper'),false);
  final restored=Game.fromJson(g.toJson());expect(restored.plotCosmetic('a','roof'),'Copper');expect(restored.hourlyIncome,income);
  expect(restored.toggleFriend('Nova'),true);expect(restored.toggleFriend('unknown'),false);expect(Game.fromJson(restored.toJson()).friends,contains('Nova'));
 });
 test('initial grant permits first house and subsequent days grant 50',(){
  var now=DateTime.utc(2026,2,2,12).millisecondsSinceEpoch;final g=Game(clock:()=>now)..tick();
  expect(g.gold,100);expect(g.claim('a',verified:true),true);expect(g.upgrade('a'),true);
  now+=Rules.dayMs;g.tick();expect(g.history.lastWhere((t)=>t.kind=='daily').amount,50);
 });
}
