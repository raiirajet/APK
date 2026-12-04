import 'dart:convert';
import 'dart:typed_data';
import 'stability.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';

class FrameItem {
  final String name,tier;
  final int price;
  final Color color,accent;
  final IconData icon;
  const FrameItem(this.name,this.tier,this.price,this.color,this.accent,this.icon);
}
const frames=<FrameItem>[
 FrameItem('Silver','Master',300,Color(0xff9ca3af),Colors.white,Icons.circle_outlined),
 FrameItem('Gold','Master',300,Color(0xffd4af37),Colors.amber,Icons.circle_outlined),
 FrameItem('Onyx','Master',300,Colors.black,Colors.grey,Icons.circle_outlined),
 FrameItem('Bronze','Master',300,Color(0xffb87333),Colors.brown,Icons.circle_outlined),
 FrameItem('Platinum','Master',300,Color(0xffd8e5ed),Colors.blueGrey,Icons.circle_outlined),
 FrameItem('Inferno','Epic',150,Colors.deepOrange,Colors.amber,Icons.local_fire_department),
 FrameItem('Frost','Epic',150,Colors.cyan,Colors.white,Icons.ac_unit),
 FrameItem('Thunder','Epic',180,Colors.indigo,Colors.yellow,Icons.bolt),
 FrameItem('Amethyst','Epic',180,Colors.deepPurple,Colors.pinkAccent,Icons.diamond),
 FrameItem('Emerald','Epic',180,Colors.teal,Colors.lightGreen,Icons.auto_awesome),
 FrameItem('Dragon','Legendary',350,Colors.red,Colors.amber,Icons.whatshot),
 FrameItem('Galaxy','Legendary',400,Colors.indigo,Colors.purpleAccent,Icons.stars),
 FrameItem('Black Diamond','Legendary',450,Colors.black,Colors.cyanAccent,Icons.diamond),
 FrameItem('Royal Crown','Legendary',400,Colors.amber,Colors.deepOrange,Icons.workspace_premium),
 FrameItem('Phoenix','Legendary',450,Colors.deepOrange,Colors.pink,Icons.auto_awesome),
];
FrameItem frameByName(String name)=>frames.firstWhere((f)=>f.name==name,orElse:()=>frames.first);
class FrameAvatar extends StatefulWidget {
  final FrameItem item; final double size; final String photo; final bool animate;
  const FrameAvatar(this.item,{super.key,this.size=72,this.photo='',this.animate=true});
  @override State<FrameAvatar> createState()=>_FrameAvatarState();
}
class _FrameAvatarState extends State<FrameAvatar> with SingleTickerProviderStateMixin {
  static final _photos=BoundedCache<String,Uint8List?>(8);
  Uint8List? get photo=>widget.photo.isEmpty||widget.photo.length>400000?null:_photos.get(widget.photo,(){try{return base64Decode(widget.photo);}on FormatException{return null;}});
  late final AnimationController pulse=AnimationController(vsync:this,duration:const Duration(milliseconds:2600));
  bool get moving=>widget.animate&&widget.item.tier!='Master';
  @override void initState(){super.initState();if(moving)pulse.repeat();}
  @override void didUpdateWidget(covariant FrameAvatar old){super.didUpdateWidget(old);if(moving&&!pulse.isAnimating)pulse.repeat();if(!moving&&pulse.isAnimating)pulse.stop();}
  @override void dispose(){pulse.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    final s=widget.size, fancy=widget.item.tier!='Master';
    final aperture=s*(fancy ? 0.60 : 0.76),bytes=photo;
    return RepaintBoundary(child:SizedBox(width:s,height:s,child:Stack(alignment:Alignment.center,children:[
      Container(width:aperture,height:aperture,decoration:BoxDecoration(shape:BoxShape.circle,color:Theme.of(context).colorScheme.surface),child:ClipOval(child:bytes==null?Icon(Icons.person,size:s*.34):Image.memory(bytes,fit:BoxFit.cover,cacheWidth:256,cacheHeight:256,errorBuilder:(_,__,___)=>Icon(Icons.person,size:s*.34)))),
      IgnorePointer(child:CustomPaint(size:Size.square(s),painter:_OrnamentPainter(widget.item,pulse,moving))),
    ])));
  }
}
class _OrnamentPainter extends CustomPainter {
  final FrameItem item;
  final Animation<double> phase;
  final bool moving;
  _OrnamentPainter(this.item,this.phase,this.moving):super(repaint:moving?phase:null);
  Offset at(double r,double a)=>Offset(math.cos(a)*r,math.sin(a)*r);
  Path shape(List<Offset> p){final path=Path()..moveTo(p.first.dx,p.first.dy);for(final v in p.skip(1)){path.lineTo(v.dx,v.dy);}return path..close();}
  void facet(Canvas c,List<Offset> vertices,List<Color> colors){
    final p=shape(vertices);
    c.drawPath(p,Paint()..shader=LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:colors).createShader(p.getBounds()));
    c.drawPath(p,Paint()..color=colors.last.withValues(alpha:.8)..style=PaintingStyle.stroke..strokeWidth=.65);
  }
  void gem(Canvas c,Offset o,double r,Color accent){
    final p=[o+Offset(0,-r),o+Offset(r*.78,0),o+Offset(0,r),o+Offset(-r*.78,0)];
    facet(c,p,[Colors.white,accent,item.color,const Color(0xff10172b)]);
    facet(c,[p[0],p[1],o,p[3]],[Colors.white,accent,item.color]);
    facet(c,[p[1],p[2],o],[accent,item.color,const Color(0xff141c36)]);
    c.drawCircle(o,r*.14,Paint()..color=Colors.white.withValues(alpha:.7));
  }
  @override void paint(Canvas canvas,Size size){
    final scale=size.shortestSide/100;
    if(scale<=0)return;
    canvas.save();canvas.translate(size.width/2,size.height/2);canvas.scale(scale);
    final epic=item.tier!='Master',legend=item.tier=='Legendary';
    final variant=frames.indexOf(item);
    final base=item.color,accent=item.accent;
    final a=(moving?phase.value:0.22)*math.pi*2;
    final shimmer=.5+.5*math.sin(a);
    final radius=epic?34.5:43.0;
    final metal=legend?const Color(0xffc7a16d):base;
    if(epic){
      canvas.drawCircle(Offset.zero,radius+3,Paint()..color=accent.withValues(alpha:.23+.20*shimmer)..style=PaintingStyle.stroke..strokeWidth=8..maskFilter=const MaskFilter.blur(BlurStyle.normal,5));
    }
    final ring=Rect.fromCircle(center:Offset.zero,radius:radius);
    canvas.drawCircle(Offset.zero,radius,Paint()..style=PaintingStyle.stroke..strokeWidth=epic?7:8..shader=SweepGradient(colors:[const Color(0xff10172a),metal,Colors.white,base,accent,const Color(0xff10172a)],transform:GradientRotation(a)).createShader(ring));
    canvas.drawCircle(Offset.zero,radius+3.4,Paint()..style=PaintingStyle.stroke..strokeWidth=1.1..color=metal);
    canvas.drawCircle(Offset.zero,radius-3.7,Paint()..style=PaintingStyle.stroke..strokeWidth=1..color=accent);
    if(!epic){canvas.restore();return;}
    // Different silhouettes, not only different colours.
    if(item.name=='Inferno'||item.name=='Phoenix'||item.name=='Dragon'){
      for(var k=0;k<10;k++){final t=k*math.pi/5;final root=at(32,t-.12);final tip=at(48,t+.18*math.sin(a+k));facet(canvas,[root,at(40,t-.2),tip,at(36,t+.27)],[base,accent,Colors.white,base]);}
    }else if(item.name=='Frost'||item.name=='Amethyst'||item.name=='Black Diamond'){
      for(var k=0;k<6;k++){final t=k*math.pi/3;gem(canvas,at(40,t),legend?8:6,accent);}
    }else if(item.name=='Thunder'){
      for(var k=0;k<4;k++){final t=k*math.pi/2;facet(canvas,[at(31,t-.25),at(48,t-.08),at(39,t+.03),at(47,t+.18),at(32,t+.24)],[base,accent,Colors.white]);}
    }else if(item.name=='Galaxy'){
      for(var k=0;k<3;k++){canvas.drawArc(Rect.fromCircle(center:Offset.zero,radius:43+k*1.5),a+k*2.1,2.2,false,Paint()..color=accent.withValues(alpha:.8)..style=PaintingStyle.stroke..strokeWidth=1.8);}
    }else if(item.name=='Emerald'){
      for(var k=0;k<8;k++){final t=k*math.pi/4;facet(canvas,[at(32,t),at(48,t-.20),at(43,t+.17),at(37,t+.30)],[base,accent,Colors.white,base]);}
    }
    final count=legend?12:8;
    for(var i=0;i<count;i++){
      final angle=i*math.pi*2/count-math.pi/2;
      final outer=legend?47.0:43.5;
      final sweep=(variant%3==0?-.22:.22);
      final root=at(32,angle-.13),tip=at(outer,angle+sweep),side=at(38,angle+.22),mid=at(38,angle);
      facet(canvas,[root,tip,side,mid],[const Color(0xff14223a),base,metal,Colors.white]);
      facet(canvas,[root,mid,side],[base,accent,const Color(0xff263750)]);
      if(legend){
        final wing=[at(34,angle-.19),at(47,angle-.34),at(45,angle-.08),at(37,angle+.09)];
        facet(canvas,wing,[const Color(0xff29304c),metal,Colors.white,accent]);
      }
      if(i%2==0)gem(canvas,at(38,angle),legend?4.5:3.2,accent);
    }
    if(legend){
      for(final sign in [-1,1]){
        final x=sign.toDouble();
        facet(canvas,[Offset(x*4,-35),Offset(x*22,-48),Offset(x*16,-35),Offset(x*9,-31)],[const Color(0xff2d314c),metal,Colors.white,base]);
        facet(canvas,[Offset(x*5,34),Offset(x*25,40),Offset(x*15,46),Offset(x*5,42)],[base,metal,Colors.white,accent]);
      }
      if(variant==13){
        for(var i=-1;i<=1;i++)facet(canvas,[Offset(i*7-4,-37),Offset(i*7,-49),Offset(i*7+4,-37)],[metal,Colors.white,accent]);
      }
      if(variant==11){
        canvas.drawArc(Rect.fromCircle(center:Offset.zero,radius:44),a,1.15,false,Paint()..color=accent..style=PaintingStyle.stroke..strokeWidth=2);
      }
      if(variant==10||variant==14){
        for(final sign in [-1,1])facet(canvas,[Offset(sign*29.0,23),Offset(sign*48.0,8),Offset(sign*38.0,30),Offset(sign*20.0,39)],[base,metal,accent,Colors.white]);
      }
    }
    if(legend){for(var i=0;i<16;i++){final angle=i*math.pi/8+a;canvas.drawArc(Rect.fromCircle(center:Offset.zero,radius:46),angle,.12,false,Paint()..color=accent.withValues(alpha:.35+.5*shimmer)..strokeWidth=1.5..style=PaintingStyle.stroke);}}else{for(var i=0;i<4;i++){final angle=a+i*math.pi/2;canvas.drawArc(Rect.fromCircle(center:Offset.zero,radius:41),angle,.45,false,Paint()..color=accent.withValues(alpha:.65)..strokeWidth=1.2..style=PaintingStyle.stroke);}}
    gem(canvas,const Offset(0,-38),legend?10:7,accent);
    if(legend)gem(canvas,const Offset(0,38),8,accent);
    final dots=legend?8:4;
    for(var i=0;i<dots;i++){
      final angle=i*math.pi*2/dots+a;
      final p=at(44+2*math.sin(angle*3),angle);
      final opacity=.35+.6*(.5+.5*math.sin(angle+a));
      canvas.drawCircle(p,legend?1.4:1,Paint()..color=accent.withValues(alpha:opacity));
      canvas.drawCircle(p,.55,Paint()..color=Colors.white.withValues(alpha:opacity));
    }
    canvas.restore();
  }
  @override bool shouldRepaint(covariant _OrnamentPainter old)=>old.item!=item||old.moving!=moving;
}
