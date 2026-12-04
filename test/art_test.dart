import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conqaro/buildings.dart';
import 'package:conqaro/frames.dart';
import 'package:conqaro/skins.dart';
void main(){
 testWidgets('all six architectural models render with each cosmetic option', (tester) async{
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:Wrap(children:[for(var i=1;i<=6;i++)BuildingArt(i,size:85,skin:'Crystal',roof:'Gold',facade:'Marble',light:'Neon')]))));
  expect(find.byType(BuildingArt),findsNWidgets(6));expect(tester.takeException(),isNull);
 });
 testWidgets('all frame and territory designs paint without error',(tester)async{
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:Wrap(children:[for(final frame in frames)FrameAvatar(frame,size:62,animate:false),for(final skin in skins)SkinPreview(skin,size:54)])))));
  expect(find.byType(FrameAvatar),findsNWidgets(frames.length));expect(find.byType(SkinPreview),findsNWidgets(skins.length));expect(tester.takeException(),isNull);
 });
}
