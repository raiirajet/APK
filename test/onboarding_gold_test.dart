import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/main.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/premium.dart';
import 'package:conqaro/world.dart';
import 'package:latlong2/latlong.dart';
import 'app_interaction_test.dart' show TestGrid,MemoryRepository;
void main(){
 test('local verification gates real acquisitions and survives reload',(){
  final g=Game()..accountRequired=true..tick();g.gold=10000;
  expect(g.claim('a',verified:true),false);expect(g.purchaseFreePlot('a',confirmedPrice:g.plotPrice('a')),false);
  expect(g.registerLocal('TestPlayer','player@example.test','testpass123'),true);
  expect(g.canPlay,false);expect(g.verifyLocal('000000'),false);
  expect(g.verifyLocal('123456'),true);expect(g.canPlay,true);
  expect(g.claim('a',verified:true),true);
  expect(g.toJson().toString(),isNot(contains('testpass123')));
  final r=Game.fromJson(g.toJson());expect(r.canPlay,true);r.signOutLocal();expect(r.canPlay,false);
  expect(r.signInLocal('player@example.test','wrong'),false);
  expect(r.signInLocal('player@example.test','testpass123'),true);expect(r.canPlay,true);
 });
 test('gold packages record only supported test purchases',(){
  final g=Game()..tick();final before=g.gold;
  expect(g.simulateGoldPurchase(999),false);expect(g.simulateGoldPurchase(1000),true);
  expect(g.gold,before+1000);expect(g.history.last.kind,'goldPack');expect(g.history.last.amount,1000);expect(g.diamonds,500);
 });
 testWidgets('full welcome flow leads to isolated claim and house', (tester)async{
  await tester.binding.setSurfaceSize(const Size(390,760));addTearDown(()=>tester.binding.setSurfaceSize(null));
  final g=Game()..accountRequired=true..tick();final before=g.gold;
  await tester.pumpWidget(Conqaro(g,MemoryRepository(),TestGrid(),showTiles:false,demoLocation:()async=>const LatLng(47.437,9.138)));
  await tester.pump(const Duration(seconds:2));await tester.pump();
  for(final e in {'registerName':'Tester','registerEmail':'tester@example.test','registerPassword':'testpass123','registerConfirmation':'testpass123'}.entries){final finder=find.byKey(ValueKey(e.key));await tester.ensureVisible(finder);await tester.enterText(finder,e.value);await tester.pump();}
  FocusManager.instance.primaryFocus?.unfocus();await tester.pump();
  await tester.ensureVisible(find.text('Registrieren').last);await tester.tap(find.text('Registrieren').last);await tester.pump();
  expect(g.canPlay,false);expect(find.byType(WorldPage),findsNothing);
  await tester.enterText(find.byKey(const ValueKey('verifyCode')),'123456');await tester.pump();
  await tester.ensureVisible(find.text('Code verifizieren'));await tester.tap(find.text('Code verifizieren'));await tester.pump();
  expect(g.canPlay,true);expect(find.text('Willkommen bei CONQARO!'),findsOneWidget);
  await tester.ensureVisible(find.text('Weiter zum Standort'));await tester.tap(find.text('Weiter zum Standort'));await tester.pump();
  await tester.tap(find.text('Standort aktivieren').last);await tester.pump();await tester.pump();
  await tester.ensureVisible(find.text('Demo starten'));await tester.tap(find.text('Demo starten'));await tester.pump();
  expect(find.text('GPS starten'),findsOneWidget);
  await tester.ensureVisible(find.text('GPS starten'));await tester.tap(find.text('GPS starten'));await tester.pump();
  await tester.ensureVisible(find.text('Übungsgrundstück auswählen'));await tester.tap(find.text('Übungsgrundstück auswählen'));await tester.pump();
  expect(find.text('TRAINING 3/13'),findsOneWidget);
  await tester.ensureVisible(find.text('Gebiet erobern').last);await tester.tap(find.text('Gebiet erobern').last);await tester.pump();await tester.pump(const Duration(seconds:6));await tester.pump();
  expect(find.text('TRAINING 4/13'),findsOneWidget);
  await tester.ensureVisible(find.text('Haus bauen').last);await tester.tap(find.text('Haus bauen').last);await tester.pump();
  expect(find.text('TRAINING 5/13'),findsOneWidget);expect(g.gold,before);expect(g.own,0);
  await tester.ensureVisible(find.text('Spiel starten').first);await tester.tap(find.text('Spiel starten').first);await tester.pump();
  expect(g.needsTutorial,false);expect(g.own,0);expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });
 testWidgets('insufficient gold store confirms purchase and returns', (tester)async{
  final g=Game()..tick();g.gold=0;var saves=0;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(c)=>TextButton(onPressed:()=>openGoldStore(c,g,()=>saves++,requiredGold:300),child:const Text('Kaufen'))))));
  await tester.tap(find.text('Kaufen'));await tester.pumpAndSettle();
  expect(find.text('Zu wenig Gold'),findsOneWidget);await tester.ensureVisible(find.text('CHF 2.90'));await tester.tap(find.text('CHF 2.90'));await tester.pumpAndSettle();
  await tester.tap(find.text('Abbrechen'));await tester.pumpAndSettle();expect(g.gold,0);
  await tester.tap(find.text('CHF 2.90'));await tester.pumpAndSettle();await tester.tap(find.widgetWithText(FilledButton,'Testkauf'));await tester.pumpAndSettle();
  expect(g.gold,1000);expect(saves,1);expect(find.text('Zu wenig Gold'),findsNothing);await tester.pageBack();await tester.pumpAndSettle();expect(find.text('Kaufen'),findsOneWidget);
 });
}
