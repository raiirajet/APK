import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'game.dart';
import 'hero_cards.dart';
import 'stability.dart';
import 'frames.dart';
import 'strings.dart';
import 'skins.dart';
import 'minigames.dart';
import 'premium.dart';
import 'game_style.dart';
import 'game_assets.dart';
import 'buildings.dart';

void showRival(BuildContext context,String name){
  showModalBottomSheet<void>(context:context,builder:(c)=>SafeArea(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[
    FrameAvatar(frames[6],size:96),const SizedBox(height:16),Text(name,style:Theme.of(c).textTheme.headlineMedium),const Text('Simuliertes öffentliches Profil'),const SizedBox(height:12),Text('ID: BOT-${name.toUpperCase()} · CH'),const Text('Kommandant · Level 12'),const Text('Gebiete: 68 · Gewonnen: 32')
  ]))));
}
class ShopPage extends StatefulWidget {
  final Game game; final VoidCallback changed;
  const ShopPage({super.key,required this.game,required this.changed});
  @override State<ShopPage> createState()=>_ShopPageState();
}
class _ShopPageState extends State<ShopPage>{
  int category=0;
  Game get game=>widget.game;
  void notify(bool ok,{bool master=false}){if(ok){widget.changed();}else{showCurrencyShortage(context,game,widget.changed,master:master);}}
  Widget itemCard({required Widget preview,required String name,required String tier,required int price,required bool active,required bool owned,required VoidCallback action}){
    final accent=tier=='Legendary'?const Color(0xffe5b74e):tier=='Epic'?const Color(0xffa78bfa):const Color(0xffa6b4c7);
    return Container(padding:const EdgeInsets.all(12),decoration:GameStyle.panel(accent:active?GameStyle.gold:accent),child:Column(mainAxisSize:MainAxisSize.min,children:[
      Text(tier.toUpperCase(),style:TextStyle(fontSize:10,letterSpacing:1.4,fontWeight:FontWeight.w800,color:Theme.of(context).colorScheme.onSurface)),
      const SizedBox(height:8),Container(width:double.infinity,height:124,decoration:BoxDecoration(borderRadius:BorderRadius.circular(12),gradient:RadialGradient(colors:[accent.withValues(alpha:.48),GameStyle.ink],radius:.9)),child:Center(child:FittedBox(fit:BoxFit.scaleDown,child:preview))),const SizedBox(height:8),
      Text(name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:15,fontWeight:FontWeight.w800)),
      const SizedBox(height:8),SizedBox(width:double.infinity,child:FilledButton(onPressed:active?null:action,child:active?const Text('Aktiv'):owned?const Text('Anlegen'):CurrencyPrice(tier=='Master'?Rules.masterPrice:price,master:tier=='Master')))
    ]));
  }
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(20),children:[
    Container(padding:const EdgeInsets.all(20),decoration:GameStyle.panel(radius:22),child:Row(children:[
      const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('THE VAULT',style:TextStyle(color:Color(0xffb8b7de),letterSpacing:2,fontSize:12,fontWeight:FontWeight.bold)),Text('Dein Stil.\nDein Imperium.',style:TextStyle(color:Colors.white,fontSize:26,fontWeight:FontWeight.w800)),Text('Kosmetik & zusätzliche Fernangriffe',style:TextStyle(color:Colors.white70,fontSize:11))])),
      InkWell(onTap:()=>openDiamondStore(context,game,widget.changed),borderRadius:BorderRadius.circular(12),child:Column(children:[const GemArt(size:44),Text('${game.diamonds} +',style:const TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.bold))]))
    ])),
    const SizedBox(height:12),
    const Text('KOLLEKTIONEN',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1.4)),
    Wrap(spacing:6,runSpacing:6,children:List.generate(5,(i)=>ChoiceChip(label:Text(['Rahmen','Gebiet','Designs','Diamanten','Gold'][i]),selected:category==i,onSelected:(_)=>setState(()=>category=i)))),
    const SizedBox(height:18),
    if(category==2)PremiumDesigns(game:game,changed:widget.changed),
    if(category==3)DiamondShop(game:game,changed:widget.changed),
    if(category==4)GoldShop(game:game,changed:widget.changed),
    if(category<2)for(final tier in ['Master','Epic','Legendary'])...[
      Text(tier.toUpperCase(),style:const TextStyle(letterSpacing:2,fontSize:14,fontWeight:FontWeight.w900)),const SizedBox(height:10),
      LayoutBuilder(builder:(c,box){
        final width=(box.maxWidth>=620?(box.maxWidth-36)/4:(box.maxWidth-12)/2);
        return Wrap(spacing:12,runSpacing:12,children:category==1?[
          for(final s in skins.where((s)=>s.tier==tier))SizedBox(width:width,child:itemCard(preview:SkinPreview(s),name:s.name,tier:s.tier,price:Game.skinPrices[s.name]!,active:game.territorySkin==s.name,owned:game.ownedSkins.contains(s.name),action:()=>notify(game.ownedSkins.contains(s.name)?game.equipSkin(s.name):game.buySkin(s.name),master:s.tier=='Master')))
        ]:[
          for(final s in frames.where((s)=>s.tier==tier))SizedBox(width:width,child:itemCard(preview:FrameAvatar(s,size:104,photo:game.avatarPhoto),name:s.name,tier:s.tier,price:s.price,active:game.frame==s.name,owned:game.inventory.contains(s.name),action:(){if(game.inventory.contains(s.name)){game.frame=s.name;notify(true);}else{notify(game.buy(s.name,s.price),master:s.tier=='Master');}}))
        ]);
      }),const SizedBox(height:24)
    ],
    const Center(child:Text('Gold- und Diamanten-Testkäufe · kein Echtgeld'))
  ]);
}
class RankingsPage extends StatefulWidget {
  final Game game;const RankingsPage({super.key,required this.game});
  @override
  State<RankingsPage> createState()=>_RankingsPageState();
}
class _RankingsPageState extends State<RankingsPage>{
  String scope='Weltweit',period='Gesamt',sort='Gebiete';
  @override
  Widget build(BuildContext context){
    final g=widget.game;
    final bots=<({String name,String country,String region,String city,String continent,int cells,int wins,int xp})>[
      (name:'Atlas',country:'CH',region:'SG',city:'Uzwil',continent:'Europa',cells:68,wins:32,xp:1500),
      (name:'Nova',country:'CH',region:'SG',city:'Diepoldsau',continent:'Europa',cells:43,wins:19,xp:890),
      (name:'Orion',country:'CH',region:'SG',city:'Uzwil',continent:'Europa',cells:23,wins:9,xp:410),
      (name:'Vanguard',country:'DE',region:'BY',city:'München',continent:'Europa',cells:105,wins:76,xp:2400),
      (name:'Solstice',country:'US',region:'NY',city:'New York',continent:'Nordamerika',cells:350,wins:201,xp:7200),
      (name:g.nickname,country:g.country,region:'SG',city:'Uzwil',continent:'Europa',cells:g.own,wins:g.wins,xp:g.xp),
    ];
    final rows=bots.where((b)=>switch(scope){'Kontinent'=>b.continent=='Europa','Land'=>b.country==g.country,'Region'=>b.country==g.country&&b.region=='SG','Stadt'=>b.country==g.country&&b.city=='Uzwil','Freunde'=>b.name==g.nickname||g.friends.contains(b.name),_=>true}).toList();
    double metric(({String name,String country,String region,String city,String continent,int cells,int wins,int xp}) b){
      final self=b.name==g.nickname;
      if(period!='Gesamt')return self?g.competitionPoints(period).toDouble():(b.xp*(period=='Woche' ? .14 : .46)).roundToDouble();
      final v=switch(sort){'Fläche'=>b.cells*0.0150475,'Duelle'=>b.wins.toDouble(),'Immobilienwert'=>self?g.portfolio.toDouble():b.cells*450.0,'Einkommen/h'=>self?g.hourlyIncome:b.cells*.5,'Miete'=>self?g.rentTotal.toDouble():b.cells*23.0,'Gold'=>self?g.gold.toDouble():(g.bots[b.name]??b.xp*2).toDouble(),_=>b.cells.toDouble()};
      return v;
    }
    rows.sort((a,b)=>metric(b).compareTo(metric(a)));
    return ListView(padding:const EdgeInsets.all(20),children:[
      Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:const LinearGradient(colors:[GameStyle.ink,GameStyle.teal])),child:Row(children:[const Icon(Icons.emoji_events,color:Color(0xffeac577),size:44),const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('HALL OF CONQUERORS',style:TextStyle(color:Color(0xffeac577),letterSpacing:1.8,fontSize:11,fontWeight:FontWeight.bold)),Text(tr(g.language,1),style:const TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.w800)),const Text('Simulierte Rangliste',style:TextStyle(color:Colors.white70,fontSize:12))]))])),const SizedBox(height:16),
      Wrap(spacing:8,runSpacing:8,children:['Weltweit','Kontinent','Land','Region','Stadt','Freunde'].map((s)=>ChoiceChip(label:Text(s),selected:scope==s,onSelected:(_)=>setState(()=>scope=s))).toList()),
      const SizedBox(height:12),Wrap(spacing:12,children:[
        DropdownButton<String>(value:period,items:['Woche','Monat','Gesamt'].map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),onChanged:(s)=>setState(()=>period=s!)),
        if(period=='Gesamt')DropdownButton<String>(value:sort,items:['Gebiete','Fläche','Immobilienwert','Einkommen/h','Miete','Duelle','Gold'].map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),onChanged:(s)=>setState(()=>sort=s!))
      ]),
      Row(children:[Expanded(child:Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[const Text('WOCHE'),Text('${g.competitionPoints('Woche')} XP',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:20))])))),Expanded(child:Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[const Text('MONAT'),Text('${g.competitionPoints('Monat')} XP',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:20))]))))]),
      const Divider(),
      for(var i=0;i<rows.length;i++)ListTile(contentPadding:EdgeInsets.zero,leading:CircleAvatar(backgroundColor:i<3?[const Color(0xffeac577),const Color(0xffb6c3d9),const Color(0xffcb9975)][i]:Theme.of(context).colorScheme.surfaceContainerHighest,foregroundColor:i<3?const Color(0xff10182c):Theme.of(context).colorScheme.onSurface,child:Text('#${i+1}',style:const TextStyle(fontSize:15,fontWeight:FontWeight.bold))),title:Text(rows[i].name),subtitle:Text('${rows[i].country} · ${Rules.rank(rows[i].cells)}'),trailing:Text(period!='Gesamt'?'${metric(rows[i]).round()} XP':sort=='Fläche'?'${metric(rows[i]).toStringAsFixed(3)} km²':sort=='Einkommen/h'?metric(rows[i]).toStringAsFixed(1):metric(rows[i]).round().toString()),onTap:rows[i].name==g.nickname?null:()=>showRival(context,rows[i].name)),
      const SizedBox(height:12),const Text('Woche/Monat: eigene tatsächlich erspielte XP seit UTC-Periodenbeginn; Gegnerwerte sind Simulation. Keine Echtgeldpreise.')
    ]);
  }
}
class ProfilePage extends StatelessWidget{
  final Game game;final VoidCallback changed;final VoidCallback? reset,guide,logout;
  const ProfilePage({super.key,required this.game,required this.changed,this.reset,this.guide,this.logout});
  void edit(BuildContext context) async {
    var name=game.nickname,country=game.country;
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Profil bearbeiten'),content:Column(mainAxisSize:MainAxisSize.min,children:[OwnedTextField(initialValue:name,label:'Nickname',maxLength:24,onChanged:(v)=>name=v),OwnedTextField(initialValue:country,label:'Land (ISO-Code)',maxLength:2,onChanged:(v)=>country=v)]),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Speichern'))]));
    if(ok==true&&context.mounted&&name.trim().isNotEmpty){game.nickname=name.trim();game.country=country.trim().toUpperCase();changed();}
  }
  Future<void> choosePhoto(BuildContext context) async {
    try {
      final file=await ImagePicker().pickImage(source:ImageSource.gallery,maxWidth:256,maxHeight:256,imageQuality:75);
      if(file==null||!context.mounted)return;
      if(await file.length()>300000)throw Exception('Bild zu gross');
      final bytes=await file.readAsBytes();if(!context.mounted)return;
      if(bytes.length>300000)throw Exception('Bild zu gross');
      game.avatarPhoto=base64Encode(bytes);changed();
    }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Profilbild konnte nicht geladen werden: $e')));}
  }
  Widget stat(String value,String label)=>Expanded(child:Card(elevation:0,margin:const EdgeInsets.all(3),child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[FittedBox(child:Text(value,style:const TextStyle(fontSize:23,fontWeight:FontWeight.w800))),Text(label,style:const TextStyle(fontSize:12))]))));
  @override
  Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(20),children:[
    Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(borderRadius:BorderRadius.circular(22),gradient:LinearGradient(colors:[GameStyle.ink,game.cosmetic('background')=='Galaxy'?const Color(0xff6946b3):game.cosmetic('background')=='Sunset'?const Color(0xffbd6843):skinByName(game.territorySkin).base])),child:Column(children:[
      const Text('IMPERIUM · SPIELERPROFIL',style:TextStyle(color:Colors.white70,letterSpacing:2,fontSize:10,fontWeight:FontWeight.w800)),const SizedBox(height:16),
      GestureDetector(onTap:()=>choosePhoto(context),child:Stack(alignment:Alignment.bottomRight,children:[FrameAvatar(frameByName(game.frame),size:104,photo:game.avatarPhoto),const CircleAvatar(radius:15,backgroundColor:Colors.white,child:Icon(Icons.camera_alt,size:16,color:Colors.black))])),
      const SizedBox(height:12),Text(game.nickname,style:const TextStyle(fontSize:26,color:Colors.white,fontWeight:FontWeight.w900)),
      if(game.cosmetic('crest').isNotEmpty)Icon(game.cosmetic('crest')=='Crown'?Icons.workspace_premium:Icons.local_fire_department,color:const Color(0xffeac577),size:28),
      Text('${Rules.rank(game.own)} · Level ${game.playerLevel} · ${game.country}',style:const TextStyle(color:Colors.white70)),
      const SizedBox(height:12),LinearProgressIndicator(value:(game.xp%100)/100,backgroundColor:Colors.white24,color:const Color(0xffffd468)),
      const SizedBox(height:6),Text('${100-game.xp%100} XP bis zum nächsten Level',style:const TextStyle(color:Colors.white70,fontSize:11)),
      TextButton(onPressed:()=>edit(context),child:const Text('Profil bearbeiten',style:TextStyle(color:Colors.white))),
    ])),
    Center(child:Text('ID ${game.playerId.toUpperCase()}')),
    Center(child:Wrap(spacing:10,children:[TextButton.icon(onPressed:()=>choosePhoto(context),icon:const Icon(Icons.photo_library_outlined),label:const Text('Profilbild wählen')),if(game.avatarPhoto.isNotEmpty)TextButton(onPressed:(){game.avatarPhoto='';changed();},child:const Text('Bild entfernen'))])),
    if(game.strategic)CampaignSummary(game:game,changed:changed),
    Container(key:const ValueKey('progressDashboardV3'),padding:const EdgeInsets.all(16),margin:const EdgeInsets.only(top:12),decoration:BoxDecoration(color:GameStyle.deep,borderRadius:BorderRadius.circular(20)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('DEIN NÄCHSTES ZIEL',style:TextStyle(color:GameStyle.gold,fontWeight:FontWeight.w900,letterSpacing:1)),const SizedBox(height:8),Text('Level ${game.playerLevel+1} · noch ${100-game.xp%100} XP',style:const TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.bold)),LinearProgressIndicator(value:(game.xp%100)/100,color:GameStyle.mint,backgroundColor:Colors.white24),const SizedBox(height:8),Text('Tagesmissionen ${game.dailyCompleted}/6 · Wochenmissionen ${game.weeklyCompleted}/4',style:const TextStyle(color:Colors.white70,fontSize:12)),if(game.nextRankAt!=null)Text('Nächster Rang: ${Rules.rank(game.nextRankAt!)} · noch ${game.nextRankAt!-game.own} Gebiete',style:const TextStyle(color:GameStyle.mint,fontSize:12))])),
    ListTile(leading:SkinPreview(skinByName(game.territorySkin),size:48),title:const Text('Gebietsdesign'),subtitle:Text(game.territorySkin)),
    const SizedBox(height:18),Row(children:[stat('${game.own}','Gebiete'),stat((game.own*0.0150475).toStringAsFixed(3),'km² (ca.)'),stat('${game.xp}','XP')]),
    const SizedBox(height:20),Row(children:[stat('${game.wins}','Siege'),stat('${game.losses}','Niederlagen'),stat('+${game.hourlyIncome.toStringAsFixed(2)}','Gold/h')]),
    const SizedBox(height:12),Row(children:[stat('${game.portfolio}','Immobilienwert'),stat('${game.rentTotal}','Miete gesamt')]),
    const SizedBox(height:8),const Text('BAUSTUFEN',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1)),SizedBox(height:120,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:6,separatorBuilder:(_,__)=>const SizedBox(width:8),itemBuilder:(c,i)=>SizedBox(width:102,child:Card(child:Column(children:[BuildingArt(i+1,size:68),FittedBox(fit:BoxFit.scaleDown,child:Text(Rules.buildings[i],style:const TextStyle(fontSize:10))),Text('+${Rules.income[i].toStringAsFixed(2)} G/h',style:const TextStyle(fontSize:12,fontWeight:FontWeight.bold))]))))),
    ListTile(leading:const Icon(Icons.style),title:const Text('Heldenkarten & Sammlung'),subtitle:Text('${game.heroes.units.length} Karten · ${game.availableHeroes.length} verfügbar'),onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>HeroCardsPage(game:game,changed:changed)))),
    ListTile(leading:const Icon(Icons.account_balance_wallet_outlined),title:const Text('Finanzen'),subtitle:const Text('Einnahmen, Ausgaben und Transaktionen'),onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>FinancePage(game:game)))),
    ListTile(leading:const Icon(Icons.design_services_outlined),title:const Text('Designs & Inventar'),onTap:()=>showDesigns(context,game,changed)),
    const Divider(height:36),
    const Text('Tägliche Missionen',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
    for(final m in {'income':'Tagesgold erhalten','claim':'Grundstück erobern','win':'Eroberungsduell gewinnen','visit':'Drei Grundstücke besuchen','upgrade':'Gebäude ausbauen','rent':'Miete erhalten','remote':'Fernangriff absolvieren'}.entries)ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:Icon(game.missions.contains(m.key)?Icons.check_circle:Icons.radio_button_unchecked),title:Text(m.value),trailing:Text('+${m.key=='income'?(game.history.where((t)=>t.kind=='daily').isEmpty?Rules.dailyGold:game.history.lastWhere((t)=>t.kind=='daily').amount):Rules.dailyMissionGold} G')),
    const Divider(height:36),const Text('Wöchentliche Missionen',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
    Text('Reset Montag 00:00 UTC · Woche ab ${game.weekKey}'),
    for(final e in Rules.weeklyGoals.entries)ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:Icon(game.weeklyClaimed.contains('${game.weekKey}/${e.key}')?Icons.check_circle:Icons.radio_button_unchecked),title:Text({'claim':'Grundstücke erobern','upgrade':'Gebäude ausbauen','win':'Duelle gewinnen','rent':'Mietbesuche erhalten'}[e.key]!),subtitle:LinearProgressIndicator(value:(game.activityCount(e.key,'Woche')/e.value).clamp(0.0,1.0).toDouble()),trailing:Text('${game.activityCount(e.key,'Woche')}/${e.value} · +${Rules.weeklyReward} G')),
    const Divider(height:36),const Text('Freunde · lokale Simulation',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
    for(final name in game.bots.keys)ListTile(title:Text(name),leading:const Icon(Icons.person_outline),trailing:TextButton(onPressed:(){game.toggleFriend(name);changed();},child:Text(game.friends.contains(name)?'Entfernen':'Hinzufügen'))),
    const Divider(height:36),const Text('Verteidigungsprofil',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
    if(game.defenseProfile!=null)Text('${game.defenseProfile!.reaction} ms · ${game.defenseProfile!.memory}/6 · Timing ${game.defenseProfile!.timing}') else const Text('Noch kein gespeicherter Verteidigungstest. Bis dahin gelten simulierte Standardwerte.'),
    FilledButton(onPressed:() async {final s=await playDuel(context,DateTime.now().millisecondsSinceEpoch%1000000000,title:'Verteidigungstest');if(s!=null){game.defenseProfile=s;changed();}},child:const Text('Verteidigungsprofil verbessern')),
    const Divider(height:36),const Text('Kaufangebote',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
    if(game.offers.isEmpty)const Text('Keine offenen Angebote'),
    for(final o in game.offers.toList())Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('${o.buyer=='me'?'Dein Angebot an ${o.seller}':'Angebot von ${o.buyer}'}: ${o.amount} G',style:const TextStyle(fontWeight:FontWeight.bold)),
      Text(Rules.buildings[game.cell(o.cell).level-1]),
      if(o.buyer=='me')const Text('Simulierte Verkäuferentscheidung'),
      Row(children:[Expanded(child:OutlinedButton(onPressed:(){game.decideOffer(o.id,false);changed();},child:const Text('Ablehnen'))),const SizedBox(width:8),Expanded(child:FilledButton(onPressed:game.busy(o.cell)?null:(){final ok=game.decideOffer(o.id,true);changed();if(!ok)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Kauf nicht möglich: Guthaben oder Preis geändert.')));},child:Text(o.buyer=='me'?'Bot akzeptiert':'Annehmen')))])
    ]))),
    const Divider(height:36),const Text('Laufende Eroberungsduelle',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
    if(game.duels.isEmpty)const Text('Keine offenen Duelle'),
    for(final d in game.duels.toList())Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('${d.attacker=='me'?'Dein Angriff auf ${d.defender}':'Angriff von ${d.attacker}'}',style:const TextStyle(fontWeight:FontWeight.bold)),
      Text('Frist: ${DateTime.fromMillisecondsSinceEpoch(d.deadline).toLocal().toString().substring(0,16)}'),
      if(d.result==null)const Text('Angreifer hat noch kein Ergebnis abgegeben.'),
      if(d.result!=null&&d.defender=='me'&&!d.defenseStarted)FilledButton(onPressed:() async {if(!game.beginDefense(d.id))return;changed();final score=await playDuel(context,d.seed,title:'Grundstück verteidigen');if(score!=null){game.defend(d.id,score);changed();}},child:const Text('Jetzt verteidigen')),
      if(d.result!=null&&d.defender!='me')OutlinedButton(onPressed:(){if(game.beginDefense(d.id))game.defend(d.id,game.botScore(d.defender));changed();},child:const Text('Bot-Verteidigung simulieren')),
      if(d.defenseStarted&&d.defender=='me')const Text('Verteidigung gestartet. Bei Abbruch gilt das gespeicherte Profil.')
    ]))),
    const Divider(height:36),const Text('Benachrichtigungen',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
    if(game.notices.isEmpty)const Text('Keine neuen Meldungen'),
    for(final n in game.notices.take(15))ListTile(dense:true,leading:const Icon(Icons.notifications_none),title:Text(n)),
    const Divider(height:36),const Text('Erfolge',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
    for(final e in game.achievements)ListTile(leading:const Icon(Icons.emoji_events_outlined),title:Text(e=='skyscraper'?'Erster Wolkenkratzer':e.replaceFirst('property-','Grundstücke: ').replaceFirst('level-','Spielerlevel: ').replaceFirst('wins-','Duellsiege: '))),
    const Divider(height:36),const Text('Einstellungen',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
    ListTile(leading:const Icon(Icons.privacy_tip_outlined),title:const Text('Sicherheit & Datenschutz'),subtitle:const Text('Kein Echtgeld-Umtausch · keine Live-Standorte anderer Spieler'),onTap:()=>showDialog<void>(context:context,builder:(c)=>AlertDialog(title:const Text('Sicherheit & Datenschutz'),content:const SingleChildScrollView(child:Text('Gold und Diamanten sind reine Spielwährungen ohne Auszahlungsfunktion. Keine bezahlten Zufallsgewinne. Eroberungen werden bei erkannter schneller Bewegung oder fehlendem sicheren GPS blockiert. Keine Live-Positionen anderer Spieler. GPS-Fixes bleiben im Arbeitsspeicher; keine GPS-Routen. Miet- und Besuchsprüfungen nutzen befristete pseudonyme Schlüssel. Grundstücke und Buchungen bleiben für das Spiel gespeichert. Kartendienste erhalten Kartenanfragen. Die lokale Sperrzonenliste ist nicht vollständig: niemals Strassen, Bahntrassen, gesperrte oder gefährliche Bereiche betreten.')),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Schliessen'))]))),
    if(logout!=null)ListTile(leading:const Icon(Icons.logout),title:const Text('Lokales Testkonto abmelden'),onTap:logout),
    if(guide!=null)ListTile(leading:const Icon(Icons.school_outlined),title:const Text('Spielanleitung'),subtitle:const Text('Training erneut starten'),onTap:guide),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Spielgeräusche'),value:game.sound,onChanged:(v){game.sound=v;changed();}),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Vibration'),value:game.vibration,onChanged:(v){game.vibration=v;changed();}),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Dark Mode'),value:game.dark,onChanged:(v){game.dark=v;changed();}),
    ListTile(contentPadding:EdgeInsets.zero,title:const Text('Sprache'),trailing:DropdownButton<String>(value:game.language,items:{'de':'Deutsch','en':'English','fr':'Français','it':'Italiano','sq':'Shqip','tr':'Türkçe'}.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),onChanged:(v){game.language=v!;changed();})),
    ListTile(contentPadding:EdgeInsets.zero,title:const Text('Mitglied seit'),subtitle:Text(DateTime.fromMillisecondsSinceEpoch(game.joined).toIso8601String().substring(0,10))),
    if(kDebugMode&&reset!=null)...[
      const Divider(height:36),const Text('DEBUG · Nur Testbuild',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
      Wrap(spacing:8,runSpacing:8,children:[
        OutlinedButton(onPressed:(){game.gold+=1000;changed();},child:const Text('+1’000 Gold')),
        OutlinedButton(onPressed:(){game.diamonds+=1000;changed();},child:const Text('+1’000 Diamanten')),
        OutlinedButton(onPressed:(){game.remoteCount=0;changed();},child:const Text('Fernangriff zurücksetzen')),
        OutlinedButton(onPressed:(){for(final e in game.territories.entries.where((e)=>e.value.owner=='me').take(1)){game.visit(e.key,'Atlas',verified:true,elapsedMs:Rules.presenceMs);}changed();},child:const Text('Bot-Mietbesuch')),
        OutlinedButton(onPressed:(){for(final e in game.territories.entries.where((e)=>e.value.owner=='me').take(1)){game.offer(e.key,'Nova',e.value.minimumPrice);}changed();},child:const Text('Bot-Kaufangebot')),
        OutlinedButton(onPressed:(){for(final e in game.territories.entries.where((e)=>e.value.owner=='me'&&!game.protected(e.key)).take(1)){final d=game.startDuel(e.key,remote:true,verified:false,confirmed:true,attacker:'Atlas');if(d!=null)game.submit(d.id,game.botScore('Atlas'));}changed();},child:const Text('Bot-Herausforderung')),
        OutlinedButton(onPressed:(){game.offset+=7200000;game.tick();changed();},child:const Text('+2 Stunden')),
        OutlinedButton(onPressed:(){game.offset+=86400000;game.tick();changed();},child:const Text('+1 Tag')),
        OutlinedButton(onPressed:(){game.inventory.addAll(frames.map((f)=>f.name));game.ownedSkins.addAll(Game.skinPrices.keys);for(final e in Game.extras.entries){game.ownedExtras.addAll(e.value.keys.map((n)=>'${e.key}/$n'));}changed();},child:const Text('Alle Skins & Rahmen')),
        OutlinedButton(onPressed:() async {final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Spielstand löschen?'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Nein')),TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Löschen'))]));if(ok==true)reset!();},child:const Text('Reset')),
      ])
    ],
    const SizedBox(height:28),const Center(child:Text('CONQARO — The World Is Yours.'))
  ]);
}
