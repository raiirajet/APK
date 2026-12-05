import 'dart:async';
import 'package:flutter/material.dart';
import 'game.dart';
import 'heroes.dart';
import 'battle_scene.dart';
import 'military_ui.dart';
import 'campaign.dart';

const cardGold=Color(0xffd7b66f);
const cardGreen=Color(0xff102c26);
String heroNumber(double n)=>n.toStringAsFixed(n==n.roundToDouble()?0:2);
Color rarityColor(String r)=>switch(r){'Legendär'=>cardGold,'Episch'=>const Color(0xffc5a7ef),'Selten'=>const Color(0xff83c7f5),_=>const Color(0xffbacdc2)};
Color heroTierColor(HeroKind k)=>switch(k.tier){1=>const Color(0xff71c5f2),2=>const Color(0xffc6a0f6),3=>cardGold,_=>rarityColor(k.rarity)};
IconData classIcon(String id)=>switch(id){'guard'||'paladin'=>Icons.shield_outlined,'archer'=>Icons.gps_fixed,'rider'=>Icons.bolt,'mage'=>Icons.auto_awesome,'commander'=>Icons.flag_outlined,'assassin'=>Icons.flash_on,_=>Icons.gavel};
class HeroArt extends StatelessWidget{
  final Game game;final HeroKind kind;
  const HeroArt({super.key,required this.game,required this.kind});
  @override Widget build(BuildContext context){
    Widget fallback()=>Container(color:cardGreen,alignment:Alignment.center,child:Icon(classIcon(kind.classId),size:52,color:heroTierColor(kind)));
    final image=Image.asset('assets/game/hero_${kind.classId}.webp',
      fit:BoxFit.contain,alignment:Alignment.bottomCenter,
      errorBuilder:(_,__,___)=>fallback());
    if(kind.tier==0)return image;
    return DecoratedBox(decoration:BoxDecoration(
      gradient:RadialGradient(center:const Alignment(0,.35),radius:.72,
        colors:[heroTierColor(kind).withValues(alpha:.23),Colors.transparent])),
      child:image);
  }
}
class HeroCard extends StatelessWidget{
  final Game game;final HeroUnit unit;final bool selected;final VoidCallback? onTap;final bool showState;
  const HeroCard({super.key,required this.game,required this.unit,this.selected=false,this.onTap,this.showState=true});
  @override Widget build(BuildContext context){
    final k=unit.kind,color=heroTierColor(k);
    final injured=!unit.ready(game.now);
    return Material(color:cardGreen,borderRadius:BorderRadius.circular(14),clipBehavior:Clip.antiAlias,child:InkWell(onTap:onTap,child:Container(
      decoration:BoxDecoration(borderRadius:BorderRadius.circular(14),
        gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[cardGreen,Color.lerp(cardGreen,color,k.tier*.065)!]),
        border:Border.all(color:selected?Colors.amber:color,width:selected?3:1+k.tier*.5)),
      padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(k.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:13))),if(selected)const Icon(Icons.check_circle,color:Colors.amber,size:18)]),
        Row(children:[for(var i=0;i<=k.tier;i++)Icon(Icons.star,size:10,color:color),const SizedBox(width:3),
          Expanded(child:Text('${k.tierName} · Lv ${unit.level}',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:color,fontSize:10)))]),
        Expanded(child:HeroArt(game:game,kind:k)),
        Row(children:[const Icon(Icons.gavel,color:Color(0xffec947f),size:15),const SizedBox(width:3),Text(heroNumber(unit.attack),style:const TextStyle(color:Color(0xffec947f),fontWeight:FontWeight.bold)),const Spacer(),const Icon(Icons.shield,color:Color(0xff8ec8f4),size:15),const SizedBox(width:3),Text(heroNumber(unit.defense),style:const TextStyle(color:Color(0xff8ec8f4),fontWeight:FontWeight.bold))]),
        if(showState)Text(game.heroCommitted(unit.id)?game.heroStatus(unit):injured?'Lazarett ${((unit.readyAt-game.now)/60000).ceil()} min':unit.assignment==null?'Einsatzbereit':unit.role.label,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white70,fontSize:10)),
      ]))));
  }
}
Widget cardGrid(List<HeroUnit> units,Game game,Set<int> selected,void Function(HeroUnit) tap)=>LayoutBuilder(builder:(c,box)=>GridView.builder(
  shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:units.length,
  gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:box.maxWidth>=650?4:2,mainAxisSpacing:9,crossAxisSpacing:9,childAspectRatio:.82),
  itemBuilder:(c,i)=>HeroCard(game:game,unit:units[i],selected:selected.contains(units[i].id),onTap:()=>tap(units[i]))));
class HeroCardsPage extends StatefulWidget{
  final Game game;final VoidCallback changed;
  const HeroCardsPage({super.key,required this.game,required this.changed});
  @override State<HeroCardsPage> createState()=>_HeroCardsPageState();
}
class _HeroCardsPageState extends State<HeroCardsPage>{
  Game get g=>widget.game;
  Timer? timer;
  int? tierFilter;
  bool catalog=false;
  @override void initState(){super.initState();timer=Timer.periodic(const Duration(seconds:15),(_){if(mounted)setState((){});});}
  @override void dispose(){timer?.cancel();super.dispose();}
  void update(){widget.changed();if(mounted)setState((){});}
  Future<void> detail(HeroUnit u)async{
    await showDialog<void>(context:context,builder:(c)=>AlertDialog(title:Text(u.kind.title),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      SizedBox(height:270,width:300,child:HeroArt(game:g,kind:u.kind)),
      Text('${u.kind.rarity} · Level ${u.level} · ATK ${heroNumber(u.attack)} · DEF ${heroNumber(u.defense)}'),
      Text(u.kind.ability),Text(u.assignment!=null?'${u.role.label} · ${stationLabel(g,u.assignment!)}':u.ready(g.now)?'Einsatzbereit':'Im Lazarett · ${heroRecoveryLabel(u.readyAt-g.now)}'),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Schliessen')),if(u.assignment==null&&!g.heroCommitted(u.id)&&u.ready(g.now)&&u.level<10)FilledButton(onPressed:g.gold>=u.kind.price*u.level?(){if(g.trainCard(u.id)){Navigator.pop(c);update();}}:null,child:Text('Training · ${u.kind.price*u.level} G'))]));
  }
  Future<void> recruit()async{
    if(g.strategic){await showCampaignRecruitment(context,g,update);return;}
    await showModalBottomSheet<void>(context:context,isScrollControlled:true,builder:(c)=>SafeArea(child:FractionallySizedBox(heightFactor:.85,child:ListView(padding:const EdgeInsets.all(16),children:[
      Text('Rekrutieren · ${g.gold} Gold',style:Theme.of(c).textTheme.headlineSmall),
      for(final k in allHeroKinds.where((k)=>tierFilter==null||k.tier==tierFilter))ListTile(leading: SizedBox(width:48,child:HeroArt(game:g,kind:k)),title:Text(k.title),subtitle:Text('${k.rarity} · ATK ${k.attack} / DEF ${k.defense}'),trailing:FilledButton(onPressed:g.gold>=k.price&&g.heroes.units.length<200?(){if(g.recruitCard(k.id)){Navigator.pop(c);update();}}:null,child:Text('${k.price} G'))),
    ]))));
  }
  @override Widget build(BuildContext context){
    final units=g.heroes.units;
    final visible=units.where((u)=>tierFilter==null||u.kind.tier==tierFilter).toList();
    final kinds=allHeroKinds.where((k)=>tierFilter==null||k.tier==tierFilter).toList();
    final owned=units.map((u)=>u.kindId).toSet();
    return Scaffold(appBar:AppBar(title:const Text('Heldenkarten')),body:ListView(padding:const EdgeInsets.all(12),children:[
      Text('Deine Sammlung',style:Theme.of(context).textTheme.headlineSmall),
      Text('${owned.length}/32 Kartentypen gesammelt · ${units.length} Karten · ${g.availableHeroes.length} frei · ${g.attackReadyHeroes.length} angriffsbereit · ${units.where((u)=>!u.ready(g.now)).length} verwundet'),
      const SizedBox(height:8),
      SegmentedButton<bool>(segments:const [ButtonSegment(value:false,label:Text('Sammlung')),ButtonSegment(value:true,label:Text('Katalog (32)'))],selected:{catalog},onSelectionChanged:(v)=>setState(()=>catalog=v.first)),
      Wrap(spacing:6,children:[ChoiceChip(label:const Text('Alle'),selected:tierFilter==null,onSelected:(_)=>setState(()=>tierFilter=null)),
        for(var i=0;i<heroTierNames.length;i++)ChoiceChip(label:Text(heroTierNames[i]),selected:tierFilter==i,onSelected:(_)=>setState(()=>tierFilter=i))]),
      const Text('Angriff: gegnerisches Gebiet auf der Karte antippen. Verteidigung: eigenes Gebiet antippen und Karten stationieren.'),
      Wrap(spacing:8,runSpacing:6,children:[
        FilledButton.icon(onPressed:recruit,icon:const Icon(Icons.add),label:const Text('Rekrutieren')),
        if(g.strategic)OutlinedButton.icon(onPressed:()=>showCampaignHQ(context,g,update),icon:const Icon(Icons.shield),label:const Text('Hauptquartier')),
        OutlinedButton.icon(onPressed:()=>showCardSelection(context,g,practice:true),icon:const Icon(Icons.play_arrow),label:const Text('Übungskampf')),
        OutlinedButton.icon(key:const ValueKey('heroHospital'),onPressed:()async{
          await showHospital(context,g,update);if(mounted)setState((){});
        },icon:const Icon(Icons.local_hospital_outlined),label:Text('Lazarett (${g.woundedHeroes.length})')),
        OutlinedButton.icon(key:const ValueKey('heroReinforcements'),onPressed:()async{
          await showReinforcements(context,g,update);if(mounted)setState((){});
        },icon:const Icon(Icons.group_add_outlined),label:const Text('Verstärken')),
        OutlinedButton.icon(key:const ValueKey('allArmies'),onPressed:() async{
          await showArmies(context,g,update);if(mounted)setState((){});
        },icon:const Icon(Icons.groups),label:const Text('Armeen')),
        OutlinedButton.icon(key:const ValueKey('allGarrisons'),onPressed:() async {
          await showOwnedGarrisons(context,g,update);if(mounted)setState((){});
        },icon:const Icon(Icons.fort),label:const Text('Garnisonen')),
      ]),
      const Text('8 fest integrierte Spielfiguren · 32 Karten · offline verfügbar'),
      if(catalog)for(final k in kinds)Card(child:ListTile(
        leading:SizedBox(width:48,child:HeroArt(game:g,kind:k)),
        title:Text(k.title),subtitle:Text('ATK ${k.attack} / DEF ${k.defense} · ${owned.contains(k.id)?'Gesammelt':'Noch nicht gesammelt'}'),
        trailing:FilledButton(onPressed:g.strategic?()=>showCampaignRecruitment(context,g,update):g.gold>=k.price&&units.length<200?(){if(g.recruitCard(k.id))update();}:null,child:Text(g.strategic?'Ausbilden':'${k.price} G')))),
      const SizedBox(height:10),
      if(!catalog&&visible.isEmpty)const Text('Keine Karten dieser Stufe. Im Katalog kannst du sie rekrutieren.'),
      if(!catalog)cardGrid(visible,g,{},detail),
      const SizedBox(height:20),Text('Kampfberichte',style:Theme.of(context).textTheme.titleLarge),
      if(g.heroes.reports.isEmpty)const Text('Noch keine Kämpfe.'),
      if(g.lastHeroReplay!=null)OutlinedButton.icon(onPressed:()=>showBattleReplay(context,g.lastHeroReplay!),icon:const Icon(Icons.play_circle_outline),label:const Text('Letzten Kampf erneut ansehen')),
      for(final r in g.heroes.reports)Card(child:ListTile(title:Text(r.replaceAll(' · ','\n')))),
    ]));
  }
}

String stationLabel(Game g,String id){
  final t=g.cell(id);
  final owned=g.territories.keys.where((k)=>g.cell(k).owner=='me').toList()..sort();
  final n=owned.indexOf(id)+1;
  final title=t.customName.isNotEmpty?t.customName:n>0?'Grundstück $n':Rules.buildings[t.level-1];
  return '$title · L${t.level}';
}

Future<void> renameMilitaryPlot(BuildContext context,Game g,String id,VoidCallback changed) async {
  var name=g.cell(id).customName;
  final result=await showDialog<String>(context:context,builder:(c)=>AlertDialog(
    title:const Text('Grundstück benennen'),
    content:TextFormField(initialValue:name,maxLength:32,autofocus:true,
      decoration:const InputDecoration(labelText:'Eigener Name',hintText:'z. B. Festung Nord'),
      onChanged:(v)=>name=v),
    actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Abbrechen')),
      FilledButton(onPressed:()=>Navigator.pop(c,name),child:const Text('Speichern'))]));
  if(result!=null&&context.mounted){
    final ok=g.renamePlot(id,result);
    if(ok)changed();
    if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ok?'Name gespeichert.':'Name konnte nicht gespeichert werden.')));
  }
}
class PlotPicker extends StatelessWidget {
  final Game game;
  final String label;
  final String? value;
  final List<String> plots;
  final bool allowFree,enabled;
  final ValueChanged<String?> onChanged;
  const PlotPicker({super.key,required this.game,required this.label,required this.value,
    required this.plots,required this.onChanged,this.allowFree=false,this.enabled=true});
  @override Widget build(BuildContext context){
    final g=game;
    final title=value==null?(allowFree?'Freie Heldensammlung':'Grundstück auswählen'):stationLabel(g,value!);
    return Padding(padding:const EdgeInsets.symmetric(vertical:4),child:OutlinedButton(
      onPressed:!enabled?null:()async{
        String query='';
        final result=await showModalBottomSheet<(bool,String?)>(context:context,isScrollControlled:true,useSafeArea:true,
          builder:(c)=>StatefulBuilder(builder:(c,update)=>Padding(
            padding:EdgeInsets.only(bottom:MediaQuery.viewInsetsOf(c).bottom),
            child:FractionallySizedBox(heightFactor:.78,child:Column(children:[
              Padding(padding:const EdgeInsets.all(12),child:Text(label,style:Theme.of(c).textTheme.titleLarge)),
              Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:TextField(
                decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Grundstück suchen'),
                onChanged:(v)=>update(()=>query=v.toLowerCase().trim()))),
              Expanded(child:ListView(children:[
                if(allowFree&&('freie heldensammlung'.contains(query)))ListTile(
                  leading:const Icon(Icons.groups),title:const Text('Freie Heldensammlung'),
                  trailing:value==null?const Icon(Icons.check):null,onTap:()=>Navigator.pop(c,(true,null))),
                for(final id in plots.where((id)=>'${stationLabel(g,id)} ${Rules.buildings[g.cell(id).level-1]}'.toLowerCase().contains(query)))
                  ListTile(key:ValueKey('pickPlot-$id'),leading:const Icon(Icons.fort),
                    title:Text(stationLabel(g,id)),subtitle:Text('${Rules.buildings[g.cell(id).level-1]} · ${g.heroStationed(id).length}/${heroCapacity(g.cell(id).level)} Helden'),
                    trailing:value==id?const Icon(Icons.check):null,onTap:()=>Navigator.pop(c,(true,id))),
              ])),
            ])),
          )));
        if(result!=null&&context.mounted)onChanged(result.$2);
      },
      style:OutlinedButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:12,vertical:10),minimumSize:const Size(double.infinity,54)),
      child:Row(children:[
        Icon(value==null&&allowFree?Icons.groups:Icons.fort),
        const SizedBox(width:10),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(label,style:Theme.of(context).textTheme.labelSmall),
          Text(title,maxLines:1,overflow:TextOverflow.ellipsis),
        ])),const Icon(Icons.expand_more),
      ]),
    ));
  }
}

Future<void> showOwnedGarrisons(BuildContext context,Game g,VoidCallback changed) async {
  await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>OwnedGarrisonsPage(game:g,changed:changed)));
}
class OwnedGarrisonsPage extends StatefulWidget {
  final Game game;final VoidCallback changed;
  const OwnedGarrisonsPage({super.key,required this.game,required this.changed});
  @override State<OwnedGarrisonsPage> createState()=>_OwnedGarrisonsPageState();
}
class _OwnedGarrisonsPageState extends State<OwnedGarrisonsPage> {
  @override Widget build(BuildContext context){
    final g=widget.game;
    final ids=g.territories.entries.where((e)=>e.value.owner=='me').map((e)=>e.key).toList()..sort();
    return Scaffold(appBar:AppBar(title:const Text('Deine Garnisonen')),body:ListView(padding:const EdgeInsets.all(12),children:[
      Text('${ids.length} Grundstücke · ${g.availableHeroes.length} freie Helden'),
      if(ids.isEmpty)const Padding(padding:EdgeInsets.all(16),child:Text('Erobere oder kaufe zuerst ein Grundstück auf der Karte.')),
      for(final id in ids)Card(child:ListTile(
        leading:const Icon(Icons.fort),
        title:Text(stationLabel(g,id)),
        subtitle:Text('${g.heroStationed(id).length}/${heroCapacity(g.cell(id).level)} belegt · ${g.heroGarrison(id).length} DEF · ${g.heroReserve(id).length} ATK${g.canManageStation(id)?'':' · gesperrt'}'),
        trailing:IconButton(tooltip:'Grundstück benennen',icon:const Icon(Icons.edit_outlined),onPressed:!g.canManageStation(id)?null:()async{await renameMilitaryPlot(context,g,id,widget.changed);if(mounted)setState((){});}),
        onTap:!g.canManageStation(id)?null:()async{
          await showGarrisonManager(context,g,id,widget.changed);
          if(mounted)setState((){});
        },
      )),
    ]));
  }
}
Future<bool?> showGarrisonManager(BuildContext context,Game g,String id,VoidCallback changed) =>
  showModalBottomSheet<bool>(context:context,isScrollControlled:true,useSafeArea:true,
    builder:(_)=>GarrisonManager(game:g,plot:id,changed:changed));

class GarrisonManager extends StatefulWidget {
  final Game game;final String plot;final VoidCallback changed;
  const GarrisonManager({super.key,required this.game,required this.plot,required this.changed});
  @override State<GarrisonManager> createState()=>_GarrisonManagerState();
}
class _GarrisonManagerState extends State<GarrisonManager> {
  Game get g=>widget.game;
  String get plot=>widget.plot;
  late final Map<int,(String?,HeroRole)> original;
  late final Map<int,HeroRole> draft;
  String filter='all';
  String? error;
  bool saving=false;
  @override void initState(){
    super.initState();
    original={for(final u in g.heroes.units)u.id:(u.assignment,u.role)};
    draft={for(final u in g.heroStationed(plot))u.id:u.role};
  }
  bool eligible(HeroUnit u)=>u.ready(g.now)&&!g.heroCommitted(u.id)&&
    (u.assignment==null||u.assignment==plot||!g.strategic&&g.canManageStation(u.assignment!));
  void choose(HeroUnit u,String value){
    setState((){
      if(value=='none'){draft.remove(u.id);error=null;return;}
      if(!eligible(u)){error='Dieser Held ist aktuell nicht verfügbar.';return;}
      if(!draft.containsKey(u.id)&&draft.length>=heroCapacity(g.cell(plot).level)){
        error='Alle Plätze belegt. Gib zuerst einen Helden frei.';return;
      }
      draft[u.id]=value=='defense'?HeroRole.defense:HeroRole.reserve;error=null;
    });
  }
  Future<void> save() async {
    if(saving)return;
    setState(()=>saving=true);
    final moves=draft.keys.where((id)=>original[id]?.$1!=null&&original[id]?.$1!=plot).length;
    if(moves>0){
      final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
        title:const Text('Helden verschieben?'),
        content:Text('$moves Helden werden von anderen Grundstücken abgezogen. Deren Verteidigung oder Angriffsreserve kann dadurch schwächer werden.'),
        actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),
          FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Verschieben'))]));
      if(!mounted)return;
      if(ok!=true){setState(()=>saving=false);return;}
    }
    if(!g.saveHeroStationing(plot,draft,allowTransfers:true,expected:original)){
      setState((){saving=false;error='Garnison konnte nicht gespeichert werden. Besitz, Helden oder Kapazität haben sich geändert. Bitte schliessen und erneut öffnen.';});
      return;
    }
    widget.changed();
    if(mounted)Navigator.pop(context,true);
  }
  @override Widget build(BuildContext context){
    final cap=heroCapacity(g.cell(plot).level);
    final defense=g.heroes.units.where((u)=>draft[u.id]==HeroRole.defense).toList();
    final reserve=g.heroes.units.where((u)=>draft[u.id]==HeroRole.reserve).toList();
    final def=calculateHeroBattle([],defense,g.cell(plot).level).defense;
    final atk=calculateHeroBattle(reserve,[],1).attack;
    final units=[...g.heroes.units]..sort((a,b){
      final aa=draft.containsKey(a.id)?0:a.assignment==plot?1:a.assignment==null?2:3;
      final bb=draft.containsKey(b.id)?0:b.assignment==plot?1:b.assignment==null?2:3;
      final order=aa.compareTo(bb);return order!=0?order:a.id.compareTo(b.id);
    });
    final visible=units.where((u)=>switch(filter){
      'here'=>draft.containsKey(u.id)||u.assignment==plot,
      'free'=>u.assignment==null&&!draft.containsKey(u.id)&&u.ready(g.now),
      'other'=>u.assignment!=null&&u.assignment!=plot,
      _=>true,
    }).toList();
    return SafeArea(top:false,child:FractionallySizedBox(heightFactor:.94,child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(12,8,6,0),child:Row(children:[
        Expanded(child:Text('Garnison verwalten',style:Theme.of(context).textTheme.titleLarge)),
        IconButton(tooltip:'Abbrechen',onPressed:saving?null:()=>Navigator.pop(context,false),icon:const Icon(Icons.close)),
      ])),
      Expanded(child:ListView(key:const ValueKey('stationList'),padding:const EdgeInsets.symmetric(horizontal:12),children:[
        Text(stationLabel(g,plot),style:Theme.of(context).textTheme.titleMedium),
        Text('${draft.length}/$cap Heldenplätze belegt',key:const ValueKey('stationCapacity')),
        const SizedBox(height:6),
        LinearProgressIndicator(value:(draft.length/cap).clamp(0.0,1.0).toDouble()),
        const SizedBox(height:8),
        Row(children:[
          Expanded(child:Text('${defense.length} Verteidiger\n${heroNumber(def)} DEF',style:const TextStyle(color:Color(0xff8ec8f4),fontWeight:FontWeight.bold))),
          Expanded(child:Text('${reserve.length} Reserve\n${heroNumber(atk)} ATK',style:const TextStyle(color:Color(0xffec947f),fontWeight:FontWeight.bold))),
        ]),
        const Padding(padding:EdgeInsets.symmetric(vertical:8),child:Text('Verteidiger schützen dieses Grundstück. Angriffsreserven zählen nicht zur Verteidigung. Freigeben entfernt die Zuweisung. Beide Rollen belegen einen Platz. Werte ohne gegnerabhängige Boni.')),
        Wrap(spacing:6,children:[
          for(final option in const [('all','Alle'),('here','Hier'),('free','Frei'),('other','Andere Gebiete')])
            ChoiceChip(label:Text(option.$2),selected:filter==option.$1,onSelected:saving?null:(_)=>setState(()=>filter=option.$1)),
        ]),
        if(visible.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('Keine Helden in dieser Auswahl.')),
        for(final u in visible)Card(key:ValueKey('stationUnit-${u.id}'),child:Padding(padding:const EdgeInsets.all(8),child:Row(children:[
          SizedBox(width:48,height:65,child:HeroArt(game:g,kind:u.kind)),
          const SizedBox(width:8),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('${u.kind.title} · L${u.level}',style:const TextStyle(fontWeight:FontWeight.bold)),
            HeroStats(attack:u.attack,defense:u.defense),
            Text(!u.ready(g.now)?'Lazarett':u.assignment==null?'Frei verfügbar':u.assignment==plot?'Hier · ${u.role.label}':'${stationLabel(g,u.assignment!)} · ${u.role.label}',style:const TextStyle(fontSize:11)),
            Wrap(key:ValueKey('stationRole-${u.id}'),spacing:5,runSpacing:0,children:[
              for(final choice in [('defense','Verteidigen'),('reserve','Reserve'),('none',u.assignment==plot||draft.containsKey(u.id)?'Freigeben':'Nicht hier')])
                ChoiceChip(
                  key:ValueKey('stationChoice-${u.id}-${choice.$1}'),
                  label:Text(choice.$2,style:const TextStyle(fontSize:11)),
                  selected:(draft[u.id]?.name??'none')==choice.$1,
                  showCheckmark:false,
                  onSelected:saving||!eligible(u)?null:(_)=>choose(u,choice.$1),
                ),
            ]),
          ])),
        ]))),
      ])),
      if(error!=null)Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),
      Padding(padding:const EdgeInsets.all(12),child:SizedBox(width:double.infinity,child:FilledButton(
        key:const ValueKey('saveStationing'),
        onPressed:saving||!g.canManageStation(plot)||draft.length>cap?null:save,
        child:const Text('Garnison speichern'),
      ))),
    ])));
  }
}



Future<void> showHospital(BuildContext context,Game g,VoidCallback changed,{String? plot}) =>
  Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>HospitalPage(game:g,changed:changed,plot:plot)));
class HospitalPage extends StatefulWidget {
  final Game game;final VoidCallback changed;final String? plot;
  const HospitalPage({super.key,required this.game,required this.changed,this.plot});
  @override State<HospitalPage> createState()=>_HospitalPageState();
}
class _HospitalPageState extends State<HospitalPage>{
  Game get g=>widget.game;
  Timer? timer;
  @override void initState(){super.initState();timer=Timer.periodic(const Duration(seconds:1),(_){if(mounted)setState((){});});}
  @override void dispose(){timer?.cancel();super.dispose();}
  Future<void> upgrade(String id)async{
    final price=g.hospitalUpgradePrice(id);if(price==null)return;
    final level=g.cell(id).hospitalLevel;
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:Text(level==0?'Lazarett bauen?':'Lazarett ausbauen?'),
      content:Text('Stufe ${level+1} · $price Gold. Neue Verletzungen heilen ${hospitalReduction(level+1)} % schneller, sofern dies dein bestes Lazarett ist. Laufende Heilungen ändern sich nicht.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),
        FilledButton(key:const ValueKey('confirmHospitalUpgrade'),onPressed:()=>Navigator.pop(c,true),child:const Text('Bestätigen'))]));
    if(ok!=true||!mounted)return;
    final success=g.upgradeHospital(id,expectedLevel:level,confirmedPrice:price);
    widget.changed();if(!mounted)return;setState((){});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(success?'Lazarett verbessert.':'Ausbau nicht möglich. Besitz, Sperre oder Gold prüfen.')));
  }
  @override Widget build(BuildContext context){
    final level=g.bestHospitalLevel;
    final wounded=g.woundedHeroes;
    final plots=g.territories.keys.where((id)=>g.cell(id).owner=='me').toList()..sort();
    if(widget.plot!=null&&plots.remove(widget.plot))plots.insert(0,widget.plot!);
    return Scaffold(appBar:AppBar(title:const Text('Lazarett')),body:ListView(padding:const EdgeInsets.all(12),children:[
      Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('${wounded.length} verwundete Helden',key:const ValueKey('hospitalWounded'),style:Theme.of(context).textTheme.titleLarge),
        Text('Bestes Lazarett: Stufe $level · ${hospitalReduction(level)} % kürzere Heilung'),
        Text('Neue Verletzungen nach Sieg: ${heroRecoveryLabel(heroRecoveryMs(true,level))}'),
        Text('Neue Verletzungen nach Niederlage: ${heroRecoveryLabel(heroRecoveryMs(false,level))}'),
        const Text('Heilung läuft automatisch, auch bei geschlossener App. Der beste Bonus gilt für neue Verletzungen, ist nicht stapelbar und verändert laufende Heilungen nicht.',style:TextStyle(fontSize:12)),
      ]))),
      const SizedBox(height:8),Text('In Behandlung',style:Theme.of(context).textTheme.titleMedium),
      if(wounded.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('Alle Helden sind einsatzbereit.')),
      for(final u in wounded)Card(child:ListTile(
        key:ValueKey('woundedHero-${u.id}'),
        leading:SizedBox(width:48,height:64,child:HeroArt(game:g,kind:u.kind)),
        title:Text('${u.kind.title} · L${u.level}'),
        subtitle:Text('Noch ${heroRecoveryLabel(u.readyAt-g.now)}'),
        trailing:const Icon(Icons.local_hospital_outlined),
      )),
      const SizedBox(height:12),Text('Medizinische Gebäude',style:Theme.of(context).textTheme.titleMedium),
      const Text('Die maximal mögliche Lazarettstufe hängt vom Gebäude-Level ab (max. 3).'),
      if(plots.isEmpty)const Text('Erobere oder kaufe ein Grundstück, um ein Lazarett zu bauen.'),
      for(final id in plots)Builder(builder:(context){
        final t=g.cell(id),price=g.hospitalUpgradePrice(id);
        return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(stationLabel(g,id),style:Theme.of(context).textTheme.titleMedium),
          Text('Lazarett L${t.hospitalLevel}/${g.hospitalCapacity(id)} · ${hospitalReduction(t.hospitalLevel)} %'),
          if(!g.canManageStation(id))const Text('Grundstück gesperrt oder Duell aktiv'),
          if(price!=null)FilledButton.icon(key:ValueKey('upgradeHospital-$id'),onPressed:g.gold>=price?()=>upgrade(id):null,
            icon:const Icon(Icons.local_hospital),label:Text('${t.hospitalLevel==0?'Bauen':'Ausbauen'} · $price G')),
          if(price==null&&g.canManageStation(id))Text(t.hospitalLevel>=3?'Maximalstufe erreicht':'Grundstück zuerst ausbauen'),
        ])));
      }),
    ]));
  }
}

Future<void> showReinforcements(BuildContext context,Game g,VoidCallback changed,{String? target}) =>
  Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ReinforcementPage(game:g,changed:changed,initialTarget:target)));
class ReinforcementPage extends StatefulWidget{
  final Game game;final VoidCallback changed;final String? initialTarget;
  const ReinforcementPage({super.key,required this.game,required this.changed,this.initialTarget});
  @override State<ReinforcementPage> createState()=>_ReinforcementPageState();
}
class _ReinforcementPageState extends State<ReinforcementPage>{
  Game get g=>widget.game;
  String? target,source;
  HeroRole role=HeroRole.defense;
  final selected=<int>{};
  String? error;
  bool sending=false;
  @override void initState(){super.initState();target=widget.initialTarget??(g.armySources.isEmpty?null:g.armySources.first);}
  Future<void> send()async{
    final dest=target,origin=source,ids=Set<int>.from(selected),chosenRole=role;
    if(sending||dest==null||ids.isEmpty)return;
    setState(()=>sending=true);
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Verstärkung entsenden?'),
      content:Text('${ids.length} Helden werden als ${chosenRole.label} nach ${stationLabel(g,dest)} verschoben.${g.strategic?' Reisezeit: ${g.marchMinutes(origin,dest)} Minuten.':''}${origin==null?'':' Die bisherige Garnison wird entsprechend schwächer.'} Keine Reisekosten.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),
        FilledButton(key:const ValueKey('confirmReinforcement'),onPressed:()=>Navigator.pop(c,true),child:const Text('Entsenden'))]));
    if(!mounted)return;
    if(ok!=true){setState(()=>sending=false);return;}
    final success=g.reinforcePlot(dest,origin,ids,chosenRole);
    widget.changed();if(!mounted)return;
    setState((){sending=false;if(success)selected.clear();error=success?(g.strategic?'Verstärkung unterwegs.':'Verstärkung angekommen.'):'Verstärkung nicht möglich. Besitz, Kapazität oder Helden haben sich geändert.';});
  }
  @override Widget build(BuildContext context){
    final plots=g.armySources;
    final dest=target;
    final free=dest==null?0:g.reinforcementSlots(dest);
    final candidates=dest==null?<HeroUnit>[]:g.reinforcementCandidates(dest,source);
    final chosen=candidates.where((u)=>selected.contains(u.id)).toList();
    final oldDef=dest==null?<HeroUnit>[]:g.heroGarrison(dest);
    final oldAtk=dest==null?<HeroUnit>[]:g.heroReserve(dest);
    final level=dest==null?1:g.cell(dest).level;
    final before=HeroBattle(calculateHeroBattle(oldAtk,[],1).attack,calculateHeroBattle([],oldDef,level).defense);
    final after=HeroBattle(calculateHeroBattle([...oldAtk,if(role==HeroRole.reserve)...chosen],[],1).attack,
      calculateHeroBattle([],[...oldDef,if(role==HeroRole.defense)...chosen],level).defense);
    return Scaffold(appBar:AppBar(title:const Text('Verstärkungen')),body:SafeArea(child:Column(children:[
      Expanded(child:ListView(padding:const EdgeInsets.all(12),children:[
        PlotPicker(key:const ValueKey('reinforceSourcePicker'),game:g,label:'Herkunft',value:source,plots:plots.where((id)=>id!=dest).toList(),allowFree:true,enabled:!sending,
          onChanged:(id)=>setState((){source=id;selected.clear();error=null;})),
        const Center(child:Icon(Icons.arrow_downward,size:18)),
        PlotPicker(key:const ValueKey('reinforceTargetPicker'),game:g,label:'Zielgrundstück',value:dest,plots:plots,enabled:!sending&&plots.isNotEmpty,
          onChanged:(id)=>setState((){target=id;if(source==id)source=null;selected.clear();error=null;})),
        if(plots.isEmpty)const Text('Keine eigenen verfügbaren Grundstücke.'),
        Wrap(spacing:6,children:[for(final r in HeroRole.values)ChoiceChip(
          key:ValueKey('reinforceRole-${r.name}'),avatar:Icon(r==HeroRole.defense?Icons.shield:Icons.gavel,size:16),
          label:Text(r.label),selected:role==r,onSelected:sending?null:(_)=>setState(()=>role=r))]),
        const SizedBox(height:6),
        FormationChange(before:before,after:after),
        if(g.strategic&&dest!=null)...[Text('Reisezeit: ${g.marchMinutes(source,dest)} Minuten'),if(g.siegeAt(dest)!=null&&g.now+g.marchMinutes(source,dest)*60000>=g.siegeAt(dest)!.deadline)const Text('Zu spät für die laufende Schlacht. Wähle eine nähere Herkunft.',style:TextStyle(color:Colors.orange))],
        const SizedBox(height:8),
        Text('Helden auswählen · ${selected.length}/$free freie Plätze',key:const ValueKey('reinforceCount'),style:Theme.of(context).textTheme.titleMedium),
        if(candidates.isEmpty)const Text('Keine einsatzbereiten Helden an diesem Ausgangspunkt.'),
        for(final u in candidates)Card(child:CheckboxListTile(
          key:ValueKey('reinforceHero-${u.id}'),value:selected.contains(u.id),
          onChanged:sending?null:(v)=>setState((){if(v==true){if(selected.length<free){selected.add(u.id);error=null;}else{error='Keine weiteren Zielplätze frei.';}}else{selected.remove(u.id);error=null;}}),
          secondary:SizedBox(width:58,height:68,child:HeroArt(game:g,kind:u.kind)),title:Text(u.kind.title),
          subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Level ${u.level} · ${u.assignment==null?'Frei':u.role.label}'),HeroStats(attack:u.attack,defense:u.defense)]),
        )),
        if(error!=null)Padding(padding:const EdgeInsets.all(8),child:Text(error!,key:const ValueKey('reinforcementStatus'))),
      ])),
      Padding(padding:const EdgeInsets.all(12),child:SizedBox(width:double.infinity,child:FilledButton(
        key:const ValueKey('sendReinforcement'),
        onPressed:!sending&&selected.isNotEmpty&&chosen.length==selected.length&&selected.length<=free&&(!g.strategic||dest==null||g.siegeAt(dest)==null||g.now+g.marchMinutes(source,dest)*60000<g.siegeAt(dest)!.deadline)?send:null,
        child:Text(selected.isEmpty?'Helden auswählen':'${selected.length} Helden entsenden · kostenlos'),
      ))),
    ])));
  }
}

Future<void> showArmies(BuildContext context,Game g,VoidCallback changed) =>
  Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ArmyLibrary(game:g,changed:changed)));
class ArmyLibrary extends StatefulWidget {
  final Game game;final VoidCallback changed;
  const ArmyLibrary({super.key,required this.game,required this.changed});
  @override State<ArmyLibrary> createState()=>_ArmyLibraryState();
}
class _ArmyLibraryState extends State<ArmyLibrary>{
  Game get g=>widget.game;
  void refresh(){widget.changed();if(mounted)setState((){});}
  Future<void> edit([ArmyTemplate? template])async{
    await showModalBottomSheet<ArmyAttackPlan>(context:context,isScrollControlled:true,useSafeArea:true,
      builder:(_)=>ArmyComposer(game:g,changed:refresh,template:template));
    if(mounted)setState((){});
  }
  Future<void> remove(ArmyTemplate a)async{
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:const Text('Armee auflösen?'),content:Text('Die Vorlage „${a.name}“ wird gelöscht. Alle Helden und ihre Stationierungen bleiben erhalten.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),
        FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Auflösen'))]));
    if(ok==true&&mounted&&g.deleteArmyTemplate(a.id))refresh();
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Angriffsarmeen')),
    body:ListView(padding:const EdgeInsets.all(12),children:[
      Text('${g.heroes.armies.length}/$maxArmyTemplates Vorlagen · maximal $heroAttackSlots Helden pro Angriff'),
      const Text('Vorlagen sind wiederverwendbar und blockieren keine Helden. Verwundete oder inzwischen anderweitig stationierte Karten müssen ersetzt werden.'),
      const SizedBox(height:10),
      FilledButton.icon(key:const ValueKey('newArmy'),onPressed:g.heroes.armies.length<maxArmyTemplates?()=>edit():null,icon:const Icon(Icons.add),label:const Text('Armee erstellen')),
      for(final a in g.heroes.armies)Builder(builder:(context){
        final available=g.armyAvailable(ArmyAttackPlan(a.source,a.unitIds));
        final power=calculateHeroBattle(available,[],1).attack;
        return Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(a.name,style:Theme.of(context).textTheme.titleMedium),
          Text(a.source==null?'Freie Sammlung':g.canManageStation(a.source!)?stationLabel(g,a.source!):'Stützpunkt nicht verfügbar'),
          Text('${available.length}/${a.unitIds.length} bereit · ${heroNumber(power)} ATK'),
          Wrap(spacing:4,children:[for(final u in available)SizedBox(width:44,height:58,child:HeroArt(game:g,kind:u.kind))]),
          Wrap(spacing:8,children:[
            TextButton.icon(onPressed:()=>edit(a),icon:const Icon(Icons.edit),label:const Text('Bearbeiten')),
            TextButton.icon(onPressed:()=>remove(a),icon:const Icon(Icons.delete_outline),label:const Text('Auflösen')),
          ]),
        ])));
      }),
      if(g.heroes.armies.isEmpty)const Padding(padding:EdgeInsets.all(16),child:Text('Noch keine Armee. Erstelle deine erste Angriffsformation.')),
    ]),
  );
}

Future<ArmyAttackPlan?> showArmyAttackSelection(BuildContext context,Game g,String target,{required bool remote,required VoidCallback changed}) =>
  showModalBottomSheet<ArmyAttackPlan>(context:context,isScrollControlled:true,useSafeArea:true,
    builder:(_)=>ArmyComposer(game:g,target:target,remote:remote,changed:changed));

class ArmyComposer extends StatefulWidget {
  final Game game;final String? target;final bool remote;
  final ArmyTemplate? template;final VoidCallback changed;
  const ArmyComposer({super.key,required this.game,required this.changed,this.target,this.remote=false,this.template});
  @override State<ArmyComposer> createState()=>_ArmyComposerState();
}
class _ArmyComposerState extends State<ArmyComposer>{
  Game get g=>widget.game;
  bool get attacking=>widget.target!=null;
  late final TextEditingController name;
  late String? source;
  late Set<int> selected;
  String? error;
  @override void initState(){
    super.initState();name=TextEditingController(text:widget.template?.name??'');
    source=widget.template?.source;selected={...?widget.template?.unitIds};
  }
  @override void dispose(){name.dispose();super.dispose();}
  ArmyAttackPlan get plan=>ArmyAttackPlan(source,selected);
  Future<void> confirmAttack()async{
    if(!attacking||!g.validArmyPlan(plan))return;
    final proposed=plan;
    final preview=g.armyAttackPreview(widget.target!,proposed);
    if(!preview.attackerWins){
      final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
        title:const Text('Voraussichtliche Niederlage'),
        content:Text('Dein Angriff: ${heroNumber(preview.attack)}. Gegnerische Verteidigung: ${heroNumber(preview.defense)}. ${preview.attack==preview.defense?'Gleichstand gewinnt die Verteidigung.':'Deine Armee ist unterlegen.'} Bei einem bestätigten Angriff gehen die Kosten auch bei einer Niederlage verloren.'),
        actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Armee verbessern')),
          FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Trotzdem angreifen'))]));
      if(!mounted||ok!=true)return;
    }
    if(!mounted||!g.validArmyPlan(proposed))return;
    Navigator.pop(context,proposed);
  }
  void suggestFormation(List<HeroUnit> eligible){
    final sorted=[...eligible]..sort((a,b)=>a.id.compareTo(b.id));
    final ids=<int>{};
    double score(Set<int> current){
      final formation=ArmyAttackPlan(source,current);
      final power=attacking?g.armyAttackPreview(widget.target!,formation):calculateHeroBattle(g.armyAvailable(formation),[],1);
      return power.attack-power.defense;
    }
    while(ids.length<heroAttackSlots&&ids.length<sorted.length){
      HeroUnit? best;double? bestScore;
      for(final u in sorted.where((u)=>!ids.contains(u.id))){
        final next=score({...ids,u.id});
        if(bestScore==null||next>bestScore){best=u;bestScore=next;}
      }
      if(best==null)break;
      ids.add(best.id);
    }
    setState((){selected=ids;error=null;});
  }
  void load(ArmyTemplate a){setState((){source=a.source;selected={...a.unitIds};name.text=a.name;error=null;});}
  void saveTemplate(){
    if(g.saveArmyTemplate(name.text,plan,editId:attacking?null:widget.template?.id)){
      widget.changed();
      if(!attacking){Navigator.pop(context);return;}
      setState(()=>error='Vorlage gespeichert.');
    }else{setState(()=>error='Name (1–32 Zeichen), freie Plätze, Stützpunkt und Helden prüfen. Namen müssen eindeutig sein.');}
  }
  @override Widget build(BuildContext context){
    final eligible=g.heroesForArmySource(source);
    final ready=g.armyAvailable(plan);
    final valid=g.validArmyPlan(plan);
    final battle=attacking?g.armyAttackPreview(widget.target!,plan):calculateHeroBattle(ready,[],1);
    final sources=<String?>[null,...g.armySources,if(source!=null&&!g.armySources.contains(source))source];
    final level=attacking?g.cell(widget.target!).level:1;
    final fee=attacking?(widget.remote?Rules.remoteCosts[level-1]:Rules.localCost):0;
    final diamonds=attacking&&widget.remote?g.remoteDiamondCost:0;
    return SafeArea(top:false,child:FractionallySizedBox(heightFactor:.94,child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(12,8,6,0),child:Row(children:[
        Expanded(child:Text(attacking?'Angriffsarmee vorbereiten':widget.template==null?'Armee erstellen':'Armee bearbeiten',style:Theme.of(context).textTheme.titleLarge)),
        IconButton(tooltip:'Schliessen',onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close)),
      ])),
      Expanded(child:ListView(key:const ValueKey('armyComposerList'),padding:const EdgeInsets.symmetric(horizontal:12),children:[
        if(attacking&&g.heroes.armies.isNotEmpty)...[
          Text('Gespeicherte Vorlagen',style:Theme.of(context).textTheme.titleMedium),
          Wrap(spacing:6,children:[for(final a in g.heroes.armies)ActionChip(label:Text(a.name),onPressed:()=>load(a))]),
        ],
        TextField(key:const ValueKey('armyName'),controller:name,maxLength:32,decoration:const InputDecoration(labelText:'Name der Armeevorlage')),
        PlotPicker(game:g,label:'Ausgangsgrundstück',value:source,plots:sources.whereType<String>().where(g.canManageStation).toList(),allowFree:true,
          onChanged:(id)=>setState((){
            source=id;final allowed=g.heroesForArmySource(id).map((u)=>u.id).toSet();selected.retainAll(allowed);error=null;
          })),
        Text('${ready.length}/${selected.length} einsatzbereit · ${selected.length}/$heroAttackSlots ausgewählt',key:const ValueKey('armyCount')),
        if(attacking)...[
          PowerComparison(battle:battle,attackCount:ready.length,defenseCount:g.heroDefenders(widget.target!).length,
            attackTitle:'Dein Angriff',defenseTitle:'Gegnerische Verteidigung',showOutcome:valid,
            breakdown:explainHeroBattle(ready,g.heroDefenders(widget.target!),level)),
          Text('Angriffskosten: $fee Gold${diamonds>0?' + $diamonds Diamanten':''}'),
        ]else HeroStats(attack:battle.attack,defense:calculateHeroBattle([],ready,1).defense),
        if(ready.length!=selected.length)const Text('Nicht alle gespeicherten Helden sind verfügbar. Entferne nicht verfügbare Karten oder wähle passende Ersatzhelden.',style:TextStyle(color:Colors.orange)),
        Wrap(spacing:8,children:[
          TextButton(onPressed:()=>setState(()=>selected.clear()),child:const Text('Leeren')),
          TextButton(onPressed:()=>suggestFormation(eligible),child:const Text('Formation vorschlagen')),
          if(ready.length!=selected.length)TextButton(onPressed:()=>setState(()=>selected=ready.map((u)=>u.id).toSet()),child:const Text('Nicht verfügbare entfernen')),
        ]),
        if(eligible.isEmpty)const Text('Keine verfügbaren Helden an diesem Ausgangspunkt.'),
        for(final u in eligible)Card(child:CheckboxListTile(
          key:ValueKey('armyUnit-${u.id}'),value:selected.contains(u.id),
          onChanged:(v)=>setState((){
            if(v==true){if(selected.length<heroAttackSlots)selected.add(u.id);else error='Maximal sechs Helden.';}
            else{selected.remove(u.id);error=null;}
          }),
          secondary:SizedBox(width:42,height:56,child:HeroArt(game:g,kind:u.kind)),
          title:Text(u.kind.title),
          subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Level ${u.level} · ${u.assignment==null?'Frei':'Reserve'}'),HeroStats(attack:u.attack,defense:u.defense)]),
        )),
        if(attacking)...[
          const Divider(),Text('Gegnerische Formation',style:Theme.of(context).textTheme.titleMedium),
          Wrap(spacing:6,children:[for(final u in g.heroDefenders(widget.target!))Tooltip(message:u.kind.title,child:SizedBox(width:48,height:66,child:HeroArt(game:g,kind:u.kind)))]),
        ],
        if(error!=null)Padding(padding:const EdgeInsets.all(8),child:Text(error!)),
      ])),
      Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(attacking)OutlinedButton(onPressed:valid&&g.heroes.armies.length<maxArmyTemplates?saveTemplate:null,child:const Text('Als Vorlage speichern')),
        FilledButton(key:const ValueKey('saveArmy'),onPressed:!valid?null:attacking?(g.gold>=fee&&g.diamonds>=diamonds?confirmAttack:null):saveTemplate,
          child:Text(attacking?(g.strategic?'Angriff vorbereiten · $fee G':battle.attackerWins?'Angriff bestätigen · $fee G':'Trotz Niederlageprognose · $fee G'):'Armee speichern')),
      ])),
    ])));
  }
}

Future<Set<int>?> showCardSelection(BuildContext context,Game g,{String? cell,bool defense=false,bool practice=false,bool remote=false})async{
  if(!practice&&cell==null)return null;
  final defending=defense&&cell!=null;
  final existing=defending?g.heroGarrison(cell!):<HeroUnit>[];
  final eligible=practice?g.heroes.units.where((u)=>u.ready(g.now)).toList():defending?[...g.availableHeroes,...existing]:g.attackReadyHeroes;
  final selected=existing.map((u)=>u.id).toSet();
  final maxSlots=defending?heroCapacity(g.cell(cell!).level):heroAttackSlots;
  final opponent=practice?heroBotArmy('Atlas',1,attack:false):defending?heroBotArmy('Atlas',g.cell(cell!).level,attack:true):g.heroDefenders(cell!);
  return showModalBottomSheet<Set<int>>(context:context,isScrollControlled:true,builder:(c)=>StatefulBuilder(builder:(c,update){
    final chosen=eligible.where((u)=>selected.contains(u.id)).toList();
    final battle=defending?calculateHeroBattle(opponent,chosen,g.cell(cell!).level):calculateHeroBattle(chosen,opponent,practice?1:g.cell(cell!).level);
    final fee=practice||defending?0:remote?Rules.remoteCosts[g.cell(cell!).level-1]:Rules.localCost;
    final diamonds=remote&&!practice&&!defending?g.remoteDiamondCost:0;
    return SafeArea(child:FractionallySizedBox(heightFactor:.94,child:Column(children:[
      Expanded(child:ListView(padding:const EdgeInsets.symmetric(horizontal:12),children:[
      Padding(padding:const EdgeInsets.fromLTRB(2,12,2,6),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(practice?'Übungskampf':defending?'Garnison zusammenstellen':'Angriffskarten wählen',style:Theme.of(c).textTheme.titleLarge)),IconButton(onPressed:()=>Navigator.pop(c),icon:const Icon(Icons.close))]),
        Text('${selected.length}/$maxSlots Karten · ${opponent.length} gegnerische Kämpfer'),
        PowerComparison(battle:battle,attackCount:defending?opponent.length:chosen.length,defenseCount:defending?chosen.length:opponent.length,playerAttacks:!defending,showOutcome:chosen.isNotEmpty),
        if(!practice&&!defending)Text('Kosten $fee G${diamonds>0?' + $diamonds Diamanten':''} · Sieg: Gebiet +25 G +25 XP · Niederlage: Kosten verloren'),
        if(defending)const Text('Verteidiger können nicht gleichzeitig angreifen.'),
        if(!defending&&!practice)const Text('Freie Helden und Angriffsreserven sind einsetzbar. Verteidiger bleiben auf ihrem Grundstück.'),
        if(practice)const Text('Kostenlos · keine Auswirkungen auf Spielstand oder Helden.'),
        Row(children:[TextButton(onPressed:()=>update(()=>selected.clear()),child:const Text('Leeren')),TextButton(onPressed:()=>update((){
          selected.clear();final sorted=[...eligible]..sort((a,b)=>(defending?b.defense:b.attack).compareTo(defending?a.defense:a.attack));selected.addAll(sorted.take(maxSlots).map((u)=>u.id));
        }),child:const Text('Stärkste wählen'))]),
      ])),
        if(eligible.isEmpty)const Text('Keine freien Karten. Löse Garnisonen auf oder rekrutiere weitere Helden.'),
        cardGrid(eligible,g,selected,(u)=>update((){if(!selected.remove(u.id)&&selected.length<maxSlots)selected.add(u.id);})),
        const SizedBox(height:12),
        Text('Gegnerische Formation',style:Theme.of(c).textTheme.titleMedium),
        Wrap(spacing:6,runSpacing:8,children:[
          for(final u in opponent)Tooltip(message:u.kind.title,child:SizedBox(width:58,height:82,child:HeroArt(game:g,kind:u.kind))),
        ]),
      ])),
      Padding(padding:const EdgeInsets.all(12),child:SizedBox(width:double.infinity,child:FilledButton(
        onPressed:(defending||selected.isNotEmpty)&&(practice||defending||(g.gold>=fee&&g.diamonds>=diamonds))?() async{
          if(practice){await showBattleReplay(c,BattleReplay.training(chosen,opponent,battle));return;}
          Navigator.pop(c,Set<int>.from(selected));
        }:null,child:Text(practice?'Übung starten':defending?'Garnison speichern':'Angriff bestätigen · $fee G')))),
    ])));
  }));
}
Future<void> showCardReport(BuildContext context,Game g,bool won)async{
  await showDialog<void>(context:context,builder:(c)=>AlertDialog(title:Row(children:[Icon(won?Icons.emoji_events:Icons.shield_outlined,color:won?Colors.amber:Colors.redAccent),const SizedBox(width:8),Text(won?'Sieg!':'Niederlage')]),content:SingleChildScrollView(child:Text(g.heroes.reports.first.replaceAll(' · ','\n'))),actions:[FilledButton(onPressed:()=>Navigator.pop(c),child:const Text('Weiter'))]));
}

Future<void> showFriendlyChallenge(BuildContext context,Game g,VoidCallback changed)async{
  final ids=<int>{};var rival='Atlas';
  await showModalBottomSheet<void>(context:context,isScrollControlled:true,useSafeArea:true,builder:(c)=>StatefulBuilder(builder:(c,update){
    final units=g.availableHeroes;
    final selected=units.where((u)=>ids.contains(u.id)).toList(),opponent=g.challengeOpponent(rival);
    final result=calculateHeroBattle(selected,opponent,1);
    return FractionallySizedBox(heightFactor:.90,child:Column(children:[
      Expanded(child:ListView(padding:const EdgeInsets.all(12),children:[
        Text('Freundschaftskampf',style:Theme.of(c).textTheme.titleLarge),
        const Text('Lokale Bot-Herausforderung. Der gewählte Bot nimmt an. Keine Kosten, Verletzungen oder Besitzverluste. Erster Sieg pro UTC-Tag: 10 XP.'),
        Wrap(spacing:8,children:[for(final name in g.bots.keys)ChoiceChip(label:Text(name),selected:rival==name,onSelected:(_)=>update(()=>rival=name))]),
        PowerComparison(battle:result,attackCount:selected.length,defenseCount:opponent.length,showOutcome:selected.isNotEmpty,attackTitle:'Deine Formation',defenseTitle:rival),
        Text('${selected.length}/$heroAttackSlots freie Helden'),
        if(units.isEmpty)const Text('Keine freien einsatzbereiten Helden.'),
        for(final u in units)CheckboxListTile(value:ids.contains(u.id),onChanged:(yes)=>update((){if(yes==true&&ids.length<heroAttackSlots){ids.add(u.id);}else{ids.remove(u.id);}}),
          secondary:SizedBox(width:42,height:55,child:HeroArt(game:g,kind:u.kind)),title:Text(u.kind.title),subtitle:HeroStats(attack:u.attack,defense:u.defense)),
      ])),
      Padding(padding:const EdgeInsets.all(12),child:SizedBox(width:double.infinity,child:FilledButton(
        onPressed:selected.isEmpty||selected.length!=ids.length?null:()async{
          final replay=g.friendlyChallenge(rival,Set<int>.from(ids));
          if(replay==null){update((){});return;}
          changed();if(c.mounted)await showBattleReplay(c,replay);
        },child:const Text('Herausforderung starten')))),
    ]));
  }));
}
Future<void> showCampaignRecruitment(BuildContext context,Game g,VoidCallback changed)=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>CampaignRecruitment(game:g,changed:changed)));
class CampaignRecruitment extends StatefulWidget{
 final Game game;final VoidCallback changed;
 const CampaignRecruitment({super.key,required this.game,required this.changed});
 @override State<CampaignRecruitment> createState()=>_CampaignRecruitmentState();
}
class _CampaignRecruitmentState extends State<CampaignRecruitment>{
 Timer? timer;
 Game get g=>widget.game;
 @override void initState(){super.initState();timer=Timer.periodic(const Duration(seconds:1),(_){if(mounted)setState((){});});}
 @override void dispose(){timer?.cancel();super.dispose();}
 void change(){widget.changed();if(mounted)setState((){});}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Kaserne & Rekrutierung')),body:ListView(padding:const EdgeInsets.all(12),children:[
  Text('${g.gold} Gold · Kaserne Stufe ${g.bestBarracks} · ${g.recruits.length}/${g.bestBarracks} Ausbildungsplätze'),
  const Text('Neue Helden erscheinen erst nach abgeschlossener Ausbildung.'),
  for(final id in g.armySources)Card(child:ListTile(title:Text(stationLabel(g,id)),subtitle:Text('Kaserne L${g.cell(id).barracks} / ${g.cell(id).level.clamp(1,4)}'),
    trailing:g.cell(id).barracks<g.cell(id).level.clamp(1,4)?FilledButton(onPressed:g.gold>=barracksCosts[g.cell(id).barracks]?()async{
      final cost=barracksCosts[g.cell(id).barracks],old=g.cell(id).barracks;
      final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Kaserne ausbauen?'),content:Text('$cost Gold'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Bauen'))]));
      if(ok==true&&mounted&&g.cell(id).barracks==old&&g.upgradeBarracks(id))change();
    }:null,child:Text('${barracksCosts[g.cell(id).barracks]} G')):null)),
  if(g.armySources.isEmpty)const Text('Beanspruche zuerst ein eigenes Grundstück.'),
  const Divider(),Text('In Ausbildung',style:Theme.of(context).textTheme.titleLarge),
  if(g.recruits.isEmpty)const Text('Keine laufenden Ausbildungen.'),
  for(final r in g.recruits)ListTile(title:Text(heroKind(r.kind)!.title),subtitle:Text('Noch ${heroRecoveryLabel(r.readyAt-g.now)}')),
  const Divider(),Text('Heldenmarkt · Tagesangebote',style:Theme.of(context).textTheme.titleLarge),
  const Text('10 % günstiger, ein Angebot pro UTC-Tag. Ausbildung und Kasernenanforderungen bleiben bestehen.'),
  for(final k in g.dailyHeroMarket)Card(child:ListTile(title:Text(k.title),
    subtitle:Text('${recruitMinutes(k)} Min. · Kaserne L${requiredBarracks(k)}'),
    trailing:FilledButton(onPressed:g.canBuyMarket(k.id)?()async{
      final yes=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text('${k.title} rekrutieren?'),content:Text('${g.marketPrice(k)} Gold'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Bestätigen'))]));
      if(yes==true&&mounted&&g.buyMarket(k.id))change();
    }:null,child:Text('${g.marketPrice(k)} G')))),
  const Divider(),Text('Kämpfer ausbilden',style:Theme.of(context).textTheme.titleLarge),
  for(final k in allHeroKinds)Card(child:ListTile(
    leading:SizedBox(width:42,height:56,child:HeroArt(game:g,kind:k)),title:Text(k.title),
    subtitle:Text('Kaserne L${requiredBarracks(k)} · ${recruitMinutes(k)} Min.'),
    trailing:FilledButton(onPressed:g.canRecruitCampaign(k.id)?()async{
      final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text('${k.title} ausbilden?'),content:Text('${recruitPrice(k)} Gold · ${recruitMinutes(k)} Minuten'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Ausbilden'))]));
      if(ok==true&&mounted&&g.queueRecruit(k.id))change();
    }:null,child:Text('${recruitPrice(k)} G')))),
 ]));
}
class CampaignSummary extends StatelessWidget{
 final Game game;final VoidCallback changed;
 const CampaignSummary({super.key,required this.game,required this.changed});
 @override Widget build(BuildContext context){
  final g=game;
  final labels=['Frei','Verteidigung','Angriffsreserve','Im Angriff','Unterwegs','Lazarett'];
  return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('Militärisches Hauptquartier',style:Theme.of(context).textTheme.titleLarge),
    Text('${g.heroes.units.length} Helden im Gesamtbestand · ${g.recruits.length} in Ausbildung'),
    for(final label in labels)Row(children:[Expanded(child:Text(label)),Text('${g.heroes.units.where((u)=>g.heroStatus(u)==label).length}',style:const TextStyle(fontWeight:FontWeight.bold))]),
    if(g.incomingSieges.isNotEmpty)Text('${g.incomingSieges.length} eingehende Angriffe!',style:const TextStyle(color:Colors.orange,fontWeight:FontWeight.bold)),
    FilledButton.icon(onPressed:()=>showCampaignHQ(context,g,changed),icon:const Icon(Icons.shield),label:const Text('Inventar & Verteidigung')),
  ])));
 }
}
Future<void> showCampaignHQ(BuildContext context,Game g,VoidCallback changed)=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>CampaignHQ(game:g,changed:changed)));
class CampaignHQ extends StatefulWidget{
 final Game game;final VoidCallback changed;
 const CampaignHQ({super.key,required this.game,required this.changed});
 @override State<CampaignHQ> createState()=>_CampaignHQState();
}
class _CampaignHQState extends State<CampaignHQ>{
 Timer? timer;
 Game get g=>widget.game;
 @override void initState(){super.initState();timer=Timer.periodic(const Duration(seconds:1),(_){if(mounted)setState((){});});}
 @override void dispose(){timer?.cancel();super.dispose();}
 void change(){widget.changed();if(mounted)setState((){});}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Hauptquartier')),body:ListView(padding:const EdgeInsets.all(12),children:[
  Text('Streitkräfte · ${g.heroes.units.length}',style:Theme.of(context).textTheme.titleLarge),
  Wrap(spacing:6,runSpacing:4,children:[
    OutlinedButton(onPressed:()=>showCampaignRecruitment(context,g,change),child:const Text('Rekrutieren')),
    OutlinedButton(onPressed:()=>showOwnedGarrisons(context,g,change),child:const Text('Garnisonen')),
    OutlinedButton(onPressed:()=>showReinforcements(context,g,change),child:const Text('Verstärken')),
    OutlinedButton(onPressed:()=>showHospital(context,g,change),child:const Text('Lazarett')),
    OutlinedButton(onPressed:()=>showFriendlyChallenge(context,g,change),child:const Text('Herausforderung')),
  ]),
  const Text('Lokale Testwelt: Fristen werden beim Öffnen der App nachgeholt. Kein echter Online-Angriff.'),
  if(g.campaignDemo)Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('DEMO · Zeit vorspulen'),Wrap(spacing:8,children:[
      for(final min in [15,60,720,1440])OutlinedButton(onPressed:(){if(g.demoAdvance(min))change();},child:Text(min<60?'+$min Min.':'+${min~/60} Std.')),
    ]),
  ]))),
  const Divider(),Text('Meilensteintruhen',style:Theme.of(context).textTheme.titleLarge),
  for(final reward in const [('firstPlot','Erstes Grundstück','100 Gold'),('threePlots','Drei Grundstücke','1 Schildwächter'),('firstVictory','Erster Sieg','150 Gold')])
    ListTile(leading:const Icon(Icons.card_giftcard),title:Text(reward.$2),subtitle:Text(reward.$3),
      trailing:FilledButton(onPressed:g.campaignRewardAvailable(reward.$1)?(){if(g.claimCampaignReward(reward.$1))change();}:null,child:Text(g.campaignRewards.contains(reward.$1)?'Erhalten':'Abholen'))),
  const Divider(),Text('Eingehende Angriffe',style:Theme.of(context).textTheme.titleLarge),
  if(g.incomingSieges.isEmpty)const Text('Keine eingehenden Angriffe.'),
  for(final s in g.incomingSieges)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('${s.attacker} · ${s.type.label} · ${stationLabel(g,s.target)}'),
    Text('Noch ${heroRecoveryLabel(s.deadline-g.now)}',style:const TextStyle(fontWeight:FontWeight.bold,color:Colors.orange)),
    PowerComparison(battle:g.siegePreview(s),attackCount:g.siegeAttackers(s).length,defenseCount:g.heroGarrison(s.target).length,playerAttacks:false,attackTitle:s.attacker,defenseTitle:'Deine Verteidigung'),
    FilledButton(onPressed:()=>showGarrisonManager(context,g,s.target,change),child:const Text('Verteidigung vorbereiten')),
    OutlinedButton(onPressed:()=>showReinforcements(context,g,change,target:s.target),child:const Text('Verstärkung anfordern')),
  ]))),
  const Divider(),Text('Eigene Angriffe',style:Theme.of(context).textTheme.titleLarge),
  if(g.outgoingSieges.isEmpty)const Text('Keine laufenden Angriffe.'),
  for(final s in g.outgoingSieges)ListTile(title:Text('${s.type.label} gegen ${s.defender}'),subtitle:Text('${s.units.length} gebundene Helden · noch ${heroRecoveryLabel(s.deadline-g.now)}')),
  const Divider(),Text('Truppenbewegungen',style:Theme.of(context).textTheme.titleLarge),
  for(final m in g.marches)Card(child:ListTile(title:Text('${m.units.length} Helden → ${stationLabel(g,m.target)}'),subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${m.source==null?'Freie Sammlung':stationLabel(g,m.source!)} · Noch ${heroRecoveryLabel(m.arrival-g.now)}'),LinearProgressIndicator(value:m.progress(g.now))]))),
  if(g.marches.isEmpty)const Text('Keine Truppen unterwegs.'),
  const Divider(),Text('Inventar',style:Theme.of(context).textTheme.titleLarge),
  for(final u in g.heroes.units)ListTile(leading:SizedBox(width:40,height:52,child:HeroArt(game:g,kind:u.kind)),title:Text('${u.kind.title} · #${u.id}'),subtitle:Text('${g.heroStatus(u)}${u.assignment==null?'':' · ${stationLabel(g,u.assignment!)}'}')),
  if(g.lastHeroReplay!=null)OutlinedButton(onPressed:()=>showBattleReplay(context,g.lastHeroReplay!),child:const Text('Letzten Kampf ansehen')),
 ]));
}
