import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'heroes.dart';
import 'military_ui.dart';

String battleValue(double n)=>n.toStringAsFixed(n==n.roundToDouble()?0:2);

Future<void> showBattleReplay(BuildContext context,BattleReplay replay)=>
  Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>BattleScene(replay:replay)));

class BattleScene extends StatefulWidget{
  final BattleReplay replay;
  const BattleScene({super.key,required this.replay});
  @override State<BattleScene> createState()=>_BattleSceneState();
}
class _BattleSceneState extends State<BattleScene> with SingleTickerProviderStateMixin {
  late final AnimationController animation;
  bool initialized=false;
  final scroll=ScrollController();
  @override void initState(){
    super.initState();
    animation=AnimationController(vsync:this,duration:const Duration(milliseconds:6200));
  }
  @override void didChangeDependencies(){
    super.didChangeDependencies();
    if(!initialized){
      initialized=true;
      if(MediaQuery.of(context).disableAnimations){animation.value=1;}else{animation.forward();}
    }
  }
  @override void dispose(){animation.dispose();scroll.dispose();super.dispose();}
  void replay(){if(scroll.hasClients)scroll.jumpTo(0);if(MediaQuery.of(context).disableAnimations){animation.value=1;}else{animation.forward(from:0);}}
  @override Widget build(BuildContext context){
    final r=widget.replay;
    return Scaffold(backgroundColor:const Color(0xff0b1d19),
      appBar:AppBar(backgroundColor:const Color(0xff102720),foregroundColor:Colors.white,
        title:Text(r.practice?'Übungsschlacht':'Schlachtfeld'),
        actions:[TextButton(key:const ValueKey('skipBattle'),onPressed:()=>animation.value=1,child:const Text('Überspringen',style:TextStyle(color:Color(0xffe5cb8a))))]),
      body:SafeArea(child:AnimatedBuilder(animation:animation,builder:(context,_){
        final t=animation.value;
        final finished=t>=1;
        final phase=t<.23?'Aufstellung':t<.45?'Vormarsch':t<.80?'Kampf':t<1?'Entscheidung':r.won?'Sieg':'Niederlage';
        return ListView(key:const ValueKey('battleScroll'),controller:scroll,padding:const EdgeInsets.all(12),children:[
          Center(child:Text(phase.toUpperCase(),key:const ValueKey('battlePhase'),style:const TextStyle(color:Color(0xffe5cb8a),fontWeight:FontWeight.bold,letterSpacing:2))),
          const SizedBox(height:8),
          PowerComparison(battle:r.result,attackCount:r.attackers.length,defenseCount:r.defenders.length,
            playerAttacks:r.playerAttacks,attackTitle:r.playerAttacks?'Dein Angriff':r.opponent,
            defenseTitle:r.playerAttacks?r.opponent:'Deine Verteidigung',showOutcome:finished,forceDark:true,
            progress:(t*4).clamp(0.0,1.0).toDouble(),breakdown:finished?r.breakdown:null),          const SizedBox(height:8),
          LayoutBuilder(builder:(context,box){
            final height=(box.maxWidth*(finished ? .50 : 1.08)).clamp(finished?160.0:280.0,finished?250.0:460.0).toDouble();
            return SizedBox(height:height,child:BattleField(replay:r,t:t));
          }),
          const SizedBox(height:8),
          LinearProgressIndicator(value:t,color:const Color(0xffe5cb8a),backgroundColor:const Color(0xff2d4940)),
          const SizedBox(height:8),
          if(!finished)const Text('Visualisierung des bereits berechneten Kampfs · keine zusätzlichen Spielaktionen.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white70,fontSize:12)),
          if(finished)...[
            BattleResultPanel(replay:r),
            const SizedBox(height:8),
            Row(children:[
              Expanded(child:OutlinedButton.icon(key:const ValueKey('replayBattle'),onPressed:replay,icon:const Icon(Icons.replay),label:const Text('Wiederholen'),style:OutlinedButton.styleFrom(foregroundColor:const Color(0xffe5cb8a)))),
              const SizedBox(width:8),
              Expanded(child:FilledButton(key:const ValueKey('closeBattle'),onPressed:()=>Navigator.pop(context),child:Text(r.practice?'Zur Übung':'Zurück'))),
            ]),
          ],
        ]);
      })),
    );
  }
}
class PowerReadout extends StatelessWidget{
  final String title,suffix;
  final double amount,progress,maximum;
  final Color color;
  const PowerReadout({super.key,required this.title,required this.suffix,required this.amount,required this.progress,required this.maximum,required this.color});
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(title,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white70,fontSize:10,fontWeight:FontWeight.bold)),
    FittedBox(fit:BoxFit.scaleDown,child:Text('${battleValue(amount*progress)} $suffix',style:TextStyle(color:color,fontSize:23,fontWeight:FontWeight.w800))),
    LinearProgressIndicator(value:(amount*progress/maximum).clamp(0.0,1.0).toDouble(),color:color,backgroundColor:const Color(0xff2d4940)),
  ]);
}

double _pulse(double t,double phase)=>math.sin(math.pi*((t-phase)/.24).clamp(0.0,1.0));
class _FighterPose{
  final BattleFigure unit;
  final bool left;
  final Offset point;
  final double size,hit;
  const _FighterPose(this.unit,this.left,this.point,this.size,this.hit);
}
List<_FighterPose> _formation(List<BattleFigure> units,bool left,Size size,double t){
  if(units.isEmpty)return [];
  final cols=units.length<=3?1:units.length<=8?2:units.length<=12?3:4;
  final rows=(units.length/cols).ceil();
  final stepX=size.width*.40/cols;
  final stepY=size.height*.66/rows;
  final sprite=math.min(stepX*.96,stepY*1.40).clamp(20.0,100.0).toDouble();
  final advance=((t-.18)/.24).clamp(0.0,1.0).toDouble();
  final retreat=((t-.82)/.18).clamp(0.0,1.0).toDouble();
  return List.generate(units.length,(i){
    final u=units[i];
    final col=i%cols,row=i~/cols;
    final hit=_pulse(t,.40+(i%3)*.055);
    final melee=switch(u.kind.classId){'rider'=>.055,'assassin'=>.08,'sword'=>.035,'paladin'=>.025,_=>.0};
    final direction=left?1.0:-1.0;
    final x=(left ? .04 : .56)*size.width+stepX*(col+.5)+direction*size.width*(.025*advance+melee*hit-.02*retreat);
    final y=size.height*.23+stepY*(row+.5)-sprite*.07*hit;
    return _FighterPose(u,left,Offset(x,y),sprite,hit);
  });
}
class BattleField extends StatelessWidget{
  final BattleReplay replay;
  final double t;
  const BattleField({super.key,required this.replay,required this.t});
  @override Widget build(BuildContext context)=>ClipRRect(borderRadius:BorderRadius.circular(14),child:LayoutBuilder(builder:(context,box){
    final size=Size(box.maxWidth,box.maxHeight);
    final left=_formation(replay.attackers,true,size,t),right=_formation(replay.defenders,false,size,t);
    final poses=[...left,...right]..sort((a,b)=>a.point.dy.compareTo(b.point.dy));
    return Stack(clipBehavior:Clip.hardEdge,children:[
      Positioned.fill(child:CustomPaint(painter:_TerrainPainter())),
      for(final p in poses)Positioned(
        left:p.point.dx-p.size/2,top:p.point.dy-p.size*.80,width:p.size,height:p.size,
        child:BattleSprite(key:ValueKey('battleFigure-${p.left}-${p.unit.id}'),pose:p,t:t)),
      Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_EffectsPainter(left,right,t)))),
      if(left.isEmpty||right.isEmpty)Positioned(top:10,left:8,right:8,child:Text(left.isEmpty?'Keine Angreifer':'Keine Verteidiger',textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70,fontSize:12))),
      if(t>=.92)Positioned(top:8,left:8,right:8,child:Center(child:Container(
        padding:const EdgeInsets.symmetric(horizontal:18,vertical:7),
        decoration:BoxDecoration(color:const Color(0xe810211d),borderRadius:BorderRadius.circular(20),border:Border.all(color:replay.won?const Color(0xffe5cb8a):const Color(0xffe99583))),
        child:Text(replay.won?'SIEG':'NIEDERLAGE',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:2,color:replay.won?const Color(0xffe5cb8a):const Color(0xffe99583))),
      ))),
    ]);
  }));
}
class BattleSprite extends StatelessWidget{
  final _FighterPose pose;
  final double t;
  const BattleSprite({super.key,required this.pose,required this.t});
  @override Widget build(BuildContext context){
    final u=pose.unit;
    final injured=u.wounded&&t>=.80;
    final asset='assets/game/hero_${u.kind.classId}.webp';
    return Semantics(label:'${u.kind.title}, Level ${u.level}${injured?', verwundet':''}',child:Stack(alignment:Alignment.bottomCenter,children:[
      Positioned(bottom:1,child:Container(width:pose.size*.70,height:pose.size*.13,decoration:BoxDecoration(color:const Color(0x99101a15),borderRadius:BorderRadius.circular(30),boxShadow:const [BoxShadow(color:Colors.black38,blurRadius:7,spreadRadius:2)],border:Border.all(color:pose.left?const Color(0xffe7a884):const Color(0xff90c7ef),width:1)))),
      Positioned.fill(bottom:3,child:Opacity(opacity:injured ? .46 : 1,child:Transform.rotate(angle:injured ? (pose.left ? -.16 : .16) : 0,
        child:Image.asset(asset,fit:BoxFit.contain,alignment:Alignment.bottomCenter,errorBuilder:(_,__,___)=>Icon(Icons.shield,color:pose.left?Colors.orangeAccent:Colors.lightBlueAccent))))),
      if(injured)const Positioned(top:0,right:0,child:Icon(Icons.local_hospital,color:Color(0xffffb9a8),size:15)),
    ]));
  }
}
class _TerrainPainter extends CustomPainter{
  @override void paint(Canvas c,Size s){
    final rect=Offset.zero&s;
    c.drawRect(rect,Paint()..shader=const LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Color(0xff233d39),Color(0xff52715a),Color(0xff24372a)]).createShader(rect));
    final hill=Path()..moveTo(0,s.height*.31)..lineTo(s.width*.17,s.height*.13)..lineTo(s.width*.32,s.height*.30)..lineTo(s.width*.53,s.height*.10)..lineTo(s.width*.76,s.height*.26)..lineTo(s.width,s.height*.15)..lineTo(s.width,s.height*.40)..lineTo(0,s.height*.40)..close();
    c.drawPath(hill,Paint()..color=const Color(0xff3c5548));
    // Layered landscape, an irregular dirt road, weathered stone wall and seeded grass.
    final road=Path()..moveTo(s.width*.35,s.height*.35)..cubicTo(s.width*.47,s.height*.50,s.width*.25,s.height*.72,s.width*.08,s.height)
      ..lineTo(s.width*.90,s.height)..cubicTo(s.width*.65,s.height*.75,s.width*.60,s.height*.50,s.width*.65,s.height*.35)..close();
    c.drawPath(road,Paint()..shader=LinearGradient(colors:const [Color(0xff76775a),Color(0xff51563d)],begin:Alignment.topCenter,end:Alignment.bottomCenter).createShader(rect));
    final wallY=s.height*.30;
    for(var i=0;i<12;i++){
      final x=s.width*i/12,w=s.width/12;
      c.drawRect(Rect.fromLTWH(x,wallY,w-1,s.height*.075),Paint()..color=Color.lerp(const Color(0xff4b564a),const Color(0xff899080),(i%3)*.25)!);
      if(i%2==0)c.drawRect(Rect.fromLTWH(x,wallY-s.height*.025,w*.72,s.height*.035),Paint()..color=const Color(0xff788072));
      c.drawLine(Offset(x,wallY+s.height*.04),Offset(x+w,wallY+s.height*.04),Paint()..color=const Color(0xff414c40));
    }
    for(final x in [s.width*.08,s.width*.92]){
      c.drawLine(Offset(x,wallY),Offset(x,wallY-s.height*.16),Paint()..color=const Color(0xffb9a383)..strokeWidth=2);
      final flag=Path()..moveTo(x,wallY-s.height*.16)..lineTo(x+s.width*.075,wallY-s.height*.13)..lineTo(x,wallY-s.height*.095)..close();
      c.drawPath(flag,Paint()..color=x<s.width*.5?const Color(0xffa96143):const Color(0xff537d94));
    }
    for(var i=0;i<160;i++){
      final x=((i*71+19)%103)/103*s.width,y=(.42+((i*43)%53)/100)*s.height;
      if(road.contains(Offset(x,y))){c.drawOval(Rect.fromLTWH(x,y,2+(i%3),1.2),Paint()..color=const Color(0x446a5740));}else{c.drawLine(Offset(x,y),Offset(x+3,y-4),Paint()..color=const Color(0x887e9a65)..strokeWidth=1);}
    }

  }
  @override bool shouldRepaint(covariant _TerrainPainter old)=>false;
}
class _EffectsPainter extends CustomPainter{
  final List<_FighterPose> left,right;
  final double t;
  _EffectsPainter(this.left,this.right,this.t);
  @override void paint(Canvas canvas,Size size){
    if(t<.40||t>.80)return;
    void effects(List<_FighterPose> from,List<_FighterPose> to){
      for(var i=0;i<from.length;i++){
        final p=from[i];final power=p.hit;
        if(power<=.02)continue;
        final center=p.point-Offset(0,p.size*.32);
        final target=to.isEmpty?Offset(size.width*.5,center.dy):to[i%to.length].point-Offset(0,to[i%to.length].size*.32);
        final f=((t-.40-(i%3)*.055)/.24).clamp(0.0,1.0).toDouble();
        final end=Offset.lerp(center,target,f)!;
        final color=switch(p.unit.kind.classId){
          'mage'=>const Color(0xffd7a4ff),'archer'=>const Color(0xffead4a0),'guard'=>const Color(0xff9bd1ff),
          'paladin'=>const Color(0xffffe7a2),'commander'=>const Color(0xffe3c17c),'assassin'=>const Color(0xffbf9fea),
          _=>const Color(0xfff0b99b),
        };
        final paint=Paint()..color=color.withValues(alpha:power*.85)..strokeWidth=2.0..strokeCap=StrokeCap.round;
        switch(p.unit.kind.classId){
          case 'mage':
            canvas.drawCircle(end,4+power*5,paint);
            canvas.drawCircle(end,9+power*7,Paint()..color=color.withValues(alpha:power*.18));
            break;
          case 'archer':
            canvas.drawLine(Offset.lerp(center,end,.68)!,end,paint);
            canvas.drawCircle(end,2,paint);
            break;
          case 'guard':
            paint.style=PaintingStyle.stroke;
            canvas.drawCircle(center,p.size*.32+power*5,paint);
            break;
          case 'paladin':
            paint.style=PaintingStyle.stroke;
            canvas.drawCircle(center,p.size*.27+power*7,paint);
            canvas.drawLine(center-const Offset(0,9),center+const Offset(0,9),paint);
            canvas.drawLine(center-const Offset(5,0),center+const Offset(5,0),paint);
            break;
          case 'commander':
            paint.style=PaintingStyle.stroke;
            canvas.drawCircle(center,p.size*.32+power*12,paint);
            final flag=Path()..moveTo(center.dx,center.dy-16)..lineTo(center.dx+13,center.dy-12)..lineTo(center.dx,center.dy-7);
            paint.style=PaintingStyle.fill;canvas.drawPath(flag,paint);
            break;
          case 'rider':
          case 'assassin':
            canvas.drawLine(center-Offset(p.left?16:-16,4),center,paint);
            canvas.drawLine(center-Offset(p.left?12:-12,-4),center+Offset(p.left?5:-5,-4),paint);
            break;
          default:
            paint.style=PaintingStyle.stroke;paint.strokeWidth=3;
            canvas.drawArc(Rect.fromCenter(center:center+Offset(p.left?8:-8,0),width:25,height:29),p.left?-1.1:1.9,1.8,false,paint);
        }
      }
    }
    effects(left,right);effects(right,left);
  }
  @override bool shouldRepaint(covariant _EffectsPainter old)=>old.t!=t||old.left!=left||old.right!=right;
}
class BattleResultPanel extends StatelessWidget{
  final BattleReplay replay;
  const BattleResultPanel({super.key,required this.replay});
  @override Widget build(BuildContext context){
    final r=replay;
    final color=r.won?const Color(0xffe5cb8a):const Color(0xffe99583);
    Widget line(String label,String value)=>Padding(padding:const EdgeInsets.symmetric(vertical:3),child:Row(children:[
      Expanded(child:Text(label,style:const TextStyle(color:Colors.white70,fontSize:13))),
      Text(value,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),
    ]));
    return Container(key:const ValueKey('battleResult'),padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:const Color(0xff16362b),borderRadius:BorderRadius.circular(12),border:Border.all(color:color)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Icon(r.won?Icons.emoji_events:Icons.shield_outlined,color:color),const SizedBox(width:8),Expanded(child:Text(r.won?'Sieg!':'Niederlage',style:TextStyle(color:color,fontSize:24,fontWeight:FontWeight.bold)))]),
      Text(r.outcome,style:const TextStyle(color:Colors.white)),
      const Divider(color:Colors.white24),
      Wrap(spacing:8,runSpacing:8,children:[
        ResultMetric(icon:Icons.favorite_outline,label:'Unverletzt',value:'${(r.playerAttacks?r.attackers:r.defenders).length-r.wounded}/${(r.playerAttacks?r.attackers:r.defenders).length}'),
        ResultMetric(icon:Icons.star_outline,label:'Erfahrung',value:'+${r.xp} XP'),
        if(r.buildingLevelAfter!=null)...[
          ResultMetric(icon:Icons.fort,label:'Erobert',value:'Gebäude L${r.buildingLevelAfter}'),
          const ResultMetric(icon:Icons.shield_outlined,label:'Gebietsschutz',value:'24 Std.'),
        ],
      ]),
      const Divider(color:Colors.white24),
      const Text('Finanzielle Abrechnung',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),
      line('Angriffskosten','${r.cost} Gold'),
      if(r.diamonds>0)line('Diamanten','${r.diamonds}'),
      line('Siegprämie','+${r.reward} Gold'),
      line('Nettoausgaben','${r.cost-r.reward} Gold'),
      line('Eigene Verwundete','${r.wounded}'),
      if(r.practice)const Text('Übung: keine Kosten, Verletzungen oder Besitzänderungen.',style:TextStyle(color:Colors.white70)),
      if(r.result.attack==r.result.defense)const Text('Gleichstand: Die Verteidigung gewinnt.',style:TextStyle(color:Colors.white70)),
    ]));
  }
}
