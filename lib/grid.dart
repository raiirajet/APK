import 'package:h3_flutter/h3_flutter.dart';
import 'package:latlong2/latlong.dart';

class WorldGrid {
  final H3 h3;
  WorldGrid(this.h3);
  static const resolution=10;
  BigInt index(LatLng p,[int res=resolution])=>h3.geoToCell(GeoCoord(lat:p.latitude,lon:p.longitude),res);
  String id(LatLng p)=>index(p).toRadixString(16);
  BigInt parse(String id)=>BigInt.parse(id,radix:16);
  List<LatLng> boundary(BigInt id)=>h3.cellToBoundary(id).map((p)=>LatLng(p.lat,p.lon)).toList();
  LatLng center(String id){final p=h3.cellToGeo(parse(id));return LatLng(p.lat,p.lon);}
  List<BigInt> nearby(LatLng p,int res,int radius)=>h3.gridDisk(index(p,res),radius);
}
