import 'package:flutter/material.dart';
import 'game.dart';
import 'game_assets.dart';
import 'game_style.dart';
import 'buildings.dart';
import 'frames.dart';
import 'skins.dart';

const diamondColor=Color(0xff89baff);
class CurrencyPrice extends StatelessWidget{
 final int amount;final bool master;const CurrencyPrice(this.amount,{super.key,this.master=false});
 @override Widget build(BuildContext context)=>FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisSize:MainAxisSize.min,children:[master?const GoldCoin(size:23):const GemArt(size:23),const SizedBox(width:5),Text('$amount')]));
}
Future<void> openDiamondStore(BuildContext context,Game game,VoidCallback changed)=>Navigator.of(context).push<void>(MaterialPageRoute(builder:(_)=>Scaffold(appBar:AppBar(title:const Text('Diamanten kaufen')),body:ListView(padding:const EdgeInsets.all(20),children:[DiamondShop(game:game,changed:changed)]))));
Future<void> showCurrencyShortage(BuildContext context,Game game,VoidCallback changed,{required bool master}) async {
 if(master){await openGoldStore(context,game,changed,requiredGold:Rules.masterPrice);return;}
 final buy=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Nicht genügend Diamanten'),content:const Text('Im Diamanten-Shop kannst du dein Testguthaben aufladen. Es erfolgt keine echte Zahlung.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Diamanten kaufen'))]));
 if(buy==true&&context.mounted)await openDiamondStore(context,game,changed);
}
Future<void> openGoldStore(BuildContext context,Game game,VoidCallback changed,{int? requiredGold})=>Navigator.of(context).push<void>(MaterialPageRoute(builder:(_)=>Scaffold(backgroundColor:GameStyle.ink,appBar:AppBar(title:const Text('Gold-Shop')),body:ListView(padding:const EdgeInsets.all(16),children:[GoldShop(game:game,changed:changed,requiredGold:requiredGold)]))));
class GoldShop extends StatefulWidget{
 final Game game;final VoidCallback changed;final int? requiredGold;
 const GoldShop({super.key,required this.game,required this.changed,this.requiredGold});
 @override State<GoldShop> createState()=>_GoldShopState();
}
class _GoldShopState extends State<GoldShop>{
 String group(int n)=>n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(_)=>'’');
 @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  if(widget.requiredGold!=null&&widget.game.gold<widget.requiredGold!)Container(decoration:GameStyle.panel(accent:Colors.redAccent),padding:const EdgeInsets.all(12),child:Row(children:[const GoldCoin(size:46),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Zu wenig Gold',style:TextStyle(color:GameStyle.gold,fontWeight:FontWeight.w900,fontSize:20)),Text('Dir fehlen ${group(widget.requiredGold!-widget.game.gold)} Goldtaler.',style:const TextStyle(color:Colors.white70))]))])),
  const SizedBox(height:10),const GameHeading(eyebrow:'CONQARO · SCHATZKAMMER',title:'Gold-Shop',subtitle:'Testpreise · keine echte Zahlung',icon:Icons.workspace_premium),
  const SizedBox(height:10),Row(mainAxisAlignment:MainAxisAlignment.center,children:[const GoldCoin(size:34),const SizedBox(width:8),Text('${group(widget.game.gold)} Gold',style:const TextStyle(color:GameStyle.gold,fontWeight:FontWeight.w900,fontSize:22))]),
  const SizedBox(height:10),LayoutBuilder(builder:(c,b)=>Wrap(spacing:10,runSpacing:10,children:[for(final e in Rules.goldPackages.entries)SizedBox(width:(b.maxWidth-10)/2,child:Container(decoration:GameStyle.panel(),padding:const EdgeInsets.all(10),child:Column(children:[
   FittedBox(child:Text('${group(e.key)} Gold',style:const TextStyle(color:GameStyle.gold,fontSize:18,fontWeight:FontWeight.bold))),
   SizedBox(height:88,child:Stack(alignment:Alignment.center,children:[if(e.key>=12500)const ChestArt(size:94)else const GoldCoin(size:75),if(e.key>=5000)const Align(alignment:Alignment.bottomRight,child:GoldCoin(size:36))])),
   SizedBox(width:double.infinity,child:GameButton(onPressed:()async{final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Gold-Testkauf bestätigen'),content:Text('${group(e.key)} Gold · CHF ${(e.value/100).toStringAsFixed(2)}. Es wird kein echtes Geld abgebucht.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Testkauf'))]));if(ok==true&&mounted&&widget.game.simulateGoldPurchase(e.key)){widget.changed();setState((){});}},child:FittedBox(child:Text('CHF ${(e.value/100).toStringAsFixed(2)}'))))
  ])))])),
  const SizedBox(height:14),Container(decoration:GameStyle.panel(),padding:const EdgeInsets.all(12),child:const Row(children:[GoldCoin(size:45),SizedBox(width:10),Expanded(child:Text('Gold erhältst du auch durch Missionen, Miete, Verkäufe und tägliche Belohnungen. Gold und Diamanten sind nicht auszahlbar oder in Echtgeld umtauschbar. Alle Pakete enthalten feste Mengen; keine bezahlten Zufallsgewinne.',style:TextStyle(color:Colors.white70)))])),
  if(widget.requiredGold!=null)TextButton(onPressed:()=>Navigator.maybePop(context),child:const Text('Zurück zum Grundstück'))
 ]);
}
const designLabels={'border':'Animierte Gebietsgrenzen','building':'Gebäudeskins','roof':'Dächer','facade':'Fassaden','light':'Beleuchtung','background':'Profilhintergründe','capture':'Eroberungsanimationen','crest':'Wappen'};
Future<void> showDesigns(BuildContext context,Game game,VoidCallback changed)=>showModalBottomSheet<void>(context:context,isScrollControlled:true,builder:(c)=>SafeArea(child:DraggableScrollableSheet(expand:false,initialChildSize:.85,builder:(c,scroll)=>ListView(controller:scroll,padding:const EdgeInsets.all(20),children:[
  Text('Gebiets- & Profilgestaltung',style:Theme.of(c).textTheme.headlineSmall),
  const SizedBox(height:8),Row(children:[CurrencyPrice(game.diamonds),const SizedBox(width:8),TextButton(onPressed:()=>openDiamondStore(c,game,changed),child:const Text('Aufladen'))]),
  TerritoryDesigns(game:game,changed:changed),PremiumDesigns(game:game,changed:changed)
]))));
Future<void> showPlotDesigns(BuildContext context,Game game,String id,VoidCallback changed)=>showModalBottomSheet<void>(context:context,isScrollControlled:true,builder:(c)=>SafeArea(child:DraggableScrollableSheet(expand:false,initialChildSize:.85,builder:(c,scroll)=>StatefulBuilder(builder:(c,refresh)=>ListView(controller:scroll,padding:const EdgeInsets.all(18),children:[
 Text('Design dieses Grundstücks',style:Theme.of(c).textTheme.headlineSmall),const Text('Kosmetik verändert weder Miete noch Einkommen. Erworbene Designs sind auf eigenen Grundstücken wiederverwendbar.'),
 for(final cat in ['building','roof','facade','light'])...[
  const Divider(),Text(designLabels[cat]!,style:const TextStyle(fontWeight:FontWeight.bold)),
  for(final n in ['',...Game.extras[cat]!.keys])ListTile(title:Text(n.isEmpty?'Standard':n),subtitle:Text(game.plotCosmetic(id,cat)==n?'Aktiv':n.isEmpty||game.ownedExtras.contains('$cat/$n')?'Im Inventar':'Nicht erworben'),trailing:TextButton(onPressed:game.cell(id).owner!='me'?null:() async{
    if(n.isNotEmpty&&!game.ownedExtras.contains('$cat/$n')){if(!game.buyExtra(cat,n,equip:false)){await showCurrencyShortage(c,game,changed,master:Game.masterExtra(cat,n));return;}}
    if(game.equipPlot(id,cat,n)){changed();if(c.mounted)refresh((){});}
  },child:n.isEmpty||game.ownedExtras.contains('$cat/$n')?const Text('Anlegen'):CurrencyPrice(Game.masterExtra(cat,n)?Rules.masterPrice:Game.extras[cat]![n]!,master:Game.masterExtra(cat,n))) )
 ]
])))));
class TerritoryDesigns extends StatefulWidget{
  final Game game;final VoidCallback changed;
  const TerritoryDesigns({super.key,required this.game,required this.changed});
  @override State<TerritoryDesigns> createState()=>_TerritoryDesignsState();
}
class _TerritoryDesignsState extends State<TerritoryDesigns>{
 @override Widget build(BuildContext context)=>Column(children:[
  for(final s in skins)ListTile(leading:SkinPreview(s,size:45),title:Text(s.name),trailing:TextButton(onPressed:widget.game.territorySkin==s.name?null:(){final g=widget.game;final ok=g.ownedSkins.contains(s.name)?g.equipSkin(s.name):g.buySkin(s.name);if(ok){widget.changed();setState((){});}else{showCurrencyShortage(context,g,widget.changed,master:s.tier=='Master');}},child:widget.game.territorySkin==s.name?const Text('Aktiv'):widget.game.ownedSkins.contains(s.name)?const Text('Anlegen'):CurrencyPrice(Game.skinPrices[s.name]!,master:s.tier=='Master')))
 ]);
}
class DiamondShop extends StatefulWidget {
  final Game game;final VoidCallback changed;
  const DiamondShop({super.key,required this.game,required this.changed});
  @override State<DiamondShop> createState()=>_DiamondShopState();
}
class _DiamondShopState extends State<DiamondShop>{
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('DIAMANTEN',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900)),const SizedBox(height:8),CurrencyPrice(widget.game.diamonds),const Text('Simulation · keine echte Zahlung. Feste Mengen, keine Auszahlung oder Zufallsgewinne.'),
    for(final e in Rules.diamondPackages.entries)Card(child:ListTile(leading:const GemArt(size:38),title:Text('${e.key} Diamanten'),subtitle:const Text('Testkauf'),trailing:FilledButton(onPressed:() async {
      final price=(e.value/100).toStringAsFixed(2);
      final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Testkauf bestätigen'),content:Text('${e.key} Diamanten · CHF $price\nSimulation. Es wird kein Geld abgebucht.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Testkauf'))]));
      if(ok==true&&mounted){widget.game.simulateDiamondPurchase(e.key);widget.changed();setState((){});}
    },child:Text('CHF ${(e.value/100).toStringAsFixed(2)}')))),
    const Text('Zusätzlicher Fernangriff: 10 Diamanten plus Goldpreis.')
  ]);
}
class PremiumDesigns extends StatefulWidget{
  final Game game;final VoidCallback changed;
  const PremiumDesigns({super.key,required this.game,required this.changed});
  @override State<PremiumDesigns> createState()=>_PremiumDesignsState();
}
class _PremiumDesignsState extends State<PremiumDesigns>{
  String category='building';
  @override Widget build(BuildContext context){
    final g=widget.game;
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Wrap(spacing:6,runSpacing:5,children:designLabels.entries.map((e)=>ChoiceChip(label:Text(e.value),selected:category==e.key,onSelected:(_)=>setState(()=>category=e.key))).toList()),
      const SizedBox(height:10),
      if(g.cosmetic(category).isNotEmpty)TextButton(onPressed:(){g.equipExtra(category,'');widget.changed();setState((){});},child:const Text('Standarddesign verwenden')),
      for(final e in Game.extras[category]!.entries)Card(child:Padding(padding:const EdgeInsets.all(10),child:Row(children:[
        PreviewDesign(category:category,name:e.key),
        const SizedBox(width:10),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(e.key,style:const TextStyle(fontWeight:FontWeight.w800)),Text(e.value>=200?'Legendary':e.value>=120?'Epic':'Master')])),
        FilledButton(onPressed:g.cosmetic(category)==e.key?null:(){final ok=g.ownedExtras.contains('$category/${e.key}')?g.equipExtra(category,e.key):g.buyExtra(category,e.key);if(ok){widget.changed();setState((){});}else{showCurrencyShortage(context,g,widget.changed,master:Game.masterExtra(category,e.key));}},child:g.cosmetic(category)==e.key?const Text('Aktiv'):g.ownedExtras.contains('$category/${e.key}')?const Text('Anlegen'):CurrencyPrice(Game.masterExtra(category,e.key)?Rules.masterPrice:e.value,master:Game.masterExtra(category,e.key)))
      ])))
    ]);
  }
}
class PreviewDesign extends StatefulWidget{
  final String category,name;
  const PreviewDesign({super.key,required this.category,required this.name});
  @override State<PreviewDesign> createState()=>_PreviewDesignState();
}
class _PreviewDesignState extends State<PreviewDesign> with SingleTickerProviderStateMixin{
  late final AnimationController pulse=AnimationController(vsync:this,duration:const Duration(seconds:2))..repeat(reverse:true);
  @override void dispose(){pulse.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    final c=widget.category,n=widget.name;
    return AnimatedBuilder(animation:pulse,builder:(context,child)=>Container(width:80,height:80,decoration:BoxDecoration(borderRadius:BorderRadius.circular(10),gradient:LinearGradient(colors:[const Color(0xff17243a),Color.lerp(const Color(0xff24395b),const Color(0xff9975e5),pulse.value)!])),child:Center(child: c=='building'||c=='roof'||c=='facade'||c=='light'?BuildingArt(c=='roof'?3:6,size:78,skin:c=='building'?n:'',roof:c=='roof'?n:'',facade:c=='facade'?n:'',light:c=='light'?n:''):c=='border'?Transform.scale(scale:.87+.12*pulse.value,child:SkinPreview(skinByName(n=='Aurora'?'Aurora':'Nebula'),size:75)):c=='crest'?Icon(n=='Crown'?Icons.workspace_premium:Icons.local_fire_department,color:const Color(0xffeac577),size:48):c=='background'?FrameAvatar(frames[11],size:60,animate:false):Transform.scale(scale:.7+.3*pulse.value,child:Icon(Icons.auto_awesome,color:const Color(0xffeac577).withValues(alpha:.4+.6*pulse.value),size:48)))));
  }
}
class FinancePage extends StatelessWidget{
 final Game game;
 const FinancePage({super.key,required this.game});
 @override Widget build(BuildContext context){
  final now=DateTime.fromMillisecondsSinceEpoch(game.now,isUtc:true);
  final today=DateTime.utc(now.year,now.month,now.day);
  final week=today.subtract(Duration(days:today.weekday-1));
  final month=DateTime.utc(now.year,now.month);
  int total(String kind)=>game.history.where((t)=>t.kind==kind&&t.currency=='gold').fold(0,(s,t)=>s+t.amount);
  int income(DateTime since)=>game.history.where((t)=>t.at>=since.millisecondsSinceEpoch&&t.amount>0&&t.currency=='gold').fold(0,(s,t)=>s+t.amount);
  return Scaffold(appBar:AppBar(title:const Text('Finanzübersicht')),body:ListView(padding:const EdgeInsets.all(18),children:[
    Text('${game.gold} Goldtaler',style:Theme.of(context).textTheme.headlineMedium),Text('${game.diamonds} Diamanten · Portfolio ${game.portfolio} G'),Text('Passiv: ${game.hourlyIncome.toStringAsFixed(2)} G/h · ${game.uncreditedGold.toStringAsFixed(3)} G angespart (unter 1 G)'),Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('ERTRAGSPROGNOSE',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1)),Text('${game.ratePerDay.toStringAsFixed(2)} Gold / 24h',style:Theme.of(context).textTheme.headlineSmall),Text('${(game.ratePerDay*7).toStringAsFixed(2)} Gold / 7 Tage · unveränderter Bestand'),const Text('Portfolio-Obergrenze: 1’000 Gold / 24h')]))),
    const SizedBox(height:12),
    for(final e in {'Einnahmen heute':income(today),'Einnahmen diese Woche':income(week),'Einnahmen diesen Monat':income(month),'Passives Einkommen':total('passive'),'Mieteinnahmen':total('rentIncome'),'Grundstücksverkäufe':total('sale'),'Grundstückskäufe':total('purchase'),'Bauinvestitionen':total('construction'),'Bezahlte Mieten':total('rentPaid'),'Duellkosten':total('duel'),'Missionen':total('mission'),'Meilensteine':total('achievement')}.entries)ListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text(e.key),trailing:Text('${e.value} G',style:TextStyle(color:e.value<0?Colors.red:Colors.teal,fontWeight:FontWeight.bold))),
    const Divider(),const Text('TRANSAKTIONSHISTORIE',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
    for(final t in game.history.reversed)ListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text(switch(t.kind){'passive'=>'Passives Einkommen','daily'=>'Tagesgold','rentPaid'=>'Miete bezahlt','rentIncome'=>'Miete erhalten','purchase'=>'Grundstückskauf','sale'=>'Grundstücksverkauf','construction'=>'Gebäudeausbau','duel'=>'Duellkosten','mission'=>'Mission','weeklyMission'=>'Wochenmission','achievement'=>'Erfolg','remotePremium'=>'Zusätzlicher Fernangriff','diamondPack'=>'Diamanten-Testkauf','goldPack'=>'Gold-Testkauf','cosmetic'=>'Kosmetik',_=>t.kind}),subtitle:Text('${DateTime.fromMillisecondsSinceEpoch(t.at).toLocal().toString().substring(0,16)} · ${t.detail}',maxLines:1,overflow:TextOverflow.ellipsis),trailing:Row(mainAxisSize:MainAxisSize.min,children:[Text('${t.amount>0?'+':''}${t.amount}'),const SizedBox(width:4),t.currency=='diamond'?const GemArt(size:18):const GoldCoin(size:18)]))
  ]));
 }
}
