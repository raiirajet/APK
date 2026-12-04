import 'dart:math' as math;
import 'package:flutter/material.dart';

class TerritorySkin {
  final String name,tier; final Color base,accent; final int style;
  const TerritorySkin(this.name,this.tier,this.base,this.accent,this.style);
}
const skins=<TerritorySkin>[
  TerritorySkin('Ocean','Master',Color(0xff1565e9),Color(0xff8dd7ff),0),
  TerritorySkin('Jade','Master',Color(0xff008c72),Color(0xff95ffd0),0),
  TerritorySkin('Violet','Master',Color(0xff733de5),Color(0xffe0c3ff),0),
  TerritorySkin('Graphite','Master',Color(0xff374151),Color(0xffb5c5d6),1),
  TerritorySkin('Arctic','Epic',Color(0xff007ba5),Color(0xffc4faff),1),
  TerritorySkin('Nebula','Epic',Color(0xff673ab7),Color(0xffff91df),2),
  TerritorySkin('Venom','Epic',Color(0xff307b22),Color(0xffd1ff66),2),
  TerritorySkin('Royal','Legendary',Color(0xff4933a4),Color(0xffffd46b),3),
  TerritorySkin('Aurora','Legendary',Color(0xff007d8d),Color(0xffd5a6ff),3),
];
TerritorySkin skinByName(String name)=>skins.firstWhere((s)=>s.name==name,orElse:()=>skins.first);
class SkinPreview extends StatelessWidget {
  final TerritorySkin skin; final double size;
  const SkinPreview(this.skin,{super.key,this.size=80});
  @override Widget build(BuildContext context)=>SizedBox(width:size,height:size,child:CustomPaint(painter:_SkinPainter(skin)));
}
class _SkinPainter extends CustomPainter {
  final TerritorySkin skin;
  _SkinPainter(this.skin);
  Path hex(Offset c,double r){
    final p=Path();
    for(var i=0;i<6;i++){
      final a=math.pi/3*i-math.pi/2;
      final v=c+Offset(math.cos(a)*r,math.sin(a)*r);
      if(i==0){p.moveTo(v.dx,v.dy);}else{p.lineTo(v.dx,v.dy);}
    }
    return p..close();
  }
  @override void paint(Canvas canvas,Size size){
    final c=size.center(Offset.zero),r=size.shortestSide*.43;
    final p=hex(c,r);
    canvas.drawPath(p,Paint()..color=skin.accent.withValues(alpha:.2)..maskFilter=const MaskFilter.blur(BlurStyle.normal,7));
    canvas.drawPath(p,Paint()..shader=LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[skin.base,skin.accent,skin.base]).createShader(p.getBounds()));
    canvas.save();canvas.clipPath(p);
    if(skin.style>=1){for(double i=-r*2;i<r*2;i+=9){canvas.drawLine(c+Offset(i,-r),c+Offset(i+r*1.4,r),Paint()..color=Colors.white.withValues(alpha:.22)..strokeWidth=1.4);}}
    if(skin.style>=2){for(var i=0;i<6;i++){final a=i*math.pi/3;final q=c+Offset(math.cos(a)*r*.58,math.sin(a)*r*.58);canvas.drawLine(c,q,Paint()..color=skin.accent.withValues(alpha:.55)..strokeWidth=1.5);canvas.drawCircle(q,3.5,Paint()..color=skin.accent);}}
    canvas.restore();
    canvas.drawPath(p,Paint()..color=skin.base..style=PaintingStyle.stroke..strokeWidth=3);
    if(skin.style>=1)canvas.drawPath(hex(c,r*.83),Paint()..color=skin.accent..style=PaintingStyle.stroke..strokeWidth=1.5);
    if(skin.style>=3){canvas.drawPath(hex(c,r*.61),Paint()..color=skin.accent..style=PaintingStyle.stroke..strokeWidth=2);for(var i=0;i<6;i++){final a=i*math.pi/3-math.pi/2;final q=c+Offset(math.cos(a)*r,math.sin(a)*r);canvas.drawCircle(q,3.2,Paint()..color=Colors.white);}}
  }
  @override bool shouldRepaint(covariant _SkinPainter old)=>old.skin!=skin;
}
