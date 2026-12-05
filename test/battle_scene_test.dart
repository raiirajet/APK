import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';
import 'package:conqaro/battle_scene.dart';

void main(){
 const now=1796400000000;
 Game setup()=>Game(clock:()=>now)..tick()..seed('enemy',level:6)..gold=100000;
 test('real replay matches battle, actual injuries and immutable participants',(){
  final g=setup();final ids=g.availableHeroes.take(3).map((u)=>u.id).toSet();
  final expected=g.heroAttackPreview('enemy',ids);
  final result=g.fightCards('enemy',ids,remote:false,verified:true,confirmed:true)!;
  final replay=g.lastHeroReplay!;
  expect(replay.result.attack,expected.attack);
  expect(replay.result.defense,result.defense);
  expect(replay.won,result.attackerWins);
  expect(replay.cost,50);expect(replay.diamonds,0);
  expect(replay.attackers.map((u)=>u.id).toSet(),ids);
  expect(replay.wounded,g.heroes.units.where((u)=>ids.contains(u.id)&&!u.ready(now)).length);
  expect(replay.defenders.every((u)=>!u.wounded),true);
  expect(replay.report,g.heroes.reports.first);
  final first=g.heroes.units.first;
  final old=replay.attackers.first.level;first.level=10;
  expect(replay.attackers.first.level,old);
  expect(()=>replay.attackers.clear(),throwsUnsupportedError);
 });
 test('practice replay does not mutate game; tie favors defense',(){
  final g=setup();final before=g.toJson();
  final a=[HeroUnit(1,'commander')],d=[HeroUnit(2,'commander')];
  final r=BattleReplay.training(a,d,calculateHeroBattle(a,d,1));
  expect(r.practice,true);expect(r.won,false);expect(r.wounded,0);expect(r.cost,0);
  expect(g.toJson(),equals(before));
 });
 testWidgets('battle animation skip replay and close are read only at phone width',(tester)async{
  await tester.binding.setSurfaceSize(const Size(320,640));
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  final g=setup();
  final ids=g.availableHeroes.take(3).map((u)=>u.id).toSet();
  g.fightCards('enemy',ids,remote:false,verified:true,confirmed:true);
  final replay=g.lastHeroReplay!;final balance=g.gold;final count=g.heroes.reports.length;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(c)=>TextButton(
    onPressed:()=>showBattleReplay(c,replay),child:const Text('Open'))))));
  await tester.tap(find.text('Open'));await tester.pump();
  await tester.pump(const Duration(seconds:3));
  expect(find.byType(BattleField),findsOneWidget);
  await tester.tap(find.byKey(const ValueKey('skipBattle')));await tester.pumpAndSettle();
  expect(tester.takeException(),isNull);
  final list=find.descendant(of:find.byKey(const ValueKey('battleScroll')),matching:find.byType(Scrollable)).first;
  final report=find.byKey(const ValueKey('battleResult'));
  await tester.scrollUntilVisible(report,150,scrollable:list);
  await tester.pumpAndSettle();
  expect(report,findsOneWidget);
  final again=find.byKey(const ValueKey('replayBattle'));
  await tester.scrollUntilVisible(again,150,scrollable:list);
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(again),alignment:.5);
  await tester.pumpAndSettle();
  expect(again.hitTestable(),findsOneWidget);
  await tester.tap(again.hitTestable());await tester.pump();
  expect(find.byKey(const ValueKey('battleResult')),findsNothing);
  await tester.tap(find.byKey(const ValueKey('skipBattle')));await tester.pumpAndSettle();
  final close=find.byKey(const ValueKey('closeBattle'));
  await tester.scrollUntilVisible(close,150,scrollable:list);await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(close),alignment:.5);await tester.pumpAndSettle();
  expect(close.hitTestable(),findsOneWidget);
  await tester.tap(close.hitTestable());await tester.pumpAndSettle();
  expect(find.text('Open'),findsOneWidget);
  expect(g.gold,balance);expect(g.heroes.reports.length,count);
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });
 testWidgets('dense defense and empty formation render without overflow',(tester)async{
  final a=[BattleFigure(1,'mage',1)];
  final d=List.generate(20,(i)=>BattleFigure(i+2,heroKinds[i%8].id,1,wounded:i==0));
  final r=BattleReplay(attackers:a,defenders:d,result:const HeroBattle(100,500),playerAttacks:false,opponent:'Atlas',outcome:'Gehalten',report:'Test');
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:296,height:240,child:BattleField(replay:r,t:.86))))));
  expect(find.byType(BattleSprite),findsNWidgets(21));
  expect(tester.takeException(),isNull);
  final empty=BattleReplay.training([HeroUnit(1,'sword')],[],const HeroBattle(40,0));
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:296,height:240,child:BattleField(replay:empty,t:.5))))));
  expect(find.text('Keine Verteidiger'),findsOneWidget);expect(tester.takeException(),isNull);
 });
}
