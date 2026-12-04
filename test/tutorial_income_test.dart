import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/game.dart';
void main(){
 test('tutorial and defense profile persist',(){
  final g=Game()..tutorialSeen=true..defenseProfile=const Scores(220,5,25);
  final restored=Game.fromJson(g.toJson());expect(restored.tutorialSeen,true);expect(restored.defenseProfile!.reaction,220);
 });
 test('diamond package prices and remote prices',(){
  expect(Rules.diamondPackages,{50:200,150:500,250:800,500:1500});
  expect(Rules.remoteCosts,[100,250,500,1000,2500,5000]);
 });
}
