import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';
import 'package:conqaro/hero_cards.dart';
import 'package:conqaro/military_ui.dart';

void main(){
 test('power breakdown matches exact battle, no divide-by-zero, defender tie',(){
  final a=[HeroUnit(1,'mage'),HeroUnit(2,'commander'),HeroUnit(3,'archer')];
  final d=[HeroUnit(4,'guard'),HeroUnit(5,'commander')];
  final b=explainHeroBattle(a,d,6);
  expect(b.battle.attack,calculateHeroBattle(a,d,6).attack);
  expect(b.baseAttack+b.counterAttack+b.commanderAttack,closeTo(b.battle.attack,.0051));
  expect(b.baseDefense+b.counterDefense+b.commanderDefense+b.fortDefense,closeTo(b.battle.defense,.0051));
  expect(attackShare(const HeroBattle(0,0)),.5);
  expect(strengthAssessment(const HeroBattle(640,332.06)),'Deutlich überlegen');
  expect(strengthAssessment(const HeroBattle(640,640),playerAttacks:false),'Gleichstand');
  expect(strengthAssessment(const HeroBattle(640,332),playerAttacks:false),'Unterlegen');
 });
 test('plot names persist and only owner may rename',(){
  final g=Game()..tick()..seed('home',owner:'me')..seed('enemy');
  expect(g.renamePlot('home',' Festung Nord '),true);
  expect(g.renamePlot('enemy','No'),false);
  expect(g.renamePlot('home','a'*33),false);
  final restored=Game.fromJson(g.toJson());
  expect(restored.cell('home').customName,'Festung Nord');
  expect(stationLabel(restored,'home'),'Festung Nord · L1');
  expect(restored.renamePlot('home',''),true);
  expect(restored.cell('home').customName,isEmpty);
 });
 testWidgets('comparison handles narrow layout and expandable bonus explanation',(tester)async{
  await tester.binding.setSurfaceSize(const Size(320,640));
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  final b=explainHeroBattle([HeroUnit(1,'mage')],[HeroUnit(2,'guard')],3);
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:ListView(children:[
    PowerComparison(battle:b.battle,attackCount:1,defenseCount:1,breakdown:b),
  ]))));
  expect(find.text('Angriffskraft'),findsOneWidget);expect(find.text('Verteidigungskraft'),findsOneWidget);
  await tester.tap(find.text('So wird gerechnet'));await tester.pumpAndSettle();
  expect(find.text('Gebäudebonus'),findsOneWidget);
  expect(tester.takeException(),isNull);
 });
 testWidgets('compact plot picker searches and returns owned selection',(tester)async{
  final g=Game()..tick()..seed('home',owner:'me')..seed('other',owner:'me');
  g.renamePlot('other','Festung Nord');
  String? selected;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:PlotPicker(game:g,label:'Ziel',value:null,
    plots:g.armySources,onChanged:(v)=>selected=v))));
  await tester.tap(find.text('Grundstück auswählen'));await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField),'Nord');await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('pickPlot-home')),findsNothing);
  final choice=find.byKey(const ValueKey('pickPlot-other'));
  await tester.tap(choice.hitTestable());await tester.pumpAndSettle();
  expect(selected,'other');expect(tester.takeException(),isNull);
 });
}
