import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/main.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/game_style.dart';
import 'package:flutter_map/flutter_map.dart';
import 'app_interaction_test.dart' show TestGrid,MemoryRepository;

void main(){
 testWidgets('very narrow HUD fits without RenderFlex overflow',(tester)async{
  await tester.pumpWidget(const MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 88,
          child: MapHeaderStats(owned:12345,hourly:999.99,level:100),
        ),
      ),
    ),
  ));
  expect(tester.takeException(),isNull);
 });
 for(final size in [const Size(320,640),const Size(390,740),const Size(750,440),const Size(900,700)]){
  testWidgets('compact map header and on-demand search at ${size.width}x${size.height}',(tester)async{
   await tester.binding.setSurfaceSize(size);
   addTearDown(()=>tester.binding.setSurfaceSize(null));
   final g=Game()..tick()..completeTutorial();
   await tester.pumpWidget(Conqaro(g,MemoryRepository(),TestGrid(),showTiles:false));
   await tester.pump(const Duration(seconds:2));await tester.pump();
   expect(find.byType(MapHeaderStats),findsOneWidget);
   expect(find.byKey(const ValueKey('mapSearchField')),findsNothing);
   expect(find.byKey(const ValueKey('mapSearchButton')),findsOneWidget);
   expect(find.byWidgetPredicate((w)=>w is Image&&w.image is AssetImage&&(w.image as AssetImage).assetName==conqaroLogoAsset),findsOneWidget);
   final mapHeight=tester.getSize(find.byType(FlutterMap)).height;
   expect(mapHeight,greaterThan(size.height*.55));
   await tester.tap(find.byKey(const ValueKey('mapSearchButton')));
   await tester.pumpAndSettle();
   expect(find.byKey(const ValueKey('mapSearchField')),findsOneWidget);
   await tester.tap(find.text('Abbrechen'));
   await tester.pumpAndSettle();
   expect(find.byKey(const ValueKey('mapSearchField')),findsNothing);
   expect(tester.takeException(),isNull);
   await tester.pumpWidget(const SizedBox());await tester.pump();
  });
 }
}
