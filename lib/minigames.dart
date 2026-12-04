import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'game.dart';

Future<Scores?> playDuel(BuildContext context,int seed,{String title='Eroberungsduell',bool Function()? safe})=>Navigator.of(context).push<Scores>(MaterialPageRoute(builder:(_)=>DuelGames(seed:seed,title:title,safe:safe)));

class DuelGames extends StatefulWidget {
  final int seed; final String title;final bool Function()? safe;
  const DuelGames({super.key,required this.seed,required this.title,this.safe});
  @override State<DuelGames> createState()=>_DuelGamesState();
}
class _DuelGamesState extends State<DuelGames> with SingleTickerProviderStateMixin {
  late final Random random=Random(widget.seed);
  late final List<int> pattern=List.generate(6,(_)=>random.nextInt(4));
  late final int delay=1500+random.nextInt(2500);
  late final double target=.2+random.nextDouble()*.6;
  late final AnimationController indicator=AnimationController(vsync:this,duration:const Duration(milliseconds:1800));
  final watch=Stopwatch();
  Timer? timer,safetyTimer;
  bool closing=false;
  bool safeNow(){if(!mounted||closing)return false;if(widget.safe?.call()!=false)return true;if(mounted&&ModalRoute.of(context)?.isCurrent==true){closing=true;safetyTimer?.cancel();timer?.cancel();indicator.stop();Navigator.pop(context);}return false;}
  @override void initState(){super.initState();if(widget.safe!=null)safetyTimer=Timer.periodic(const Duration(milliseconds:500),(_)=>safeNow());}
  int step=0,phase=0,reaction=10000,memory=0,timing=1000,index=0;
  final entered=<int>[];
  static const colors=[Color(0xff5c9aff),Color(0xffebaa45),Color(0xff49c8a8),Color(0xffb58aff)];
  @override void dispose(){safetyTimer?.cancel();timer?.cancel();indicator.dispose();super.dispose();}
  void begin(){
    if(!safeNow()||phase!=0)return;
    setState(()=>phase=1);
    if(step==0){
      timer=Timer(Duration(milliseconds:delay),(){if(!mounted)return;watch.reset();watch.start();setState(()=>phase=2);timer=Timer(const Duration(seconds:10),(){if(mounted)finishReaction(10000);});});
    }else if(step==1){
      timer=Timer.periodic(const Duration(milliseconds:650),(t){if(!mounted)return;if(index==5){t.cancel();setState(()=>phase=2);timer=Timer(const Duration(seconds:20),(){if(mounted)finishMemory();});}else{setState(()=>index++);}});
    }else{
      indicator.repeat(reverse:true);setState(()=>phase=2);
      timer=Timer(const Duration(seconds:12),(){if(mounted)finishTiming(1000);});
    }
  }
  void finishReaction(int score){if(!safeNow()||step!=0||(phase!=1&&phase!=2))return;timer?.cancel();watch.stop();setState((){reaction=score.clamp(0,10000).toInt();phase=3;});}
  void finishMemory(){if(!safeNow()||step!=1||phase!=2)return;timer?.cancel();setState((){memory=0;for(var i=0;i<min(entered.length,pattern.length);i++){if(entered[i]==pattern[i])memory++;}phase=3;});}
  void finishTiming(int score){if(!safeNow()||step!=2||phase!=2)return;timer?.cancel();indicator.stop();setState((){timing=score;phase=3;});}
  void next(){if(!safeNow()||phase!=3)return;if(step==2){closing=true;safetyTimer?.cancel();Navigator.pop(context,Scores(reaction,memory,timing));return;}setState((){step++;phase=0;});}
  @override Widget build(BuildContext context){
    final title=['REAKTION','GEDÄCHTNIS','TIMING'][step];
    return Scaffold(backgroundColor:const Color(0xff10182c),appBar:AppBar(backgroundColor:const Color(0xff10182c),foregroundColor:Colors.white,title:Text(widget.title)),body:SafeArea(child:Padding(padding:const EdgeInsets.all(22),child:Column(children:[
      LinearProgressIndicator(value:(step+1)/3,color:const Color(0xffeac577),backgroundColor:Colors.white24),
      const SizedBox(height:22),Text('0${step+1} / 03',style:const TextStyle(color:Color(0xffeac577),letterSpacing:3)),
      Text(title,style:const TextStyle(color:Colors.white,fontSize:30,fontWeight:FontWeight.w900)),
      const SizedBox(height:10),Text(['Warte auf Grün. Tippe so schnell wie möglich.','Merke dir sechs Farben in der richtigen Reihenfolge.','Stoppe den Indikator möglichst genau in der Mitte des Zielbereichs.'][step],textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70,fontSize:15)),
      Expanded(child:LayoutBuilder(builder:(context,box)=>SingleChildScrollView(child:ConstrainedBox(constraints:BoxConstraints(minHeight:box.maxHeight),child:Center(child:phase==0?FilledButton(onPressed:begin,child:const Text('Start')):phase==3?Column(mainAxisSize:MainAxisSize.min,children:[
        const Icon(Icons.check_circle_outline,color:Color(0xff49c8a8),size:66),const SizedBox(height:16),Text(step==0?(reaction==10000?'Fehler / Zeitlimit':'$reaction ms'):step==1?'$memory / 6 korrekt':'Abweichung: $timing / 1000',style:const TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.bold))
      ]):step==0?GestureDetector(onTap:()=>finishReaction(phase==1?10000:watch.elapsedMilliseconds),child:AnimatedContainer(duration:const Duration(milliseconds:100),width:double.infinity,height:220,decoration:BoxDecoration(color:phase==1?const Color(0xff9c3543):const Color(0xff15976c),borderRadius:BorderRadius.circular(24)),child:Center(child:Text(phase==1?'WARTEN':'JETZT!',style:const TextStyle(color:Colors.white,fontSize:30,fontWeight:FontWeight.bold))))):step==1?Column(mainAxisSize:MainAxisSize.min,children:[
        if(phase==1)...[Text('${index+1} / 6',style:const TextStyle(color:Colors.white70)),const SizedBox(height:12),Container(width:140,height:140,decoration:BoxDecoration(color:colors[pattern[index]],borderRadius:BorderRadius.circular(22)))],
        if(phase==2)...[Text('${entered.length} / 6',style:const TextStyle(color:Colors.white)),const SizedBox(height:10),Wrap(spacing:8,runSpacing:8,children:List.generate(4,(i)=>GestureDetector(onTap:(){if(!safeNow()||step!=1||phase!=2||entered.length>=pattern.length)return;setState(()=>entered.add(i));if(entered.length==pattern.length)finishMemory();},child:Container(width:100,height:85,decoration:BoxDecoration(color:colors[i],borderRadius:BorderRadius.circular(15))))))]
      ]):Column(mainAxisSize:MainAxisSize.min,children:[
        AnimatedBuilder(animation:indicator,builder:(c,_)=>LayoutBuilder(builder:(c,b)=>Container(height:64,decoration:BoxDecoration(color:Colors.white12,borderRadius:BorderRadius.circular(12)),child:Stack(children:[
          Positioned(left:(target-.065)*b.maxWidth,width:.13*b.maxWidth,top:0,bottom:0,child:Container(color:const Color(0xff49c8a8))),
          Positioned(left:(b.maxWidth-5)*indicator.value,top:0,bottom:0,width:5,child:Container(color:Colors.white))
        ])))),
        const SizedBox(height:22),FilledButton(onPressed:()=>finishTiming(((indicator.value-target).abs()*1000).round()),child:const Text('STOPP'))
      ])))))),
      if(phase==3)SizedBox(width:double.infinity,child:FilledButton(onPressed:next,child:Text(step==2?'Ergebnis speichern':'Nächstes Minispiel')))
    ]))));
  }
}
