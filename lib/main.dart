import 'dart:async';
import 'dart:convert';
import 'stability.dart';
import 'dach_region.dart';
import 'safety.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:h3_flutter/h3_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'game.dart';
import 'grid.dart';
import 'locations.dart';
import 'storage.dart';
import 'strings.dart';
import 'world.dart';
import 'pages.dart';
import 'hero_cards.dart';
import 'heroes.dart';
import 'intro.dart';
import 'minigames.dart';
import 'premium.dart';
import 'game_style.dart';
import 'onboarding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final repository=LocalRepository(await SharedPreferences.getInstance());
    final data=await repository.load();
    final game=data==null?Game.newCampaign():Game.fromJson(data);game.strategic=true;game.accountRequired=true;if(game.needsTutorial)game.dark=true;
    final h3=await const H3Factory().load();
    final grid=WorldGrid(h3);
    game.travelTime=(source,target){if(source==null)return 5;try{final km=const Distance().as(LengthUnit.Kilometer,grid.center(source),grid.center(target));return km<=1?5:km<=5?15:km<=20?30:km<=100?60:120;}catch(_){return 120;}};
    final region=await DachRegion.load(rootBundle);
    final regionCache=BoundedCache<String,String?>(5000);
    game.geographicRestriction=(id)=>regionCache.get(id,(){
      try{
        final center=grid.center(id);
        final boundary=grid.boundary(grid.parse(id));
        if(!region.containsPlot(center,boundary))return 'Ausserhalb der DACH-Spielregion oder Grenzdaten fehlen';
        return SafetyZones.forPlot(center,boundary);
      }catch(_){return 'Ungültiges Grundstück';}
    });
    game.tick();
    if(!game.demoSeeded){
      final center=const LatLng(47.437,9.138);
      final centerId=grid.id(center);
      final ids=grid.nearby(center,10,1).map((v)=>v.toRadixString(16)).where((v)=>v!=centerId).toList();
      for(var i=0;i<3&&i<ids.length;i++){game.setPlotZone(ids[i],PlotLocation.zone(grid.center(ids[i])));game.seed(ids[i],owner:['Atlas','Nova','Orion'][i],level:i+2);}
      game.demoSeeded=true;
    }
    await repository.save(game.toJson());
    runApp(Conqaro(game,repository,grid));
  } catch(e) {
    runApp(MaterialApp(home:Scaffold(body:Center(child:Text('CONQARO: startup failed. $e')))));
  }
}
class Conqaro extends StatefulWidget {
  final Game game; final GameRepository repository; final WorldGrid grid;final bool showTiles,showWelcome;
  final Future<LatLng?> Function()? demoLocation;
  const Conqaro(this.game,this.repository,this.grid,{super.key,this.showTiles=true,this.showWelcome=true,this.demoLocation});
  @override
  State<Conqaro> createState()=>_ConqaroState();
}
class _ConqaroState extends State<Conqaro> {
  late Game real=widget.game;
  Game? training,guestDemo;
  Game get game=>guide?training!:(guestDemo??real);
  void startGuestDemo(){
    final demo=Game()..tick()..completeTutorial();
    demo.gold=100000;demo.diamonds=1000;demo.nickname='Demo';demo.strategic=true;demo.campaignDemo=true;demo.travelTime=real.travelTime;
    demo.dark=real.dark;demo.sound=real.sound;demo.vibration=real.vibration;
    for(final k in allHeroKinds.where((k)=>k.tier>0)){demo.heroes.add(k.id);}
    const center=LatLng(47.437,9.138);
    final home=widget.grid.id(center);
    demo.seed(home,owner:'me',level:3);demo.cell(home).barracks=3;
    final others=widget.grid.nearby(center,10,1).map((id)=>id.toRadixString(16)).where((id)=>id!=home).toList();
    for(var i=0;i<others.length&&i<3;i++){demo.seed(others[i],owner:['Atlas','Nova','Orion'][i],level:i+1);}
    setState((){guestDemo=demo;tab=0;welcome=false;});
  }
  void exitGuestDemo(){setState((){guestDemo=null;tab=0;});}
  int guideStep=0;
  final mapKey=GlobalKey<WorldPageState>();
  String? trainingOwn,trainingEnemy;
  late Timer timer;
  int tab=0;
  bool splash=true, guide=false,welcome=false;
  LatLng? demoCenter;
  bool get mandatoryDemo=>real.accountRequired&&!real.tutorialSeen;
  Future<LatLng?> locateForDemo() async{if(widget.demoLocation!=null)return widget.demoLocation!();try{if(!await Geolocator.isLocationServiceEnabled())return null;var perm=await Geolocator.checkPermission();if(perm==LocationPermission.denied)perm=await Geolocator.requestPermission();if(perm==LocationPermission.denied||perm==LocationPermission.deniedForever)return null;final p=await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(accuracy:LocationAccuracy.best,timeLimit:Duration(seconds:20)));final point=LatLng(p.latitude,p.longitude);return validMapCoordinate(point)?point:null;}catch(_){return null;}}
  void openWelcome(){if(widget.showWelcome){welcome=true;tab=0;}else{prepareGuide();}}
  void accountChanged(){if(real.canPlay&&real.needsTutorial&&!guide&&!welcome){setState(openWelcome);}changed();}
  Timer? splashTimer;
  bool saving=false;
  String? queuedSnapshot;
  Future<void> flushSave() async{if(saving)return;saving=true;try{while(queuedSnapshot!=null){final snapshot=queuedSnapshot!;queuedSnapshot=null;try{await widget.repository.save(Map<String,dynamic>.from(jsonDecode(snapshot)));if(mounted&&saveError!=null)setState(()=>saveError=null);}catch(_){queuedSnapshot??=snapshot;if(mounted)setState(()=>saveError='Speichern fehlgeschlagen. Bitte erneut versuchen.');break;}}}finally{saving=false;}}
  String? saveError;
  @override
  void initState(){
    super.initState();
    splashTimer=Timer(const Duration(milliseconds:1500),(){if(mounted)setState((){splash=false;if(real.canPlay&&real.needsTutorial)openWelcome();});});
    timer=Timer.periodic(const Duration(seconds:1),(_){
      final old=game.day;
      final n=game.duels.length+game.sieges.length+game.marches.length+game.recruits.length;
      final balance=game.gold;final presence=game.rentCooldown.length+game.visited.length;
      game.tick();
      if(old!=game.day||n!=game.duels.length+game.sieges.length+game.marches.length+game.recruits.length||balance!=game.gold||presence!=game.rentCooldown.length+game.visited.length){changed();}
    });
  }
  void changed(){
    if(!mounted)return;
    setState((){});
    if(guide){
      if(guideStep==0&&mapKey.currentState?.trainingGpsReady==true){guideStep=1;}
      else if(guideStep==1&&mapKey.currentState?.trainingSelection==trainingOwn){guideStep=2;}
      else if(guideStep==2&&training!.cell(trainingOwn!).owner=='me'){guideStep=3;}
      else if(guideStep==3&&training!.cell(trainingOwn!).level>=2){guideStep=4;}
      return;
    }
    if(guestDemo!=null)return; // Never persist a guest session to the account.
    // Serialize queued snapshots so slow writes cannot overwrite newer state.
    try{queuedSnapshot=jsonEncode(real.toJson());unawaited(flushSave());}catch(_){if(mounted)setState(()=>saveError='Spielstand konnte nicht serialisiert werden.');}
  }
  void prepareGuide([LatLng? position]){
    welcome=false;demoCenter=position;
    training=Game()..tick();training!.gold=10000;training!.diamonds=1000;training!.dark=real.dark;training!.sound=real.sound;training!.vibration=real.vibration;
    final center=position!=null&&validMapCoordinate(position)?position:const LatLng(47.437,9.138);
    trainingOwn=widget.grid.id(center);
    final ids=widget.grid.nearby(center,10,1).map((v)=>v.toRadixString(16)).where((v)=>v!=trainingOwn).toList();
    trainingEnemy=ids.isEmpty?trainingOwn:ids.first;if(ids.isNotEmpty)training!.seed(trainingEnemy!,level:3);
    if(ids.length>1)training!.seed(ids[1],owner:'Nova',level:2);
    guide=true;guideStep=0;tab=0;
  }
  void leaveGuide({int destination=0}){
    if(!guide||mandatoryDemo&&guideStep<4)return;
    setState((){guide=false;training=null;demoCenter=null;tab=destination;});
    real.completeTutorial();changed();
  }
  Future<void> finishGuide(BuildContext c) async {
    leaveGuide();
    if(real.defenseProfile==null&&c.mounted){final score=await playDuel(c,DateTime.now().millisecondsSinceEpoch%1000000000,title:'Persönlicher Verteidigungstest');if(score!=null&&mounted){real.defenseProfile=score;changed();}}
  }
  Future<void> advanceGuide(BuildContext c) async {
    if(!guide)return;
    if(guideStep==12){await finishGuide(c);return;}
    final g=training!;
    if(guideStep<4){
      final map=mapKey.currentState;
      if(map==null)return;
      if(guideStep==0){await map.locate();}
      else if(guideStep==1){map.trainingSelect(trainingOwn!);changed();}
      else if(guideStep==2){if(map.claiming==null){map.trainingSelect(trainingOwn!);await map.claim(trainingOwn!);}}
      else if(guideStep==3){if(g.cell(trainingOwn!).level==1){map.trainingSelect(trainingOwn!);g.upgrade(trainingOwn!);changed();}}
      return;
    }
    if(guideStep==5)g.visit(trainingOwn!,'Atlas',verified:true,elapsedMs:Rules.presenceMs);
    if(guideStep==6)mapKey.currentState?.trainingSelect(trainingEnemy!);
    if(guideStep==7){final o=g.offer(trainingEnemy!,'me',g.cell(trainingEnemy!).minimumPrice);if(o!=null)g.decideOffer(o.id,true);}
    if(guideStep==8){final score=await playDuel(c,123456,title:'Tutorial · Übungsduell');if(score==null||!mounted||!guide||training!=g)return;}
    if(!mounted||!guide||training!=g)return;
    setState((){guideStep++;tab=guideStep==10||guideStep==12?2:guideStep==11?3:0;});
  }
  @override
  void dispose(){splashTimer?.cancel();timer.cancel();super.dispose();}
  @override
  Widget build(BuildContext context){
    final labels=List.generate(4,(i)=>tr(game.language,i));
    return MaterialApp(
      title:'CONQARO',debugShowCheckedModeBanner:false,
      localizationsDelegates:GlobalMaterialLocalizations.delegates,
      supportedLocales:const [Locale('de'),Locale('en'),Locale('fr'),Locale('it'),Locale('tr')],
      locale:Locale(game.language=='sq'?'en':game.language),
      theme:theme(Brightness.light),darkTheme:theme(Brightness.dark),themeMode:game.dark?ThemeMode.dark:ThemeMode.light,
      home:Builder(builder:(context)=>splash?const BrandSplash():!real.canPlay&&guestDemo==null?AccountGate(game:real,changed:accountChanged,demo:startGuestDemo):welcome?WelcomeGuide(locate:locateForDemo,start:(p)=>setState(()=>prepareGuide(p))):Scaffold(
        appBar:gameHeader(context),
        body:Column(children:[
          if(guestDemo!=null)Material(color:GameStyle.deep,child:Row(children:[
            const SizedBox(width:10),const Expanded(child:Text('DEMO · Nur Testspielstand',style:TextStyle(color:GameStyle.mint,fontSize:11,fontWeight:FontWeight.bold))),
            TextButton(key:const ValueKey('exitGuestDemo'),onPressed:exitGuestDemo,child:const Text('Demo beenden')),
          ])),
          if(saveError!=null&&guestDemo==null) MaterialBanner(content:Text(saveError!),actions:[TextButton(onPressed:changed,child:const Text('Erneut speichern'))]),
          if(tab!=0&&guestDemo==null)Container(width:double.infinity,padding:const EdgeInsets.symmetric(vertical:4),color:GameStyle.deep,child:Text(guide?'ÜBUNGSMODUS · DEIN SPIELSTAND BLEIBT ERHALTEN':'DACH · LOKALE TESTWELT',textAlign:TextAlign.center,style:const TextStyle(color:GameStyle.mint,fontSize:9,letterSpacing:.9,fontWeight:FontWeight.w700))),
          Expanded(child:LayoutBuilder(builder:(context,space){
            final pages=IndexedStack(index:tab,children:[
            WorldPage(game:game,grid:widget.grid,changed:changed,active:tab==0,training:guide||guestDemo!=null,guestDemo:guestDemo!=null,trainingTarget:trainingOwn,trainingStep:guestDemo!=null?4:guideStep,trainingCenter:guestDemo!=null?const LatLng(47.437,9.138):demoCenter,showTiles:widget.showTiles,key:mapKey),
            TickerMode(enabled:tab==1,child:RankingsPage(game:game)),
            TickerMode(enabled:tab==2,child:ShopPage(game:game,changed:changed)),
            TickerMode(enabled:tab==3,child:ProfilePage(game:game,changed:changed,guide:guide||guestDemo!=null?null:(){setState(openWelcome);},logout:!guide&&guestDemo==null&&real.accountRequired?(){real.signOutLocal();changed();}:null,reset:kDebugMode&&WorldPageState.debugTools&&!guide&&guestDemo==null?(){real=Game.newCampaign()..accountRequired=widget.game.accountRequired..geographicRestriction=widget.game.geographicRestriction..tick();changed();}:null)),
          ]);
            if(!guide)return pages;
            final coach=GuideCoach(step:guideStep,next:()=>advanceGuide(context),skip:()=>leaveGuide(),canSkip:!mandatoryDemo||guideStep>=4);
            if(space.maxWidth>=600&&space.maxHeight<520){return Row(children:[Expanded(child:pages),SizedBox(width:220,child:SingleChildScrollView(child:coach))]);}
            return Column(children:[Expanded(child:pages),ConstrainedBox(constraints:BoxConstraints(maxHeight:space.maxHeight*.40),child:SingleChildScrollView(child:coach))]);
          }))
        ]),
        bottomNavigationBar:DecoratedBox(decoration:const BoxDecoration(border:Border(top:BorderSide(color:GameStyle.rim,width:1))),child:NavigationBar(height:MediaQuery.sizeOf(context).height<520?56:70,selectedIndex:tab,onDestinationSelected:(i){if(guide&&i!=tab){if(mandatoryDemo&&guideStep<4){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Baue zuerst dein Demo-Haus.')));return;}leaveGuide(destination:i);return;}setState(()=>tab=i);},destinations:[
          NavigationDestination(icon:const Icon(Icons.public),label:labels[0]),
          NavigationDestination(icon:const Icon(Icons.emoji_events_outlined),label:labels[1]),
          NavigationDestination(icon:const Icon(Icons.shopping_bag_outlined),label:labels[2]),
          NavigationDestination(icon:const Icon(Icons.shield_outlined),label:labels[3]),
        ]))
      ))
    );
  }
  PreferredSizeWidget gameHeader(BuildContext context){
    final size=MediaQuery.sizeOf(context);
    final map=tab==0;
    final wide=size.width>=700;
    final short=size.height<520;
    final toolbar=short?52.0:58.0;
    final stats=MapHeaderStats(owned:game.own,hourly:game.hourlyIncome,level:game.playerLevel);
    return AppBar(
      automaticallyImplyLeading:false,
      titleSpacing:8,toolbarHeight:toolbar,
      backgroundColor:GameStyle.ink,foregroundColor:Colors.white,
      elevation:0,surfaceTintColor:Colors.transparent,
      title:Row(children:[
        Expanded(flex:wide?3:2,child:const BrandMark(logoSize:52)),
        if(map&&wide)...[
          const SizedBox(width:8),
          Expanded(flex:6,child:stats),
          const SizedBox(width:8),
        ],
        if(!guide)IconButton(key:const ValueKey('heroCards'),tooltip:'Heldenkarten',visualDensity:VisualDensity.compact,padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:40,height:44),onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>HeroCardsPage(game:game,changed:changed))),icon:const Icon(Icons.style,color:GameStyle.gold,size:21)),
        if(!guide&&guestDemo==null)IconButton(key:const ValueKey('replayTutorial'),tooltip:'Einführung starten',visualDensity:VisualDensity.compact,padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:40,height:44),onPressed:()=>setState(openWelcome),icon:const Icon(Icons.school_outlined,color:GameStyle.mint,size:21)),
        Expanded(flex:wide?4:3,child:FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerRight,child:Row(mainAxisSize:MainAxisSize.min,children:[
          WalletPill(amount:game.gold,gold:true,onTap:()=>openGoldStore(context,game,changed)),
          const SizedBox(width:5),
          WalletPill(amount:game.diamonds,onTap:()=>openDiamondStore(context,game,changed)),
        ]))),
      ]),
      bottom:map&&!wide?PreferredSize(
        preferredSize:const Size.fromHeight(39),
        child:Padding(padding:const EdgeInsets.fromLTRB(8,0,8,4),child:stats),
      ):null,
    );
  }
  ThemeData theme(Brightness brightness){
    final dark=brightness==Brightness.dark;
    final scheme=ColorScheme.fromSeed(seedColor:GameStyle.teal,brightness:brightness).copyWith(primary:dark?GameStyle.gold:GameStyle.teal,onPrimary:dark?GameStyle.ink:Colors.white,surface:dark?GameStyle.deep:const Color(0xfff1f5f2));
    return ThemeData(useMaterial3:true,fontFamily:'Roboto',colorScheme:scheme,scaffoldBackgroundColor:scheme.surface,appBarTheme:AppBarTheme(backgroundColor:scheme.surface,elevation:0,centerTitle:false),navigationBarTheme:NavigationBarThemeData(backgroundColor:GameStyle.ink,indicatorColor:const Color(0xff826020),labelTextStyle:WidgetStateProperty.resolveWith((states)=>TextStyle(color:states.contains(WidgetState.selected)?GameStyle.gold:Colors.white70,fontSize:11,fontWeight:FontWeight.w700)),iconTheme:WidgetStateProperty.resolveWith((states)=>IconThemeData(color:states.contains(WidgetState.selected)?Colors.white:Colors.white60))),filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(minimumSize:const Size(0,46),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14)))));
  }
}
