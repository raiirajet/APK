import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';

void main(){
 const now=1796400000000;
 Game setup()=>Game(clock:()=>now)..tick()..seed('home',owner:'me')..seed('other',owner:'me',level:2)..seed('enemy')..gold=100000;
 test('roles share capacity, reserve can attack, defense cannot',(){
   final g=setup();final a=g.heroes.units.firstWhere((u)=>u.kindId=='paladin');
   final b=g.heroes.units.firstWhere((u)=>u.kindId=='mage');
   final c=g.heroes.units.firstWhere((u)=>u.kindId=='commander');
   expect(g.saveHeroStationing('home',{a.id:HeroRole.defense,b.id:HeroRole.reserve,c.id:HeroRole.defense}),true);
   expect(g.heroStationed('home').length,3);
   expect(g.heroGarrison('home').map((u)=>u.id),[a.id,c.id]);
   expect(g.heroReserve('home').single.id,b.id);
   expect(g.heroStationPower('home').defense,176);
   expect(g.heroStationPower('home').attack,100);
   expect(g.selectedHeroes({a.id,b.id}).single.id,b.id);
   final free=g.availableHeroes.first;
   expect(g.saveHeroStationing('home',{a.id:HeroRole.defense,b.id:HeroRole.reserve,c.id:HeroRole.defense,free.id:HeroRole.reserve}),false);
   expect(g.heroStationed('home').length,3);
   expect(g.saveHeroStationing('home',{a.id:HeroRole.reserve,b.id:HeroRole.defense}),true);
   expect(c.assignment,isNull);expect(c.role,HeroRole.defense);
   expect(g.heroGarrison('home').single.id,b.id);
 });
 test('transfer is explicit and atomic, stale draft and locks rejected',(){
   final g=setup();final a=g.availableHeroes.first;final b=g.availableHeroes[1];
   expect(g.saveHeroStationing('home',{a.id:HeroRole.defense,b.id:HeroRole.reserve}),true);
   expect(g.saveHeroStationing('other',{a.id:HeroRole.reserve}),false);
   expect(g.saveHeroStationing('other',{a.id:HeroRole.reserve,999:HeroRole.defense},allowTransfers:true),false);
   expect(g.heroStationed('home').length,2);
   final expected={for(final u in g.heroes.units)u.id:(u.assignment,u.role)};
   expect(g.saveHeroStationing('home',{a.id:HeroRole.reserve,b.id:HeroRole.reserve}),true);
   expect(g.saveHeroStationing('other',{a.id:HeroRole.defense},allowTransfers:true,expected:expected),false);
   expect(g.saveHeroStationing('other',{a.id:HeroRole.defense},allowTransfers:true),true);
   expect(g.heroStationed('home').single.id,b.id);
   expect(g.heroGarrison('other').single.id,a.id);
   expect(g.startDuel('other',remote:true,verified:false,confirmed:true,attacker:'Atlas'),isNotNull);
   expect(g.saveHeroStationing('home',{a.id:HeroRole.reserve},allowTransfers:true),false);
   expect(g.saveHeroStationing('other',{}),false);
   expect(a.assignment,'other');
 });
 test('roles survive serialization, legacy assignments migrate to defense',(){
   final g=setup();final a=g.availableHeroes.first;final b=g.availableHeroes[1];
   expect(g.saveHeroStationing('home',{a.id:HeroRole.defense,b.id:HeroRole.reserve}),true);
   final json=g.toJson();final restored=Game.fromJson(json,clock:()=>now);
   expect(restored.heroGarrison('home').single.id,a.id);
   expect(restored.heroReserve('home').single.id,b.id);
   final units=(json['heroes'] as Map)['units'] as List;
   for(final u in units){(u as Map).remove('role');}
   final legacy=Game.fromJson(json,clock:()=>now);
   expect(legacy.heroGarrison('home').length,2);expect(legacy.heroReserve('home'),isEmpty);
   expect(legacy.heroes.units.length,g.heroes.units.length);
 });
 test('injury, ownership loss and blocking release both roles safely',(){
   final g=setup();final a=g.availableHeroes.first;final b=g.availableHeroes[1];
   expect(g.saveHeroStationing('home',{a.id:HeroRole.defense,b.id:HeroRole.reserve}),true);
   a.readyAt=now+60000;g.tick();
   expect(a.assignment,isNull);expect(g.saveHeroStationing('other',{a.id:HeroRole.reserve}),false);
   final offer=g.offer('home','Atlas',g.cell('home').minimumPrice)!;
   expect(g.decideOffer(offer.id,true),true);expect(b.assignment,isNull);
   expect(g.saveHeroStationing('other',{b.id:HeroRole.reserve}),true);
   g.blockPlot('other');g.tick();expect(b.assignment,isNull);expect(b.role,HeroRole.defense);
 });
 test('reserve attack can occupy a captured plot; other defenders stay behind',(){
   final g=setup();
   final a=g.heroes.units.firstWhere((u)=>u.kindId=='mage');
   final b=g.heroes.units.firstWhere((u)=>u.kindId=='paladin');
   final c=g.heroes.units.firstWhere((u)=>u.kindId=='guard');
   expect(g.saveHeroStationing('home',{a.id:HeroRole.reserve,b.id:HeroRole.reserve,c.id:HeroRole.defense}),true);
   final ids={a.id,b.id,...g.availableHeroes.where((u)=>['commander','rider','assassin','archer'].contains(u.kindId)).map((u)=>u.id)};
   expect(g.heroAttackPreview('enemy',ids).attackerWins,true);
   expect(g.fightCards('enemy',ids,remote:false,verified:true,confirmed:true)!.attackerWins,true);
   expect(g.heroGarrison('home').single.id,c.id);
   expect(g.heroGarrison('enemy').length,1);
   expect(g.heroes.units.where((u)=>u.assignment=='enemy').length,1);
 });
}
