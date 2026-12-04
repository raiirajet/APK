import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/dach_safety.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/safety.dart';
import 'package:latlong2/latlong.dart';
import 'dart:convert';
void main(){
 const approved='8a1f1234567890f',unknown='8a1f1234567891f';
 final now=DateTime.utc(2026,12,4);
 DachSafetyPack make({String country='CH'})=>DachSafetyPack.parse(jsonEncode({'schema':1,'resolution':10,'source':'reviewed-dach-v1','generated_at':now.toIso8601String(),'expires_at':now.add(const Duration(days:7)).toIso8601String(),'cells':{approved:country}}));
 test('unknown, invalid country, missing and expired packs fail closed',(){
  expect(make().restriction(approved,at:now),isNull);
  expect(make().restriction(unknown,at:now),isNotNull);
  expect(make(country:'FR').restriction(approved,at:now),isNotNull);
  expect(make().restriction(approved,at:now.add(const Duration(days:7))),isNotNull);
  expect(DachSafetyPack.parse('broken').restriction(approved,at:now),isNotNull);
 });
 test('model rejects unapproved plot even without map UI',(){
  final g=Game()..tick();g.gold=10000;g.seed(unknown,owner:'Atlas');g.seed('legacy',owner:'me',level:2);
  g.geographicRestriction=(id)=>make().restriction(id,at:now);
  expect(g.claim(unknown,verified:true),false);
  expect(g.purchaseFreePlot('outside',confirmedPrice:g.plotPrice('outside')),false);
  expect(g.offer(unknown,'me',10000),isNull);
  expect(g.canDuel(unknown,'me',remote:true,verified:false),false);
  expect(g.visit(unknown,'me',verified:true,elapsedMs:30000),0);
  expect(g.upgrade('legacy'),false);
  expect(g.ratePerDayCents,0);
  expect(g.claim(approved,verified:true),true);
 });
 test('uncertainty disk must fit inside plot',(){
  const polygon=[LatLng(47,9),LatLng(47,9.002),LatLng(47.002,9.002),LatLng(47.002,9)];
  expect(SafetyZones.insidePlot(const LatLng(47.001,9.001),polygon,25),true);
  expect(SafetyZones.insidePlot(const LatLng(47.001,9.00001),polygon,25),false);
 });
}
