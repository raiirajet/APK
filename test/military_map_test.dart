import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';
import 'package:conqaro/military_map.dart';
import 'package:conqaro/hero_cards.dart';
import 'package:conqaro/world.dart';
import 'app_interaction_test.dart' show TestGrid;

void main(){
  const now=1796400000000;
  Game setup()=>Game(clock:()=>now)..tick()..seed('1',owner:'me',level:3)..seed('2',owner:'Atlas',level:3);
  test('military snapshot separates roles, uses exact baseline powers and caps sprites',(){
    final g=setup();
    final a=g.heroes.units.firstWhere((u)=>u.classId=='paladin');
    final b=g.heroes.units.firstWhere((u)=>u.classId=='guard');
    final c=g.heroes.units.firstWhere((u)=>u.classId=='commander');
    final r=g.heroes.units.firstWhere((u)=>u.classId=='mage');
    expect(g.saveHeroStationing('1',{a.id:HeroRole.defense,b.id:HeroRole.defense,c.id:HeroRole.defense,r.id:HeroRole.reserve}),isTrue);
    final own=MilitaryMapData.forPlot(g,'1')!;
    expect(own.defenders.length,3);expect(own.reserves.length,1);expect(own.total,4);
    expect(own.defense,g.heroStationPower('1').defense);
    expect(own.attack,100);
    expect(own.displayUnits.length,3);
    expect(own.displayUnits.any((e)=>e.$2==HeroRole.reserve),isTrue);
    final enemy=MilitaryMapData.forPlot(g,'2')!;
    expect(enemy.own,isFalse);expect(enemy.reserves,isEmpty);expect(enemy.attack,0);
    expect(enemy.defenders.length,g.heroDefenders('2').length);
    expect(MilitaryMapData.forPlot(g,'3'),isNull);
    g.blockPlot('1');expect(MilitaryMapData.forPlot(g,'1'),isNull);
  });
  testWidgets('badge adapts by zoom, sprites are limited, and empty owned defense is shown',(tester)async{
    final g=setup();
    final empty=MilitaryMapData.forPlot(g,'1')!;
    expect(empty.defense,0);
    expect(g.saveHeroStationing('1',{for(final u in g.availableHeroes.take(5))u.id:HeroRole.defense}),isTrue);
    final data=MilitaryMapData.forPlot(g,'1')!;
    Future<void> render(double zoom,double size,MilitaryMapData value)async{
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:size,height:size,
        child:MilitaryMapOverlay(game:g,data:value,zoom:zoom,size:size))))));
      await tester.pump();
    }
    await render(15,60,data);expect(find.byKey(const ValueKey('militaryBadge')),findsNothing);
    await render(16,60,data);expect(find.byKey(const ValueKey('militaryBadge')),findsOneWidget);
    expect(find.byType(HeroArt),findsNothing);
    expect(find.text('5 · ${heroNumber(data.defense)} DEF'),findsOneWidget);
    await render(17.5,94,data);expect(find.byType(HeroArt),findsNWidgets(3));
    await render(16,60,empty);expect(find.text('0 · 0 DEF'),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('map toggle and zoom retain normal plot geometry',(tester)async{
    final g=setup();
    expect(g.saveHeroStationing('1',{g.availableHeroes.first.id:HeroRole.defense}),isTrue);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:WorldPage(game:g,grid:TestGrid(),changed:(){},
      active:true,showTiles:false,training:true,guestDemo:true,trainingStep:4))));
    await tester.pump();await tester.pump();
    final state=tester.state<WorldPageState>(find.byType(WorldPage));
    final before=state.polygons().length;
    expect(state.showMilitary,isTrue);
    final toggle=find.byKey(const ValueKey('militaryMapToggle'));
    expect(toggle,findsOneWidget);
    await tester.tap(toggle);await tester.pump();
    expect(state.showMilitary,isFalse);expect(state.polygons().length,before);
    await tester.tap(toggle);await tester.pump();
    expect(state.showMilitary,isTrue);
    state.controller.move(state.center,15);await tester.pump();await tester.pump();
    expect(state.ownerMarkers(),isEmpty);
    state.controller.move(state.center,18);await tester.pump();await tester.pump();
    expect(state.ownerMarkers(),hasLength(2));
    expect(state.polygons(),isNotEmpty);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());await tester.pump();
  });
}
