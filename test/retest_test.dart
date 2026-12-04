import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/frames.dart';
import 'package:conqaro/premium.dart';
import 'package:conqaro/game_assets.dart';
import 'package:conqaro/intro.dart';

void main(){
 test('frame catalog matches centrally validated prices',(){
   final g=Game()..tick();g.gold=600;
   for(final frame in frames){expect(Game.framePrices[frame.name],frame.price);}
   expect(g.buy('Unknown',0),false);
   expect(g.buy('Dragon',1),false);
   expect(g.buy('Gold',1),false);
   expect(g.gold,600);expect(g.diamonds,500);
   expect(g.buy('Gold',300),true);
   expect(g.buy('Gold',300),false);expect(g.gold,300);
   expect(g.buy('Dragon',350),true);expect(g.diamonds,150);
 });
 test('occupied, insufficient and invalid land purchases never consume quota',(){
   final g=Game()..tick();g.seed('owned',owner:'Atlas');
   final p=g.plotPrice('a');
   g.gold=p-1;
   expect(g.purchaseFreePlot('a',confirmedPrice:p),false);expect(g.gold,p-1);
   g.gold=50000;
   expect(g.purchaseFreePlot('owned',confirmedPrice:g.plotPrice('owned')),false);
   expect(g.purchaseFreePlot('',confirmedPrice:g.plotPrice('')),false);
   expect(g.freePlotsLeft,2);expect(g.gold,50000);
   expect(g.claim('local',verified:true),true);expect(g.freePlotsLeft,2);
 });
 test('training copy cannot change original balances or ownership',(){
   final original=Game()..tick();final before=original.gold;
   final training=Game()..tick();training.gold=10000;
   expect(training.claim('a',verified:true),true);expect(training.upgrade('a'),true);
   expect(training.cell('a').level,2);expect(training.hourlyIncome,.25);
   expect(original.own,0);expect(original.gold,before);
 });
 testWidgets('diamond page shows all prices and confirmed test purchase only', (tester) async {
   final g=Game()..tick();var saves=0;
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:DiamondShop(game:g,changed:()=>saves++)))));
   for(final price in ['CHF 2.00','CHF 5.00','CHF 8.00','CHF 15.00']){expect(find.text(price),findsOneWidget);}
   final gold=g.gold;
   await tester.tap(find.text('CHF 2.00'));await tester.pumpAndSettle();
   expect(find.text('Testkauf bestätigen'),findsOneWidget);
   await tester.tap(find.text('Abbrechen'));await tester.pumpAndSettle();
   expect(g.diamonds,500);expect(saves,0);
   await tester.tap(find.text('CHF 2.00'));await tester.pumpAndSettle();
   await tester.tap(find.widgetWithText(FilledButton,'Testkauf'));await tester.pumpAndSettle();
   expect(g.diamonds,550);expect(g.gold,gold);expect(saves,1);
   expect(find.text('550'),findsOneWidget);
   expect(tester.takeException(),isNull);
 });
 testWidgets('premium and gold shortage open dedicated stores', (tester) async {
   final g=Game()..tick();g.diamonds=0;
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>Column(children:[
     TextButton(onPressed:()=>showCurrencyShortage(context,g,(){},master:false),child:const Text('Premium')),
     TextButton(onPressed:()=>showCurrencyShortage(context,g,(){},master:true),child:const Text('Master'))
   ])))));
   await tester.tap(find.text('Master'));await tester.pumpAndSettle();
   expect(find.text('Gold-Shop'),findsWidgets);await tester.pageBack();await tester.pumpAndSettle();
   await tester.tap(find.text('Premium'));await tester.pumpAndSettle();
   await tester.tap(find.widgetWithText(FilledButton,'Diamanten kaufen'));await tester.pumpAndSettle();
   expect(find.text('Diamanten kaufen'),findsOneWidget);expect(find.text('CHF 15.00'),findsOneWidget);
   expect(tester.takeException(),isNull);
 });
 testWidgets('prices distinguish gold and diamonds with consistent icons', (tester) async {
   await tester.pumpWidget(const MaterialApp(home:Scaffold(body:Column(children:[CurrencyPrice(300,master:true),CurrencyPrice(150),CurrencyPrice(500)]))));
   expect(find.byType(GoldCoin),findsOneWidget);expect(find.byType(GemArt),findsNWidgets(2));
 });
 testWidgets('coach always provides functional recovery and exit controls', (tester) async {
   var next=0;var skip=0;
   for(var i=0;i<4;i++){
     await tester.pumpWidget(MaterialApp(home:Scaffold(body:GuideCoach(step:i,next:()=>next++,skip:()=>skip++))));
     expect(find.byType(FilledButton),findsOneWidget);
     await tester.tap(find.byType(FilledButton));expect(next,i+1);
     expect(find.text('TRAINING ${i+1}/13'),findsOneWidget);
   }
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:GuideCoach(step:4,next:()=>next++,skip:()=>skip++))));
   await tester.tap(find.widgetWithText(FilledButton,'Weiter'));expect(next,5);
   await tester.tap(find.text('Spiel starten'));expect(skip,1);
   expect(tester.takeException(),isNull);
 });
}
