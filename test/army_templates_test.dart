import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';

void main(){
 const now=1796400000000;
 Game setup()=>Game(clock:()=>now)..tick()..seed('home',owner:'me',level:3)..seed('other',owner:'me',level:3)..seed('enemy')..gold=100000;
 test('army source restricts reserves and prevents use of defenders',(){
  final g=setup();final a=g.availableHeroes[0],b=g.availableHeroes[1],c=g.availableHeroes[2],free=g.availableHeroes[3];
  expect(g.saveHeroStationing('home',{a.id:HeroRole.reserve,b.id:HeroRole.defense}),true);
  expect(g.saveHeroStationing('other',{c.id:HeroRole.reserve}),true);
  expect(g.validArmyPlan(ArmyAttackPlan('home',{a.id,free.id})),true);
  expect(g.validArmyPlan(ArmyAttackPlan('home',{b.id})),false);
  expect(g.validArmyPlan(ArmyAttackPlan('home',{c.id})),false);
  expect(g.validArmyPlan(ArmyAttackPlan(null,{a.id})),false);
  expect(g.validArmyPlan(ArmyAttackPlan('enemy',{free.id})),false);
  final gold=g.gold;
  expect(g.fightArmy('enemy',ArmyAttackPlan('home',{c.id}),remote:false,verified:true,confirmed:true),isNull);
  expect(g.gold,gold);
 });
 test('named templates create edit persist and delete without assigning units',(){
  final g=setup();final a=g.availableHeroes.first;
  final plan=ArmyAttackPlan(null,{a.id});
  expect(g.saveArmyTemplate('  Alpha  ',plan),true);
  final id=g.heroes.armies.single.id;
  expect(g.saveArmyTemplate('alpha',plan),false);
  expect(g.saveArmyTemplate('',plan),false);
  expect(g.saveArmyTemplate('Too many',ArmyAttackPlan(null,g.availableHeroes.take(7).map((u)=>u.id))),false);
  expect(g.saveArmyTemplate('Bravo',plan,editId:id),true);
  expect(a.assignment,isNull);
  final loaded=Game.fromJson(g.toJson(),clock:()=>now);
  expect(loaded.heroes.armies.single.name,'Bravo');
  expect(loaded.heroes.armies.single.unitIds,{a.id});
  expect(loaded.deleteArmyTemplate(id),true);
  expect(loaded.heroes.armies,isEmpty);
  expect(loaded.heroes.units.length,g.heroes.units.length);
  expect(loaded.saveArmyTemplate('Next',plan),true);
  expect(loaded.heroes.armies.single.id,greaterThan(id));
 });
 test('stale army stays saved but cannot attack after injury or ownership loss',(){
  final g=setup();final a=g.availableHeroes.first;
  expect(g.saveHeroStationing('home',{a.id:HeroRole.reserve}),true);
  final plan=ArmyAttackPlan('home',{a.id});
  expect(g.saveArmyTemplate('Home army',plan),true);
  a.readyAt=now+60000;g.tick();
  final before=g.gold;
  expect(g.fightArmy('enemy',plan,remote:false,verified:true,confirmed:true),isNull);
  expect(g.gold,before);expect(g.heroes.armies.length,1);
  a.readyAt=0;g.cell('home').owner='Atlas';g.tick();
  expect(g.validArmyPlan(plan),false);expect(g.heroes.armies.single.source,'home');
 });
 test('valid source-specific attack uses same battle forecast and costs',(){
  final g=setup();
  final a=g.heroes.units.firstWhere((u)=>u.classId=='mage');
  expect(g.saveHeroStationing('home',{a.id:HeroRole.reserve}),true);
  final ids={a.id,...g.availableHeroes.where((u)=>['commander','rider','assassin','paladin','archer'].contains(u.classId)).map((u)=>u.id)};
  final plan=ArmyAttackPlan('home',ids);
  final preview=g.armyAttackPreview('enemy',plan);
  final result=g.fightArmy('enemy',plan,remote:false,verified:true,confirmed:true);
  expect(result,isNotNull);expect(result!.attack,preview.attack);expect(result.defense,preview.defense);
 });
 test('malformed and duplicate template records are ignored on load',(){
  final g=setup();final a=g.availableHeroes.first;
  final json=g.toJson();final roster=json['heroes'] as Map;
  roster['armies']=[{'id':1,'name':'Valid','units':[a.id]}, {'id':1,'name':'Duplicate','units':[a.id]}, {'id':2,'name':'Invalid','units':[a.id,a.id]}];
  final loaded=Game.fromJson(json,clock:()=>now);
  expect(loaded.heroes.armies.length,1);
  expect(loaded.heroes.nextArmyId,2);
 });
}
