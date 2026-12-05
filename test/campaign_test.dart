import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/heroes.dart';
import 'package:conqaro/campaign.dart';
void main(){
 const t=1796400000000;
 test('campaign starts small and first claim has 72h protection',(){
  final g=Game.newCampaign(clock:()=>t);
  expect(g.gold,500);expect(g.diamonds,0);expect(g.heroes.units.length,1);
  expect(g.claim('home',verified:true),true);expect(g.cell('home').protectedUntil,t+3*Rules.dayMs);
  final old=Game()..tick();expect(Game.fromJson(old.toJson()).heroes.units.length,12);
 });
 test('recruit queue persists and completes once',(){
  var time=t;final g=Game.newCampaign(clock:()=>time)..seed('home',owner:'me');
  expect(g.upgradeBarracks('home'),true);expect(g.queueRecruit('sword'),true);
  expect(g.heroes.units.length,1);expect(g.queueRecruit('sword'),false);
  time+=15*60000;final loaded=Game.fromJson(g.toJson(),clock:()=>time)..tick();
  expect(loaded.heroes.units.length,2);expect(loaded.recruits,isEmpty);
  loaded.tick();expect(loaded.heroes.units.length,2);
 });
 test('incoming siege allows defense until deadline and resolves once',(){
  var time=t;final g=Game.newCampaign(clock:()=>time)..seed('home',owner:'me');
  expect(g.announceBotSiege('home'),true);
  final u=g.heroes.units.single;expect(g.saveHeroStationing('home',{u.id:HeroRole.defense}),true);
  time+=Rules.dayMs-1;g.tick();expect(g.incomingSieges.length,1);
  time++;final loaded=Game.fromJson(g.toJson(),clock:()=>time)..tick();
  expect(loaded.sieges,isEmpty);expect(loaded.heroes.reports.length,1);
  loaded.tick();expect(loaded.heroes.reports.length,1);
 });
 test('committed hero cannot attack or station twice',(){
  var time=t;final g=Game.newCampaign(clock:()=>time)..seed('home',owner:'me')..seed('enemy')..seed('enemy2');
  final u=g.heroes.units.single;
  expect(g.startSiege('enemy',ArmyAttackPlan(null,{u.id}),remote:false,verified:true),true);
  expect(g.availableHeroes,isEmpty);expect(g.trainCard(u.id),false);
  expect(g.saveHeroStationing('home',{u.id:HeroRole.defense}),false);
  expect(g.startSiege('enemy2',ArmyAttackPlan(null,{u.id}),remote:false,verified:true),false);
  expect(g.dispatchMarch('home',null,{u.id},HeroRole.defense),false);
  time+=Rules.dayMs;g.tick();expect(g.sieges,isEmpty);
 });
 test('march persists and only arrives at deadline',(){
  var time=t;final g=Game.newCampaign(clock:()=>time)..seed('home',owner:'me');
  final u=g.heroes.units.single;
  expect(g.dispatchMarch('home',null,{u.id},HeroRole.defense),true);
  expect(g.heroGarrison('home'),isEmpty);expect(g.availableHeroes,isEmpty);
  time+=5*60000;final loaded=Game.fromJson(g.toJson(),clock:()=>time)..tick();
  expect(loaded.heroGarrison('home').single.id,u.id);expect(loaded.marches,isEmpty);
 });
 test('milestone rewards once, market daily limit, demo advance is isolated',(){
  final g=Game.newCampaign(clock:()=>t)..seed('home',owner:'me')..seed('b',owner:'me')..seed('c',owner:'me');
  expect(g.claimCampaignReward('threePlots'),true);expect(g.heroes.units.length,2);
  expect(g.claimCampaignReward('threePlots'),false);
  expect(g.demoAdvance(60),false);g.campaignDemo=true;expect(g.demoAdvance(60),true);
  final loaded=Game.fromJson(g.toJson(),clock:()=>t);expect(loaded.demoAdvance(60),false);
  expect(loaded.claimCampaignReward('threePlots'),false);
 });
 test('sabotage income is split precisely at recovery time',(){
  var time=t;final g=Game.newCampaign(clock:()=>time)..seed('home',owner:'me',level:6);
  final base=g.gold;g.cell('home').sabotageUntil=t+12*Rules.hourMs;
  expect(g.hourlyIncome,1.5);
  time+=24*Rules.hourMs;g.accrue(time);
  expect(g.gold-base,54);expect(g.hourlyIncome,3);
 });
 test('bot defense shares six unique units across plots',(){
  final g=Game.newCampaign(clock:()=>t);
  for(var i=0;i<8;i++){g.seed('bot$i',level:1);}
  final all=[for(var i=0;i<8;i++)...g.heroDefenders('bot$i')];
  expect(all.length,6);expect(all.map((u)=>u.id).toSet().length,6);
  expect(g.heroDefenders('bot0').length,lessThanOrEqualTo(2));
 });
 test('march origin persists and late reinforcements are rejected',(){
  var time=t;final g=Game.newCampaign(clock:()=>time)..seed('home',owner:'me')..seed('other',owner:'me');
  g.travelTime=(_,__)=>30;
  final u=g.heroes.units.single;expect(g.saveHeroStationing('other',{u.id:HeroRole.defense}),true);
  expect(g.announceBotSiege('home'),true);
  time+=Rules.dayMs-30*60000;
  expect(g.dispatchMarch('home','other',{u.id},HeroRole.defense),false);
  expect(u.assignment,'other');
  // Use a separate order to avoid manipulating a running clock backwards.
  time+=Rules.dayMs;
  final h=Game.newCampaign(clock:()=>time)..seed('home',owner:'me')..seed('other',owner:'me');
  h.travelTime=(_,__)=>30;final unit=h.heroes.units.single;
  expect(h.saveHeroStationing('other',{unit.id:HeroRole.defense}),true);
  expect(h.dispatchMarch('home','other',{unit.id},HeroRole.defense),true);
  time+=15*60000;
  final loaded=Game.fromJson(h.toJson(),clock:()=>time);
  expect(loaded.marches.single.source,'other');
  expect(loaded.marches.single.progress(time),closeTo(.5,.0001));
  expect(loaded.availableHeroes,isEmpty);
 });
 test('friendly challenge rewards only once, never changes hero or plot state',(){
  final g=Game.newCampaign(clock:()=>t);
  expect(g.claim('home',verified:true),true);
  final mage=g.heroes.add('mage_mythic')..level=10;
  final initialGold=g.gold,initialXp=g.xp;
  final r=g.friendlyChallenge('Atlas',{mage.id})!;
  expect(r.won,true);expect(r.xp,10);expect(g.xp,initialXp+10);
  expect(g.gold,initialGold);expect(mage.readyAt,0);expect(mage.assignment,isNull);
  expect(g.cell('home').owner,'me');
  expect(g.friendlyChallenge('Atlas',{mage.id})!.xp,0);
  final loaded=Game.fromJson(g.toJson(),clock:()=>t);
  expect(loaded.friendlyChallenge('Atlas',{mage.id})!.xp,0);
  expect(loaded.saveHeroStationing('home',{mage.id:HeroRole.defense}),true);
  expect(loaded.friendlyChallenge('Atlas',{mage.id}),isNull);
 });
 test('incoming raid and sabotage keep ownership',(){
  var time=t;final g=Game.newCampaign(clock:()=>time)..seed('home',owner:'me');
  expect(g.announceBotSiege('home',type:CampaignAttack.raid),true);
  time+=12*Rules.hourMs;g.tick();expect(g.cell('home').owner,'me');
  expect(g.lastHeroReplay!.outcome,contains('Überfall'));
  time+=Rules.dayMs;g.tick();
  expect(g.announceBotSiege('home',type:CampaignAttack.sabotage),true);
  time+=12*Rules.hourMs;g.tick();expect(g.cell('home').owner,'me');
  expect(g.cell('home').sabotageUntil,time+12*Rules.hourMs);
 });
}
