import 'dart:async';
import 'package:flutter/material.dart';
import 'game.dart';
import 'heroes.dart';
import 'hero_cards.dart';
import 'military_ui.dart';

enum EnemyAttackMode { local, remote }

/// Public defender values only; no reference to mutable player-owned units.
class PublicDefender {
  final String kindId;
  final int level;
  final double attack,defense;
  const PublicDefender(this.kindId,this.level,this.attack,this.defense);
  HeroKind get kind=>heroKind(kindId)!;
  String get fingerprint=>'$kindId/$level/$attack/$defense';
}

class EnemyDefenseSnapshot {
  final String owner;
  final int level;
  final List<PublicDefender> defenders;
  final double baseDefense,effectiveDefense,fortification;
  final bool commander;
  const EnemyDefenseSnapshot({required this.owner,required this.level,required this.defenders,
    required this.baseDefense,required this.effectiveDefense,required this.fortification,required this.commander});
  static EnemyDefenseSnapshot? read(Game g,String plot){
    final t=g.cell(plot);
    if(t.owner.isEmpty||t.owner=='me'||g.plotBlocked(plot))return null;
    final units=g.heroDefenders(plot);
    return EnemyDefenseSnapshot(
      owner:t.owner,level:t.level,
      defenders:List.unmodifiable(units.map((u)=>PublicDefender(u.kindId,u.level,u.attack,u.defense))),
      baseDefense:units.fold<double>(0,(total,u)=>total+u.defense),
      effectiveDefense:calculateHeroBattle([],units,t.level).defense,
      fortification:[0.0,.05,.10,.20,.30,.40][t.level.clamp(1,6).toInt()-1],
      commander:units.any((u)=>u.classId=='commander'));
  }
  bool sameFormation(EnemyDefenseSnapshot? other){
    if(other==null||owner!=other.owner||level!=other.level||defenders.length!=other.defenders.length)return false;
    for(var i=0;i<defenders.length;i++){
      if(defenders[i].fingerprint!=other.defenders[i].fingerprint)return false;
    }
    return true;
  }
}

/// Reason why an attack cannot currently be prepared. Null means available.
String? enemyAttackBlock(Game g,String plot,EnemyAttackMode mode,{required bool verified,required bool motionAllowed}){
  if(EnemyDefenseSnapshot.read(g,plot)==null)return 'Gebiet nicht verfügbar';
  if(!g.canPlay)return 'Konto nicht freigeschaltet';
  if(g.protected(plot))return 'Gebiet ist geschützt';
  if(g.busy(plot))return 'Duell läuft bereits';
  if(!motionAllowed)return 'GPS / Bewegung prüfen';
  final remote=mode==EnemyAttackMode.remote;
  if(!remote&&!verified)return 'Standort nicht bestätigt';
  if(remote&&!g.remoteAllowed)return 'Fernangriffslimit erreicht';
  if(!g.canDuel(plot,'me',remote:remote,verified:verified))return 'Angriff derzeit gesperrt (Abklingzeit)';
  if(g.attackReadyHeroes.isEmpty)return 'Keine angriffsbereiten Helden';
  if(g.gold<(remote?Rules.remoteCosts[g.cell(plot).level-1]:Rules.localCost))return 'Nicht genug Gold';
  if(remote&&g.diamonds<g.remoteDiamondCost)return 'Nicht genug Diamanten';
  return null;
}

Future<EnemyAttackMode?> showEnemyOverview(BuildContext context,Game g,String plot,{
  required bool Function() verified,required bool Function() motionAllowed,
})=>showModalBottomSheet<EnemyAttackMode>(context:context,isScrollControlled:true,useSafeArea:true,
  builder:(_)=>EnemyOverview(game:g,plot:plot,verified:verified,motionAllowed:motionAllowed));

class EnemyOverview extends StatefulWidget {
  final Game game;final String plot;
  final bool Function() verified,motionAllowed;
  const EnemyOverview({super.key,required this.game,required this.plot,required this.verified,required this.motionAllowed});
  @override State<EnemyOverview> createState()=>_EnemyOverviewState();
}
class _EnemyOverviewState extends State<EnemyOverview> {
  Timer? timer;
  @override void initState(){super.initState();timer=Timer.periodic(const Duration(seconds:1),(_){if(mounted)setState((){});});}
  @override void dispose(){timer?.cancel();super.dispose();}
  String? block(EnemyAttackMode mode)=>enemyAttackBlock(widget.game,widget.plot,mode,verified:widget.verified(),motionAllowed:widget.motionAllowed());
  @override Widget build(BuildContext context){
    final g=widget.game,plot=widget.plot;
    final data=EnemyDefenseSnapshot.read(g,plot);
    return SafeArea(top:false,child:FractionallySizedBox(heightFactor:.94,child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(14,8,6,0),child:Row(children:[
        Expanded(child:Text('Gegnerische Verteidigung',style:Theme.of(context).textTheme.titleLarge)),
        IconButton(tooltip:'Schliessen',onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close)),
      ])),
      Expanded(child:data==null?const Center(child:Text('Dieses Gebiet ist nicht mehr verfügbar.')):
        ListView(key:const ValueKey('enemyDefenderList'),padding:const EdgeInsets.fromLTRB(12,0,12,12),children:[
          Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(data.owner,style:Theme.of(context).textTheme.headlineSmall),
            Text('${Rules.buildings[data.level-1]} · Gebäude-Level ${data.level}'),
            const SizedBox(height:8),
            Text('${heroNumber(data.effectiveDefense)} Verteidigung',key:const ValueKey('enemyDefensePower'),
              style:const TextStyle(color:Color(0xff72b1e8),fontSize:28,fontWeight:FontWeight.w800)),
            Text('${data.defenders.length} stationierte Verteidiger'),
            const Divider(),
            Text('Grundwert der Verteidiger: ${heroNumber(data.baseDefense)}'),
            Text('Gebäudebonus: +${(data.fortification*100).round()} %'),
            Text('Kommandantenbonus: +${data.commander?10:0} %'),
            if(g.protected(plot))const Text('Gebiet geschützt',style:TextStyle(color:Colors.orange)),
            if(g.busy(plot))const Text('Duell läuft bereits',style:TextStyle(color:Colors.orange)),
            const SizedBox(height:6),
            const Text('Grundverteidigung ohne gegnerabhängige Spezialboni. Die genaue Prognose erscheint nach der Auswahl deiner Angriffskarten. Lokale Bot-Simulation.',style:TextStyle(fontSize:12)),
          ]))),
          const SizedBox(height:8),
          Text('Stationierte Helden',style:Theme.of(context).textTheme.titleMedium),
          if(data.defenders.isEmpty)const Text('Keine Verteidiger stationiert.'),
          for(final (index,u) in data.defenders.indexed)
            Card(key:ValueKey('publicDefender-$index'),child:Padding(padding:const EdgeInsets.all(10),child:Row(children:[
              SizedBox(width:66,height:90,child:HeroArt(game:g,kind:u.kind)),
              const SizedBox(width:10),
              Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(u.kind.name,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:15)),
                Text('${u.kind.tierName} · Level ${u.level} · ${u.kind.rarity}',style:TextStyle(color:heroTierColor(u.kind),fontSize:12)),
                HeroStats(attack:u.attack,defense:u.defense),
                Text(u.kind.ability,style:const TextStyle(fontSize:12)),
              ])),
            ]))),
          const Padding(padding:EdgeInsets.symmetric(vertical:8),child:Text('Nur stationierte Verteidiger sind sichtbar. Sammlung und Angriffsreserve des Gegners bleiben privat.',style:TextStyle(fontSize:12))),
          for(final mode in EnemyAttackMode.values)...[
            Builder(builder:(context){
              final remote=mode==EnemyAttackMode.remote;
              final reason=block(mode);
              final gold=remote?Rules.remoteCosts[data.level-1]:Rules.localCost;
              return Padding(padding:const EdgeInsets.only(bottom:8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                FilledButton.icon(key:ValueKey('prepareEnemyAttack-${mode.name}'),
                  onPressed:reason==null?(){if(block(mode)==null)Navigator.pop(context,mode);else setState((){});}:null,
                  icon:Icon(remote?Icons.public:Icons.gavel),
                  label:Text('${remote?'Fernangriff':'Angriff'} vorbereiten · $gold G${remote&&g.remoteDiamondCost>0?' + ${g.remoteDiamondCost} D':''}')),
                if(reason!=null)Text(reason,style:TextStyle(color:Theme.of(context).colorScheme.error,fontSize:12)),
              ]));
            }),
          ],
          const Text('Die Vorbereitung ist kostenlos. Kosten entstehen erst nach der endgültigen Bestätigung des Angriffs.',style:TextStyle(fontSize:12)),
        ])),
    ])));
  }
}
