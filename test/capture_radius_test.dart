import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:conqaro/safety.dart';
import 'package:conqaro/dach_region.dart';
void main(){
 test('one km radius includes nearby cells, excludes beyond radius and uncertainty',(){
  const p=LatLng(47,9);
  expect(SafetyZones.withinCaptureRadius(p,const LatLng(47.005,9),5),true);
  expect(SafetyZones.withinCaptureRadius(p,const LatLng(47.010,9),5),false);
  expect(SafetyZones.withinCaptureRadius(p,p,21),false);
  expect(SafetyZones.withinCaptureRadius(p,const LatLng(double.nan,9),0),false);
  const nearEdge=LatLng(47.0089,9);
  expect(SafetyZones.withinCaptureRadius(p,nearEdge,0),true);
  expect(SafetyZones.withinCaptureRadius(p,nearEdge,20),false);
 });
 test('administrative border and holes remain restricted',(){
  final region=DachRegion.parse('{"schema":1,"polygons":[{"bounds":[8,46,10,48],"rings":[[[8,46],[10,46],[10,48],[8,48],[8,46]],[[8.5,46.5],[9,46.5],[9,47],[8.5,47],[8.5,46.5]]]}]}');
  expect(region.contains(const LatLng(47.5,9.5)),true);
  expect(region.contains(const LatLng(46.8,8.8)),false);
  expect(region.contains(const LatLng(49,9)),false);
  expect(region.containsPlot(const LatLng(47.9,9.5),const [LatLng(47.8,9.4),LatLng(47.8,9.6),LatLng(48.1,9.5)]),false);
  expect(DachRegion.parse('bad').contains(const LatLng(47,9)),false);
 });
}
