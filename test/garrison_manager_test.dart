import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';
import 'package:conqaro/hero_cards.dart';

void main(){
 testWidgets('garrison UI assigns roles, cancels and releases using visible buttons',(tester) async {
  await tester.binding.setSurfaceSize(const Size(390,740));
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  final g=Game()..tick()..seed('home',owner:'me');
  int saves=0;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(c)=>TextButton(
    onPressed:()=>showGarrisonManager(c,g,'home',(){saves++;}),child:const Text('Open'))))));
  final unit=g.heroes.units.first;
  Future<void> open() async{
    await tester.tap(find.text('Open').hitTestable());await tester.pumpAndSettle();
    expect(find.byType(GarrisonManager),findsOneWidget);
  }
  Future<void> choose(String role) async {
    final choice=find.byKey(ValueKey('stationChoice-${unit.id}-$role'));
    await tester.ensureVisible(choice);await tester.pumpAndSettle();
    expect(choice.hitTestable(),findsOneWidget);
    await tester.tap(choice.hitTestable());await tester.pumpAndSettle();
    final list=find.descendant(of:find.byKey(const ValueKey('stationList')),matching:find.byType(Scrollable)).first;
    tester.state<ScrollableState>(list).position.jumpTo(0);await tester.pumpAndSettle();
  }
  Future<void> save() async{
    await tester.tap(find.byKey(const ValueKey('saveStationing')).hitTestable());
    await tester.pumpAndSettle();expect(find.byType(GarrisonManager),findsNothing);
  }
  await open();await choose('reserve');
  expect(find.text('1/3 Heldenplätze belegt'),findsOneWidget);
  expect(unit.assignment,isNull);
  await save();
  expect(unit.assignment,'home');expect(unit.role,HeroRole.reserve);expect(saves,1);
  await open();await choose('none');
  expect(find.text('0/3 Heldenplätze belegt'),findsOneWidget);
  await tester.tap(find.byTooltip('Abbrechen').hitTestable());await tester.pumpAndSettle();
  expect(unit.assignment,'home');expect(saves,1);
  await open();await choose('defense');await save();
  expect(unit.role,HeroRole.defense);expect(saves,2);
  await open();await choose('none');await save();
  expect(unit.assignment,isNull);expect(saves,3);
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });
}
