import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/main.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';
import 'package:conqaro/hero_cards.dart';
import 'app_interaction_test.dart' show TestGrid,MemoryRepository;

void main(){
 testWidgets('all eight bundled sprites decode and cover all 32 kinds',(tester) async {
  await tester.runAsync(() async {
  for(final k in heroKinds){
   final data=await rootBundle.load('assets/game/hero_${k.id}.webp');
   final codec=await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes));
   final frame=await codec.getNextFrame();
   expect(frame.image.width,432);expect(frame.image.height,432);
   frame.image.dispose();codec.dispose();
  }
  });
  expect(allHeroKinds.every((k)=>heroKinds.any((b)=>b.id==k.classId)),isTrue);
 });
 testWidgets('guest demo opens heroes without account and does not save progress',(tester)async{
  await tester.binding.setSurfaceSize(const Size(390,740));
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  final real=Game()..accountRequired=true..tick();
  final repo=MemoryRepository();
  final gold=real.gold;
  await tester.pumpWidget(Conqaro(real,repo,TestGrid(),showTiles:false));
  await tester.pump(const Duration(seconds:2));await tester.pump();
  expect(find.byKey(const ValueKey('startGuestDemo')),findsOneWidget);
  await tester.ensureVisible(find.byKey(const ValueKey('startGuestDemo')));
  await tester.tap(find.byKey(const ValueKey('startGuestDemo')));
  await tester.pump();await tester.pump(const Duration(milliseconds:400));
  expect(find.byKey(const ValueKey('exitGuestDemo')),findsOneWidget);
  await tester.tap(find.byKey(const ValueKey('heroCards')));
  await tester.pump();await tester.pump(const Duration(milliseconds:400));
  final page=tester.widget<HeroCardsPage>(find.byType(HeroCardsPage));
  expect(page.game.heroes.units.map((u)=>u.kindId).toSet().length,32);
  expect(page.game.gold,100000);
  expect(page.game.recruitCard('sword_premium'),isTrue);page.changed();
  expect(repo.data,isNull);expect(real.gold,gold);expect(real.canPlay,isFalse);
  Navigator.of(tester.element(find.byType(HeroCardsPage))).pop();
  // Route transitions must finish before interacting with the underlying map.
  await tester.pumpAndSettle(const Duration(milliseconds:50),EnginePhase.sendSemanticsUpdate,const Duration(seconds:10));
  expect(find.byType(HeroCardsPage),findsNothing);
  final exit=find.byKey(const ValueKey('exitGuestDemo')).hitTestable();
  expect(exit,findsOneWidget);
  await tester.tap(exit);
  await tester.pumpAndSettle(const Duration(milliseconds:50),EnginePhase.sendSemanticsUpdate,const Duration(seconds:10));
  expect(find.byKey(const ValueKey('startGuestDemo')),findsOneWidget);
  expect(real.canPlay,isFalse);expect(repo.data,isNull);
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });
}
