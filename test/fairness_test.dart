import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
void main(){
 late int now;late Game g;
 const winning=Scores(100,6,0);
 setUp((){now=DateTime.utc(2026,1,1,12).millisecondsSinceEpoch;g=Game(clock:()=>now)..tick();g.gold=10000;g.seed('a',level:3);g.seed('b');g.seed('c');});
 test('remote first no diamonds; others exactly 10 and confirmation',(){
  expect(g.startDuel('a',remote:true,verified:false,confirmed:false),isNull);
  final d=g.startDuel('a',remote:true,verified:false,confirmed:true)!;
  expect(g.diamonds,500);expect(g.remoteCount,1);expect(g.history.lastWhere((t)=>t.kind=='duel').amount,-500);
  expect(g.startDuel('b',remote:true,verified:false,confirmed:true),isNotNull);expect(g.diamonds,490);
  expect(g.startDuel('c',remote:true,verified:false,confirmed:false),isNull);expect(g.diamonds,490);
  g.submit(d.id,winning);now+=Rules.dayMs;g.tick();expect(g.cell('a').owner,'me');expect(g.cell('a').level,2);expect(g.protected('a'),true);
 });
 test('ties go to defender and locked property cannot sell or upgrade',(){
  final d=g.startDuel('a',remote:false,verified:true,confirmed:true)!;
  expect(g.offer('a','me',750),isNull);expect(g.startDuel('a',remote:true,verified:false,confirmed:true),isNull);
  expect(g.submit(d.id,g.botScore('Atlas')),true);expect(g.submit(d.id,winning),false);
  expect(g.beginDefense(d.id),true);expect(g.beginDefense(d.id),false);
  expect(g.defend(d.id,g.botScore('Atlas')),true);expect(g.cell('a').owner,'Atlas');expect(g.losses,1);expect(g.canDuel('a','me',remote:true,verified:false),false);
 });
 test('local attack requires GPS and never spends diamonds',(){
  g.remoteCount=1;expect(g.startDuel('a',remote:false,verified:false,confirmed:true),isNull);
  expect(g.startDuel('a',remote:false,verified:true,confirmed:true),isNotNull);expect(g.diamonds,500);
  expect(g.history.lastWhere((t)=>t.kind=='duel').amount,-50);
 });
 test('protection and insufficient money do not charge',(){
  g.cell('a').protectedUntil=now+Rules.dayMs;g.remoteCount=1;g.diamonds=9;
  expect(g.startDuel('a',remote:true,verified:false,confirmed:true),isNull);
  expect(g.startDuel('b',remote:true,verified:false,confirmed:true),isNull);expect(g.gold,10000);expect(g.diamonds,9);
 });
 test('rent is rolling 24h, capped by balance, own plot exempt',(){
  g.gold=3;final bot=g.bots['Atlas']!;
  expect(g.visit('a','me',verified:true,elapsedMs:29999),0);
  expect(g.visit('a','me',verified:true,elapsedMs:30000),3);expect(g.gold,0);expect(g.bots['Atlas'],bot+3);
  g.gold=100;expect(g.visit('a','me',verified:true,elapsedMs:30000),0);
  now+=Rules.dayMs;expect(g.visit('a','me',verified:true,elapsedMs:30000),25);
  g.seed('own',owner:'me');expect(g.visit('own','me',verified:true,elapsedMs:30000),0);
 });
 test('incoming rent and offers transfer to owner',(){
  g.seed('own',owner:'me',level:2);final before=g.gold;final bot=g.bots['Nova']!;
  expect(g.visit('own','Nova',verified:true,elapsedMs:30000),10);expect(g.rentTotal,10);expect(g.bots['Nova'],bot-10);expect(g.gold,greaterThanOrEqualTo(before+10));
  final o=g.offer('own','Nova',500)!;expect(g.decideOffer(o.id,true),true);expect(g.cell('own').owner,'Nova');
 });
 test('offline defender profile wins ties after reload',(){
  g.seed('own',owner:'me',level:4);g.defenseProfile=winning;
  final d=g.startDuel('own',remote:true,verified:false,confirmed:true,attacker:'Atlas')!;
  g.submit(d.id,winning);expect(g.upgrade('own'),false);
  final restored=Game.fromJson(g.toJson(),clock:()=>now);now+=Rules.dayMs;restored.tick();expect(restored.cell('own').owner,'me');expect(restored.wins,1);
 });
}
