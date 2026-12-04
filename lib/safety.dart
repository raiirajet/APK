import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import 'game.dart' show Rules;

/// Conservative local movement gate. No location trail: only the last fix,
/// a stationary interval and a temporary movement lock are held in RAM.
class MovementGuard {
 static const speedLimit=2.8; // m/s, approx. 10 km/h
 static const stationaryWait=Duration(seconds:10);
 static const vehicleWait=Duration(seconds:30);
 static const freshness=Duration(seconds:10);
 final Duration vehicleCooldown;
 final double limit;
 MovementGuard({this.vehicleCooldown=vehicleWait,this.limit=speedLimit});
 LatLng? _last;
 DateTime? _at,_slowSince,_lockedUntil;
 double _accuracy=999;
 int violations=0;
 void clearFix(){_last=null;_at=null;_slowSince=null;_accuracy=999;violations++;}
 void observe(LatLng p,{required DateTime at,required double accuracy,required double speed}){
  if(_at!=null&&!at.isAfter(_at!))return;
  if(!accuracy.isFinite||accuracy<0||accuracy>20||!p.latitude.isFinite||!p.longitude.isFinite||p.latitude.abs()>90||p.longitude.abs()>180){clearFix();return;}
  final old=_last,oldAt=_at,oldAcc=_accuracy;
  final dt=oldAt==null?0:at.difference(oldAt).inMilliseconds/1000;
  final inferred=old!=null&&dt>=1&&dt<=15?math.max(0.0,const Distance().as(LengthUnit.Meter,old,p)-oldAcc-accuracy)/dt:0.0;
  _last=p;_at=at;_accuracy=accuracy;
  if((speed.isFinite&&speed>=limit)||inferred>=limit){_lockedUntil=at.add(vehicleCooldown);_slowSince=null;violations++;return;}
  if(!speed.isFinite||speed<0){_slowSince=null;violations++;return;}
  if(dt>freshness.inSeconds)_slowSince=null;
  _slowSince??=at;
 }
 bool moving(DateTime now)=>_lockedUntil!=null&&now.isBefore(_lockedUntil!);
 bool allowed(DateTime now)=>_at!=null&&_slowSince!=null&&!now.isBefore(_at!)&&now.difference(_at!)<=freshness&&!moving(now)&&_at!.difference(_slowSince!)>=stationaryWait;
 String reason(DateTime now)=>moving(now)?'Fahrmodus: Eroberungen gesperrt. Nach dem Anhalten mindestens ${vehicleCooldown.inSeconds} Sekunden warten.':'Für Eroberungen: aktuelles GPS und mindestens 10 Sekunden langsame Bewegung oder Stillstand erforderlich.';
}
/// Approximate conservative buffers, not official restricted area boundaries.
/// Coordinates: OurAirports LSZH, LSZB, LFSB; IVAO Switzerland LSGG.
class SafetyZones {
 static bool withinCaptureRadius(LatLng gps,LatLng target,double accuracy){
  if(!accuracy.isFinite||accuracy<0||accuracy>20)return false;
  bool valid(LatLng p)=>p.latitude.isFinite&&p.longitude.isFinite&&p.latitude.abs()<=90&&p.longitude.abs()<=180;
  if(!valid(gps)||!valid(target))return false;
  // Conservative: the uncertainty radius must also fit inside the 1 km limit.
  return const Distance().as(LengthUnit.Meter,gps,target)+accuracy<=Rules.captureRadiusMeters;
 }
 // Require the entire GPS uncertainty disk to fit inside the selected hexagon.
 // Local projection is used only for small resolution-10 cells.
 static bool insidePlot(LatLng p,List<LatLng> boundary,double radius){
  if(boundary.length<3||!radius.isFinite||radius<0||!p.latitude.isFinite||!p.longitude.isFinite)return false;
  final scale=111000.0;final lonScale=scale*math.cos(p.latitude*math.pi/180);
  final points=boundary.map((v)=>(x:(v.longitude-p.longitude)*lonScale,y:(v.latitude-p.latitude)*scale)).toList();
  var inside=false;
  for(var i=0,j=points.length-1;i<points.length;j=i++){
   final a=points[j],b=points[i];final dx=b.x-a.x,dy=b.y-a.y;
   final len=dx*dx+dy*dy;if(len<=0)return false;
   final t=(-(a.x*dx+a.y*dy)/len).clamp(0.0,1.0);
   final x=a.x+t*dx,y=a.y+t*dy;
   if(x*x+y*y<=radius*radius)return false;
   if((a.y>0)!=(b.y>0)&&a.x+(b.x-a.x)*(-a.y)/(b.y-a.y)>0)inside=!inside;
  }
  return inside;
 }
 static const airports=<({String name,double lat,double lon,double radius})>[
 (name:'Flughafen Zürich',lat:47.458056,lon:8.548056,radius:2800),
 (name:'Flughafen Genf',lat:46.238333,lon:6.108333,radius:2400),
 (name:'Flughafen Bern',lat:46.912736,lon:7.498819,radius:1600),
 (name:'EuroAirport Basel',lat:47.600680,lon:7.521117,radius:2400),
 ];
 static String? restriction(LatLng p,{double buffer=0}){
  for(final site in airports){if(const Distance().as(LengthUnit.Meter,p,LatLng(site.lat,site.lon))<=site.radius+buffer)return site.name;}
  return null;
 }
 static String? forPlot(LatLng center,List<LatLng> boundary){
  // Conservative cover of the complete plot, including its edges.
  double extent=0;for(final p in boundary){extent=math.max(extent,const Distance().as(LengthUnit.Meter,center,p));}
  return restriction(center,buffer:extent);
 }
}
