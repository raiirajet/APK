import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
import 'package:conqaro/safety.dart';
import 'package:latlong2/latlong.dart';
void main(){
 test('movement lock, 30s stop and recent slow evidence',(){
  final g=MovementGuard();final t=DateTime.utc(2026,1,1);const p=LatLng(47,9);
  void fix(int s,double v,{double accuracy=5})=>g.observe(p,at:t.add(Duration(seconds:s)),accuracy:accuracy,speed:v);
  fix(0,0);expect(g.allowed(t),false);fix(5,0);fix(10,0);expect(g.allowed(t.add(const Duration(seconds:10))),true);
  fix(11,12);expect(g.allowed(t.add(const Duration(seconds:11))),false);fix(20,0);fix(30,0);fix(40,0);expect(g.allowed(t.add(const Duration(seconds:40))),false);fix(41,0);expect(g.allowed(t.add(const Duration(seconds:41))),true);
  expect(g.allowed(t.add(const Duration(seconds:52))),false);g.clearFix();expect(g.allowed(t.add(const Duration(seconds:41))),false);
 });
 test('GPS jumps and invalid speed fail closed',(){
  final g=MovementGuard();final t=DateTime.utc(2026,1,1);g.observe(const LatLng(47,9),at:t,accuracy:3,speed:0);g.observe(const LatLng(47.01,9),at:t.add(const Duration(seconds:5)),accuracy:3,speed:0);expect(g.moving(t.add(const Duration(seconds:5))),true);
  g.observe(const LatLng(47.01,9),at:t.add(const Duration(seconds:40)),accuracy:3,speed:-1);expect(g.allowed(t.add(const Duration(seconds:40))),false);
 });
 test('airport buffers and explicit unsafe plot exclusions',(){
  expect(SafetyZones.restriction(const LatLng(47.458056,8.548056)),isNotNull);expect(SafetyZones.restriction(const LatLng(47.437,9.138)),isNull);
  final g=Game()..tick();g.gold=10000;g.blockPlot('a');expect(g.claim('a',verified:true),false);expect(g.purchaseFreePlot('a',confirmedPrice:g.plotPrice('a')),false);g.seed('b');g.blockPlot('b');expect(g.canDuel('b','me',remote:true,verified:false),false);expect(g.offer('b','me',10000),isNull);expect(Game.fromJson(g.toJson()).plotBlocked('a'),true);
 });
 test('no raw visit tokens, duplicates and retention',(){
  var now=DateTime.utc(2026,1,1,12).millisecondsSinceEpoch;var g=Game(clock:()=>now)..tick();g.gold=1000;g.seed('private-cell');
  expect(g.noteVisit('private-cell'),true);expect(g.noteVisit('private-cell'),false);expect(g.visited.single,startsWith('v1:'));g.noteVisit('b');g.noteVisit('c');expect(g.missions.contains('visit'),true);expect(g.visited,isEmpty);
  expect(g.visit('private-cell','me',verified:true,elapsedMs:30000),5);expect(g.rentCooldown.keys.single,startsWith('v1:'));expect(g.history.last.detail,'Mietbesuch');
  g=Game.fromJson(g.toJson(),clock:()=>now);expect(g.visit('private-cell','me',verified:true,elapsedMs:30000),0);now+=Rules.dayMs;g.tick();expect(g.rentCooldown,isEmpty);expect(g.visited,isEmpty);
 });
}
