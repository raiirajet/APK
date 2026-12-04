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
 test('catalog has 32 unique cards with exact cumulative tier bonuses',(){
  expect(allHeroKinds.length,32);
  expect(allHeroKinds.map((k)=>k.id).toSet().length,32);
  for(final base in heroKinds){
    for(var tier=0;tier<4;tier++){
      final k=heroKind(base.id+heroTierSuffixes[tier])!;
      expect(k.classId,base.id);
      expect(k.attack,base.attack+tier*10);
      expect(k.defense,base.defense+tier*10);
      expect(k.tier,tier);
    }
  }
 });
 test('premium cards retain abilities and can fight, defend and survive save/load',(){
  expect(calculateHeroBattle([HeroUnit(1,'rider_premium')],[HeroUnit(2,'archer_elite')],1).attack,112.5);
  expect(calculateHeroBattle([HeroUnit(1,'commander_mythic')],[],1).attack,99);
  final g=Game(clock:()=>now)..tick();g.gold=100000;g.seed('home',owner:'me');g.seed('enemy');
  expect(g.recruitCard('paladin_mythic'),true);
  final p=g.heroes.units.last;
  expect(p.defense,130);
  expect(g.saveGarrison('home',{p.id}),true);
  expect(g.availableHeroes.any((u)=>u.id==p.id),false);
  final restored=Game.fromJson(g.toJson(),clock:()=>now);
  expect(restored.heroGarrison('home').single.kindId,'paladin_mythic');
  expect(restored.heroGarrison('home').single.defense,130);
  expect(restored.saveGarrison('home',{}),true);
  expect(restored.recruitCard('mage_mythic'),true);
  final m=restored.heroes.units.last;
  expect(restored.heroAttackPreview('enemy',{m.id}).attack,130);
 });
 test('full tier artwork ZIP is accepted; incomplete tier pack rejected',(){
  final bytes=Uint8List.fromList([82,73,70,70,0,0,0,0,87,69,66,80]);
  Uint8List pack(Iterable<HeroKind> kinds){
    final archive=Archive();
    for(final k in kinds)archive.addFile(ArchiveFile('hero_${k.id}.webp',bytes.length,bytes));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }
  expect(decodeHeroPack(pack(allHeroKinds)).length,32);
  expect(()=>decodeHeroPack(pack(allHeroKinds.take(31))),throwsFormatException);
 });
 test('pack is all or nothing',(){
  expect(()=>decodeHeroPack(Uint8List(0)),throwsFormatException);
  final archive=Archive();final bytes=Uint8List.fromList([82,73,70,70,0,0,0,0,87,69,66,80]);
  for(final k in heroKinds)archive.addFile(ArchiveFile('assets/game/hero_${k.id}.webp',bytes.length,bytes));
  final zip=ZipEncoder().encode(archive);
  expect(decodeHeroPack(Uint8List.fromList(zip!)).length,8);
 });
}
