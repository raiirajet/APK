import 'dart:math';
import 'heroes.dart';
import 'campaign.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';

class Rules {
  static const baseValue=300, localCost=50, extraRemoteDiamonds=10;
  static const masterPrice=300,freePlotMin=300,freePlotMax=20000,freePlotDailyLimit=2;
  static int freePlotPrice(String id){
    var hash=2166136261;
    for(final c in id.toLowerCase().codeUnits){hash=((hash^c)*16777619)&0xffffffff;}
    return freePlotMin+(hash%((freePlotMax-freePlotMin)~/100+1))*100;
  }
  static const dayMs=86400000, hourMs=3600000, presenceMs=30000;
  static const passiveCap=1000; // Gold per 24h, accrued continuously
  static const int? extraRemoteLimit=null;
  static const upgrades=[100,300,750,1500,3000];
  static const incomeCents=[10,25,50,100,200,300];
  static const income=[0.10,0.25,0.50,1.00,2.00,3.00];
  static const dailyGold=50,welcomeGold=100;
  static const tutorialRevision=4;
  static const double captureRadiusMeters=1000;
  static const goldPackages={1000:290,5000:1190,12500:2490,30000:4990};
  static const dailyMissionGold=10;
  static const weeklyGoals={'claim':3,'upgrade':5,'win':3,'rent':5};
  static const weeklyReward=50;
  static const landBands={'Land':(300,750),'Wohnquartier':(750,2000),'Dorfzentrum':(2000,4000),'Stadtzentrum':(4000,8000),'Grossstadt':(8000,15000),'Sehenswürdigkeit':(15000,20000)};
  static int locationPrice(String id,String zone){final bounds=landBands[zone]??landBands['Land']!;return bounds.$1+((freePlotPrice(id)-freePlotMin)*(bounds.$2-bounds.$1)~/(freePlotMax-freePlotMin));}
  static const rent=[5,10,25,50,100,200];
  static const remoteCosts=[100,250,500,1000,2500,5000];
  static const buildings=['Unbebautes Grundstück','Kleines Haus','Villa','Wohnblock','Hochhaus','Wolkenkratzer'];
  static const diamondPackages={50:200,150:500,250:800,500:1500};
  static const ranks={1:'Siedler',5:'Grundbesitzer',10:'Eroberer',25:'Investor',50:'Kommandant',100:'General',250:'Tycoon',500:'König',1000:'Magnat',2000:'Kaiser',5000:'Imperator',10000:'Weltherrscher'};
  static String rank(int count){var s='Entdecker';for(final e in ranks.entries){if(count>=e.key)s=e.value;}return s;}
  static int investment(int level)=>upgrades.take(level-1).fold(0,(a,b)=>a+b);
  static int minimumPrice(int level,{int land=baseValue})=>((land+investment(level))*5+3)~/4;
}
class Territory {
  String owner;
  int level,protectedUntil,rentReceived,landValue,hospitalLevel;
  String zone;
  String customName='';
  int barracks=0,sabotageUntil=0;
  final designs=<String,String>{};
  Territory({this.owner='',this.level=1,this.protectedUntil=0,this.rentReceived=0,this.landValue=Rules.baseValue,this.zone='Land',this.hospitalLevel=0});
  double get income=>Rules.income[level-1];
  int get rent=>Rules.rent[level-1];
  int get investment=>Rules.investment(level);
  int get value=>landValue+investment;
  int get minimumPrice=>Rules.minimumPrice(level,land:landValue);
  Map<String,dynamic> toJson()=>{'owner':owner,'level':level,'protectedUntil':protectedUntil,'rentReceived':rentReceived,'landValue':landValue,'zone':zone,'designs':designs,'hospitalLevel':hospitalLevel,'customName':customName,'barracks':barracks,'sabotageUntil':sabotageUntil};
  factory Territory.fromJson(Map<String,dynamic> j)=>Territory(owner:j['owner']??'',level:(j['level'] as int? ??1).clamp(1,6).toInt(),protectedUntil:j['protectedUntil']??0,rentReceived:j['rentReceived']??0,landValue:(j['landValue'] as int? ??Rules.baseValue).clamp(Rules.freePlotMin,Rules.freePlotMax).toInt(),zone:j['zone']??'Land',hospitalLevel:(j['hospitalLevel'] is int?j['hospitalLevel'] as int:0).clamp(0,min(3,(j['level'] as int? ??1).clamp(1,6).toInt())).toInt())..customName=((j['customName'] is String&&(j['customName'] as String).length<=32)?(j['customName'] as String).trim():'')..barracks=((j['barracks'] as int? ??0).clamp(0,min(4,(j['level'] as int? ??1).clamp(1,6).toInt())).toInt())..sabotageUntil=(j['sabotageUntil'] as int? ??0)..designs.addAll(Map<String,String>.from(j['designs']??{}));
}
class Scores {
  final int reaction,memory,timing;
  const Scores(this.reaction,this.memory,this.timing);
  bool get valid=>reaction>=0&&reaction<=10000&&memory>=0&&memory<=6&&timing>=0&&timing<=1000;
  int winsAgainst(Scores d)=>(reaction<d.reaction?1:0)+(memory>d.memory?1:0)+(timing<d.timing?1:0);
  Map<String,dynamic> toJson()=>{'reaction':reaction,'memory':memory,'timing':timing};
  factory Scores.fromJson(Map<String,dynamic> j)=>Scores(j['reaction'],j['memory'],j['timing']);
}
class Duel {
  final String id,cell,attacker,defender;
  final int seed,started;
  int deadline;
  Scores? result,baseline;
  bool defenseStarted=false,remote=false;
  Duel({required this.id,required this.cell,required this.attacker,required this.defender,required this.seed,required this.started,required this.deadline,this.result,this.baseline});
  Map<String,dynamic> toJson()=>{'id':id,'cell':cell,'attacker':attacker,'defender':defender,'seed':seed,'started':started,'deadline':deadline,'result':result?.toJson(),'baseline':baseline?.toJson(),'defenseStarted':defenseStarted,'remote':remote};
  factory Duel.fromJson(Map<String,dynamic> j)=>Duel(id:j['id'],cell:j['cell'],attacker:j['attacker'],defender:j['defender'],seed:j['seed'],started:j['started'],deadline:j['deadline'],result:j['result']==null?null:Scores.fromJson(Map<String,dynamic>.from(j['result'])),baseline:j['baseline']==null?null:Scores.fromJson(Map<String,dynamic>.from(j['baseline'])))..defenseStarted=(j['defenseStarted']==true)..remote=(j['remote']==true);
}
class Offer {
  final String id,cell,buyer,seller;
  final int amount;
  Offer(this.id,this.cell,this.buyer,this.seller,this.amount);
  Map<String,dynamic> toJson()=>{'id':id,'cell':cell,'buyer':buyer,'seller':seller,'amount':amount};
  factory Offer.fromJson(Map<String,dynamic> j)=>Offer(j['id'],j['cell'],j['buyer'],j['seller'],j['amount']);
}
class Transaction {
  final int at,amount;
  final String kind,detail,currency;
  Transaction(this.at,this.amount,this.kind,this.detail,{this.currency='gold'});
  Map<String,dynamic> toJson()=>{'at':at,'amount':amount,'kind':kind,'detail':detail,'currency':currency};
  factory Transaction.fromJson(Map<String,dynamic> j)=>Transaction(j['at'],j['amount'],j['kind'],j['detail'],currency:j['currency']??'gold');
}
abstract class GameRepository {
  Future<Map<String,dynamic>?> load();
  Future<void> save(Map<String,dynamic> data);
}
class Activity {
 final int at;final String kind;final int points;
 const Activity(this.at,this.kind,this.points);
 Map<String,dynamic> toJson()=>{'at':at,'kind':kind,'points':points};
 factory Activity.fromJson(Map<String,dynamic> j)=>Activity(j['at'],j['kind'],j['points']);
}
class Game {
  final Random random;
  final int Function() clock;
  Game({Random? random,int Function()? clock}):random=random??Random(),clock=clock??_clock;
  static int _clock()=>DateTime.now().millisecondsSinceEpoch;
  int gold=0,diamonds=500,xp=0,wins=0,losses=0,offset=0,lastAccrual=0,remainder=0,remoteCount=0,rentTotal=0,freePlotCount=0;
  String day='',nickname='Explorer',country='CH',frame='Silver',territorySkin='Ocean',avatarPhoto='',language='de';
  bool tutorialSeen=false,dark=true,demoSeeded=false,sound=true,vibration=true;
  int tutorialRevision=0;
  bool accountRequired=false,accountVerified=false,signedIn=false;
  String accountEmail='',accountSalt='',accountDigest='';
  bool get canPlay=>!accountRequired||(signedIn&&accountVerified);
  bool get hasAccount=>accountDigest.isNotEmpty;
  String _digest(String password,String salt){List<int> bytes=utf8.encode('$salt:$password');for(var i=0;i<10000;i++){bytes=sha256.convert(bytes).bytes;}return base64Encode(bytes);}
  bool registerLocal(String name,String email,String password){final mail=email.trim();if(hasAccount||name.trim().length<3||name.trim().length>24||!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(mail)||password.length<8||password.length>128)return false;nickname=name.trim();accountEmail=mail.toLowerCase();final secure=Random.secure();accountSalt=base64Encode(List.generate(24,(_)=>secure.nextInt(256)));accountDigest=_digest(password,accountSalt);accountVerified=false;signedIn=true;return true;}
  bool verifyLocal(String code){if(!hasAccount||!signedIn||code!='123456')return false;accountVerified=true;return true;}
  bool signInLocal(String email,String password){if(!hasAccount||accountEmail!=email.trim().toLowerCase()||password.length>128||_digest(password,accountSalt)!=accountDigest)return false;signedIn=true;return true;}
  void signOutLocal(){signedIn=false;}
  bool get needsTutorial=>!tutorialSeen||tutorialRevision<Rules.tutorialRevision;
  void completeTutorial(){tutorialSeen=true;tutorialRevision=Rules.tutorialRevision;}
  int get dailyCompleted=>missions.where((m)=>m!='income').length;
  int get weeklyCompleted=>Rules.weeklyGoals.keys.where((k)=>weeklyClaimed.contains('$weekKey/$k')).length;
  final activity=<Activity>[];
  final friends=<String>{};
  final weeklyClaimed=<String>{};
  final plotZones=<String,String>{};
  final blockedPlots=<String>{};
  // The real app installs a non-persisted, fail-closed policy on startup.
  // Tutorial and isolated model tests deliberately use a separate simulation.
  String? Function(String id)? geographicRestriction;
  String? plotRestriction(String id)=>blockedPlots.contains(id)?'Lokal gesperrtes Gebiet':geographicRestriction?.call(id);
  bool plotBlocked(String id)=>plotRestriction(id)!=null;
  void blockPlot(String id){if(id.isNotEmpty)blockedPlots.add(id);}
  String privateToken(String value)=>value.startsWith('v1:')?value:'v1:${sha256.convert(utf8.encode('$playerId/$value'))}';
  bool noteVisit(String id){tick();if(!canPlay||plotBlocked(id)||missions.contains('visit'))return false;final added=visited.add(privateToken(id));if(visited.length>=3){mission('visit');visited.clear();}return added;}
  void prunePresence(){rentCooldown.removeWhere((_,at)=>now-at>=Rules.dayMs);if(missions.contains('visit'))visited.clear();}
  int get playerLevel=>1+xp~/100;
  int? get nextRankAt{for(final n in Rules.ranks.keys){if(n>own)return n;}return null;}
  String get weekKey=>DateTime.fromMillisecondsSinceEpoch(periodStart('Woche'),isUtc:true).toIso8601String().substring(0,10);
  int periodStart(String period){final d=DateTime.fromMillisecondsSinceEpoch(now,isUtc:true);final today=DateTime.utc(d.year,d.month,d.day);return (period=='Woche'?today.subtract(Duration(days:d.weekday-1)):period=='Monat'?DateTime.utc(d.year,d.month):DateTime.utc(1970)).millisecondsSinceEpoch;}
  int activityCount(String kind,String period)=>activity.where((a)=>a.kind==kind&&a.at>=periodStart(period)&&a.at<=now).length;
  int competitionPoints(String period)=>activity.where((a)=>a.at>=periodStart(period)&&a.at<=now).fold(0,(s,a)=>s+a.points);
  bool toggleFriend(String name){if(!bots.containsKey(name))return false;if(!friends.remove(name))friends.add(name);return true;}
  void event(String kind,int points,{int? at}){final stamp=at??now;activity.add(Activity(stamp,kind,points));xp+=points;final goal=Rules.weeklyGoals[kind];final d=DateTime.fromMillisecondsSinceEpoch(stamp,isUtc:true);final start=DateTime.utc(d.year,d.month,d.day).subtract(Duration(days:d.weekday-1));final key=start.toIso8601String().substring(0,10);final count=activity.where((a)=>a.kind==kind&&a.at>=start.millisecondsSinceEpoch&&a.at<start.millisecondsSinceEpoch+7*Rules.dayMs).length;if(goal!=null&&count>=goal&&weeklyClaimed.add('$key/$kind')){record(Rules.weeklyReward,'weeklyMission',kind,at:stamp);notice('Wochenmission abgeschlossen: $kind');}milestones();}
  void setPlotZone(String id,String zone){if(id.isNotEmpty&&Rules.landBands.containsKey(zone))plotZones[id]=zone;}
  String plotZone(String id)=>plotZones[id]??'Land';
  int plotPrice(String id)=>Rules.locationPrice(id,plotZone(id));
  String plotCosmetic(String id,String c)=>cell(id).designs[c]??cosmetic(c);
  bool equipPlot(String id,String c,String n){final t=cell(id);if(plotBlocked(id)||t.owner!='me'||!['building','roof','facade','light'].contains(c))return false;if(n.isNotEmpty&&(!ownedExtras.contains('$c/$n')||!extras[c]!.containsKey(n)))return false;t.designs[c]=n;return true;}

  String playerId=DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  int joined=DateTime.now().millisecondsSinceEpoch;
  HeroRoster heroes=HeroRoster();
  bool strategic=false,starterPlotClaimed=false;
  bool campaignDemo=false;
  final campaignRewards=<String>{};
  String marketDay='',challengeDay='';
  final recruits=<RecruitOrder>[];
  final sieges=<SiegeOrder>[];
  final marches=<MarchOrder>[];
  int nextCampaignId=1;
  bool _advancing=false;
  int Function(String?,String)? travelTime;
  int marchMinutes(String? source,String target)=>source==null?5:(travelTime?.call(source,target)??120).clamp(5,120).toInt();
  static Game newCampaign({int Function()? clock}){
    final g=Game(clock:clock)..strategic=true;
    g.heroes=HeroRoster(starter:false)..add('sword');
    g.diamonds=0;g.tick();g.record(500-g.gold,'starter','Startgold');return g;
  }
  bool demoAdvance(int minutes){
    if(!campaignDemo||minutes<=0||minutes>1440)return false;
    offset+=minutes*60000;tick();return true;
  }
  bool campaignRewardAvailable(String id)=>strategic&&canPlay&&!campaignRewards.contains(id)&&(switch(id){
    'firstPlot'=>own>=1,'threePlots'=>own>=3,'firstVictory'=>wins>=1,_=>false,
  });
  bool claimCampaignReward(String id){
    tick();if(!campaignRewardAvailable(id))return false;
    if(id=='threePlots'&&heroes.units.length+recruits.length>=200)return false;
    campaignRewards.add(id);
    if(id=='threePlots'){heroes.add('guard');notice('Meilensteintruhe: Schildwächter erhalten.');}
    else{record(id=='firstPlot'?100:150,'campaignReward',id);}
    return true;
  }
  List<HeroKind> get dailyHeroMarket{
    final date=DateTime.fromMillisecondsSinceEpoch(now,isUtc:true);
    final rotation=date.difference(DateTime.utc(2026,1,1)).inDays;
    return List.generate(3,(i)=>heroKinds[(rotation+i*3)%heroKinds.length]);
  }
  String get currentMarketDay=>DateTime.fromMillisecondsSinceEpoch(now,isUtc:true).toIso8601String().substring(0,10);
  int marketPrice(HeroKind kind)=>recruitPrice(kind)*9~/10;
  bool canBuyMarket(String id){
    final kind=heroKind(id);
    return strategic&&canPlay&&kind!=null&&dailyHeroMarket.any((k)=>k.id==id)&&marketDay!=currentMarketDay&&
      bestBarracks>=requiredBarracks(kind)&&gold>=marketPrice(kind)&&heroes.units.length+recruits.length<200&&recruits.length<max(1,bestBarracks);
  }
  bool buyMarket(String id){
    tick();if(!canBuyMarket(id))return false;
    final k=heroKind(id)!;record(-marketPrice(k),'heroMarket',k.name);marketDay=currentMarketDay;
    recruits.add(RecruitOrder(nextCampaignId++,id,now+recruitMinutes(k)*60000));return true;
  }
  List<HeroUnit> challengeOpponent(String rival)=>bots.containsKey(rival)?heroBotArmy(rival,1,attack:false).take(2).toList():[];
  BattleReplay? friendlyChallenge(String rival,Set<int> ids){
    tick();
    if(!strategic||!canPlay||!bots.containsKey(rival)||ids.isEmpty||ids.length>heroAttackSlots)return null;
    final a=availableHeroes.where((u)=>ids.contains(u.id)).toList(),d=challengeOpponent(rival);
    if(a.length!=ids.length||d.isEmpty)return null;
    final breakdown=explainHeroBattle(a,d,1),result=breakdown.battle;
    final reward=result.attackerWins&&challengeDay!=currentMarketDay?10:0;
    if(reward>0){challengeDay=currentMarketDay;event('friendlyChallenge',reward);}
    return BattleReplay(attackers:a.map((u)=>BattleFigure.fromUnit(u)),defenders:d.map((u)=>BattleFigure.fromUnit(u)),
      result:result,playerAttacks:true,opponent:rival,outcome:'Freundschaftskampf · kein Besitzwechsel',
      report:'Simulierter Freundschaftskampf gegen $rival · +$reward XP · keine Verletzungen oder Kosten',
      xp:reward,practice:true,breakdown:breakdown);
  }
  bool heroCommitted(int id)=>sieges.any((s)=>s.attacker=='me'&&s.units.contains(id))||marches.any((m)=>m.units.contains(id));
  String heroStatus(HeroUnit u)=>!u.ready(now)?'Lazarett':marches.any((m)=>m.units.contains(u.id))?'Unterwegs':heroCommitted(u.id)?'Im Angriff':u.assignment==null?'Frei':u.role.label;
  List<SiegeOrder> get incomingSieges=>sieges.where((s)=>s.defender=='me').toList();
  List<SiegeOrder> get outgoingSieges=>sieges.where((s)=>s.attacker=='me').toList();
  SiegeOrder? siegeAt(String id){for(final s in sieges){if(s.target==id)return s;}return null;}
  int get bestBarracks=>territories.entries.where((e)=>e.value.owner=='me'&&!plotBlocked(e.key)).fold<int>(0,(n,e)=>max(n,e.value.barracks));
  bool upgradeBarracks(String id){
    tick();final t=cell(id);
    if(!canManageStation(id)||t.barracks>=min(4,t.level)||gold<barracksCosts[t.barracks])return false;
    record(-barracksCosts[t.barracks],'barracks',id);t.barracks++;return true;
  }
  bool canRecruitCampaign(String id){
    final k=heroKind(id);
    return canPlay&&k!=null&&bestBarracks>=requiredBarracks(k)&&gold>=recruitPrice(k)&&
      heroes.units.length+recruits.length<200&&recruits.length<max(1,bestBarracks);
  }
  bool queueRecruit(String id){
    tick();if(!canRecruitCampaign(id))return false;
    final k=heroKind(id)!;record(-recruitPrice(k),'heroRecruit',k.name);
    recruits.add(RecruitOrder(nextCampaignId++,id,now+recruitMinutes(k)*60000));return true;
  }
  bool startSiege(String target,ArmyAttackPlan plan,{required bool remote,required bool verified,CampaignAttack type=CampaignAttack.siege}){
    tick();
    if(!strategic||!validArmyPlan(plan)||outgoingSieges.length>=3||!canDuel(target,'me',remote:remote,verified:verified))return false;
    final t=cell(target),price=remote?Rules.remoteCosts[t.level-1]:Rules.localCost,premium=remote?remoteDiamondCost:0;
    if(gold<price||diamonds<premium||remote&&!remoteAllowed)return false;
    record(-price,'siegeEscrow',target);recordDiamonds(-premium,'siegeEscrow',target);
    if(remote)remoteCount++;
    for(final u in armyAvailable(plan)){u.release();}
    sieges.add(SiegeOrder(nextCampaignId++,target,'me',t.owner,type,now+type.hours*Rules.hourMs,plan.unitIds,price,premium));
    cooldown['me/$target']=now;notice('${type.label} angekündigt: ${type.hours} Stunden.');return true;
  }
  bool announceBotSiege(String target,{CampaignAttack type=CampaignAttack.siege}){
    tick();if(!strategic||!canPlay||cell(target).owner!='me'||!canDuel(target,'Atlas',remote:true,verified:false)||incomingSieges.isNotEmpty)return false;
    final price=Rules.remoteCosts[cell(target).level-1];
    if(balance('Atlas')<price)return false;
    bots['Atlas']=balance('Atlas')-price;cooldown['Atlas/$target']=now;
    sieges.add(SiegeOrder(nextCampaignId++,target,'Atlas','me',type,now+type.hours*Rules.hourMs,{},price,0));
    notice('Atlas: ${type.label} · ${type.hours} Stunden Verteidigungszeit.');return true;
  }
  List<HeroUnit> campaignBotDefense(String owner,String target){
    final plots=territories.entries.where((e)=>e.value.owner==owner&&!plotBlocked(e.key)).map((e)=>e.key).toList()..sort();
    if(!plots.contains(target))return [];
    final roster=heroBotArmy(owner,6,attack:false),result=<HeroUnit>[];
    final assigned=<String,int>{};
    for(var i=0;i<roster.length;i++){
      final plot=plots[i%plots.length];
      final cap=min(heroCapacity(cell(plot).level),cell(plot).level+1);
      if((assigned[plot]??0)>=cap)continue;
      assigned[plot]=(assigned[plot]??0)+1;
      if(plot==target)result.add(roster[i]);
    }
    return result;
  }
  List<HeroUnit> campaignBotAttack(String owner,int level)=>heroBotArmy(owner,level,attack:true).take(3).map((u)=>HeroUnit(u.id-100,u.kindId,level:u.level)).toList();
  List<HeroUnit> siegeAttackers(SiegeOrder s)=>s.attacker=='me'?heroes.units.where((u)=>s.units.contains(u.id)&&u.ready(now)).toList():campaignBotAttack(s.attacker,cell(s.target).level);
  HeroBattle siegePreview(SiegeOrder s)=>calculateHeroBattle(siegeAttackers(s),heroDefenders(s.target),cell(s.target).level);
  bool dispatchMarch(String target,String? source,Set<int> ids,HeroRole role){
    tick();if(!strategic||ids.isEmpty||ids.length>reinforcementSlots(target))return false;
    final deadline=siegeAt(target)?.deadline;
    if(deadline!=null&&now+marchMinutes(source,target)*60000>=deadline)return false;
    final units=reinforcementCandidates(target,source).where((u)=>ids.contains(u.id)).toList();
    if(units.length!=ids.length)return false;
    for(final u in units){u.release();}
    marches.add(MarchOrder(nextCampaignId++,target,ids,role,now+marchMinutes(source,target)*60000,source:source,departed:now));return true;
  }
  void _advanceCampaign(int time){
    if(_advancing)return;
    _advancing=true;
    try{
      while(true){
        final due=<({int at,int priority,int id,void Function() run})>[
          for(final r in recruits)if(r.readyAt<=time)(at:r.readyAt,priority:0,id:r.id,run:(){recruits.remove(r);if(heroes.units.length<200){heroes.add(r.kind);notice('${heroKind(r.kind)!.title} ausgebildet.');}}),
          for(final s in sieges)if(s.deadline<=time)(at:s.deadline,priority:1,id:s.id,run:()=>_resolveSiege(s)),
          for(final d in duels)if(d.deadline<=time)(at:d.deadline,priority:1,id:-1,run:()=>_finish(d,d.baseline??const Scores(450,3,200),at:d.deadline)),
          for(final m in marches)if(m.arrival<=time)(at:m.arrival,priority:2,id:m.id,run:()=>_arriveMarch(m)),
        ]..sort((a,b){final x=a.at.compareTo(b.at);if(x!=0)return x;final y=a.priority.compareTo(b.priority);return y!=0?y:a.id.compareTo(b.id);});
        if(due.isEmpty)break;
        accrue(due.first.at);due.first.run();
      }
    }finally{_advancing=false;}
  }
  void _arriveMarch(MarchOrder m){
    marches.remove(m);
    if(cell(m.target).owner!='me'||plotBlocked(m.target)){notice('Verstärkung zurück: Ziel nicht verfügbar.');return;}
    final slots=max(0,heroCapacity(cell(m.target).level)-heroes.assigned(m.target,m.arrival).length);
    for(final u in heroes.units.where((u)=>m.units.contains(u.id)&&u.ready(m.arrival)&&u.assignment==null&&!heroCommitted(u.id)).take(slots)){u.station(m.target,m.role);}
    notice('Verstärkung angekommen.');
  }
  void _resolveSiege(SiegeOrder s){
    sieges.remove(s);final t=cell(s.target);
    if(plotBlocked(s.target)||t.owner!=s.defender){
      if(s.attacker=='me'){record(s.cost,'siegeRefund',s.target,at:s.deadline);recordDiamonds(s.premium,'siegeRefund',s.target);}
      else{bots[s.attacker]=balance(s.attacker)+s.cost;}notice('Angriff aufgehoben.');return;
    }
    final a=s.attacker=='me'?heroes.units.where((u)=>s.units.contains(u.id)&&u.ready(s.deadline)).toList():campaignBotAttack(s.attacker,t.level);
    final def=s.defender=='me'?heroes.assigned(s.target,s.deadline).where((u)=>u.role==HeroRole.defense).toList():campaignBotDefense(s.defender,s.target);
    final breakdown=explainHeroBattle(a,def,t.level),result=breakdown.battle;
    final won=s.attacker=='me'?result.attackerWins:!result.attackerWins;
    final mine=s.attacker=='me'?a:def,low=min(result.attack,result.defense),high=max(result.attack,result.defense);
    final injured=heroes.injure(mine,won:won,ratio:low==0?double.infinity:high/low,now:s.deadline,hospitalLevel:bestHospitalLevel);
    final ra=a.map((u)=>BattleFigure.fromUnit(u,wounded:s.attacker=='me'&&!u.ready(s.deadline))).toList();
    final rd=def.map((u)=>BattleFigure.fromUnit(u,wounded:s.defender=='me'&&!u.ready(s.deadline))).toList();
    var reward=0,loot=0;
    if(result.attackerWins){
      if(s.type==CampaignAttack.siege){
        t.owner=s.attacker;t.customName='';t.designs.clear();t.level=max(1,t.level-1);
        t.hospitalLevel=min(t.hospitalLevel,min(3,t.level));t.barracks=min(t.barracks,min(4,t.level));
        t.rentReceived=0;offers.removeWhere((o)=>o.cell==s.target);
        if(s.attacker=='me'){reward=25;record(reward,'heroWin','Belagerung',at:s.deadline);}
      }else if(s.type==CampaignAttack.raid){
        loot=min(100,balance(s.defender)~/10);transfer(s.defender,s.attacker,loot,'raidLoss','raidLoot',s.target);if(s.attacker=='me')reward=loot;
      }else if(s.type==CampaignAttack.sabotage){t.sabotageUntil=s.deadline+12*Rules.hourMs;}
    }
    t.protectedUntil=max(t.protectedUntil,s.deadline+Rules.dayMs);
    if(won){wins++;event('win',25,at:s.deadline);if(DateTime.fromMillisecondsSinceEpoch(s.deadline,isUtc:true).toIso8601String().substring(0,10)==day)mission('win');}else{losses++;}
    syncHeroCards(at:s.deadline);
    final outcome=s.type==CampaignAttack.siege?(result.attackerWins?'Gebiet erobert':'Gebiet gehalten'):s.type==CampaignAttack.raid?(result.attackerWins?'Überfall: $loot Gold Beute':'Überfall abgewehrt'):result.attackerWins?'Einkommen 12 Stunden reduziert':'Sabotage abgewehrt';
    final report='${won?'Sieg':'Niederlage'} · ${s.type.label} · $outcome · Angriff ${result.attack} / Verteidigung ${result.defense} · Verwundete $injured/${mine.length}';
    heroes.report(report);notice(report);
    lastHeroReplay=BattleReplay(attackers:ra,defenders:rd,result:result,playerAttacks:s.attacker=='me',opponent:s.attacker=='me'?s.defender:s.attacker,outcome:outcome,report:report,cost:s.attacker=='me'?s.cost:0,diamonds:s.attacker=='me'?s.premium:0,reward:reward,xp:won?25:0,breakdown:breakdown,buildingLevelAfter:s.type==CampaignAttack.siege&&s.attacker=='me'&&won?t.level:null);
  }
  BattleReplay? lastHeroReplay;
  void syncHeroCards({int? at}){
    final counts=<String,int>{};
    for(final u in heroes.units){
      final id=u.assignment;if(id==null){u.release();continue;}
      final cap=cell(id).owner=='me'&&!plotBlocked(id)?heroCapacity(cell(id).level):0;
      final n=counts[id]??0;
      if(!u.ready(at??now)||n>=cap||heroCommitted(u.id)){u.release();}else{counts[id]=n+1;}
    }
  }
  List<HeroUnit> get woundedHeroes=>heroes.units.where((u)=>!u.ready(now)).toList()..sort((a,b)=>a.readyAt.compareTo(b.readyAt));
  bool renamePlot(String id,String name){
    tick();final title=name.trim();
    if(!canManageStation(id)||title.length>32||title.contains(RegExp(r'[\x00-\x1f\x7f]')))return false;
    cell(id).customName=title;return true;
  }
  int hospitalCapacity(String id)=>min(3,cell(id).level);
  int get bestHospitalLevel{
    var level=0;
    for(final e in territories.entries){
      if(e.value.owner=='me'&&!plotBlocked(e.key))level=max(level,e.value.hospitalLevel.clamp(0,hospitalCapacity(e.key)).toInt());
    }
    return level;
  }
  int? hospitalUpgradePrice(String id){
    final t=cell(id);
    if(!canManageStation(id)||t.hospitalLevel<0||t.hospitalLevel>=hospitalCapacity(id))return null;
    return hospitalUpgradeCosts[t.hospitalLevel];
  }
  bool upgradeHospital(String id,{required int expectedLevel,required int confirmedPrice}){
    tick();final t=cell(id);final price=hospitalUpgradePrice(id);
    if(price==null||price!=confirmedPrice||t.hospitalLevel!=expectedLevel||gold<price)return false;
    record(-price,'hospitalUpgrade',id);t.hospitalLevel++;return true;
  }
  int reinforcementSlots(String target)=>canManageStation(target)?max(0,heroCapacity(cell(target).level)-heroStationed(target).length-marches.where((m)=>m.target==target).fold<int>(0,(n,m)=>n+m.units.length)):0;
  List<HeroUnit> reinforcementCandidates(String target,String? source){
    if(!canManageStation(target)||source==target||(source!=null&&!canManageStation(source)))return [];
    return heroes.units.where((u)=>u.ready(now)&&!heroCommitted(u.id)&&u.assignment==source).toList();
  }
  bool reinforcePlot(String target,String? source,Set<int> ids,HeroRole role){
    if(strategic)return dispatchMarch(target,source,ids,role);
    tick();
    if(ids.isEmpty||ids.length>reinforcementSlots(target))return false;
    final candidates=reinforcementCandidates(target,source).where((u)=>ids.contains(u.id)).toList();
    if(candidates.length!=ids.length)return false;
    return saveHeroStationing(target,{
      for(final u in heroStationed(target))u.id:u.role,
      for(final u in candidates)u.id:role,
    },allowTransfers:true);
  }
  List<HeroUnit> get availableHeroes=>heroes.units.where((u)=>u.assignment==null&&u.ready(now)&&!heroCommitted(u.id)).toList();
  bool canManageStation(String id)=>canPlay&&cell(id).owner=='me'&&!plotBlocked(id)&&!duels.any((d)=>d.cell==id)&&(siegeAt(id)==null||siegeAt(id)!.defender=='me'&&siegeAt(id)!.deadline>now);
  List<HeroUnit> heroStationed(String id)=>cell(id).owner=='me'&&!plotBlocked(id)?heroes.assigned(id,now):<HeroUnit>[];
  List<HeroUnit> heroGarrison(String id)=>heroStationed(id).where((u)=>u.role==HeroRole.defense).toList();
  List<HeroUnit> heroReserve(String id)=>heroStationed(id).where((u)=>u.role==HeroRole.reserve).toList();
  List<HeroUnit> get attackReadyHeroes=>heroes.units.where((u)=>u.ready(now)&&!heroCommitted(u.id)&&
    (u.assignment==null||(u.role==HeroRole.reserve&&canManageStation(u.assignment!)))).toList();
  List<HeroUnit> heroDefenders(String id)=>cell(id).owner.isEmpty||plotBlocked(id)?<HeroUnit>[]:cell(id).owner=='me'?heroGarrison(id):strategic?campaignBotDefense(cell(id).owner,id):heroBotArmy(cell(id).owner,cell(id).level,attack:false);
  List<HeroUnit> selectedHeroes(Set<int> ids)=>attackReadyHeroes.where((u)=>ids.contains(u.id)).toList();
  List<String> get armySources=>territories.keys.where(canManageStation).toList()..sort();
  List<HeroUnit> heroesForArmySource(String? source){
    if(!canPlay||(source!=null&&!canManageStation(source)))return [];
    return attackReadyHeroes.where((u)=>u.assignment==null||source!=null&&u.assignment==source).toList();
  }
  List<HeroUnit> armyAvailable(ArmyAttackPlan plan)=>heroesForArmySource(plan.source).where((u)=>plan.unitIds.contains(u.id)).toList();
  bool validArmyPlan(ArmyAttackPlan plan)=>plan.unitIds.isNotEmpty&&plan.unitIds.length<=heroAttackSlots&&armyAvailable(plan).length==plan.unitIds.length;
  bool saveArmyTemplate(String name,ArmyAttackPlan plan,{int? editId}){
    tick();final title=name.trim();
    if(!canPlay||title.isEmpty||title.length>32||!validArmyPlan(plan)||
      heroes.armies.any((a)=>a.id!=editId&&a.name.toLowerCase()==title.toLowerCase()))return false;
    if(editId==null){
      if(heroes.armies.length>=maxArmyTemplates)return false;
      heroes.armies.add(ArmyTemplate(heroes.nextArmyId++,title,plan.source,plan.unitIds));
    }else{
      final index=heroes.armies.indexWhere((a)=>a.id==editId);
      if(index<0)return false;
      heroes.armies[index]=ArmyTemplate(editId,title,plan.source,plan.unitIds);
    }
    return true;
  }
  bool deleteArmyTemplate(int id){
    if(!canPlay)return false;
    final index=heroes.armies.indexWhere((a)=>a.id==id);
    if(index<0)return false;
    heroes.armies.removeAt(index);return true;
  }
  HeroBattle armyAttackPreview(String target,ArmyAttackPlan plan)=>calculateHeroBattle(armyAvailable(plan),heroDefenders(target),cell(target).level);
  HeroBattle? fightArmy(String target,ArmyAttackPlan plan,{required bool remote,required bool verified,required bool confirmed}){
    tick();
    if(!validArmyPlan(plan))return null;
    return fightCards(target,plan.unitIds,remote:remote,verified:verified,confirmed:confirmed);
  }
  HeroBattle heroStationPower(String id)=>HeroBattle(
    calculateHeroBattle(heroReserve(id),[],1).attack,
    calculateHeroBattle([],heroGarrison(id),cell(id).level).defense);
  HeroBattle heroAttackPreview(String id,Set<int> ids)=>calculateHeroBattle(selectedHeroes(ids),heroDefenders(id),cell(id).level);
  HeroBattle heroDefensePreview(String id)=>calculateHeroBattle(heroBotArmy('Atlas',cell(id).level,attack:true),heroGarrison(id),cell(id).level);
  bool recruitCard(String id){
    if(strategic)return queueRecruit(id);
    tick();final k=heroKind(id);
    if(!canPlay||k==null||gold<k.price||heroes.units.length>=200)return false;
    record(-k.price,'heroRecruit',k.name);heroes.add(id);return true;
  }
  bool trainCard(int id){
    tick();final i=heroes.units.indexWhere((u)=>u.id==id);
    if(!canPlay||i<0)return false;final u=heroes.units[i];
    final cost=u.kind.price*u.level;
    if(u.assignment!=null||heroCommitted(u.id)||!u.ready(now)||u.level>=10||gold<cost)return false;
    record(-cost,'heroTrain',u.kind.name);u.level++;return true;
  }
  // A full target formation is committed atomically after checking every unit.
  // Other plots can only lose units through explicitly permitted transfers.
  bool saveHeroStationing(String id,Map<int,HeroRole> placements,{
    bool allowTransfers=false,Map<int,(String?,HeroRole)>? expected,
  }){
    tick();
    if(!canManageStation(id)||placements.length+marches.where((m)=>m.target==id).fold<int>(0,(n,m)=>n+m.units.length)>heroCapacity(cell(id).level))return false;
    final current=heroStationed(id);
    final byId={for(final u in heroes.units)u.id:u};
    final affected={...current.map((u)=>u.id),...placements.keys};
    if(expected!=null){
      if(expected.keys.any((unitId)=>expected[unitId]!.$1==id&&!affected.contains(unitId)))return false;
      for(final unitId in affected){
        final u=byId[unitId];
        if(u==null||expected[unitId]!=(u.assignment,u.role))return false;
      }
    }
    for(final entry in placements.entries){
      final u=byId[entry.key];
      if(u==null||!u.ready(now)||heroCommitted(u.id))return false;
      final source=u.assignment;
      if(source!=null&&source!=id&&(strategic||!allowTransfers||!canManageStation(source)))return false;
    }
    for(final u in current){if(!placements.containsKey(u.id))u.release();}
    for(final entry in placements.entries){byId[entry.key]!.station(id,entry.value);}
    return true;
  }
  // Legacy defense-only API keeps any reserve units already at this plot.
  bool saveGarrison(String id,Set<int> ids)=>saveHeroStationing(id,{
    for(final u in heroReserve(id))u.id:HeroRole.reserve,
    for(final unitId in ids)unitId:HeroRole.defense,
  });
  HeroBattle? fightCards(String id,Set<int> ids,{required bool remote,required bool verified,required bool confirmed,String attacker='me'}){
    tick();
    if(strategic||!canPlay||!confirmed||!canDuel(id,attacker,remote:remote,verified:verified))return null;
    final target=cell(id),defender=target.owner,oldLevel=target.level;
    if(attacker!='me'&&(defender!='me'||attacker!='Atlas'))return null;
    final a=attacker=='me'?selectedHeroes(ids):heroBotArmy(attacker,oldLevel,attack:true);
    if(a.isEmpty||a.length>heroAttackSlots||(attacker=='me'&&a.length!=ids.length))return null;
    final d=heroDefenders(id);
    final breakdown=explainHeroBattle(a,d,oldLevel);
    final result=breakdown.battle;
    final cost=attacker=='me'?(remote?Rules.remoteCosts[oldLevel-1]:Rules.localCost):0;
    final premium=attacker=='me'&&remote?remoteDiamondCost:0;
    final treatmentLevel=bestHospitalLevel;
    final duel=startDuel(id,remote:remote,verified:verified,confirmed:true,attacker:attacker);
    if(duel==null)return null;
    final won=attacker=='me'?result.attackerWins:!result.attackerWins;
    final low=min(result.attack,result.defense),high=max(result.attack,result.defense);
    final myArmy=attacker=='me'?a:d;
    final injured=heroes.injure(myArmy,won:won,ratio:low==0?double.infinity:high/low,now:now,hospitalLevel:treatmentLevel);
    // Copy actual participants and injuries before ownership or stationing changes.
    final replayAttackers=a.map((u)=>BattleFigure.fromUnit(u,wounded:attacker=='me'&&!u.ready(now))).toList();
    final replayDefenders=d.map((u)=>BattleFigure.fromUnit(u,wounded:attacker!='me'&&!u.ready(now))).toList();
    if(attacker=='me'){event('duel',2);if(remote)mission('remote');}
    _finish(duel,const Scores(0,0,0),at:now,heroSuccess:result.attackerWins);
    var reward=0;
    if(attacker=='me'&&won&&cell(id).owner=='me'){
      reward=25;record(reward,'heroWin','Heldenkampf');
      final survivors=a.where((u)=>u.ready(now)).toList()..sort((a,b)=>b.defense.compareTo(a.defense));
      if(survivors.isNotEmpty)saveHeroStationing(id,{
        for(final u in heroStationed(id))u.id:u.role,
        survivors.first.id:HeroRole.defense,
      },allowTransfers:true);
    }
    final outcome=attacker=='me'?(won?'Gebiet gewonnen, Gebäude L${cell(id).level}':'Kein Gebiet gewonnen'):(won?'Gebiet gehalten':'Gebiet verloren');
    final report='${won?'Sieg':'Niederlage'} · ATK ${result.attack.toStringAsFixed(2)} / DEF ${result.defense.toStringAsFixed(2)} · $outcome · Kosten $cost Gold / $premium Diamanten · Prämie +$reward Gold · ${won?'+25 XP':'Keine Sieg-XP'} · Verwundete $injured/${myArmy.length}${injured>0?' · Heilung ${heroRecoveryLabel(heroRecoveryMs(won,treatmentLevel))}':''}';
    heroes.report(report);
    lastHeroReplay=BattleReplay(attackers:replayAttackers,defenders:replayDefenders,
      result:result,playerAttacks:attacker=='me',opponent:attacker=='me'?defender:attacker,
      outcome:outcome,report:report,cost:cost,diamonds:premium,reward:reward,xp:won?25:0,
      breakdown:breakdown,buildingLevelAfter:attacker=='me'&&won?cell(id).level:null);
    return result;
  }
  Scores? defenseProfile;
  final territories=<String,Territory>{};
  final duels=<Duel>[];
  final offers=<Offer>[];
  final history=<Transaction>[];
  final notices=<String>[];
  final bots=<String,int>{'Atlas':20000,'Nova':15000,'Orion':10000};
  final cooldown=<String,int>{},rentCooldown=<String,int>{};
  final inventory=<String>{'Silver'},ownedSkins=<String>{'Ocean'},visited=<String>{},missions=<String>{},achievements=<String>{},ownedExtras=<String>{};
  final equippedExtras=<String,String>{};
  static const masterFrames={'Silver','Gold','Onyx','Bronze','Platinum'};
  static const framePrices={'Silver':300,'Gold':300,'Onyx':300,'Bronze':300,'Platinum':300,'Inferno':150,'Frost':150,'Thunder':180,'Amethyst':180,'Emerald':180,'Dragon':350,'Galaxy':400,'Black Diamond':450,'Royal Crown':400,'Phoenix':450};
  static const masterSkins={'Ocean','Jade','Violet','Graphite'};
  static bool masterExtra(String category,String name)=>(extras[category]?[name]??999)<120;
  static const skinPrices={'Ocean':0,'Jade':Rules.masterPrice,'Violet':Rules.masterPrice,'Graphite':Rules.masterPrice,'Arctic':150,'Nebula':220,'Venom':250,'Royal':350,'Aurora':400};
  static const extras={'border':{'Pulse':100,'Aurora':180},'building':{'Glas':80,'Schwarz-Gold':180,'Futuristic':220,'Luxury':200,'Cyber':250,'Crystal':350},'roof':{'Copper':60,'Gold':100},'facade':{'Marble':90,'Carbon':120},'light':{'Neon':100,'Aurora':180},'background':{'Galaxy':150,'Sunset':100},'capture':{'Radiant':120,'Storm':180},'crest':{'Crown':100,'Phoenix':160}};
  int get now=>clock()+offset;
  int get own=>territories.values.where((t)=>t.owner=='me').length;
  int get portfolio=>territories.values.where((t)=>t.owner=='me').fold(0,(s,t)=>s+t.value);
  int _rateAt(int at)=>min(Rules.passiveCap*100,territories.entries.where((e)=>e.value.owner=='me'&&!plotBlocked(e.key)).fold<int>(0,(s,e)=>s+Rules.incomeCents[e.value.level-1]*24*(e.value.sabotageUntil>at?1:2)~/2));
  int get ratePerDayCents=>_rateAt(now);
  double get ratePerDay=>ratePerDayCents/100;
  double get hourlyIncome=>ratePerDayCents/2400;
  double get passive=>ratePerDay;
  double get uncreditedGold=>remainder/(Rules.dayMs*100);
  bool get remoteUsed=>remoteCount>0;
  int get remoteDiamondCost=>remoteUsed?Rules.extraRemoteDiamonds:0;
  bool get remoteAllowed=>Rules.extraRemoteLimit==null||remoteCount<=Rules.extraRemoteLimit!;
  Territory cell(String id)=>territories[id]??Territory();
  bool busy(String id)=>duels.any((d)=>d.cell==id)||siegeAt(id)!=null;
  bool protected(String id)=>cell(id).protectedUntil>now;
  String cosmetic(String category)=>equippedExtras[category]??'';
  bool equipExtra(String c,String n){if(!extras.containsKey(c))return false;if(n.isEmpty){equippedExtras.remove(c);return true;}if(!ownedExtras.contains('$c/$n')||!extras[c]!.containsKey(n))return false;equippedExtras[c]=n;return true;}
  bool payCosmetic(String name,int price,bool master){final cost=master?Rules.masterPrice:price;if(cost<0||(master?gold:diamonds)<cost)return false;if(master){record(-cost,'cosmetic',name);}else{recordDiamonds(-cost,'cosmetic',name);}return true;}
  bool buyExtra(String c,String n,{bool equip=true}){final price=extras[c]?[n];if(price==null||ownedExtras.contains('$c/$n')||!payCosmetic('$c/$n',price,masterExtra(c,n)))return false;ownedExtras.add('$c/$n');return !equip||equipExtra(c,n);}
  bool buy(String n,int p){final price=framePrices[n];if(price==null||price!=p||inventory.contains(n)||!payCosmetic(n,price,masterFrames.contains(n)))return false;inventory.add(n);frame=n;return true;}
  bool equipSkin(String n){if(!ownedSkins.contains(n))return false;territorySkin=n;return true;}
  bool buySkin(String n){final p=skinPrices[n];if(p==null||ownedSkins.contains(n)||!payCosmetic(n,p,masterSkins.contains(n)))return false;ownedSkins.add(n);territorySkin=n;return true;}
  bool simulateGoldPurchase(int n){if(!canPlay||!Rules.goldPackages.containsKey(n))return false;record(n,'goldPack','Simulierter Goldkauf CHF ${(Rules.goldPackages[n]!/100).toStringAsFixed(2)}');return true;}
  bool simulateDiamondPurchase(int n){if(!Rules.diamondPackages.containsKey(n))return false;recordDiamonds(n,'diamondPack','Simulierter Kauf CHF ${(Rules.diamondPackages[n]!/100).toStringAsFixed(2)}');return true;}
  void notice(String s){notices.insert(0,s);if(notices.length>100)notices.removeLast();}
  void recordDiamonds(int amount,String kind,String detail){if(amount==0)return;diamonds+=amount;history.add(Transaction(now,amount,kind,detail,currency:'diamond'));}
  void record(int amount,String kind,String detail,{int? at}){if(amount==0)return;gold+=amount;final stamp=at??now;if(kind=='passive'&&history.isNotEmpty){final last=history.last;if(last.kind==kind&&last.currency=='gold'&&last.at~/900000==stamp~/900000){history[history.length-1]=Transaction(stamp,last.amount+amount,kind,detail);return;}}history.add(Transaction(stamp,amount,kind,detail));}
  int balance(String owner)=>owner=='me'?gold:bots[owner]??0;
  void transfer(String from,String to,int amount,String debit,String credit,String detail){
    if(amount<=0)return;
    if(from=='me'){record(-amount,debit,detail);}else{bots[from]=balance(from)-amount;}
    if(to=='me'){record(amount,credit,detail);}else{bots[to]=balance(to)+amount;}
  }
  void accrue(int until){
    if(lastAccrual==0){lastAccrual=until;return;}
    if(until<=lastAccrual)return;
    while(lastAccrual<until){
      final rate=_rateAt(lastAccrual);
      final midnight=(lastAccrual~/Rules.dayMs+1)*Rules.dayMs;
      var end=min(until,midnight);
      for(final t in territories.values){if(t.owner=='me'&&t.sabotageUntil>lastAccrual&&t.sabotageUntil<end)end=t.sabotageUntil;}
      final numerator=(end-lastAccrual)*rate+remainder;
      final amount=numerator~/(Rules.dayMs*100);remainder=numerator%(Rules.dayMs*100);
      lastAccrual=end;record(amount,'passive','Grundstücksertrag',at:end==midnight?end-1:end);
    }
  }
  void tick(){
    if(_advancing)return;
    final time=now;prunePresence();
    if(strategic)_advanceCampaign(time);
    final due=duels.where((d)=>d.deadline<=time).toList()..sort((a,b)=>a.deadline.compareTo(b.deadline));
    for(final d in due){accrue(d.deadline);_finish(d,d.baseline??const Scores(450,3,200),at:d.deadline);}
    syncHeroCards();accrue(time);
    final date=DateTime.fromMillisecondsSinceEpoch(time,isUtc:true).toIso8601String().substring(0,10);
    if(day.isEmpty||date.compareTo(day)>0){
      final first=day.isEmpty;day=date;remoteCount=0;freePlotCount=0;visited.clear();missions.clear();record(first?Rules.welcomeGold:Rules.dailyGold,'daily',first?'Willkommensgold':'Tagesbelohnung');missions.add('income');
    }
  }
  void mission(String key){if(missions.add(key))record(Rules.dailyMissionGold,'mission',key);}
  void milestones(){for(final n in Rules.ranks.keys){if(own>=n&&achievements.add('property-$n'))record(25,'achievement','$n Grundstücke');}for(final n in [5,10,25,50,100]){if(playerLevel>=n&&achievements.add('level-$n'))record(25,'achievement','Spielerlevel $n');if(wins>=n&&achievements.add('wins-$n'))record(25,'achievement','$n Duellsiege');}if(territories.values.any((t)=>t.owner=='me'&&t.level==6)&&achievements.add('skyscraper'))record(25,'achievement','Erster Wolkenkratzer');}
  bool claim(String id,{required bool verified}){
    tick();if(!canPlay||plotBlocked(id)||id.isEmpty||!verified||cell(id).owner.isNotEmpty||busy(id))return false;
    territories[id]=Territory(owner:'me',protectedUntil:now+Rules.dayMs*(strategic&&!starterPlotClaimed?3:1),landValue:plotPrice(id),zone:plotZone(id));
    if(strategic)starterPlotClaimed=true;
    event('claim',10);mission('claim');return true;
  }
  int get freePlotsLeft=>max(0,Rules.freePlotDailyLimit-freePlotCount);
  bool purchaseFreePlot(String id,{required int confirmedPrice}){
    tick();if(!canPlay)return false;final price=plotPrice(id);
    if(plotBlocked(id)||id.isEmpty||confirmedPrice!=price||freePlotsLeft<=0||cell(id).owner.isNotEmpty||busy(id)||gold<price)return false;
    record(-price,'purchase',id);freePlotCount++;territories[id]=Territory(owner:'me',protectedUntil:now+Rules.dayMs,landValue:price,zone:plotZone(id));event('purchase',5);return true;
  }
  bool upgrade(String id){
    tick();final t=cell(id);if(!canPlay||plotBlocked(id)||t.owner!='me'||t.level>=6||busy(id))return false;
    final p=Rules.upgrades[t.level-1];if(gold<p)return false;
    record(-p,'construction',id);t.level++;event('upgrade',5);mission('upgrade');return true;
  }
  int visit(String id,String visitor,{required bool verified,required int elapsedMs}){
    tick();final t=cell(id);if(plotBlocked(id)||!verified||elapsedMs<Rules.presenceMs||t.owner.isEmpty||visitor==t.owner||!bots.containsKey(visitor)&&visitor!='me')return 0;
    final key=privateToken('$visitor/$id');if(now-(rentCooldown[key]??-Rules.dayMs)<Rules.dayMs)return 0;
    rentCooldown[key]=now;
    final amount=min(balance(visitor),t.rent);
    transfer(visitor,t.owner,amount,'rentPaid','rentIncome','Mietbesuch');
    t.rentReceived+=amount;
    if(t.owner=='me'&&amount>0){rentTotal+=amount;event('rent',2);notice('Miete erhalten: +$amount Gold.');mission('rent');}
    if(visitor=='me')notice('$amount Gold Miete bezahlt.');
    return amount;
  }
  Offer? offer(String id,String buyer,int amount){
    tick();if(plotBlocked(id)||buyer=='me'&&!canPlay)return null;final t=cell(id);
    if(t.owner.isEmpty||t.owner==buyer||busy(id)||amount<t.minimumPrice||balance(buyer)<amount||!bots.containsKey(buyer)&&buyer!='me'||offers.any((o)=>o.cell==id&&o.buyer==buyer))return null;
    final o=Offer('${now}_${random.nextInt(1<<30)}',id,buyer,t.owner,amount);offers.add(o);
    notice(buyer=='me'?'Kaufangebot an ${t.owner}: $amount Gold.':'$buyer bietet $amount Gold für dein Grundstück.');return o;
  }
  bool decideOffer(String id,bool accept){
    tick();final i=offers.indexWhere((o)=>o.id==id);if(i<0)return false;
    final o=offers[i];final t=cell(o.cell);
    if(!accept){offers.removeAt(i);notice('Kaufangebot abgelehnt.');return true;}
    if(plotBlocked(o.cell)||busy(o.cell)||t.owner!=o.seller||o.amount<t.minimumPrice||balance(o.buyer)<o.amount)return false;
    transfer(o.buyer,o.seller,o.amount,'purchase','sale',o.cell);
    t.owner=o.buyer;t.customName='';syncHeroCards();t.designs.clear();t.protectedUntil=now+Rules.dayMs;t.rentReceived=0;
    offers.removeWhere((a)=>a.cell==o.cell);notice('Grundstück verkauft / gekauft: ${o.amount} Gold.');if(o.buyer=='me')event('purchase',5);if(o.seller=='me')event('sale',3);return true;
  }
  bool canDuel(String id,String attacker,{required bool remote,required bool verified}){
    final t=cell(id);
    return !plotBlocked(id)&&(attacker!='me'||canPlay)&&t.owner.isNotEmpty&&t.owner!=attacker&&!busy(id)&&!protected(id)&&now-(cooldown['$attacker/$id']??-Rules.dayMs)>=Rules.dayMs&&(remote||verified);
  }
  Duel? startDuel(String id,{required bool remote,required bool verified,required bool confirmed,String attacker='me'}){
    tick();if(strategic||!confirmed||!canDuel(id,attacker,remote:remote,verified:verified))return null;
    final t=cell(id),price=remote?Rules.remoteCosts[cell(id).level-1]:Rules.localCost;
    final premium=attacker=='me'&&remote?remoteDiamondCost:0;
    if(balance(attacker)<price||diamonds<premium||(attacker=='me'&&remote&&!remoteAllowed))return null;
    if(attacker=='me'){record(-price,'duel',id);recordDiamonds(-premium,'remotePremium',id);if(remote){remoteCount++;}}
    else{bots[attacker]=balance(attacker)-price;}
    cooldown['$attacker/$id']=now;
    final d=Duel(id:'${now}_${random.nextInt(1<<30)}',cell:id,attacker:attacker,defender:t.owner,seed:random.nextInt(1<<30),started:now,deadline:now+Rules.dayMs,baseline:t.owner=='me'?defenseProfile??const Scores(450,3,200):botScore(t.owner));
    d.remote=remote;duels.add(d);return d;
  }
  Scores botScore(String name)=>switch(name){'Nova'=>const Scores(360,4,130),'Orion'=>const Scores(550,3,260),_=>const Scores(440,4,180)};
  bool submit(String id,Scores s){
    tick();final i=duels.indexWhere((d)=>d.id==id);if(i<0||!s.valid)return false;
    final d=duels[i];if(plotBlocked(d.cell)||d.result!=null)return false;
    d.result=s;d.deadline=now+Rules.dayMs;if(d.attacker=='me'){event('duel',2);if(d.remote)mission('remote');}notice('Duell gestartet: ${d.attacker} gegen ${d.defender}.');return true;
  }
  bool beginDefense(String id){tick();final i=duels.indexWhere((d)=>d.id==id);if(i<0||plotBlocked(duels[i].cell)||duels[i].result==null||duels[i].defenseStarted)return false;duels[i].defenseStarted=true;return true;}
  bool defend(String id,Scores s){
    tick();final i=duels.indexWhere((d)=>d.id==id);if(i<0||!s.valid||plotBlocked(duels[i].cell)||duels[i].result==null||!duels[i].defenseStarted)return false;
    _finish(duels[i],s,at:now);return true;
  }
  void _finish(Duel d,Scores defense,{required int at,bool? heroSuccess}){
    if(plotBlocked(d.cell)){duels.remove(d);notice('Duell wegen Sicherheitszone aufgehoben.');return;}
    final t=cell(d.cell);
    final success=(heroSuccess??(d.result!=null&&d.result!.winsAgainst(defense)>=2))&&t.owner==d.defender;
    if(success){t.owner=d.attacker;t.customName='';t.designs.clear();t.level=max(1,t.level-1);t.hospitalLevel=min(t.hospitalLevel,min(3,t.level));t.barracks=min(t.barracks,min(4,t.level));t.protectedUntil=at+Rules.dayMs;t.rentReceived=0;offers.removeWhere((o)=>o.cell==d.cell);}
    if(d.attacker=='me'||d.defender=='me'){
      final won=d.attacker=='me'?success:!success;
      if(won){wins++;event('win',25,at:at);if(DateTime.fromMillisecondsSinceEpoch(at,isUtc:true).toIso8601String().substring(0,10)==day)mission('win');}else{losses++;}
      notice(won?'Eroberungsduell gewonnen.':'Eroberungsduell verloren.');
    }
    duels.remove(d);syncHeroCards(at:at);
  }
  void seed(String id,{String owner='Atlas',int level=1}){if(!plotBlocked(id)&&cell(id).owner.isEmpty){territories[id]=Territory(owner:owner,level:level.clamp(1,6).toInt(),landValue:plotZones.containsKey(id)?plotPrice(id):Rules.baseValue,zone:plotZone(id));}}
  Map<String,dynamic> toJson()=>{'schema':6,'strategic':strategic,'campaignRewards':campaignRewards.toList(),'marketDay':marketDay,'challengeDay':challengeDay,'starterPlotClaimed':starterPlotClaimed,'nextCampaignId':nextCampaignId,'recruits':recruits.map((r)=>r.toJson()).toList(),'sieges':sieges.map((s)=>s.toJson()).toList(),'marches':marches.map((m)=>m.toJson()).toList(),'heroes':heroes.toJson(),'accountRequired':accountRequired,'accountVerified':accountVerified,'signedIn':signedIn,'accountEmail':accountEmail,'accountSalt':accountSalt,'accountDigest':accountDigest,'tutorialRevision':tutorialRevision,'sound':sound,'vibration':vibration,'activity':activity.map((a)=>a.toJson()).toList(),'friends':friends.toList(),'weeklyClaimed':weeklyClaimed.toList(),'blockedPlots':blockedPlots.toList(),'plotZones':Map.fromEntries(plotZones.entries.where((e)=>territories.containsKey(e.key))),'gold':gold,'diamonds':diamonds,'xp':xp,'wins':wins,'losses':losses,'offset':offset,'day':day,'nickname':nickname,'country':country,'frame':frame,'territorySkin':territorySkin,'avatarPhoto':avatarPhoto,'tutorialSeen':tutorialSeen,'demoSeeded':demoSeeded,'playerId':playerId,'joined':joined,'remoteCount':remoteCount,'freePlotCount':freePlotCount,'dark':dark,'language':language,'lastAccrual':lastAccrual,'remainder':remainder,'rentTotal':rentTotal,'defenseProfile':defenseProfile?.toJson(),'territories':territories.map((k,v)=>MapEntry(k,v.toJson())),'duels':duels.map((v)=>v.toJson()).toList(),'offers':offers.map((v)=>v.toJson()).toList(),'history':history.map((v)=>v.toJson()).toList(),'notices':notices,'bots':bots,'cooldown':cooldown,'rentCooldown':rentCooldown,'inventory':inventory.toList(),'ownedSkins':ownedSkins.toList(),'visited':visited.toList(),'missions':missions.toList(),'achievements':achievements.toList(),'ownedExtras':ownedExtras.toList(),'equippedExtras':equippedExtras};
  factory Game.fromJson(Map<String,dynamic> j,{int Function()? clock}){
    final g=Game(clock:clock);
    g.gold=j['gold']??0;g.diamonds=j['diamonds']??500;g.xp=j['xp']??0;g.wins=j['wins']??0;g.losses=j['losses']??0;g.offset=j['offset']??0;g.day=j['day']??'';g.nickname=j['nickname']??'Explorer';g.country=j['country']??'CH';g.frame=j['frame']??'Silver';g.playerId=j['playerId']??g.playerId;g.joined=j['joined']??g.joined;g.dark=j['dark']==true;g.language=j['language']??'de';g.remoteCount=j['remoteCount']??(j['remoteUsed']==true?1:0);g.freePlotCount=j['freePlotCount']??0;g.avatarPhoto=j['avatarPhoto']??'';g.tutorialSeen=(j['schema']==5||j['schema']==6)&&j['tutorialSeen']==true;g.demoSeeded=j['demoSeeded']==true;g.lastAccrual=j['lastAccrual']??g.now;g.remainder=(j['remainder'] as int? ??0)*(j['schema']==6?1:100);g.rentTotal=j['rentTotal']??0;
    g.accountRequired=j['accountRequired']==true;g.accountVerified=j['accountVerified']==true;g.signedIn=j['signedIn']==true;g.accountEmail=j['accountEmail']??'';g.accountSalt=j['accountSalt']??'';g.accountDigest=j['accountDigest']??'';g.tutorialRevision=j['tutorialRevision']??0;g.sound=j['sound']!=false;g.vibration=j['vibration']!=false;g.friends.addAll(List<String>.from(j['friends']??[]));g.weeklyClaimed.addAll(List<String>.from(j['weeklyClaimed']??[]));g.plotZones.addAll(Map<String,String>.from(j['plotZones']??{}));g.blockedPlots.addAll(List<String>.from(j['blockedPlots']??[]));for(final a in j['activity']??[])g.activity.add(Activity.fromJson(Map<String,dynamic>.from(a)));
    if(j['heroes'] is Map)g.heroes=HeroRoster.fromJson(Map<String,dynamic>.from(j['heroes']));
    if(j['defenseProfile']!=null)g.defenseProfile=Scores.fromJson(Map<String,dynamic>.from(j['defenseProfile']));
    g.territories.addAll(Map<String,dynamic>.from(j['territories']??{}).map((k,v)=>MapEntry(k,Territory.fromJson(Map<String,dynamic>.from(v)))));
    for(final v in j['duels']??[])g.duels.add(Duel.fromJson(Map<String,dynamic>.from(v)));
    for(final v in j['offers']??[])g.offers.add(Offer.fromJson(Map<String,dynamic>.from(v)));
    for(final v in j['history']??[]){final t=Transaction.fromJson(Map<String,dynamic>.from(v));g.history.add(t.kind=='rentPaid'||t.kind=='rentIncome'?Transaction(t.at,t.amount,t.kind,'Mietbesuch',currency:t.currency):t);}
    g.notices.addAll(List<String>.from(j['notices']??[]));g.bots.addAll(Map<String,int>.from(j['bots']??{}));g.cooldown.addAll(Map<String,int>.from(j['cooldown']??{}));for(final e in Map<String,int>.from(j['rentCooldown']??{}).entries){g.rentCooldown[g.privateToken(e.key)]=e.value;}
    g.inventory.addAll(List<String>.from(j['inventory']??[]));g.ownedSkins.addAll(List<String>.from(j['ownedSkins']??[]));g.equipSkin(j['territorySkin']??'Ocean');
    g.visited.addAll(List<String>.from(j['visited']??[]).map(g.privateToken));g.missions.addAll(List<String>.from(j['missions']??[]));g.achievements.addAll(List<String>.from(j['achievements']??[]));g.ownedExtras.addAll(List<String>.from(j['ownedExtras']??[]));
    for(final e in Map<String,String>.from(j['equippedExtras']??{}).entries)g.equipExtra(e.key,e.value);
    g.plotZones.removeWhere((key,_)=>!g.territories.containsKey(key));g.prunePresence();g.notices.removeWhere((n)=>n.contains('hat dein Grundstück besucht')||n.contains('Miete bezahlt.')&&n.startsWith('Grundstück von'));
    g.campaignRewards.addAll(List<String>.from(j['campaignRewards']??[]));g.marketDay=j['marketDay'] is String?j['marketDay']:'';g.challengeDay=j['challengeDay'] is String?j['challengeDay']:'';
    g.strategic=j['strategic']==true;g.starterPlotClaimed=j['starterPlotClaimed']==true||g.own>0;
    g.nextCampaignId=max(1,j['nextCampaignId'] as int? ??1);
    for(final raw in j['recruits']??[]){final r=RecruitOrder.parse(raw);if(r!=null)g.recruits.add(r);}
    for(final raw in j['sieges']??[]){final s=SiegeOrder.parse(raw);if(s!=null&&g.siegeAt(s.target)==null&&s.units.every((id)=>!g.heroCommitted(id)))g.sieges.add(s);}
    for(final raw in j['marches']??[]){final m=MarchOrder.parse(raw);if(m!=null&&m.units.every((id)=>!g.heroCommitted(id)))g.marches.add(m);}
    for(final id in [...g.recruits.map((r)=>r.id),...g.sieges.map((s)=>s.id),...g.marches.map((m)=>m.id)]){g.nextCampaignId=max(g.nextCampaignId,id+1);}
    if(!g.strategic)g.syncHeroCards();
    return g;
  }
}
