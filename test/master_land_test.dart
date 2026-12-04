import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
void main(){
 test('Master cosmetics use gold and do not consume diamonds',(){
 final g=Game()..tick();g.gold=900;
 expect(g.buy('Gold',300),true);expect(g.gold,600);expect(g.diamonds,500);
 expect(g.buySkin('Jade'),true);expect(g.gold,300);expect(g.buyExtra('roof','Copper'),true);
 expect(g.gold,0);expect(g.diamonds,500);expect(g.buySkin('Violet'),false);
 expect(g.buySkin('Royal'),true);expect(g.diamonds,150);
 });
 test('plot prices stable within bounds, vary by cell',(){
 final prices=List.generate(100,(i)=>Rules.freePlotPrice('8a000000$i'));
 expect(prices.toSet().length,greaterThan(1));
 for(final p in prices){expect(p,inInclusiveRange(300,20000));}
 expect(Rules.freePlotPrice('abc'),Rules.freePlotPrice('abc'));
 });
 test('free plot purchase limit, UTC reset, persistence and no double purchase',(){
 var now=DateTime.utc(2026,1,1,23,59).millisecondsSinceEpoch;
 final g=Game(clock:()=>now)..tick();g.gold=100000;
 final p=g.plotPrice('a');expect(g.purchaseFreePlot('a',confirmedPrice:p+100),false);
 expect(g.purchaseFreePlot('a',confirmedPrice:p),true);expect(g.gold,100000-p+25);
 expect(g.cell('a').level,1);expect(g.protected('a'),true);
 expect(g.purchaseFreePlot('a',confirmedPrice:p),false);
 expect(g.purchaseFreePlot('b',confirmedPrice:g.plotPrice('b')),true);
 expect(g.purchaseFreePlot('c',confirmedPrice:g.plotPrice('c')),false);
 final restored=Game.fromJson(g.toJson(),clock:()=>now);expect(restored.freePlotsLeft,0);
 now+=60000;restored.tick();expect(restored.freePlotsLeft,2);
 expect(restored.purchaseFreePlot('c',confirmedPrice:restored.plotPrice('c')),true);
 });
}
