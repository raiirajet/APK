import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';
import 'package:conqaro/hero_artwork.dart';
import 'dart:typed_data';
import 'package:archive/archive.dart';

void main(){
 const now=1796400000000;
 test('all original classes available at start with unique unit IDs',(){
  final g=Game(clock:()=>now)..tick();
  expect(g.heroes.units.map((u)=>u.kindId).toSet().length,8);
  expect(g.availableHeroes.length,12);
  expect(g.heroes.units.map((u)=>u.id).toSet().length,12);
 });
 test('select cards directly, capture and station one, prevent repeated capture',(){
  final g=Game(clock:()=>now)..tick();g.gold=1000;g.seed('enemy');
  final ids=g.availableHeroes.where((u)=>['mage','commander','rider','assassin','paladin','archer'].contains(u.kindId)).map((u)=>u.id).toSet();
  final preview=g.heroAttackPreview('enemy',ids);
  expect(preview.attackerWins,true);
  final actual=g.fightCards('enemy',ids,remote:false,verified:true,confirmed:true);
  expect(actual!.attack,preview.attack);
  expect(g.cell('enemy').owner,'me');
  expect(g.heroGarrison('enemy').length,1);
  expect(g.history.where((t)=>t.kind=='heroWin').single.amount,25);
  expect(g.fightCards('enemy',ids,remote:false,verified:true,confirmed:true),isNull);
 });
 test('garrison exclusive, capacity and save migration',(){
  final g=Game(clock:()=>now)..tick();g.seed('home',owner:'me');g.seed('other',owner:'me');g.seed('enemy');
  final ids=g.availableHeroes.take(3).map((u)=>u.id).toSet();
  expect(g.saveGarrison('home',ids),true);
  expect(g.saveGarrison('other',ids),false);
  expect(g.saveGarrison('home',{...ids,g.availableHeroes.first.id}),false);
  expect(g.fightCards('enemy',ids,remote:false,verified:true,confirmed:true),isNull);
  final restored=Game.fromJson(g.toJson(),clock:()=>now);
  expect(restored.heroGarrison('home').length,3);
  expect(restored.saveGarrison('home',{}),true);
  expect(restored.availableHeroes.length,12);
 });
 test('no cost for invalid selection, blocked plot or no confirmation',(){
  final g=Game(clock:()=>now)..tick();g.gold=1000;g.seed('enemy');
  expect(g.fightCards('enemy',{999},remote:true,verified:false,confirmed:true),isNull);
  expect(g.fightCards('enemy',g.availableHeroes.map((u)=>u.id).toSet(),remote:true,verified:false,confirmed:true),isNull);
  g.blockPlot('enemy');
  expect(g.fightCards('enemy',{g.availableHeroes.first.id},remote:true,verified:false,confirmed:true),isNull);
  expect(g.gold,1000);
 });
 test('loss costs gold, no permanent cards lost',(){
  final g=Game(clock:()=>now)..tick();g.gold=1000;g.seed('enemy',level:6);
  final u=g.availableHeroes.firstWhere((u)=>u.kindId=='sword');
  final r=g.fightCards('enemy',{u.id},remote:false,verified:true,confirmed:true);
  expect(r!.attackerWins,false);expect(g.cell('enemy').owner,'Atlas');
  expect(g.gold,950);expect(g.heroes.units.length,12);
 });
 test('counter bonuses and equal strength favor defender',(){
  expect(calculateHeroBattle([HeroUnit(1,'rider')],[HeroUnit(2,'archer')],1).attack,100);
  expect(calculateHeroBattle([HeroUnit(1,'commander')],[HeroUnit(2,'commander')],1).attackerWins,false);
 });
 test('pack is all or nothing',(){
  expect(()=>decodeHeroPack(Uint8List(0)),throwsFormatException);
  final archive=Archive();final bytes=Uint8List.fromList([82,73,70,70,0,0,0,0,87,69,66,80]);
  for(final k in heroKinds)archive.addFile(ArchiveFile('assets/game/hero_${k.id}.webp',bytes.length,bytes));
  final zip=ZipEncoder().encode(archive);
  expect(decodeHeroPack(Uint8List.fromList(zip!)).length,8);
 });
}
