import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'game.dart';
import 'heroes.dart';
import 'hero_artwork.dart';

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
    final encoded=game.heroes.portraits[kind.id];
    if(encoded!=null){
      try{return Image.memory(base64Decode(encoded),fit:BoxFit.contain,errorBuilder:(_,__,___)=>fallback());}catch(_){}
    }
    return Image.asset('assets/game/hero_${kind.id}.webp',fit:BoxFit.contain,errorBuilder:(_,__,___)=>fallback());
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
        if(showState)Text(injured?'Lazarett ${((unit.readyAt-game.now)/60000).ceil()} min':unit.assignment==null?'Einsatzbereit':'Stationiert',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white70,fontSize:10)),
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
  bool importing=false;
  int? tierFilter;
  bool catalog=false;
  @override void initState(){super.initState();timer=Timer.periodic(const Duration(seconds:15),(_){if(mounted)setState((){});});}
  @override void dispose(){timer?.cancel();super.dispose();}
  void update(){widget.changed();if(mounted)setState((){});}
  Future<void> importPack()async{
    if(importing)return;setState(()=>importing=true);
    try{
      final choice=await openFile(acceptedTypeGroups:const [
        XTypeGroup(label:'Heldenkarten ZIP',extensions:['zip'],
          uniformTypeIdentifiers:['public.zip-archive']),
      ]);
      if(choice==null||!mounted)return;
      final length=await choice.length();
      if(!mounted)return;
      if(length<=0||length>maxHeroPackBytes)throw const FormatException('ZIP zu gross oder leer');
      final bytes=await choice.readAsBytes();
      if(!mounted)return;
      final pack=decodeHeroPack(bytes);
      g.heroes.portraits.addAll(pack);update();
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('${pack.length} Originalkarten importiert.')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Import fehlgeschlagen: $e')));}
    finally{if(mounted)setState(()=>importing=false);}
  }
  Future<void> detail(HeroUnit u)async{
    await showDialog<void>(context:context,builder:(c)=>AlertDialog(title:Text(u.kind.title),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      SizedBox(height:270,width:300,child:HeroArt(game:g,kind:u.kind)),
      Text('${u.kind.rarity} · Level ${u.level} · ATK ${heroNumber(u.attack)} · DEF ${heroNumber(u.defense)}'),
      Text(u.kind.ability),Text(u.assignment!=null?'Stationiert: auf eigenem Gebiet freigeben':u.ready(g.now)?'Einsatzbereit':'Im Lazarett'),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Schliessen')),if(u.assignment==null&&u.ready(g.now)&&u.level<10)FilledButton(onPressed:g.gold>=u.kind.price*u.level?(){if(g.trainCard(u.id)){Navigator.pop(c);update();}}:null,child:Text('Training · ${u.kind.price*u.level} G'))]));
  }
  Future<void> recruit()async{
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
      Text('${owned.length}/32 Kartentypen gesammelt · ${units.length} Karten · ${g.availableHeroes.length} frei · ${units.where((u)=>!u.ready(g.now)).length} verwundet'),
      const SizedBox(height:8),
      SegmentedButton<bool>(segments:const [ButtonSegment(value:false,label:Text('Sammlung')),ButtonSegment(value:true,label:Text('Katalog (32)'))],selected:{catalog},onSelectionChanged:(v)=>setState(()=>catalog=v.first)),
      Wrap(spacing:6,children:[ChoiceChip(label:const Text('Alle'),selected:tierFilter==null,onSelected:(_)=>setState(()=>tierFilter=null)),
        for(var i=0;i<heroTierNames.length;i++)ChoiceChip(label:Text(heroTierNames[i]),selected:tierFilter==i,onSelected:(_)=>setState(()=>tierFilter=i))]),
      const Text('Angriff: gegnerisches Gebiet auf der Karte antippen. Verteidigung: eigenes Gebiet antippen und Karten stationieren.'),
      Wrap(spacing:8,runSpacing:6,children:[
        FilledButton.icon(onPressed:recruit,icon:const Icon(Icons.add),label:const Text('Rekrutieren')),
        OutlinedButton.icon(onPressed:()=>showCardSelection(context,g,practice:true),icon:const Icon(Icons.play_arrow),label:const Text('Übungskampf')),
        OutlinedButton.icon(onPressed:importing?null:importPack,icon:const Icon(Icons.file_download_outlined),label:Text(g.heroes.portraits.length==32?'Originalkarten erneut importieren':'8 oder 32 Karten als ZIP importieren')),
      ]),
      if(g.heroes.portraits.length<32)const Text('Fehlende Originalbilder werden durch passende Klassensymbole ersetzt.'),
      if(catalog)for(final k in kinds)Card(child:ListTile(
        leading:SizedBox(width:48,child:HeroArt(game:g,kind:k)),
        title:Text(k.title),subtitle:Text('ATK ${k.attack} / DEF ${k.defense} · ${owned.contains(k.id)?'Gesammelt':'Noch nicht gesammelt'}'),
        trailing:FilledButton(onPressed:g.gold>=k.price&&units.length<200?(){if(g.recruitCard(k.id))update();}:null,child:Text('${k.price} G')))),
      const SizedBox(height:10),
      if(!catalog&&visible.isEmpty)const Text('Keine Karten dieser Stufe. Im Katalog kannst du sie rekrutieren.'),
      if(!catalog)cardGrid(visible,g,{},detail),
      const SizedBox(height:20),Text('Kampfberichte',style:Theme.of(context).textTheme.titleLarge),
      if(g.heroes.reports.isEmpty)const Text('Noch keine Kämpfe.'),
      for(final r in g.heroes.reports)Card(child:ListTile(title:Text(r.replaceAll(' · ','\n')))),
    ]));
  }
}
Future<Set<int>?> showCardSelection(BuildContext context,Game g,{String? cell,bool defense=false,bool practice=false,bool remote=false})async{
  if(!practice&&cell==null)return null;
  final defending=defense&&cell!=null;
  final existing=defending?g.heroGarrison(cell!):<HeroUnit>[];
  final eligible=practice?g.heroes.units.where((u)=>u.ready(g.now)).toList():[...g.availableHeroes,...existing];
  final selected=existing.map((u)=>u.id).toSet();
  final maxSlots=defending?heroCapacity(g.cell(cell!).level):heroAttackSlots;
  final opponent=practice?heroBotArmy('Atlas',1,attack:false):defending?heroBotArmy('Atlas',g.cell(cell!).level,attack:true):g.heroDefenders(cell!);
  return showModalBottomSheet<Set<int>>(context:context,isScrollControlled:true,builder:(c)=>StatefulBuilder(builder:(c,update){
    final chosen=eligible.where((u)=>selected.contains(u.id)).toList();
    final battle=defending?calculateHeroBattle(opponent,chosen,g.cell(cell!).level):calculateHeroBattle(chosen,opponent,practice?1:g.cell(cell!).level);
    final favorable=defending?!battle.attackerWins:battle.attackerWins;
    final fee=practice||defending?0:remote?Rules.remoteCosts[g.cell(cell!).level-1]:Rules.localCost;
    final diamonds=remote&&!practice&&!defending?g.remoteDiamondCost:0;
    return SafeArea(child:FractionallySizedBox(heightFactor:.94,child:Column(children:[
      Expanded(child:ListView(padding:const EdgeInsets.symmetric(horizontal:12),children:[
      Padding(padding:const EdgeInsets.fromLTRB(2,12,2,6),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(practice?'Übungskampf':defending?'Garnison zusammenstellen':'Angriffskarten wählen',style:Theme.of(c).textTheme.titleLarge)),IconButton(onPressed:()=>Navigator.pop(c),icon:const Icon(Icons.close))]),
        Text('${selected.length}/$maxSlots Karten · ${opponent.length} gegnerische Kämpfer'),
        Row(children:[Expanded(child:Text('ATK ${heroNumber(battle.attack)}',style:const TextStyle(color:Color(0xffe17d68),fontWeight:FontWeight.bold,fontSize:20))),Expanded(child:Text('DEF ${heroNumber(battle.defense)}',textAlign:TextAlign.end,style:const TextStyle(color:Color(0xff72b1e8),fontWeight:FontWeight.bold,fontSize:20)))]),
        if(chosen.isNotEmpty)Text(favorable?'Deine Formation gewinnt nach aktueller Berechnung.':'Deine Formation würde verlieren.',style:TextStyle(color:favorable?Colors.green:Colors.redAccent,fontWeight:FontWeight.bold)),
        if(!practice&&!defending)Text('Kosten $fee G${diamonds>0?' + $diamonds Diamanten':''} · Sieg: Gebiet +25 G +25 XP · Niederlage: Kosten verloren'),
        if(defending)const Text('Stationierte Karten können nicht gleichzeitig angreifen.'),
        if(practice)const Text('Kostenlos · keine Auswirkungen auf Spielstand oder Helden.'),
        Row(children:[TextButton(onPressed:()=>update(()=>selected.clear()),child:const Text('Leeren')),TextButton(onPressed:()=>update((){
          selected.clear();final sorted=[...eligible]..sort((a,b)=>(defending?b.defense:b.attack).compareTo(defending?a.defense:a.attack));selected.addAll(sorted.take(maxSlots).map((u)=>u.id));
        }),child:const Text('Stärkste wählen'))]),
      ])),
        if(eligible.isEmpty)const Text('Keine freien Karten. Löse Garnisonen auf oder rekrutiere weitere Helden.'),
        cardGrid(eligible,g,selected,(u)=>update((){if(!selected.remove(u.id)&&selected.length<maxSlots)selected.add(u.id);})),
        const SizedBox(height:12),
        Text('Gegner: ${opponent.map((u)=>u.kind.title).join(', ')}'),
      ])),
      Padding(padding:const EdgeInsets.all(12),child:SizedBox(width:double.infinity,child:FilledButton(
        onPressed:(defending||selected.isNotEmpty)&&(practice||defending||(g.gold>=fee&&g.diamonds>=diamonds))?() async{
          if(practice){await showDialog<void>(context:c,builder:(d)=>AlertDialog(title:Text(battle.attackerWins?'Übung gewonnen!':'Übung verloren'),content:Text('ATK ${heroNumber(battle.attack)} gegen DEF ${heroNumber(battle.defense)}. Gleichstand gewinnt die Verteidigung. Kein echter Gebietswechsel.'),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('Weiter'))]));return;}
          Navigator.pop(c,Set<int>.from(selected));
        }:null,child:Text(practice?'Übung starten':defending?'Garnison speichern':'Angriff bestätigen · $fee G')))),
    ])));
  }));
}
Future<void> showCardReport(BuildContext context,Game g,bool won)async{
  await showDialog<void>(context:context,builder:(c)=>AlertDialog(title:Row(children:[Icon(won?Icons.emoji_events:Icons.shield_outlined,color:won?Colors.amber:Colors.redAccent),const SizedBox(width:8),Text(won?'Sieg!':'Niederlage')]),content:SingleChildScrollView(child:Text(g.heroes.reports.first.replaceAll(' · ','\n'))),actions:[FilledButton(onPressed:()=>Navigator.pop(c),child:const Text('Weiter'))]));
}
