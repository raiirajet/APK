import 'dart:async';
import 'package:flutter/services.dart';
import 'locations.dart';
import 'safety.dart';
import 'stability.dart';
import 'game_style.dart';
import 'game_assets.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'game.dart';
import 'hero_cards.dart';
import 'military_map.dart';
import 'enemy_overview.dart';
import 'battle_scene.dart';
import 'campaign.dart';
import 'heroes.dart';
import 'grid.dart';
import 'strings.dart';
import 'pages.dart';
import 'frames.dart';
import 'skins.dart';
import 'buildings.dart';
import 'minigames.dart';
import 'premium.dart';

class WorldPage extends StatefulWidget {
  final Game game; final WorldGrid grid; final VoidCallback changed; final bool active,training,guestDemo;
  final String? trainingTarget;final int trainingStep;final bool showTiles;final LatLng? trainingCenter;
  const WorldPage({super.key,required this.game,required this.grid,required this.changed,required this.active,this.training=false,this.guestDemo=false,this.trainingTarget,this.trainingStep=0,this.showTiles=true,this.trainingCenter});
  @override
  State<WorldPage> createState()=>WorldPageState();
}
class WorldPageState extends State<WorldPage> with WidgetsBindingObserver {
  final controller=MapController();
  final mapWidgetKey=GlobalKey();
  final geometry=BoundedCache<BigInt,List<LatLng>>(1800);
  final centers=BoundedCache<String,LatLng>(1800);
  final restrictions=BoundedCache<String,String?>(1800);
  final disks=BoundedCache<String,List<BigInt>>(24);
  List<LatLng> pointsFor(BigInt id)=>geometry.get(id,()=>grid.boundary(id));
  LatLng centerFor(String id)=>centers.get(id,()=>grid.center(id));
  List<BigInt> nearby(int res,int radius){final index=grid.index(center,res);return disks.get('$index/$res/$radius',()=>grid.nearby(center,res,radius).where((id)=>id>BigInt.zero).toList(growable:false));}
  bool cameraQueued=false;
  LatLng? pendingCenter;double? pendingZoom;
  void cameraChanged(LatLng p,double z){if(!mounted||!validMapCoordinate(p)||!z.isFinite)return;pendingCenter=p;pendingZoom=z;if(cameraQueued)return;cameraQueued=true;WidgetsBinding.instance.addPostFrameCallback((_){cameraQueued=false;if(!mounted)return;final p=pendingCenter,z=pendingZoom;if(p!=null&&z!=null&&(p!=center||z!=zoom))setState((){center=p;zoom=z;});});}
  bool actionBusy=false;
  Future<void> runAction(Future<void> Function() action) async{if(actionBusy||!mounted)return;actionBusy=true;try{await action();}finally{actionBusy=false;}}
  final motion=MovementGuard();
  static const debugTools=bool.fromEnvironment('CONQARO_DEBUG_TOOLS',defaultValue:false);
  String? restriction(String id)=>widget.training?null:game.plotRestriction(id)??restrictions.get(id,()=>SafetyZones.forPlot(centerFor(id),pointsFor(grid.parse(id))));
  bool checkArea(String id){if(restriction(id)==null)return true;message(restriction(id)??'Sicherheitszone');return false;}
  bool get motionAllowed=>foreground&&(widget.guestDemo||widget.training&&fake||motion.allowed(DateTime.now()));
  bool checkMotion(){if(motionAllowed)return true;message(motion.reason(DateTime.now()));return false;}
  int locationEpoch=0;
  void stopLocation(){locationEpoch++;locating=false;sub?.cancel();sub=null;motion.clearFix();gps=null;fixTime=null;accuracy=999;fake=false;rentCell=null;rentStart=null;rentDone=false;status='GPS nicht aktiviert';}
  final search=TextEditingController();
  StreamSubscription<Position>? sub;
  Timer? claimTimer,rentTimer,militaryTimer;
  String? rentCell;
  DateTime? rentStart;
  bool rentDone=false;
  LatLng center=const LatLng(47.437,9.138);
  LatLng? gps;
  DateTime? fixTime;
  double accuracy=999,zoom=16;
  bool fake=false,foreground=true,locating=false,searching=false;
  String? selected,claiming;
  int remaining=0;
  DateTime? lastSearch;
  String status='GPS nicht aktiviert';
  Game get game=>widget.game;
  WorldGrid get grid=>widget.grid;
  String t(int key)=>tr(game.language,key);
  @override
  void initState(){super.initState();if(widget.trainingCenter!=null)center=widget.trainingCenter!;WidgetsBinding.instance.addObserver(this);rentTimer=Timer.periodic(const Duration(seconds:1),(_)=>checkRent());militaryTimer=Timer.periodic(const Duration(seconds:2),(_){if(mounted&&foreground&&widget.active&&showMilitary&&game.strategic&&(game.marches.isNotEmpty||game.sieges.isNotEmpty))setState((){});});}
  @override
  void didUpdateWidget(covariant WorldPage old){super.didUpdateWidget(old);if(old.grid!=widget.grid){geometry.clear();centers.clear();restrictions.clear();disks.clear();}if(old.game!=widget.game){if(widget.trainingCenter!=null){center=widget.trainingCenter!;}claimTimer?.cancel();claiming=null;remaining=0;selected=null;rentCell=null;rentStart=null;rentDone=false;fake=false;gps=null;accuracy=999;fixTime=null;status='GPS nicht aktiviert';stopLocation();}if(old.active&&!widget.active&&!widget.training){stopLocation();}if(!widget.active&&claiming!=null){claimTimer?.cancel();claiming=null;remaining=0;}}
  @override
  void didChangeAppLifecycleState(AppLifecycleState state){
    foreground=state==AppLifecycleState.resumed;if(!foreground){stopLocation();if(mounted)setState((){});}
    if(!foreground&&claiming!=null)cancelClaim('Eroberung abgebrochen');
  }
  @override
  void dispose(){WidgetsBinding.instance.removeObserver(this);stopLocation();claimTimer?.cancel();rentTimer?.cancel();militaryTimer?.cancel();search.dispose();controller.dispose();super.dispose();}
  void message(String s){if(mounted)ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:Text(s)));}
  bool get freshGps=>foreground&&widget.active&&motionAllowed&&gps!=null&&accuracy<=20&&(widget.training&&fake||(fixTime!=null&&DateTime.now().difference(fixTime!).inMilliseconds>=0&&DateTime.now().difference(fixTime!).inMilliseconds<=10000));
  // Rental and local duels retain the original physical-presence rule.
  bool verified(String id)=>widget.guestDemo?foreground&&widget.active:freshGps&&grid.id(gps!)==id&&restriction(id)==null;
  bool canCapture(String id){
    if(widget.guestDemo)return foreground&&widget.active;
    if(!freshGps||restriction(id)!=null)return false;
    if(widget.training)return grid.id(gps!)==id;
    try{return SafetyZones.withinCaptureRadius(gps!,centerFor(id),accuracy);}
    catch(_){return false;}
  }
  void checkRent(){
    if(!mounted)return;
    final fresh=freshGps;
    final id=fresh?grid.id(gps!):null;
    if(id==null||restriction(id)!=null||game.cell(id).owner.isEmpty||game.cell(id).owner=='me'){rentCell=null;rentStart=null;rentDone=false;return;}
    if(rentCell!=id){rentCell=id;rentStart=DateTime.now();rentDone=false;}
    if(rentDone||DateTime.now().difference(rentStart!).inMilliseconds<Rules.presenceMs)return;
    rentDone=true;final before=game.notices.length;final amount=game.visit(id,'me',verified:true,elapsedMs:Rules.presenceMs);widget.changed();
    if(amount>0||game.notices.length!=before)message('Miete an ${game.cell(id).owner}: $amount Gold');
  }
  void track(LatLng p,double acc,{DateTime? time,double speed=-1}){
    if(!mounted||!foreground||!widget.active)return;
    if(!validMapCoordinate(p)||!acc.isFinite||acc<0){motion.clearFix();if(claiming!=null)cancelClaim('Ungültiges GPS-Signal');setState((){gps=null;fixTime=null;accuracy=999;status='GPS nicht verfügbar';});return;}
    final stamp=time??DateTime.now();if(!foreground||!widget.active||fixTime!=null&&stamp.isBefore(fixTime!))return;if(!fake)motion.observe(p,at:stamp,accuracy:acc,speed:speed);
    setState((){gps=p;accuracy=acc;fixTime=stamp;status=motion.moving(DateTime.now())?'Fahrmodus · Eroberung gesperrt':motionAllowed?'GPS bereit · ±${acc.isFinite?acc.round():999} m':'GPS · Sicherheitsprüfung';});
    if(claiming!=null&&!canCapture(claiming!))cancelClaim(motionAllowed?'1-km-Radius verlassen, Gebiet gesperrt oder GPS ungenau':'Eroberung abgebrochen: Bewegung oder GPS-Sicherheit');
    checkRent();
    final id=grid.id(p);
    if(acc<=20&&foreground&&motionAllowed&&restriction(id)==null&&game.cell(id).owner.isNotEmpty&&game.noteVisit(id)){
      widget.changed();
    }
  }
  bool get trainingGpsReady=>fake&&gps!=null;
  bool get initialTraining=>widget.training&&widget.trainingStep<4;
  void preparePlot(String id)=>game.setPlotZone(id,PlotLocation.zone(grid.center(id)));
  void feedback(){if(game.vibration)HapticFeedback.lightImpact();if(game.sound)SystemSound.play(SystemSoundType.click);}
  void selectPlot(String id){
    if(claiming!=null&&id!=claiming)return;
    if(initialTraining&&widget.trainingStep<2&&id!=widget.trainingTarget){message('Wähle das goldene Übungsgrundstück oder nutze den Tutorial-Button.');return;}
    preparePlot(id);setState(()=>selected=id);feedback();
    if(widget.training)widget.changed();
  }
  String? get trainingSelection=>selected;
  void trainingSelect(String id){if(!widget.training)return;simulate(grid.center(id));widget.changed();}
  Future<void> locate() async {
    if(widget.training){simulate(widget.trainingTarget==null||widget.trainingStep>=4?center:grid.center(widget.trainingTarget!));if(widget.trainingStep<=1)setState(()=>selected=null);widget.changed();return;}
    if(locating)return;
    final epoch=++locationEpoch;setState(()=>locating=true);
    try{
      if(!await Geolocator.isLocationServiceEnabled())throw Exception('Standortdienst deaktiviert');
      var permission=await Geolocator.checkPermission();
      if(permission==LocationPermission.denied)permission=await Geolocator.requestPermission();
      if(permission==LocationPermission.denied||permission==LocationPermission.deniedForever)throw Exception('Standortberechtigung fehlt');
      if(!mounted||epoch!=locationEpoch||!foreground||!widget.active)return;
      fake=false;
      await sub?.cancel();if(!mounted||epoch!=locationEpoch||!foreground||!widget.active)return;
      sub=Geolocator.getPositionStream(locationSettings:const LocationSettings(accuracy:LocationAccuracy.best,distanceFilter:0)).listen((p){if(!fake&&epoch==locationEpoch)track(LatLng(p.latitude,p.longitude),p.accuracy,time:p.timestamp,speed:p.speed);},onError:(Object e){if(mounted&&epoch==locationEpoch){motion.clearFix();setState(()=>status='GPS nicht verfügbar');}});
      final p=await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(accuracy:LocationAccuracy.best,timeLimit:Duration(seconds:20)));
      if(!mounted||epoch!=locationEpoch||!foreground||!widget.active)return;
      track(LatLng(p.latitude,p.longitude),p.accuracy,time:p.timestamp,speed:p.speed);
      if(gps!=null)controller.move(gps!,17);
    }catch(e){if(mounted&&epoch==locationEpoch){motion.clearFix();setState(()=>status='GPS nicht verfügbar');message('Standort konnte nicht ermittelt werden.');}}
    finally{if(mounted&&epoch==locationEpoch)setState(()=>locating=false);}
  }
  Future<void> openSearch() async {
    if(!mounted||!widget.active||searching)return;
    final query=await showDialog<String>(context:context,builder:(dialog)=>AlertDialog(
      title:Text(t(9)),
      content:TextField(key:const ValueKey('mapSearchField'),controller:search,autofocus:true,
        textInputAction:TextInputAction.search,
        onSubmitted:(value)=>Navigator.pop(dialog,value.trim()),
        decoration:InputDecoration(hintText:t(9),prefixIcon:const Icon(Icons.search),border:const OutlineInputBorder())),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(dialog),child:const Text('Abbrechen')),
        FilledButton(onPressed:()=>Navigator.pop(dialog,search.text.trim()),child:Text(t(9))),
      ],
    ));
    if(!mounted||!widget.active||query==null||query.isEmpty)return;
    search.text=query;
    await find();
  }
  Future<void> find() async {
    final q=search.text.trim();
    if(q.isEmpty||searching)return;
    if(lastSearch!=null&&DateTime.now().difference(lastSearch!).inSeconds<2)return;
    lastSearch=DateTime.now();setState(()=>searching=true);
    try{
      final uri=Uri.https('nominatim.openstreetmap.org','/search',{'q':q,'format':'jsonv2','limit':'5','countrycodes':'ch,de,at'});
      final r=await http.get(uri,headers:{'User-Agent':'CONQARO/0.1 (private development test)'}).timeout(const Duration(seconds:12));
      if(r.statusCode!=200)throw Exception('Suche vorübergehend nicht verfügbar');
      final rows=jsonDecode(r.body) as List;
      if(!mounted||!widget.active)return;
      if(rows.isEmpty){message('Kein Ort gefunden');return;}
      final picked=await showModalBottomSheet<Map<String,dynamic>>(context:context,builder:(c)=>SafeArea(child:ListView(shrinkWrap:true,children:rows.map((r)=>ListTile(title:Text(r['display_name'].toString()),onTap:()=>Navigator.pop(c,Map<String,dynamic>.from(r)))).toList())));
      if(picked!=null&&mounted&&widget.active){final lat=double.tryParse('${picked['lat']}'),lon=double.tryParse('${picked['lon']}');if(lat!=null&&lon!=null&&validMapCoordinate(LatLng(lat,lon)))controller.move(LatLng(lat,lon),16);else message('Ungültiger Suchtreffer');}
    }catch(e){message(e.toString());}
    finally{if(mounted)setState(()=>searching=false);}
  }
  void cancelClaim(String reason){claimTimer?.cancel();if(mounted)setState((){claiming=null;remaining=0;});message(reason);}
  Future<void> claim(String id)=>runAction(()=>_claim(id));
  Future<void> _claim(String id) async {
    if(!checkArea(id)||!checkMotion())return;
    if(claiming!=null||!canCapture(id)){message('Das Gebiet muss im Umkreis von 1 km liegen (aktuelles GPS, ±20 m).');return;}
    if(!game.canPlay){message('Verifiziere zuerst dein Konto.');return;}
    final safe=widget.training?true:await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Sicher erobern'),content:const Text('Du kannst aus bis zu 1 km Entfernung erobern. Bleibe an einem sicheren, öffentlich zugänglichen Ort. Betritt niemals gefährliche oder private Bereiche. Nicht beim Fahren spielen.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Ich bin an einem sicheren Ort'))]));
    if(safe!=true||!mounted||claiming!=null||!canCapture(id))return;
    final seconds=widget.training?5:Rules.presenceMs~/1000;
    setState((){claiming=id;remaining=seconds;});
    final started=Stopwatch()..start();
    claimTimer?.cancel();claimTimer=Timer.periodic(const Duration(seconds:1),(timer){
      if(!mounted){timer.cancel();return;}if(!canCapture(id)){cancelClaim('Eroberung abgebrochen: Radius, Bewegung, GPS oder Sperrzone');return;}
      final elapsed=widget.training?timer.tick:started.elapsed.inSeconds;
      if(elapsed>=seconds){timer.cancel();preparePlot(id);final ok=game.claim(id,verified:canCapture(id));if(ok)feedback();if(ok&&game.cosmetic('capture').isNotEmpty){showCaptureEffect();}setState((){claiming=null;remaining=0;});widget.changed();message(ok?'Gebiet erobert! +10 XP':'Eroberung fehlgeschlagen');}
      else{setState(()=>remaining=seconds-elapsed);}
    });
  }
  void showCaptureEffect(){showDialog<void>(context:context,builder:(c)=>AlertDialog(title:const Text('Gebiet erobert'),content:TweenAnimationBuilder<double>(tween:Tween(begin:0.2,end:1),duration:const Duration(milliseconds:900),builder:(c,v,_)=>Transform.scale(scale:v,child:Icon(Icons.auto_awesome,color:game.cosmetic('capture')=='Storm'?Colors.cyan:Colors.amber,size:88))),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Weiter'))]));}
  Color color(String id){
    if(restriction(id)!=null)return Colors.red.shade700;
    if(game.busy(id))return Colors.deepOrange;
    final owner=game.cell(id).owner;
    return owner=='me'?skinByName(game.territorySkin).base:owner.isEmpty?const Color(0xff587a65):const Color(0xffd64f54);
  }
  // Land ownership always uses the original H3 resolution, regardless of camera zoom.
  static const double territoryMinZoom=12;
  static const double neutralGridMinZoom=15;
  List<Polygon> polygons(){
    if(zoom<territoryMinZoom)return [];
    final detailed=zoom>=neutralGridMinZoom;
    final ids=<BigInt>{
      if(detailed)...nearby(WorldGrid.resolution,zoom>=17?3:10),
    };
    // Include saved plots even when they lie outside the small local neutral grid.
    // PolygonLayer clips off-screen polygons; never substitute parent H3 cells.
    for(final entry in game.territories.entries){
      if(entry.value.owner.isEmpty)continue;
      final id=BigInt.tryParse(entry.key,radix:16);
      if(id!=null&&id>BigInt.zero)ids.add(id);
    }
    final result=<Polygon>[];
    final skin=skinByName(game.territorySkin);
    final ownedStroke=zoom>=16?4.2:zoom>=15?2.0:zoom>=14?1.0:0.5;
    // Neutral cells are painted first so neighboring neutral borders cannot hide ownership.
    final ordered=ids.toList()..sort((a,b){
      int order(BigInt v)=>game.cell(v.toRadixString(16)).owner.isEmpty?0:1;
      return order(a).compareTo(order(b));
    });
    for(final id in ordered){
      final key=id.toRadixString(16);
      final territory=game.cell(key);
      final occupied=territory.owner.isNotEmpty;
      final own=territory.owner=='me';
      final selectedCell=detailed&&key==selected;
      late final List<LatLng> points;
      late final Color c;
      try{
        points=pointsFor(id);if(points.length<3)continue;
        c=color(key);
      }catch(_){continue;/* Ignore malformed legacy geometry without modifying the save. */}
      result.add(Polygon(points:points,color:(selectedCell&&!occupied&&restriction(key)==null?Colors.amber:c).withValues(alpha:occupied ? 0.45 : 0.10),borderColor:c.withValues(alpha:occupied ? 1 : 0.65),borderStrokeWidth:occupied ? ownedStroke : 0.8));
      if(restriction(key)==null&&zoom>=16&&own&&(skin.style>=1||game.cosmetic('border').isNotEmpty)){
        final mid=centerFor(key);
        for(final scale in [0.84,if(skin.style>=3)0.67]){
          final inner=points.map((p)=>LatLng(mid.latitude+(p.latitude-mid.latitude)*scale,mid.longitude+(p.longitude-mid.longitude)*scale)).toList();
          result.add(Polygon(points:inner,color:Colors.transparent,borderColor:skin.accent.withValues(alpha:game.cosmetic('border').isEmpty ? 0.95 : 0.65+.30*math.sin(DateTime.now().millisecondsSinceEpoch/350)),borderStrokeWidth:game.cosmetic('border').isEmpty?1.8:3));
        }
      }
      if(restriction(key)==null&&detailed&&(selectedCell||(initialTraining&&widget.training&&widget.trainingStep>=1&&key==widget.trainingTarget))){result.add(Polygon(points:points,color:Colors.transparent,borderColor:GameStyle.gold.withValues(alpha:.32),borderStrokeWidth:zoom>=16?10:4));result.add(Polygon(points:points,color:Colors.transparent,borderColor:GameStyle.gold,borderStrokeWidth:zoom>=16?4:2));}
    }
    return result;
  }
  Widget building(Territory t,{double size=100,String? id})=>BuildingArt(t.level,size:size,skin:t.owner=='me'?(id==null?game.cosmetic('building'):game.plotCosmetic(id,'building')):'',roof:t.owner=='me'?(id==null?game.cosmetic('roof'):game.plotCosmetic(id,'roof')):'',facade:t.owner=='me'?(id==null?game.cosmetic('facade'):game.plotCosmetic(id,'facade')):'',light:t.owner=='me'?(id==null?game.cosmetic('light'):game.plotCosmetic(id,'light')):'');
  bool militaryVisible=true;
  bool get showMilitary=>militaryVisible&&(!widget.training||widget.guestDemo);
  List<Polyline> campaignRoutes(){
    if(!showMilitary||!game.strategic||zoom<13)return [];
    final lines=<Polyline>[];
    for(final march in game.marches){
      final source=march.source;if(source==null)continue;
      try{
        if(game.plotBlocked(source)||game.plotBlocked(march.target))continue;
        lines.add(Polyline(points:[centerFor(source),centerFor(march.target)],strokeWidth:3,color:const Color(0xffe2bd75)));
      }catch(_){continue;}
    }
    return lines;
  }
  List<Marker> campaignMarkers(){
    if(!showMilitary||!game.strategic||zoom<13)return [];
    final markers=<Marker>[];
    for(final march in game.marches){
      try{
        if(game.plotBlocked(march.target))continue;
        final end=centerFor(march.target),start=march.source==null?end:centerFor(march.source!);
        final p=march.progress(game.now);
        final position=LatLng(start.latitude+(end.latitude-start.latitude)*p,start.longitude+(end.longitude-start.longitude)*p);
        markers.add(Marker(point:position,width:100,height:34,child:IgnorePointer(child:Center(child:Container(
          padding:const EdgeInsets.symmetric(horizontal:6,vertical:3),decoration:BoxDecoration(color:const Color(0xef102a20),borderRadius:BorderRadius.circular(8),border:Border.all(color:GameStyle.gold)),
          child:Text('↗ ${march.units.length} · ${((march.arrival-game.now).clamp(0,1<<31)/60000).ceil()}m',style:const TextStyle(color:Colors.white,fontSize:11)),
        )))));
      }catch(_){continue;}
    }
    for(final siege in game.sieges){
      try{
        if(game.plotBlocked(siege.target))continue;
        markers.add(Marker(point:centerFor(siege.target),width:110,height:40,child:GestureDetector(onTap:()=>showCampaignHQ(context,game,widget.changed),child:Align(alignment:Alignment.topCenter,child:Container(
          padding:const EdgeInsets.symmetric(horizontal:5,vertical:3),decoration:BoxDecoration(color:const Color(0xee4b2925),borderRadius:BorderRadius.circular(7),border:Border.all(color:Colors.orangeAccent)),
          child:Text('${siege.defender=='me'?'⚠':'⚔'} ${siege.type.label} · ${((siege.deadline-game.now).clamp(0,1<<31)/3600000).ceil()}h',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.bold)),
        )))));
      }catch(_){continue;}
    }
    return markers;
  }
  List<Marker> ownerMarkers(){
    if(zoom<16)return [];
    final ids=nearby(10,zoom>=17?4:10);
    final markers=<Marker>[];
    for(final id in ids){
      final key=id.toRadixString(16),t=game.cell(key);
      if(t.owner.isEmpty||restriction(key)!=null)continue;
      final own=t.owner=='me',detail=zoom>=17.5;
      final avatar=zoom>=18?50.0:detail?40.0:28.0;
      final art=zoom>=18.5?132.0:zoom>=18?112.0:detail?94.0:60.0;
      final military=showMilitary?MilitaryMapData.forPlot(game,key):null;
      markers.add(Marker(point:centerFor(key),width:art+14,height:art+avatar+22,child:GestureDetector(onTap:()=>selectPlot(key),child:Column(mainAxisSize:MainAxisSize.min,children:[
        Row(mainAxisAlignment:MainAxisAlignment.center,children:[FrameAvatar(own?frameByName(game.frame):frames[6],size:avatar,photo:own?game.avatarPhoto:'',animate:false),const SizedBox(width:2),Container(padding:const EdgeInsets.all(2),decoration:BoxDecoration(color:Colors.black87,borderRadius:BorderRadius.circular(4)),child:Text('L${t.level}',style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.bold)))]),
        SizedBox(width:art,height:art,child:Stack(alignment:Alignment.center,children:[
          building(t,size:art,id:key),
          if(military!=null)
            Positioned.fill(child:MilitaryMapOverlay(key:ValueKey('military-$key'),game:game,data:military,zoom:zoom,size:art)),
        ])),
        if(detail)Container(padding:const EdgeInsets.symmetric(horizontal:3),decoration:BoxDecoration(color:Colors.black87,borderRadius:BorderRadius.circular(3)),child:Text(own?game.nickname:t.owner,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.bold)))
      ]))));
    }
    return markers;
  }
  Future<void> inspectEnemy(String id)async{
    if(actionBusy||!mounted||!checkArea(id))return;
    final snapshot=EnemyDefenseSnapshot.read(game,id);
    if(snapshot==null)return;
    final result=await showEnemyOverview(context,game,id,
      verified:()=>verified(id),motionAllowed:()=>motionAllowed);
    if(result==null||!mounted||!checkArea(id))return;
    if(!snapshot.sameFormation(EnemyDefenseSnapshot.read(game,id))){
      message('Verteidigung hat sich geändert. Bitte Gebiet erneut ansehen.');return;
    }
    await chooseCardAttack(id,result==EnemyAttackMode.remote);
  }
  Future<void> chooseCardAttack(String id,bool remote)=>runAction(() async {
    if(!checkArea(id)||!checkMotion())return;
    game.tick();widget.changed();
    if(!game.canDuel(id,'me',remote:remote,verified:verified(id))||remote&&!game.remoteAllowed){message('Angriff nicht verfügbar: Schutz, Standort oder Sperre.');return;}
    final owner=game.cell(id).owner,level=game.cell(id).level,premium=game.remoteDiamondCost;
    final defenseSnapshot=EnemyDefenseSnapshot.read(game,id);
    final plan=await showArmyAttackSelection(context,game,id,remote:remote,changed:widget.changed);
    if(plan==null||!mounted||!checkArea(id)||!checkMotion())return;
    if(game.cell(id).owner!=owner||game.cell(id).level!=level||remote&&game.remoteDiamondCost!=premium||defenseSnapshot==null||!defenseSnapshot.sameFormation(EnemyDefenseSnapshot.read(game,id))){message('Gebiet oder Kosten geändert. Bitte erneut wählen.');return;}
    if(game.strategic){
      final type=await showDialog<CampaignAttack>(context:context,builder:(c)=>SimpleDialog(title:const Text('Angriffsart wählen'),children:[
        SimpleDialogOption(onPressed:()=>Navigator.pop(c,CampaignAttack.siege),child:const Text('Belagerung · 24 Stunden\nGrundstück erobern')),
        SimpleDialogOption(onPressed:()=>Navigator.pop(c,CampaignAttack.raid),child:const Text('Überfall · 12 Stunden\n10 % Goldbeute, maximal 100 Gold')),
        SimpleDialogOption(onPressed:()=>Navigator.pop(c,CampaignAttack.sabotage),child:const Text('Sabotage · 12 Stunden\nPassives Einkommen für 12 Stunden halbieren')),
      ]));
      if(type==null||!mounted||!checkArea(id)||!checkMotion())return;
      if(game.cell(id).owner!=owner||game.cell(id).level!=level||remote&&game.remoteDiamondCost!=premium){message('Konditionen geändert.');return;}
      final ok=game.startSiege(id,plan,remote:remote,verified:verified(id),type:type);
      widget.changed();message(ok?'Angriff angekündigt. Helden sind bis zur Schlacht gebunden.':'Angriff nicht verfügbar.');return;
    }
    final result=game.fightArmy(id,plan,remote:remote,verified:verified(id),confirmed:true);
    widget.changed();
    if(result==null){message('Angriff nicht mehr verfügbar.');return;}
    if(result.attackerWins)feedback();
    if(mounted){final replay=game.lastHeroReplay;if(replay!=null){await showBattleReplay(context,replay);}else{await showCardReport(context,game,result.attackerWins);}}
  });
  Future<void> chooseGarrison(String id)=>runAction(() async {
    if(!checkArea(id))return;
    final saved=await showGarrisonManager(context,game,id,widget.changed);
    if(saved==true&&mounted)message('Garnison gespeichert.');
  });
  Future<void> chooseBotAttack(String id)=>runAction(() async {
    if(!checkArea(id)||!checkMotion())return;
    if(game.strategic){
      final type=await showDialog<CampaignAttack>(context:context,builder:(c)=>SimpleDialog(title:const Text('Atlas-Angriff simulieren'),children:[
        for(final type in CampaignAttack.values)SimpleDialogOption(onPressed:()=>Navigator.pop(c,type),child:Text('${type.label} · ${type.hours} Std.')),
        const Padding(padding:EdgeInsets.all(12),child:Text('Belagerung kann Besitz kosten. Überfall kann Gold kosten. Sabotage halbiert passives Einkommen.')),
      ]));
      if(type!=null&&mounted&&checkArea(id)&&checkMotion()){final started=game.announceBotSiege(id,type:type);widget.changed();message(started?'${type.label} angekündigt · ${type.hours} Std.':'Gebiet geschützt oder Angriff läuft.');}return;
    }
    final preview=game.heroDefensePreview(id);
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Bot-Verteidigung testen'),content:Text('Atlas: ${heroNumber(preview.attack)} ATK · Deine Garnison: ${heroNumber(preview.defense)} DEF. Achtung: Bei Niederlage geht das Gebiet wirklich verloren.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Kampf starten'))]));
    if(ok!=true||!mounted||!checkArea(id)||!checkMotion())return;
    final result=game.fightCards(id,{},remote:true,verified:false,confirmed:true,attacker:'Atlas');widget.changed();
    if(result==null){message('Gebiet geschützt oder Kampf nicht verfügbar.');return;}
    if(mounted){final replay=game.lastHeroReplay;if(replay!=null){await showBattleReplay(context,replay);}else{await showCardReport(context,game,!result.attackerWins);}}
  });
  Future<void> chooseAttack(String id,bool remote)=>runAction(()=>_chooseAttack(id,remote));
  Future<void> _chooseAttack(String id,bool remote) async {
    if(!checkArea(id)||!checkMotion())return;
    game.tick();widget.changed();
    if(!game.canDuel(id,'me',remote:remote,verified:verified(id))){message('Duell nicht verfügbar: Standort, Schutz oder 24h-Sperre.');return;}
    final target=game.cell(id);final targetOwner=target.owner;
    final price=remote?Rules.remoteCosts[target.level-1]:Rules.localCost;
    final premium=remote?game.remoteDiamondCost:0;
    if(game.gold<price){await openGoldStore(context,game,widget.changed,requiredGold:price);return;}if(game.diamonds<premium){await openDiamondStore(context,game,widget.changed);return;}
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(remote?'Fernangriff':'Eroberungsduell vor Ort'),content:Text('Kosten: $price Goldtaler${premium>0?' + $premium Diamanten':''}. Drei Minispiele, 24 Stunden Verteidigungszeit. Bei Gleichstand gewinnt der Verteidiger. Die Kosten werden nicht zurückerstattet.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:Text(premium>0?'$price Gold + $premium Diamanten bezahlen':'$price Gold bezahlen'))]));
    if(ok!=true||!mounted)return;if(!checkArea(id)||!checkMotion())return;
    game.tick();
    if(game.cell(id).owner!=targetOwner||(remote&&Rules.remoteCosts[game.cell(id).level-1]!=price)||(remote&&game.remoteDiamondCost!=premium)){message('Konditionen geändert. Bitte erneut bestätigen.');widget.changed();return;}
    final duel=game.startDuel(id,remote:remote,verified:verified(id),confirmed:true);
    if(duel==null){message('Duell nicht mehr verfügbar.');widget.changed();return;}
    widget.changed();
    final beforeMovement=motion.violations;final scores=await playDuel(context,duel.seed,safe:widget.training?null:()=>mounted&&motionAllowed&&motion.violations==beforeMovement&&restriction(id)==null);
    if(!mounted)return;
    if(scores!=null&&motionAllowed&&motion.violations==beforeMovement){game.submit(duel.id,scores);message('Herausforderung gesendet. 24 Stunden Verteidigungszeit.');}else{game.submit(duel.id,const Scores(10000,0,1000));message('Duell abgebrochen oder Bewegung erkannt. Fehlversuch gespeichert.');}
    widget.changed();
  }
  Future<void> buyFree(String id)=>runAction(()=>_buyFree(id));
  Future<void> _buyFree(String id) async {
    if(!checkArea(id)||motion.moving(DateTime.now())){if(motion.moving(DateTime.now()))checkMotion();return;}preparePlot(id);game.tick();widget.changed();final price=game.plotPrice(id);if(!game.canPlay||game.freePlotsLeft<=0||game.cell(id).owner.isNotEmpty)return;if(game.gold<price){await openGoldStore(context,game,widget.changed,requiredGold:price);return;}
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Freies Grundstück kaufen'),content:Text('$price Goldtaler. Verbleibende Käufe heute: ${game.freePlotsLeft}/${Rules.freePlotDailyLimit}. Kein GPS nötig. Level 1 mit 24 Stunden Schutz.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:CurrencyPrice(price,master:true))]));
    if(ok!=true||!mounted||!checkArea(id)||motion.moving(DateTime.now()))return;final bought=game.purchaseFreePlot(id,confirmedPrice:price);if(bought)feedback();widget.changed();message(bought?'Grundstück gekauft!':'Kauf nicht möglich: Guthaben, Tageslimit oder Besitzer geändert.');
  }
  Future<void> buyOffer(String id)=>runAction(()=>_buyOffer(id));
  Future<void> _buyOffer(String id) async {
    if(!checkArea(id)||motion.moving(DateTime.now())){if(motion.moving(DateTime.now()))checkMotion();return;}final t=game.cell(id);
    if(game.gold<t.minimumPrice){await openGoldStore(context,game,widget.changed,requiredGold:t.minimumPrice);return;}
    var offerText='${t.minimumPrice}';
    final amount=await showDialog<int>(context:context,builder:(c)=>AlertDialog(title:const Text('Kaufangebot'),content:Column(mainAxisSize:MainAxisSize.min,children:[Text('Mindestpreis: ${t.minimumPrice} Gold · Guthaben: ${game.gold}'),OwnedTextField(initialValue:offerText,label:'Dein Angebot (Gold)',keyboardType:TextInputType.number,onChanged:(v)=>offerText=v),const Text('Der Verkäufer entscheidet. Gebäude bleibt erhalten.')]),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,int.tryParse(offerText)),child:const Text('Angebot senden'))]));
    if(amount==null||!mounted||!checkArea(id)||motion.moving(DateTime.now()))return;if(amount>game.gold){await openGoldStore(context,game,widget.changed,requiredGold:amount);return;}
    final o=game.offer(id,'me',amount);
    widget.changed();
    message(o==null?'Angebot nicht möglich. Preis, Guthaben oder Duellsperre prüfen.':'Kaufangebot gesendet. Simulierte Antwort im Profil.');
  }
  void seed(String id){preparePlot(id);game.seed(id);widget.changed();}
  void simulate(LatLng p){if(!widget.training&&!(kDebugMode&&debugTools)||!validMapCoordinate(p))return;preparePlot(grid.id(p));fake=true;sub?.cancel();track(p,3);setState((){center=p;zoom=17;selected=grid.id(p);});try{controller.move(p,17);}catch(_){/* Map can still be attaching after a tab change. */}}
  void ownDetails(String id){
    final t=game.cell(id);
    showModalBottomSheet<void>(context:context,isScrollControlled:true,builder:(c)=>StatefulBuilder(builder:(c,refresh)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      Center(child:building(t,size:150,id:id)),Text(stationLabel(game,id),style:Theme.of(c).textTheme.headlineSmall),Text('${Rules.buildings[t.level-1]} · Level ${t.level}'),
      Text('Grundstück-ID: $id',style:Theme.of(c).textTheme.bodySmall),
      OutlinedButton.icon(onPressed:game.canManageStation(id)?()async{await renameMilitaryPlot(c,game,id,widget.changed);if(c.mounted)refresh((){});}:null,icon:const Icon(Icons.edit_outlined),label:const Text('Grundstück benennen')),
      const Divider(),Text('Standortzone: ${t.zone} (Offline-Schätzung)'),Text('Bodenwert: ${t.landValue} Gold'),Text('Grundstückswert: ${t.value} Gold'),Text('Bisherige Bauinvestitionen: ${t.investment} Gold'),Text('Einkommen: ${t.income.toStringAsFixed(2)} Gold/h'),Text('Miete: ${t.rent} Gold pro Besuch'),Text('Bisherige Mieteinnahmen: ${t.rentReceived} Gold'),Text('Mindestverkaufspreis: ${t.minimumPrice} Gold'),
      if(t.level<6&&restriction(id)==null)...[const SizedBox(height:10),Text('Nächste Stufe: ${Rules.buildings[t.level]}'),FilledButton(onPressed:game.busy(id)?null:() async{final cost=Rules.upgrades[t.level-1];if(game.gold<cost){await openGoldStore(c,game,widget.changed,requiredGold:cost);if(c.mounted)refresh((){});return;}if(game.upgrade(id))feedback();widget.changed();refresh((){});},child:Text('Ausbauen · ${Rules.upgrades[t.level-1]} Gold'))],
      const SizedBox(height:10),OutlinedButton(onPressed:(){Navigator.pop(c);showPlotDesigns(context,game,id,widget.changed);},child:const Text('Design ändern'))
    ])))));
  }
  @override
  Widget build(BuildContext context){
    final id=selected;
    final territory=id==null?null:game.cell(id);
    return LayoutBuilder(builder:(context,space){
      final compact=space.maxHeight<360;
      final side=compact&&space.maxWidth>=440;
      final details=id!=null&&territory!=null?propertyPanel(id,territory):null;
      final map=Stack(children:[
        FlutterMap(key:mapWidgetKey,mapController:controller,options:MapOptions(initialCenter:center,initialZoom:zoom,minZoom:2,maxZoom:19,onPositionChanged:(camera,gesture)=>cameraChanged(camera.center,camera.zoom),onTap:(tap,p){if(!validMapCoordinate(p))return;if(zoom<15){controller.move(p,16);return;}selectPlot(grid.id(p));}),children:[
          if(widget.showTiles)ColorFiltered(colorFilter:const ColorFilter.matrix([.85,.10,.03,0,8,.08,.86,.06,0,9,.03,.12,.77,0,12,0,0,0,1,0]),child:TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'ch.conqaro.app',maxNativeZoom:19)),
          PolygonLayer(polygons:polygons()),
          if(showMilitary&&game.strategic)PolylineLayer(polylines:campaignRoutes()),
          MarkerLayer(markers:ownerMarkers()),
          if(showMilitary&&game.strategic)MarkerLayer(markers:campaignMarkers()),
          if(gps!=null&&!widget.training)CircleLayer(circles:[CircleMarker(point:gps!,radius:Rules.captureRadiusMeters,useRadiusInMeter:true,color:GameStyle.mint.withValues(alpha:.035),borderColor:GameStyle.teal.withValues(alpha:.75),borderStrokeWidth:1.5)]),
          if(gps!=null)MarkerLayer(markers:[Marker(point:gps!,width:30,height:30,child:GestureDetector(behavior:HitTestBehavior.opaque,onTap:()=>selectPlot(grid.id(gps!)),child:Container(decoration:BoxDecoration(color:Colors.blue,shape:BoxShape.circle,border:Border.all(color:Colors.white,width:3),boxShadow:const [BoxShadow(blurRadius:8,color:Colors.black26)]))))]),
        ]),
        if(!widget.training||widget.guestDemo)
          Positioned(left:8,top:8,child:MilitaryMapToggle(
            enabled:militaryVisible,zoom:zoom,onChanged:()=>setState(()=>militaryVisible=!militaryVisible))),
        if(widget.showTiles)Positioned(right:5,bottom:4,child:Material(color:Colors.white.withValues(alpha:.9),child:InkWell(onTap:()=>launchUrl(Uri.parse('https://www.openstreetmap.org/copyright'),mode:LaunchMode.externalApplication),child:const Padding(padding:EdgeInsets.all(4),child:Text('© OpenStreetMap contributors',style:TextStyle(color:Colors.black,fontSize:10)))))),
        if(kDebugMode&&debugTools&&!widget.training)Positioned(top:8,right:8,child:Material(borderRadius:BorderRadius.circular(8),child:PopupMenuButton<String>(tooltip:'Debug map tools',onSelected:(v){if(v=='gps')simulate(id==null?center:grid.center(id));if(v=='enemy'&&id!=null)seed(id);if(v=='level'&&id!=null&&game.cell(id).owner.isNotEmpty){final t=game.cell(id);t.level=t.level%6+1;widget.changed();}},itemBuilder:(_)=>const [PopupMenuItem(value:'gps',child:Text('GPS hier simulieren')),PopupMenuItem(value:'enemy',child:Text('Gegnerfeld erstellen')),PopupMenuItem(value:'level',child:Text('Gebietslevel ändern'))],icon:const Icon(Icons.bug_report))))
      ]);
      return Column(children:[
      Container(
        key:const ValueKey('mapStatusBar'),
        padding:const EdgeInsets.symmetric(horizontal:8,vertical:2),
        decoration:const BoxDecoration(color:GameStyle.ink,border:Border(bottom:BorderSide(color:GameStyle.rim,width:1))),
        child:Row(children:[
          Expanded(child:Row(children:[
            const Icon(Icons.gps_fixed,color:GameStyle.mint,size:14),
            const SizedBox(width:4),
            Expanded(child:Text(status,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white70,fontSize:11))),
          ])),
          if(space.maxWidth>=700)...[
            const SizedBox(width:6),
            const SizedBox(height:20,child:VerticalDivider(width:1,color:Colors.white24)),
            Expanded(child:Text(widget.training?'ÜBUNGSMODUS':'DACH · LOKALE TESTWELT',textAlign:TextAlign.center,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:GameStyle.mint,fontSize:10,fontWeight:FontWeight.w700,letterSpacing:.5))),
          ],
          const SizedBox(width:4),
          Flexible(child:FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerRight,child:Row(mainAxisSize:MainAxisSize.min,children:[
            Text('Käufe: ${game.freePlotsLeft}/2',style:const TextStyle(color:Colors.white70,fontSize:11)),
            const SizedBox(width:6),
            Text(game.remoteUsed?'Fern: +10':'Fern: 1 frei',style:const TextStyle(color:Colors.white70,fontSize:11)),
            if(game.remoteUsed)const GemArt(size:13),
          ]))),
          const SizedBox(width:4),
          IconButton(key:const ValueKey('mapSearchButton'),tooltip:t(9),onPressed:searching?null:openSearch,
            icon:searching?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2,color:GameStyle.mint)):const Icon(Icons.search,color:Colors.white,size:22),
            style:IconButton.styleFrom(backgroundColor:GameStyle.deep,side:const BorderSide(color:GameStyle.rim),minimumSize:const Size(40,40),padding:EdgeInsets.zero)),
          const SizedBox(width:4),
          IconButton(tooltip:'GPS',onPressed:locating?null:locate,icon:Icon(Icons.my_location,size:21,color:widget.training&&widget.trainingStep==0?GameStyle.ink:Colors.white),
            style:IconButton.styleFrom(backgroundColor:widget.training&&widget.trainingStep==0?GameStyle.gold:GameStyle.teal,minimumSize:const Size(40,40),padding:EdgeInsets.zero)),
        ]),
      ),
      Expanded(child:side&&details!=null?Row(children:[Expanded(child:map),SizedBox(width:space.maxWidth*.48,child:SingleChildScrollView(child:details))]):map),
      if(!side&&details!=null)ConstrainedBox(constraints:BoxConstraints(maxHeight:space.maxHeight*.46),child:SingleChildScrollView(child:details))
      ]);
    });
  }
  Widget propertyPanel(String id,Territory territory)=>Container(key:const ValueKey('propertyPanelV3'),decoration:GameStyle.panel(radius:22),child:Padding(padding:const EdgeInsets.fromLTRB(12,6,12,10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          building(territory,size:82,id:id),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(territory.owner.isEmpty?'Freies Grundstück':Rules.buildings[territory.level-1],style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
            if(territory.owner.isNotEmpty)Text('${territory.owner=='me'?game.nickname:territory.owner} · Level ${territory.level} · ${territory.value} G',style:const TextStyle(fontSize:12)) else Text('${game.plotZone(id)} · Offline-Preiszone',style:const TextStyle(fontSize:12))
          ])),
          if(territory.owner.isNotEmpty&&territory.owner!='me')GestureDetector(onTap:()=>showRival(context,territory.owner),child:FrameAvatar(frames[6],size:42,animate:false)),
          IconButton(onPressed:()=>setState(()=>selected=null),icon:const Icon(Icons.close))
        ]),
        if(territory.owner.isNotEmpty)Wrap(spacing:5,runSpacing:3,children:[
          _territoryStat(Icons.savings_outlined,'+${territory.income.toStringAsFixed(2)} G/h'),
          _territoryStat(Icons.payments_outlined,'Miete ${territory.rent} G'),
          if(game.protected(id))_territoryStat(Icons.shield_outlined,'Geschützt'),
          if(game.busy(id))_territoryStat(Icons.timer_outlined,'Duell aktiv')
        ]),
        if(restriction(id)!=null)Padding(padding:const EdgeInsets.all(8),child:Text('${restriction(id)} · Erwerb und Eroberung gesperrt',style:const TextStyle(color:Colors.orangeAccent,fontWeight:FontWeight.bold))),
        if(!widget.training&&!game.blockedPlots.contains(id))TextButton.icon(onPressed:()async{final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Gefährliches Gebiet lokal sperren?'),content:const Text('Das Grundstück wird auf diesem Gerät für Spielaktionen und Erträge gesperrt. Dies ist keine zentrale Meldung.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Abbrechen')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Lokal sperren'))]));if(ok==true&&mounted){game.blockPlot(id);widget.changed();}},icon:const Icon(Icons.flag_outlined,size:16),label:const Text('Gefährliches Gebiet melden')),
        if(territory.owner.isEmpty&&restriction(id)==null)...[
          if(!widget.training)Text(gps==null?'GPS aktivieren · Eroberungsradius 1 km':'Entfernung: ${const Distance().as(LengthUnit.Meter,gps!,centerFor(id)).round()} m · Radius 1 km',style:const TextStyle(fontSize:11)),
          SizedBox(width:double.infinity,child:GameButton(onPressed:claiming==null?()=>claim(id):null,child:Text(claiming==id?'Erobern · ${remaining}s':'Gebiet erobern'))),
          if(!widget.training||widget.trainingStep>=4)SizedBox(width:double.infinity,child:GameButton(onPressed:claiming==null&&game.freePlotsLeft>0?()=>buyFree(id):null,secondary:true,child:FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisSize:MainAxisSize.min,children:[const Text('Kaufen · '),CurrencyPrice(game.plotPrice(id),master:true),Text(' · ${game.freePlotsLeft}/2')])))),
        ],
        if((!widget.training||widget.guestDemo)&&territory.owner=='me'&&restriction(id)==null)...[
          Wrap(spacing:5,runSpacing:3,children:[
            _territoryStat(Icons.shield_outlined,'${game.heroGarrison(id).length} DEF · ${heroNumber(game.heroStationPower(id).defense)}'),
            _territoryStat(Icons.gavel,'${game.heroReserve(id).length} ATK · ${heroNumber(game.heroStationPower(id).attack)}'),
          ]),
          SizedBox(width:double.infinity,child:OutlinedButton.icon(key:const ValueKey('heroGarrison'),onPressed:!game.canManageStation(id)?null:()=>chooseGarrison(id),icon:const Icon(Icons.shield),label:Text('Garnison verwalten · ${game.heroStationed(id).length}/${heroCapacity(territory.level)}'))),
          Wrap(spacing:6,children:[
            OutlinedButton.icon(onPressed:()=>showHospital(context,game,widget.changed,plot:id),icon:const Icon(Icons.local_hospital_outlined),label:Text('Lazarett L${territory.hospitalLevel}')),
            OutlinedButton.icon(onPressed:game.canManageStation(id)?()=>showReinforcements(context,game,widget.changed,target:id):null,icon:const Icon(Icons.group_add_outlined),label:const Text('Verstärken')),
          ]),
          if(game.strategic&&game.siegeAt(id)!=null)Text('Belagerung · noch ${heroRecoveryLabel(game.siegeAt(id)!.deadline-game.now)}'),
          if(!game.protected(id)&&!game.busy(id))TextButton(onPressed:()=>chooseBotAttack(id),child:const Text('Bot-Angriff testen')),
        ],
        if(territory.owner=='me'&&widget.training&&widget.trainingStep==3&&id==widget.trainingTarget)SizedBox(width:double.infinity,child:FilledButton(style:FilledButton.styleFrom(backgroundColor:Colors.amber,foregroundColor:Colors.black),onPressed:(){if(game.upgrade(id))feedback();widget.changed();},child:const Text('Haus bauen · 100 G'))),
        if(territory.owner=='me'&&!(widget.training&&widget.trainingStep==3&&id==widget.trainingTarget))Row(children:[
          Expanded(child:GameButton(onPressed:()=>ownDetails(id),child:const FittedBox(fit:BoxFit.scaleDown,child:Text('Grundstück & Ausbau')))),
          const SizedBox(width:8),Flexible(child:GameButton(secondary:true,onPressed:()=>showPlotDesigns(context,game,id,widget.changed),child:const FittedBox(fit:BoxFit.scaleDown,child:Text('Design'))))
        ]),
        if(territory.owner.isNotEmpty&&territory.owner!='me'&&restriction(id)==null)...[
          if(!widget.training||widget.guestDemo)...[
            Text('Heldenkarten · ${game.heroDefenders(id).length} gegnerische Karten'),
            SizedBox(width:double.infinity,child:OutlinedButton.icon(
              key:const ValueKey('enemyOverview'),
              onPressed:()=>inspectEnemy(id),icon:const Icon(Icons.visibility_outlined),
              label:const Text('Verteidigung ansehen'),
            )),
            SizedBox(width:double.infinity,child:FilledButton.icon(key:const ValueKey('heroCardAttack'),onPressed:game.canDuel(id,'me',remote:false,verified:verified(id))?()=>chooseCardAttack(id,false):null,icon:const Icon(Icons.style),label:Text(game.strategic?'Angriff ankündigen · 50 G':'Mit Karten angreifen · 50 G'))),
            SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:game.canDuel(id,'me',remote:true,verified:false)&&game.remoteAllowed?()=>chooseCardAttack(id,true):null,icon:const Icon(Icons.public),label:Text('Karten-Fernangriff · ${Rules.remoteCosts[territory.level-1]} G'))),
            if(!game.strategic)const Text('Klassische Minispiel-Duelle',style:TextStyle(fontSize:11)),
          ],
          const SizedBox(height:5),SizedBox(width:double.infinity,child:GameButton(onPressed:!game.busy(id)?()=>buyOffer(id):null,child:Text('Kaufangebot ab ${territory.minimumPrice} G'))),
          if(!game.strategic)Row(children:[
            Expanded(child:GameButton(danger:true,onPressed:game.canDuel(id,'me',remote:false,verified:verified(id))?()=>chooseAttack(id,false):null,child:const Text('Duell · 50 G'))),
            const SizedBox(width:6),Expanded(child:GameButton(danger:true,onPressed:game.canDuel(id,'me',remote:true,verified:false)&&game.remoteAllowed?()=>chooseAttack(id,true):null,child:FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisSize:MainAxisSize.min,children:[Text('Fern · ${Rules.remoteCosts[territory.level-1]} G'),if(game.remoteUsed)...[const Text(' + '),const CurrencyPrice(10)]]))))
          ])
        ]
      ])));
  Widget _territoryStat(IconData icon,String label)=>Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),decoration:BoxDecoration(color:Theme.of(context).colorScheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(8)),child:Row(mainAxisSize:MainAxisSize.min,children:[Icon(icon,size:15),const SizedBox(width:5),Text(label,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:12))]));
}
