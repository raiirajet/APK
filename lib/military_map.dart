import 'package:flutter/material.dart';
import 'game.dart';
import 'heroes.dart';
import 'hero_cards.dart';

/// One rendering snapshot. Enemy information is restricted to public defenders.
class MilitaryMapData {
  final bool own;
  final List<HeroUnit> defenders,reserves;
  final double defense,attack;
  const MilitaryMapData({required this.own,required this.defenders,required this.reserves,
    required this.defense,required this.attack});
  static MilitaryMapData? forPlot(Game game,String plot){
    final territory=game.cell(plot);
    if(territory.owner.isEmpty||game.plotBlocked(plot))return null;
    final own=territory.owner=='me';
    final defenders=game.heroDefenders(plot);
    final reserves=own?game.heroReserve(plot):<HeroUnit>[];
    return MilitaryMapData(own:own,
      defenders:List.unmodifiable(defenders),reserves:List.unmodifiable(reserves),
      defense:calculateHeroBattle([],defenders,territory.level).defense,
      attack:own?calculateHeroBattle(reserves,[],1).attack:0.0);
  }
  int get total=>defenders.length+reserves.length;
  // Show both roles when present, but keep a strict upper bound on sprites.
  List<(HeroUnit,HeroRole)> get displayUnits {
    final result=<(HeroUnit,HeroRole)>[];
    if(defenders.isNotEmpty)result.add((defenders.first,HeroRole.defense));
    if(reserves.isNotEmpty)result.add((reserves.first,HeroRole.reserve));
    result.addAll(defenders.skip(1).map((u)=>(u,HeroRole.defense)));
    result.addAll(reserves.skip(1).map((u)=>(u,HeroRole.reserve)));
    return result.take(3).toList(growable:false);
  }
}
class MilitaryMapOverlay extends StatelessWidget {
  static const minZoom=16.0,detailZoom=17.5;
  static const defenseColor=Color(0xff9bd1ff),reserveColor=Color(0xffffb49c);
  final Game game;
  final MilitaryMapData data;
  final double zoom,size;
  const MilitaryMapOverlay({super.key,required this.game,required this.data,required this.zoom,required this.size});
  @override Widget build(BuildContext context){
    if(zoom<minZoom)return const SizedBox.shrink();
    final detailed=zoom>=detailZoom;
    final units=detailed?data.displayUnits:<(HeroUnit,HeroRole)>[];
    final showReserve=data.own&&data.reserves.isNotEmpty;
    final defenseLabel='${data.defenders.length} · ${heroNumber(data.defense)} DEF';
    final reserveLabel=detailed?'${data.reserves.length} · ${heroNumber(data.attack)} ATK':'+${data.reserves.length} ATK';
    final badgeHeight=showReserve&&detailed?30.0:18.0;
    return IgnorePointer(child:Semantics(
      label:'${data.own?'Eigene Garnison':'Gegnerische Verteidigung'}: ${data.defenders.length} Verteidiger, ${heroNumber(data.defense)} Grundverteidigung${data.own?', ${data.reserves.length} Angriffsreserve, ${heroNumber(data.attack)} Grundangriff':''}',
      child:Stack(clipBehavior:Clip.hardEdge,alignment:Alignment.bottomCenter,children:[
        if(units.isNotEmpty)Positioned(bottom:badgeHeight-1,left:1,right:1,child:Row(
          mainAxisAlignment:MainAxisAlignment.center,
          children:[
            for(final entry in units)
              SizedBox(width:size*.30,height:size*.48,child:Stack(alignment:Alignment.bottomCenter,children:[
                Positioned(bottom:0,child:Container(width:size*.23,height:6,decoration:BoxDecoration(
                  color:const Color(0xff101a16),borderRadius:BorderRadius.circular(8),
                  border:Border.all(color:entry.$2==HeroRole.defense?defenseColor:reserveColor,width:1.2)))),
                Positioned.fill(bottom:3,child:HeroArt(key:ValueKey('mapHero-${entry.$1.id}'),game:game,kind:entry.$1.kind)),
              ])),
          ],
        )),
        Positioned(bottom:0,left:1,right:1,child:Container(
          key:const ValueKey('militaryBadge'),
          height:badgeHeight,padding:const EdgeInsets.symmetric(horizontal:3,vertical:1),
          decoration:BoxDecoration(color:const Color(0xee101d1a),borderRadius:BorderRadius.circular(6),
            border:Border.all(color:data.own?const Color(0xff668f7a):const Color(0xffcb7669))),
          child:FittedBox(fit:BoxFit.scaleDown,child:Column(mainAxisSize:MainAxisSize.min,children:[
            Row(mainAxisSize:MainAxisSize.min,children:[
              const Icon(Icons.shield,size:11,color:defenseColor),const SizedBox(width:2),
              Text(defenseLabel,style:const TextStyle(fontSize:10,color:defenseColor,fontWeight:FontWeight.w800,height:1.05)),
              if(showReserve&&!detailed)...[
                const SizedBox(width:3),
                Text(reserveLabel,style:const TextStyle(fontSize:9,color:reserveColor,fontWeight:FontWeight.w700,height:1.05)),
              ],
            ]),
            if(showReserve&&detailed)Row(mainAxisSize:MainAxisSize.min,children:[
              const Icon(Icons.gavel,size:10,color:reserveColor),const SizedBox(width:2),
              Text(reserveLabel,style:const TextStyle(fontSize:10,color:reserveColor,fontWeight:FontWeight.w800,height:1.05)),
            ]),
          ])),
        )),
      ]),
    ));
  }
}

class MilitaryMapToggle extends StatelessWidget {
  final bool enabled;
  final double zoom;
  final VoidCallback onChanged;
  const MilitaryMapToggle({super.key,required this.enabled,required this.zoom,required this.onChanged});
  @override Widget build(BuildContext context)=>Material(
    color:const Color(0xf010211d),borderRadius:BorderRadius.circular(12),
    child:InkWell(key:const ValueKey('militaryMapToggle'),borderRadius:BorderRadius.circular(12),onTap:onChanged,
      child:Semantics(button:true,toggled:enabled,child:Padding(
        padding:const EdgeInsets.symmetric(horizontal:10,vertical:8),
        child:Row(mainAxisSize:MainAxisSize.min,children:[
          Icon(enabled?Icons.shield:Icons.shield_outlined,color:enabled?const Color(0xff9bd1ff):Colors.white54,size:18),
          const SizedBox(width:5),
          Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(enabled?'Militär: An':'Militär: Aus',style:const TextStyle(fontSize:11,color:Colors.white,fontWeight:FontWeight.w700)),
            if(enabled&&zoom<MilitaryMapOverlay.minZoom)const Text('Heranzoomen',style:TextStyle(fontSize:9,color:Colors.white70)),
          ]),
        ]),
      )),
    ),
  );
}
