import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';
import 'package:conqaro/hero_cards.dart';

void main(){
 testWidgets('garrison UI assigns roles and cancels without saving',(tester) async {
  await tester.binding.setSurfaceSize(const Size(390,740));
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  final g=Game()..tick()..seed('home',owner:'me');
  int saves=0;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(c)=>TextButton(
    onPressed:()=>showGarrisonManager(c,g,'home',(){saves++;}),child:const Text('Open'))))));
  await tester.tap(find.text('Open'));await tester.pumpAndSettle();
  final unit=g.heroes.units.first;
  final role=find.byKey(ValueKey('stationRole-${unit.id}'));
  await tester.ensureVisible(role);await tester.tap(role);await tester.pumpAndSettle();
  await tester.tap(find.text('Angriffsreserve').last);await tester.pumpAndSettle();
  expect(find.text('1/3 Heldenplätze belegt'),findsOneWidget);
  expect(unit.assignment,isNull);
  await tester.tap(find.byKey(const ValueKey('saveStationing')));await tester.pumpAndSettle();
  expect(unit.assignment,'home');expect(unit.role,HeroRole.reserve);expect(saves,1);
  await tester.tap(find.text('Open'));await tester.pumpAndSettle();
  await tester.ensureVisible(role);await tester.tap(role);await tester.pumpAndSettle();
  await tester.tap(find.text('Freigeben').last);await tester.pumpAndSettle();
  expect(find.text('0/3 Heldenplätze belegt'),findsOneWidget);
  await tester.tap(find.byTooltip('Abbrechen'));await tester.pumpAndSettle();
  expect(unit.assignment,'home');expect(saves,1);
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });
}
