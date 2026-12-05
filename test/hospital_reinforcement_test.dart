import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';

void main(){
 const start=1796400000000;
 Game setup()=>Game(clock:()=>start)..tick()..seed('home',owner:'me',level:3)..seed('other',owner:'me',level:1)..seed('enemy',level:6)..gold=100000;
 test('hospital levels cost once, respect cap and persist, best bonus never stacks',(){
  final g=setup();final gold=g.gold;
  expect(g.upgradeHospital('home',expectedLevel:0,confirmedPrice:250),true);
  expect(g.upgradeHospital('home',expectedLevel:0,confirmedPrice:250),false);
  expect(g.gold,gold-250);
  expect(g.upgradeHospital('home',expectedLevel:1,confirmedPrice:600),true);
  expect(g.upgradeHospital('other',expectedLevel:0,confirmedPrice:250),true);
  expect(g.upgradeHospital('other',expectedLevel:1,confirmedPrice:600),false);
  expect(g.bestHospitalLevel,2);
  expect(g.upgradeHospital('enemy',expectedLevel:0,confirmedPrice:250),false);
  expect(g.upgradeHospital('home',expectedLevel:2,confirmedPrice:1200),true);
  expect(g.bestHospitalLevel,3);
  final restored=Game.fromJson(g.toJson(),clock:()=>start);
  expect(restored.cell('home').hospitalLevel,3);expect(restored.bestHospitalLevel,3);
  restored.blockPlot('home');expect(restored.bestHospitalLevel,1);
 });
 test('actual combat uses best hospital only for new wounds, heals offline',(){
  var now=start;
  final g=Game(clock:()=>now)..tick()..seed('home',owner:'me',level:3)..seed('enemy',level:6)..gold=100000;
  final old=g.availableHeroes.last;old.readyAt=now+3600000;
  expect(g.upgradeHospital('home',expectedLevel:0,confirmedPrice:250),true);
  expect(old.readyAt,start+3600000);
  final ids=g.availableHeroes.take(3).map((u)=>u.id).toSet();
  final result=g.fightCards('enemy',ids,remote:false,verified:true,confirmed:true)!;
  expect(result.attackerWins,false);
  final injured=g.woundedHeroes.where((u)=>ids.contains(u.id)).toList();
  expect(injured,isNotEmpty);
  expect(injured.every((u)=>u.readyAt==start+heroRecoveryMs(false,1)),true);
  expect(g.lastHeroReplay!.wounded,injured.length);
  now+=heroRecoveryMs(false,1);
  final restored=Game.fromJson(g.toJson(),clock:()=>now);
  expect(restored.woundedHeroes.map((u)=>u.id),[old.id]);
  expect(restored.availableHeroes.any((u)=>u.id==injured.first.id),true);
  expect(heroRecoveryMs(true,3),495000);
  expect(heroRecoveryMs(false,3),1980000);
 });
 test('reinforcement adds units atomically, preserves target and rejects stale sources',(){
  final g=setup();final a=g.availableHeroes[0],b=g.availableHeroes[1],c=g.availableHeroes[2],d=g.availableHeroes[3];
  expect(g.saveHeroStationing('home',{a.id:HeroRole.defense,b.id:HeroRole.reserve}),true);
  expect(g.saveHeroStationing('other',{c.id:HeroRole.defense}),true);
  expect(g.reinforcePlot('other','home',{a.id,b.id},HeroRole.reserve),true);
  expect(g.heroStationed('home'),isEmpty);
  expect(g.heroGarrison('other').single.id,c.id);
  expect(g.heroReserve('other').map((u)=>u.id).toSet(),{a.id,b.id});
  expect(g.reinforcePlot('other',null,{d.id},HeroRole.defense),false);
  expect(g.reinforcePlot('home','home',{a.id},HeroRole.defense),false);
  expect(g.reinforcePlot('home','home',{d.id},HeroRole.defense),false);
  expect(g.reinforcePlot('home',null,{d.id,999},HeroRole.defense),false);
  expect(d.assignment,isNull);
  expect(g.reinforcePlot('home','other',{a.id},HeroRole.defense),true);
  expect(g.heroGarrison('home').single.id,a.id);
  expect(g.heroStationed('other').length,2);
 });
 test('locks, injuries and ownership loss prevent reinforcements',(){
  final g=setup();final a=g.availableHeroes[0],b=g.availableHeroes[1];
  expect(g.saveHeroStationing('home',{a.id:HeroRole.reserve}),true);
  b.readyAt=start+60000;
  expect(g.reinforcePlot('other',null,{b.id},HeroRole.defense),false);
  expect(g.startDuel('home',remote:true,verified:false,confirmed:true,attacker:'Atlas'),isNotNull);
  expect(g.reinforcePlot('other','home',{a.id},HeroRole.defense),false);
  expect(a.assignment,'home');
  g.cell('other').owner='Atlas';
  expect(g.reinforcePlot('other',null,{g.availableHeroes.first.id},HeroRole.defense),false);
 });
}
