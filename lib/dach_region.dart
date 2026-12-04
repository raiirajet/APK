import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

/// Administrative play-region only; not a certification of physical safety.
class DachRegion {
 final List<_RegionPolygon> _polygons;
 DachRegion._(this._polygons);
 factory DachRegion.parse(String raw){
  try{
   final data=jsonDecode(raw) as Map<String,dynamic>;
   if(data['schema']!=1)return DachRegion._([]);
   final polygons=(data['polygons'] as List).map((v)=>_RegionPolygon(
      (v['bounds'] as List).map((n)=>(n as num).toDouble()).toList(),
      (v['rings'] as List).map((r)=>(r as List).map((p)=>LatLng((p[1] as num).toDouble(),(p[0] as num).toDouble())).toList()).toList())).toList();
   if(polygons.any((p)=>p.bounds.length!=4||p.rings.isEmpty||p.rings.any((r)=>r.length<4)))return DachRegion._([]);
   return DachRegion._(polygons);
  }catch(_){return DachRegion._([]);}
 }
 static Future<DachRegion> load(AssetBundle bundle)async{
  try{return DachRegion.parse(await bundle.loadString('assets/game/dach_region.json'));}
  catch(_){return DachRegion._([]);}
 }
 bool contains(LatLng point)=>_polygons.any((p)=>p.contains(point));
 bool containsPlot(LatLng center,List<LatLng> vertices){
  if(vertices.length<3||!contains(center))return false;
  // Test each vertex and each edge midpoint conservatively near the border.
  for(var i=0;i<vertices.length;i++){
   final a=vertices[i],b=vertices[(i+1)%vertices.length];
   if(!contains(a)||!contains(LatLng((a.latitude+b.latitude)/2,(a.longitude+b.longitude)/2)))return false;
  }
  return true;
 }
}
class _RegionPolygon{
 final List<double> bounds;
 final List<List<LatLng>> rings;
 _RegionPolygon(this.bounds,this.rings);
 bool contains(LatLng p){
  if(p.longitude<bounds[0]||p.longitude>bounds[2]||p.latitude<bounds[1]||p.latitude>bounds[3])return false;
  return inside(p,rings.first)&&!rings.skip(1).any((r)=>inside(p,r));
 }
 static bool inside(LatLng p,List<LatLng> ring){
  var result=false;
  for(var i=0,j=ring.length-1;i<ring.length;j=i++){
   final a=ring[i],b=ring[j];
   if((a.latitude>p.latitude)!=(b.latitude>p.latitude)&&p.longitude<(b.longitude-a.longitude)*(p.latitude-a.latitude)/(b.latitude-a.latitude)+a.longitude)result=!result;
  }
  return result;
 }
}
