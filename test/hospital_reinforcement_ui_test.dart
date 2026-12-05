import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';
import 'package:conqaro/hero_cards.dart';

void main(){
 testWidgets('hospital shows wounded and confirms upgrade on a narrow screen',(tester)async{
  await tester.binding.setSurfaceSize(const Size(320,640));
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  final g=Game()..tick()..seed('home',owner:'me',level:3)..gold=1000;
  final u=g.availableHeroes.first;u.readyAt=g.now+600000;
  int saves=0;
  await tester.pumpWidget(MaterialApp(home:HospitalPage(game:g,changed:(){saves++;})));
  expect(find.byKey(ValueKey('woundedHero-${u.id}')),findsOneWidget);
  final upgrade=find.byKey(const ValueKey('upgradeHospital-home'));
  await tester.scrollUntilVisible(upgrade,150);
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(upgrade),alignment:.5);
  await tester.pumpAndSettle();
  expect(upgrade.hitTestable(),findsOneWidget);
  await tester.tap(upgrade.hitTestable());await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('confirmHospitalUpgrade')));await tester.pumpAndSettle();
  expect(g.cell('home').hospitalLevel,1);expect(g.gold,750);expect(saves,1);
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });
 testWidgets('reinforcement selection confirms without deleting existing target heroes',(tester)async{
  await tester.binding.setSurfaceSize(const Size(390,740));
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  final g=Game()..tick()..seed('home',owner:'me')..seed('other',owner:'me');
  final a=g.availableHeroes.first,b=g.availableHeroes[1];
  expect(g.saveHeroStationing('home',{a.id:HeroRole.defense}),true);
  await tester.pumpWidget(MaterialApp(home:ReinforcementPage(game:g,changed:(){},initialTarget:'home')));
  final choice=find.byKey(ValueKey('reinforceHero-${b.id}'));
  await tester.scrollUntilVisible(choice,150);await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(choice),alignment:.5);await tester.pumpAndSettle();
  expect(choice.hitTestable(),findsOneWidget);
  await tester.tap(choice.hitTestable());await tester.pumpAndSettle();
  expect(b.assignment,isNull);
  await tester.tap(find.byKey(const ValueKey('sendReinforcement')).hitTestable());await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('confirmReinforcement')).hitTestable());await tester.pumpAndSettle();
  expect(g.heroGarrison('home').map((u)=>u.id).toSet(),{a.id,b.id});
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });
}
