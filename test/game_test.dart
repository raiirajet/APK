import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
void main(){
 late int now;late Game g;
 setUp((){now=DateTime.utc(2026,1,1,12).millisecondsSinceEpoch;g=Game(clock:()=>now)..tick();});
 test('six levels exact cumulative values and rents',(){
  expect(List.generate(6,(i)=>Rules.minimumPrice(i+1)),[375,500,875,1813,3688,7438]);
  expect(Rules.rent,[5,10,25,50,100,200]);expect(Rules.income,[.10,.25,.50,1.00,2.00,3.00]);
  g.gold=10000;expect(g.claim('a',verified:false),false);expect(g.claim('a',verified:true),true);
  for(var i=1;i<6;i++){expect(g.upgrade('a'),true);expect(g.cell('a').level,i+1);}
  expect(g.upgrade('a'),false);expect(g.cell('a').investment,5650);expect(g.cell('a').value,g.cell('a').landValue+5650);
 });
 test('offline income accrues and does not double collect',(){
  g.claim('a',verified:true);final before=g.gold;now+=3*Rules.hourMs;g.tick();expect(g.gold,before);g.tick();expect(g.gold,before);
  final restored=Game.fromJson(g.toJson(),clock:()=>now);now+=7*Rules.hourMs;restored.tick();expect(restored.gold,before+1);
 });
 test('daily reset at UTC midnight',(){
  g.remoteCount=3;final before=g.gold;now+=12*Rules.hourMs;g.tick();expect(g.remoteCount,0);expect(g.gold,before+Rules.dailyGold);
  g.tick();expect(g.gold,before+Rules.dailyGold);
 });
 test('passive cap',(){for(var i=0;i<100;i++)g.seed('$i',owner:'me',level:6);expect(g.hourlyIncome,closeTo(1000/24,.00001));});
 test('purchase preserves level and transfers full price',(){
  g.gold=10000;g.seed('a',level:3);g.cell('a').protectedUntil=now+Rules.dayMs;
  expect(g.offer('a','me',874),isNull);final o=g.offer('a','me',875)!;final bot=g.bots['Atlas']!;
  expect(g.decideOffer(o.id,true),true);expect(g.cell('a').level,3);expect(g.cell('a').owner,'me');expect(g.bots['Atlas'],bot+875);expect(g.protected('a'),true);
 });
}
