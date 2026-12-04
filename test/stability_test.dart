import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:conqaro/stability.dart';
import 'package:conqaro/storage.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/main.dart';
import 'package:conqaro/world.dart';
import 'package:conqaro/frames.dart';
import 'package:conqaro/minigames.dart';
import 'package:latlong2/latlong.dart';
import 'app_interaction_test.dart' show TestGrid,MemoryRepository;
void main(){
 test('bounded cache retains null values and evicts older entries',(){
  final cache=BoundedCache<String,int?>(2);var calls=0;
  expect(cache.get('a',(){calls++;return null;}),isNull);expect(cache.get('a',(){calls++;return 1;}),isNull);expect(calls,1);
  cache.get('b',()=>2);cache.get('c',()=>3);expect(cache.length,2);expect(cache.get('a',()=>4),4);
  expect(validMapCoordinate(const LatLng(double.nan,9)),false);expect(validMapCoordinate(const LatLng(91,9)),false);expect(validMapCoordinate(const LatLng(47,9)),true);
 });
 test('corrupt local primary restores previous intact save without deleting it',()async{
  SharedPreferences.setMockInitialValues({});
  final prefs=await SharedPreferences.getInstance();final repo=LocalRepository(prefs);
  final g=Game()..tick();g.gold=123;await repo.save(g.toJson());g.gold=456;await repo.save(g.toJson());
  await prefs.setString(LocalRepository.key,'{broken');
  final recovered=Game.fromJson((await repo.load())!);expect(recovered.gold,123);await repo.save(recovered.toJson());
  expect(Game.fromJson((await repo.load())!).gold,123);
  await prefs.setString(LocalRepository.key,'invalid');await prefs.setString(LocalRepository.backupKey,'invalid');
  await expectLater(repo.load(),throwsFormatException);expect(prefs.getString(LocalRepository.key),'invalid');
 });
 test('passive history aggregation preserves balance and period boundaries',(){
  final g=Game();final before=g.gold;final stamp=DateTime.utc(2026,1,1).millisecondsSinceEpoch;
  for(var i=0;i<100;i++)g.record(1,'passive','Grundstücksertrag',at:stamp+i*1000);
  expect(g.gold,before+100);expect(g.history.single.amount,100);
  g.record(2,'passive','Grundstücksertrag',at:stamp+900000);expect(g.history.length,2);
 });
 testWidgets('invalid profile photo is safe and dialog survives exit animation',(tester)async{
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(c)=>Column(children:[
   FrameAvatar(frames.first,photo:'%%broken%%'),
   TextButton(onPressed:()=>showDialog<void>(context:c,builder:(d)=>AlertDialog(content:OwnedTextField(initialValue:'123',label:'Angebot',onChanged:(_){}),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('OK'))])),child:const Text('Dialog'))
  ])))));
  expect(find.byIcon(Icons.person),findsOneWidget);await tester.tap(find.text('Dialog'));await tester.pumpAndSettle();await tester.enterText(find.byType(TextField),'456');await tester.tap(find.text('OK'));await tester.pumpAndSettle();expect(tester.takeException(),isNull);
 });
 testWidgets('map survives Fold resize, tab switches and bad GPS input',(tester)async{
  await tester.binding.setSurfaceSize(const Size(390,740));addTearDown(()=>tester.binding.setSurfaceSize(null));
  final g=Game()..tick()..completeTutorial();
  await tester.pumpWidget(Conqaro(g,MemoryRepository(),TestGrid(),showTiles:false));await tester.pump(const Duration(seconds:2));await tester.pump();
  final map=tester.state<WorldPageState>(find.byType(WorldPage));map.selectPlot('1');await tester.pump();
  map.track(const LatLng(double.nan,9),5,speed:0);await tester.pump();expect(map.gps,isNull);expect(map.verified('1'),false);
  for(final size in [const Size(750,440),const Size(390,740),const Size(750,440)]){
   await tester.binding.setSurfaceSize(size);await tester.pump();await tester.pump(const Duration(milliseconds:300));expect(tester.takeException(),isNull);
  }
  await tester.tap(find.byIcon(Icons.shopping_bag_outlined));await tester.pump();await tester.tap(find.byIcon(Icons.public));await tester.pump();expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });
 testWidgets('rapid minigame input does not exceed six memory entries',(tester)async{
  await tester.pumpWidget(const MaterialApp(home:DuelGames(seed:123,title:'Test')));
  await tester.tap(find.text('Start'));await tester.pump();
  await tester.tap(find.text('WARTEN'));await tester.pump();
  await tester.tap(find.text('Nächstes Minispiel'));await tester.pump();
  await tester.tap(find.text('Start'));await tester.pump();await tester.pump(const Duration(seconds:4));await tester.pump();
  final finder=find.byWidgetPredicate((w)=>w is GestureDetector&&w.onTap!=null&&w.child is Container&&(w.child as Container).constraints?.maxWidth==100);
  expect(finder,findsNWidgets(4));final tap=tester.widget<GestureDetector>(finder.first).onTap!;for(var i=0;i<12;i++)tap();
  await tester.pump();expect(find.textContaining(' / 6 korrekt'),findsOneWidget);expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await tester.pump();
 });
}
