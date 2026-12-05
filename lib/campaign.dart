import 'heroes.dart';
enum CampaignAttack { siege,raid,sabotage }
extension CampaignAttackInfo on CampaignAttack {
 String get label=>switch(this){CampaignAttack.siege=>'Belagerung',CampaignAttack.raid=>'Überfall',CampaignAttack.sabotage=>'Sabotage'};
 int get hours=>this==CampaignAttack.siege?24:12;
}
const barracksCosts=[100,300,600,1200];
const _prices=[100,150,200,350,500,750,1000,1500],_minutes=[15,30,45,60,120,180,240,360];
int recruitPrice(HeroKind k)=>_prices[heroKinds.indexWhere((b)=>b.id==k.classId)]*(k.tier+1);
int recruitMinutes(HeroKind k)=>_minutes[heroKinds.indexWhere((b)=>b.id==k.classId)]*(k.tier+1);
int requiredBarracks(HeroKind k){final i=heroKinds.indexWhere((b)=>b.id==k.classId);return ((i~/2)+1+k.tier).clamp(1,4).toInt();}
Set<int>? _ids(dynamic raw){if(raw is! List||raw.any((v)=>v is! int||v<=0))return null;final ids=raw.cast<int>().toSet();return ids.length==raw.length?ids:null;}
class RecruitOrder{
 final int id,readyAt;final String kind;
 const RecruitOrder(this.id,this.kind,this.readyAt);
 Map<String,dynamic> toJson()=>{'id':id,'kind':kind,'readyAt':readyAt};
 static RecruitOrder? parse(dynamic j)=>j is Map&&j['id'] is int&&j['kind'] is String&&heroKind(j['kind'])!=null&&j['readyAt'] is int?RecruitOrder(j['id'],j['kind'],j['readyAt']):null;
}
class SiegeOrder{
 final int id,deadline,cost,premium;final String target,attacker,defender;final CampaignAttack type;final Set<int> units;
 SiegeOrder(this.id,this.target,this.attacker,this.defender,this.type,this.deadline,Iterable<int> ids,this.cost,this.premium):units=Set.unmodifiable(ids);
 Map<String,dynamic> toJson()=>{'id':id,'target':target,'attacker':attacker,'defender':defender,'type':type.name,'deadline':deadline,'units':units.toList(),'cost':cost,'premium':premium};
 static SiegeOrder? parse(dynamic j){
  if(j is! Map||j['id'] is! int||j['deadline'] is! int||j['target'] is! String||j['attacker'] is! String||j['defender'] is! String||j['cost'] is! int||j['premium'] is! int)return null;
  final ids=_ids(j['units']);final types=CampaignAttack.values.where((t)=>t.name==j['type']);
  if(ids==null||types.isEmpty||ids.length>heroAttackSlots||j['cost']<0||j['premium']<0)return null;
  if(j['attacker']=='me'?ids.isEmpty||j['defender']=='me':j['attacker']!='Atlas'||j['defender']!='me'||ids.isNotEmpty)return null;
  return SiegeOrder(j['id'],j['target'],j['attacker'],j['defender'],types.first,j['deadline'],ids,j['cost'],j['premium']);
 }
}
class MarchOrder{
 final int id,arrival,departed;final String target;final String? source;final Set<int> units;final HeroRole role;
 MarchOrder(this.id,this.target,Iterable<int> ids,this.role,this.arrival,{this.source,this.departed=0}):units=Set.unmodifiable(ids);
 double progress(int now)=>departed<=0||arrival<=departed?0:((now-departed)/(arrival-departed)).clamp(0.0,1.0).toDouble();
 Map<String,dynamic> toJson()=>{'id':id,'target':target,'units':units.toList(),'role':role.name,'arrival':arrival,'source':source,'departed':departed};
 static MarchOrder? parse(dynamic j){
  if(j is! Map||j['id'] is! int||j['arrival'] is! int||j['target'] is! String)return null;
  final ids=_ids(j['units']);if(ids==null||ids.isEmpty||ids.length>20||!['defense','reserve'].contains(j['role']))return null;
  return MarchOrder(j['id'],j['target'],ids,j['role']=='reserve'?HeroRole.reserve:HeroRole.defense,j['arrival'],source:j['source'] is String?j['source']:null,departed:j['departed'] is int?j['departed']:0);
 }
}
