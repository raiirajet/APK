import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/main.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/grid.dart';
import 'package:conqaro/world.dart';
import 'package:latlong2/latlong.dart';
import 'package:h3_flutter/h3_flutter.dart';
class TestGrid implements WorldGrid {
 @override H3 get h3=>throw UnimplementedError();
 @override BigInt index(LatLng p,[int res=10])=>BigInt.one;
 @override String id(LatLng p)=>'1';
 @override BigInt parse(String id)=>BigInt.parse(id,radix:16);
 @override LatLng center(String id)=>LatLng(47.437,9.138+(int.parse(id,radix:16)-1)*.001);
 @override List<BigInt> nearby(LatLng p,int res,int radius)=>[BigInt.one,BigInt.two,BigInt.from(3)];
 @override List<LatLng> boundary(BigInt id){
   final c=center(id.toRadixString(16));
   return [LatLng(c.latitude+.0003,c.longitude),LatLng(c.latitude+.00015,c.longitude+.0003),LatLng(c.latitude-.00015,c.longitude+.0003),LatLng(c.latitude-.0003,c.longitude),LatLng(c.latitude-.00015,c.longitude-.0003),LatLng(c.latitude+.00015,c.longitude-.0003)];
 }
}
class MemoryRepository implements GameRepository {
 Map<String,dynamic>? data;
 @override Future<Map<String,dynamic>?> load() async=>data;
 @override Future<void> save(Map<String,dynamic> value) async{data=value;}
}
void main(){
 testWidgets('zoom preserves individual owned hex boundaries and hides the distant overlay',(tester) async{
  final game=Game()..territorySkin='Ocean';
  game.seed('1',owner:'me');
  game.seed('2',owner:'Atlas');
  game.seed('4',owner:'me'); // Outside the local neutral grid.
  final grid=TestGrid();
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:WorldPage(game:game,grid:grid,changed:(){},active:true,training:true,showTiles:false))));
  await tester.pump();
  final state=tester.state<WorldPageState>(find.byType(WorldPage));
  Future<void> zoomTo(double value) async{
   state.controller.move(state.center,value);
   await tester.pump();
   await tester.pump();
   expect(state.zoom,value);
  }
  await zoomTo(16);
  final original=state.polygons();
  expect(original,hasLength(4));
  for(final value in [15.0,14.0,12.0]){
   await zoomTo(value);
   final visible=state.polygons();
   expect(visible,hasLength(value>=15?4:3));
   for(final id in [BigInt.one,BigInt.two,BigInt.from(4)]){
    final boundary=grid.boundary(id);
    final before=original.singleWhere((p)=>listEquals(p.points,boundary));
    final after=visible.singleWhere((p)=>listEquals(p.points,boundary));
    expect(after.borderColor,before.borderColor);
    expect(after.borderStrokeWidth,lessThan(before.borderStrokeWidth));
   }
   expect(state.ownerMarkers(),isEmpty);
  }
  await zoomTo(11);
  expect(state.polygons(),isEmpty);
  expect(state.ownerMarkers(),isEmpty);
  await zoomTo(16);
  expect(state.polygons(),hasLength(4));
  expect(game.own,2);
  expect(game.cell('2').owner,'Atlas');
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });

 testWidgets('existing save replays updated guide once and allows immediate replay', (tester) async {
  final real=Game.fromJson({'schema':6,'tutorialSeen':true,'gold':1234,'diamonds':500,'day':'2099-01-01','territories':{'1':{'owner':'me','level':4}}});final repo=MemoryRepository();
  await tester.pumpWidget(Conqaro(real,repo,TestGrid(),showTiles:false,showWelcome:false));await tester.pump(const Duration(seconds:2));await tester.pump();
  expect(find.byKey(const ValueKey('guideCoachV3')),findsOneWidget);expect(find.text('GPS starten'),findsOneWidget);
  await tester.ensureVisible(find.text('Spiel starten').first);await tester.tap(find.text('Spiel starten').first);await tester.pump();
  expect(real.gold,1234);expect(real.cell('1').level,4);expect(real.needsTutorial,false);expect(find.byKey(const ValueKey('replayTutorial')),findsOneWidget);
  await tester.tap(find.byKey(const ValueKey('replayTutorial')));await tester.pump();expect(find.text('GPS starten'),findsOneWidget);
  expect(tester.takeException(),isNull);await tester.pumpWidget(const SizedBox());await tester.pump();
 });
 for(final size in [const Size(390,740),const Size(750,440)]){
  testWidgets('guided claim, build and exit at ${size.width}x${size.height}',(tester) async{
   await tester.binding.setSurfaceSize(size);
   addTearDown(()=>tester.binding.setSurfaceSize(null));
   final real=Game()..tick();final repo=MemoryRepository();
   await tester.pumpWidget(Conqaro(real,repo,TestGrid(),showTiles:false,showWelcome:false));
   await tester.pump(const Duration(seconds:2));await tester.pump();
   expect(find.text('GPS starten'),findsOneWidget);
   await tester.tap(find.text('GPS starten'));await tester.pump();
   expect(find.text('Übungsgrundstück auswählen'),findsOneWidget);
   await tester.tap(find.text('Übungsgrundstück auswählen'));await tester.pump();
   expect(find.text('TRAINING 3/13'),findsOneWidget);
   final claim=find.text('Gebiet erobern').last;
   await tester.ensureVisible(claim);await tester.tap(claim);await tester.pump();
   await tester.pump(const Duration(seconds:6));await tester.pump();
   expect(find.text('TRAINING 4/13'),findsOneWidget);
   await tester.ensureVisible(find.text('Haus bauen').last);await tester.tap(find.text('Haus bauen').last);await tester.pump();
   expect(find.text('TRAINING 5/13'),findsOneWidget);
   final map=tester.state<WorldPageState>(find.byType(WorldPage));
   expect(map.game.cell('1').level,2);expect(real.own,0);
   await tester.ensureVisible(find.text('Spiel starten').first);await tester.tap(find.text('Spiel starten').first);await tester.pump();
   expect(real.tutorialSeen,true);expect(find.textContaining('TRAINING'),findsNothing);
   expect(find.byType(NavigationBar),findsOneWidget);
   await tester.tap(find.byIcon(Icons.shopping_bag_outlined));await tester.pump();
   expect(find.text('THE VAULT'),findsOneWidget);
   expect(tester.takeException(),isNull);
   await tester.pumpWidget(const SizedBox());await tester.pump();
   await tester.binding.setSurfaceSize(null);
  });
 }
 testWidgets('navigation exits blocked training immediately and diamond shop opens',(tester) async{
  final real=Game()..tick();final repo=MemoryRepository();
  await tester.pumpWidget(Conqaro(real,repo,TestGrid(),showTiles:false,showWelcome:false));
  await tester.pump(const Duration(seconds:2));await tester.pump();
  await tester.tap(find.byIcon(Icons.shopping_bag_outlined));await tester.pump();
  expect(real.tutorialSeen,true);expect(find.textContaining('TRAINING'),findsNothing);
  await tester.tap(find.byIcon(Icons.add_circle_outline).last);await tester.pump();await tester.pump(const Duration(milliseconds:400));
  expect(find.text('Diamanten kaufen'),findsOneWidget);
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });
}
