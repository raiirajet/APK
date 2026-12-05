import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';
import 'package:conqaro/enemy_overview.dart';

void main(){
 const now=1796400000000;
 Game setup()=>Game(clock:()=>now)..tick()..seed('enemy',level:4)..seed('home',owner:'me')..gold=100000;
 test('public enemy overview equals actual defense and does not expose own reserves',(){
  final g=setup();final u=g.availableHeroes.first;
  expect(g.saveHeroStationing('home',{u.id:HeroRole.reserve}),isTrue);
  final before=g.toJson();
  final data=EnemyDefenseSnapshot.read(g,'enemy')!;
  final defenders=g.heroDefenders('enemy');
  expect(data.defenders.length,defenders.length);
  expect(data.effectiveDefense,calculateHeroBattle([],defenders,4).defense);
  expect(data.commander,defenders.any((u)=>u.classId=='commander'));
  expect(data.fortification,.2);
  expect(EnemyDefenseSnapshot.read(g,'home'),isNull);
  expect(EnemyDefenseSnapshot.read(g,'free'),isNull);
  expect(data.sameFormation(EnemyDefenseSnapshot.read(g,'enemy')),isTrue);
  expect(g.toJson(),equals(before));
  g.cell('enemy').level=5;
  expect(data.sameFormation(EnemyDefenseSnapshot.read(g,'enemy')),isFalse);
  g.blockPlot('enemy');expect(EnemyDefenseSnapshot.read(g,'enemy'),isNull);
 });
 test('attack preparation uses current safety, protection and resources without charges',(){
  final g=setup();
  String? reason(EnemyAttackMode mode,{bool gps=true,bool motion=true})=>enemyAttackBlock(g,'enemy',mode,verified:gps,motionAllowed:motion);
  expect(reason(EnemyAttackMode.local),isNull);
  expect(reason(EnemyAttackMode.remote,gps:false),isNull);
  expect(reason(EnemyAttackMode.local,gps:false),isNotNull);
  expect(reason(EnemyAttackMode.remote,motion:false),isNotNull);
  g.cell('enemy').protectedUntil=now+60000;
  expect(reason(EnemyAttackMode.remote),isNotNull);
  g.cell('enemy').protectedUntil=0;
  g.gold=0;expect(reason(EnemyAttackMode.local),isNotNull);
  expect(g.gold,0);
 });
 testWidgets('enemy overview is read only, scrollable and returns preparation mode',(tester)async{
  await tester.binding.setSurfaceSize(const Size(320,640));
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  final g=setup();final balance=g.gold;
  EnemyAttackMode? result;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(c)=>TextButton(
    onPressed:()async{result=await showEnemyOverview(c,g,'enemy',verified:()=>true,motionAllowed:()=>true);},
    child:const Text('Open'))))));
  await tester.tap(find.text('Open'));await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('enemyDefensePower')),findsOneWidget);
  final button=find.byKey(const ValueKey('prepareEnemyAttack-remote'));
  final scrollable=find.descendant(of:find.byKey(const ValueKey('enemyDefenderList')),matching:find.byType(Scrollable)).first;
  await tester.scrollUntilVisible(button,220,scrollable:scrollable);
  await tester.ensureVisible(button);await tester.pumpAndSettle();
  expect(button.hitTestable(),findsOneWidget);
  await tester.tap(button.hitTestable());await tester.pumpAndSettle();
  expect(result,EnemyAttackMode.remote);
  expect(g.gold,balance);expect(g.cell('enemy').owner,'Atlas');
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });
}
