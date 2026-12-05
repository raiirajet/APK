import 'dart:math';

class HeroKind {
  final String id,name,rarity,ability;
  final int attack,defense,price;
  final int tier;
  const HeroKind(this.id,this.name,this.rarity,this.attack,this.defense,this.price,this.ability,{this.tier=0});
  String get classId=>id.split('_').first;
  String get tierName=>heroTierNames[tier];
  String get title=>tier==0?name:'$name · $tierName';
}
const heroKinds = [
  HeroKind('sword','Schwertkämpfer','Gewöhnlich',40,30,80,'Allrounder'),
  HeroKind('archer','Bogenschütze','Gewöhnlich',55,20,100,'+20 % Angriff gegen Schildwächter'),
  HeroKind('guard','Schildwächter','Selten',20,75,180,'+25 % Verteidigung gegen Reiter'),
  HeroKind('rider','Reiter','Selten',80,35,220,'+25 % Angriff gegen Bogenschützen'),
  HeroKind('assassin','Assassine','Episch',90,15,400,'+20 % Angriff gegen Kommandanten'),
  HeroKind('paladin','Paladin','Legendär',75,100,750,'20 % weniger Verwundungen (nicht stapelbar)'),
  HeroKind('mage','Magier','Episch',100,25,450,'Halbiert den Gebäudebonus (nicht stapelbar)'),
  HeroKind('commander','Kommandant','Legendär',60,60,800,'+10 % Kampfkraft (nicht stapelbar)'),
];
const heroTierNames=['Standard','Premium','Elite','Mythisch'];
const heroTierSuffixes=['','_premium','_elite','_mythic'];
final allHeroKinds=List<HeroKind>.unmodifiable([
  for(var tier=0;tier<heroTierNames.length;tier++)
    for(final base in heroKinds)
      if(tier==0)base else HeroKind(
        base.id+heroTierSuffixes[tier],base.name,base.rarity,
        base.attack+tier*10,base.defense+tier*10,
        base.price*(tier+1),base.ability,tier:tier),
]);
HeroKind? heroKind(String id) {
  for(final k in allHeroKinds) { if(k.id==id) return k; }
  return null;
}
enum HeroRole { defense, reserve }
extension HeroRoleLabel on HeroRole {
  String get label=>this==HeroRole.defense?'Verteidigung':'Angriffsreserve';
}
class HeroUnit {
  final int id;
  final String kindId;
  int level,readyAt;
  String? assignment;
  HeroRole role;
  HeroUnit(this.id,this.kindId,{this.level=1,this.readyAt=0,this.assignment,this.role=HeroRole.defense});
  void station(String id,HeroRole newRole){assignment=id;role=newRole;}
  void release(){assignment=null;role=HeroRole.defense;}
  HeroKind get kind=>heroKind(kindId)!;
  String get classId=>kind.classId;
  double get attack=>kind.attack*(1+(level-1)*.1);
  double get defense=>kind.defense*(1+(level-1)*.1);
  bool ready(int now)=>readyAt<=now;
  Map<String,dynamic> toJson()=>{'id':id,'kind':kindId,'level':level,'readyAt':readyAt,'assignment':assignment,'role':assignment==null?null:role.name};
  factory HeroUnit.fromJson(Map<String,dynamic> j)=>HeroUnit(j['id'] as int,j['kind'] as String,level:(j['level'] as int? ??1).clamp(1,10).toInt(),readyAt:j['readyAt'] as int? ??0,assignment:j['assignment'] as String?,role:j['assignment']!=null&&j['role']=='reserve'?HeroRole.reserve:HeroRole.defense);
}
class HeroBattle {
  final double attack,defense;
  const HeroBattle(this.attack,this.defense);
  bool get attackerWins=>attack>defense;
}
/// Detached playback data; never references mutable HeroUnit instances.
class BattleFigure {
  final int id,level;
  final String kindId;
  final bool wounded;
  const BattleFigure(this.id,this.kindId,this.level,{this.wounded=false});
  HeroKind get kind=>heroKind(kindId)!;
  factory BattleFigure.fromUnit(HeroUnit u,{bool wounded=false})=>
    BattleFigure(u.id,u.kindId,u.level,wounded:wounded);
}
class BattleReplay {
  final List<BattleFigure> attackers,defenders;
  final HeroBattle result;
  final bool playerAttacks,practice;
  final String opponent,outcome,report;
  final int cost,diamonds,reward,xp;
  final int? buildingLevelAfter;
  final HeroPowerBreakdown? breakdown;
  BattleReplay({required Iterable<BattleFigure> attackers,required Iterable<BattleFigure> defenders,
    required this.result,required this.playerAttacks,required this.opponent,required this.outcome,
    required this.report,this.cost=0,this.diamonds=0,this.reward=0,this.xp=0,this.practice=false,this.buildingLevelAfter,this.breakdown})
    :attackers=List.unmodifiable(attackers),defenders=List.unmodifiable(defenders);
  bool get won=>playerAttacks?result.attackerWins:!result.attackerWins;
  int get wounded=>(playerAttacks?attackers:defenders).where((u)=>u.wounded).length;
  factory BattleReplay.training(List<HeroUnit> attackers,List<HeroUnit> defenders,HeroBattle result)=>
    BattleReplay(attackers:attackers.map((u)=>BattleFigure.fromUnit(u)),
      defenders:defenders.map((u)=>BattleFigure.fromUnit(u)),result:result,playerAttacks:true,
      opponent:'Atlas',outcome:'Übung beendet · kein Gebietswechsel',breakdown:explainHeroBattle(attackers,defenders,1),report:'Kostenloser Übungskampf. Keine Änderungen am Spielstand.',practice:true);
}
int heroCapacity(int buildingLevel)=>[3,5,8,12,16,20][buildingLevel.clamp(1,6).toInt()-1];
const heroAttackSlots=6;
const hospitalUpgradeCosts=[250,600,1200];
int hospitalReduction(int level)=>level.clamp(0,3).toInt()*15;
int heroRecoveryMs(bool won,int hospitalLevel)=>
  (won?15:60)*60000*(100-hospitalReduction(hospitalLevel))~/100;
String heroRecoveryLabel(int milliseconds){
  final seconds=(max(0,milliseconds)+999)~/1000;
  final hours=seconds~/3600,minutes=(seconds~/60)%60;
  final s=(seconds%60).toString().padLeft(2,'0');
  return hours>0?'${hours}h ${minutes.toString().padLeft(2,'0')}m ${s}s':'${minutes}m ${s}s';
}
const heroAttackAssignment='attack';
class HeroPowerBreakdown {
  final double baseAttack,baseDefense,counterAttack,counterDefense,commanderAttack,commanderDefense,fortDefense;
  final HeroBattle battle;
  const HeroPowerBreakdown(this.baseAttack,this.baseDefense,this.counterAttack,this.counterDefense,
    this.commanderAttack,this.commanderDefense,this.fortDefense,this.battle);
}
HeroBattle calculateHeroBattle(List<HeroUnit> attackers,List<HeroUnit> defenders,int buildingLevel) =>
  explainHeroBattle(attackers,defenders,buildingLevel).battle;
HeroPowerBreakdown explainHeroBattle(List<HeroUnit> attackers,List<HeroUnit> defenders,int buildingLevel) {
  double share(List<HeroUnit> army,String kind)=>army.isEmpty?0.0:army.where((u)=>u.classId==kind).length/army.length;
  double a=0,d=0;
  for(final u in attackers) {
    final bonus=switch(u.classId) {
      'archer'=>.20*share(defenders,'guard'),
      'rider'=>.25*share(defenders,'archer'),
      'assassin'=>.20*share(defenders,'commander'),
      _=>0.0,
    };
    a+=u.attack*(1+bonus);
  }
  for(final u in defenders) {
    d+=u.defense*(1+(u.classId=='guard' ? .25*share(attackers,'rider'):0.0));
  }
  final ba=attackers.fold<double>(0,(s,u)=>s+u.attack),bd=defenders.fold<double>(0,(s,u)=>s+u.defense);
  final ca=a-ba,cd=d-bd;
  final beforeCommanderA=a,beforeCommanderD=d;
  if(attackers.any((u)=>u.classId=='commander'))a*=1.1;
  if(defenders.any((u)=>u.classId=='commander'))d*=1.1;
  final commanderA=a-beforeCommanderA,commanderD=d-beforeCommanderD;
  final beforeFort=d;
  final fort=[0.0,.05,.10,.20,.30,.40][buildingLevel.clamp(1,6).toInt()-1];
  d*=1+fort*(attackers.any((u)=>u.classId=='mage') ? .5:1);
  return HeroPowerBreakdown(ba,bd,ca,cd,commanderA,commanderD,d-beforeFort,HeroBattle((a*100).round()/100,(d*100).round()/100));
}
List<HeroUnit> heroBotArmy(String owner,int level,{required bool attack}) {
  final patterns=attack
    ? <String,List<String>>{'Atlas':['sword','rider','archer','sword','mage','commander'],'Nova':['archer','assassin','sword','rider','mage','commander'],'Orion':['sword','guard','rider','sword','paladin','commander']}
    : <String,List<String>>{'Atlas':['guard','sword','archer','paladin','guard','commander'],'Nova':['archer','guard','sword','mage','guard','commander'],'Orion':['guard','sword','guard','paladin','sword','commander']};
  final pattern=patterns[owner]??patterns['Atlas']!;
  final count=min(heroCapacity(level),min(6,level+2));
  return List.generate(count,(i)=>HeroUnit(-i-1,pattern[i]));
}
const maxArmyTemplates=20;
class ArmyTemplate {
  final int id;
  final String name;
  final String? source;
  final Set<int> unitIds;
  ArmyTemplate(this.id,this.name,this.source,Iterable<int> ids):unitIds=Set.unmodifiable(ids);
  Map<String,dynamic> toJson()=>{'id':id,'name':name,'source':source,'units':unitIds.toList()};
  static ArmyTemplate? parse(dynamic raw){
    if(raw is! Map)return null;
    final id=raw['id'],name=raw['name'],source=raw['source'],units=raw['units'];
    if(id is! int||id<=0||name is! String||name.trim().isEmpty||name.trim().length>32||
      (source!=null&&(source is! String||source.isEmpty))||units is! List||
      units.isEmpty||units.length>heroAttackSlots||units.any((u)=>u is! int||u<=0))return null;
    final ids=units.cast<int>().toSet();
    if(ids.length!=units.length)return null;
    return ArmyTemplate(id,name.trim(),source as String?,ids);
  }
}
class ArmyAttackPlan {
  final String? source;
  final Set<int> unitIds;
  ArmyAttackPlan(this.source,Iterable<int> ids):unitIds=Set.unmodifiable(ids);
}
class HeroRoster {
  final units=<HeroUnit>[];
  final reports=<String>[];
  final armies=<ArmyTemplate>[];
  int nextArmyId=1;
  final portraits=<String,String>{};
  int nextId=1;
  HeroRoster({bool starter=true}) {
    if(starter) {
      for(final kind in heroKinds) { add(kind.id); }
      add('sword');add('sword');add('guard');add('guard');
    }
  }
  HeroUnit add(String kind,{String? assignment}) {
    final u=HeroUnit(nextId++,kind,assignment:assignment);
    units.add(u);
    return u;
  }
  List<HeroUnit> assigned(String location,int now)=>units.where((u)=>u.assignment==location&&u.ready(now)).toList();
  void report(String value) {
    reports.insert(0,value);
    if(reports.length>30)reports.removeLast();
  }
  int injure(List<HeroUnit> army,{required bool won,required double ratio,required int now,int hospitalLevel=0}) {
    final rate=ratio>=1.5?(won ? .05:.40):ratio>=1.2?(won ? .10:.30):(won ? .20:.25);
    final protection=army.any((u)=>u.classId=='paladin') ? .8:1.0;
    final count=min(army.length-(won&&army.isNotEmpty?1:0),(army.length*rate*protection).round());
    final ordered=[...army]..sort((a,b)=>a.id.compareTo(b.id));
    for(final u in ordered.take(count)) {
      u.readyAt=now+heroRecoveryMs(won,hospitalLevel);
      u.release();
    }
    return count;
  }
  Map<String,dynamic> toJson()=>{'units':units.map((u)=>u.toJson()).toList(),'nextId':nextId,'reports':reports,'portraits':portraits,'armies':armies.map((a)=>a.toJson()).toList(),'nextArmyId':nextArmyId};
  factory HeroRoster.fromJson(Map<String,dynamic> j) {
    final r=HeroRoster(starter:false);
    for(final raw in j['units']??[]) {
      final m=Map<String,dynamic>.from(raw);
      if(heroKind(m['kind'] as String)==null)continue;
      final u=HeroUnit.fromJson(m);
      if(u.id>0&&!r.units.any((v)=>v.id==u.id))r.units.add(u);
    }
    r.nextId=max(j['nextId'] as int? ??1,r.units.fold(0,(int a,u)=>max(a,u.id))+1);
    r.reports.addAll(List<String>.from(j['reports']??[]).take(30));
    r.portraits.addAll(Map<String,String>.from(j['portraits']??{}));
    final saved=j['armies'];
    if(saved is List){for(final raw in saved){
      final a=ArmyTemplate.parse(raw);
      if(a!=null&&!r.armies.any((v)=>v.id==a.id)&&r.armies.length<maxArmyTemplates)r.armies.add(a);
    }}
    final next=j['nextArmyId'];
    r.nextArmyId=max(next is int?next:1,r.armies.fold(0,(int n,a)=>max(n,a.id))+1);
    return r;
  }
}
