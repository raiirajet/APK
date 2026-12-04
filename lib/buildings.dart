import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Six original isometric architectural silhouettes on raised hexagonal parcels.
class BuildingArt extends StatelessWidget {
 final int level;final String skin,roof,facade,light;final double size;
 const BuildingArt(this.level,{super.key,this.skin='',this.roof='',this.facade='',this.light='',this.size=110});
 @override Widget build(BuildContext context)=>RepaintBoundary(child:SizedBox(width:size,height:size,child:skin.isEmpty&&roof.isEmpty&&facade.isEmpty&&light.isEmpty?SvgPicture.asset('assets/game/building_$level.svg',fit:BoxFit.contain):CustomPaint(painter:_CityPainter(level,skin,roof,facade,light))));
}
class _CityPainter extends CustomPainter {
 final int level;final String skin,roof,facade,light;
 _CityPainter(this.level,this.skin,this.roof,this.facade,this.light);
 Color get glass=>switch(skin){'Glas'=>const Color(0xff64c6e2),'Schwarz-Gold'=>const Color(0xff30333e),'Futuristic'=>const Color(0xffb5c8d9),'Luxury'=>const Color(0xffd4b378),'Cyber'=>const Color(0xff7356a5),'Crystal'=>const Color(0xffa4d7f7),_=>const Color(0xff5d9cb2)};
 Color get stone=>facade=='Marble'?const Color(0xfff3e2cd):facade=='Carbon'?const Color(0xff454951):skin.isEmpty?const Color(0xffe8d6b2):glass;
 Color get roofColor=>roof=='Gold'?const Color(0xffffcc55):roof=='Copper'?const Color(0xffbb7050):const Color(0xffb74c39);
 Color get lamp=>light=='Neon'?const Color(0xff55ffe1):light=='Aurora'?const Color(0xffdc9aff):const Color(0xffffdb81);
 Offset iso(double x,double y,double z)=>Offset(64+(x-y)*.82,103+(x+y)*.38-z);
 Path shape(List<Offset> ps){final p=Path()..moveTo(ps.first.dx,ps.first.dy);for(final v in ps.skip(1))p.lineTo(v.dx,v.dy);return p..close();}
 void face(Canvas c,List<Offset> ps,Color a,[Color? b]){final p=shape(ps);final paint=Paint()..color=a;if(b!=null)paint.shader=LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[a,b]).createShader(p.getBounds());c.drawPath(p,paint);c.drawPath(p,Paint()..color=const Color(0xff102d32).withValues(alpha:.6)..style=PaintingStyle.stroke..strokeWidth=.65);}
 Color shade(Color c,double k)=>Color.lerp(c,Colors.black,k)!;
 Color shine(Color c,double k)=>Color.lerp(c,Colors.white,k)!;
 void slab(Canvas c,double x,double y,double w,double d,double z,Color color)=>face(c,[iso(x,y,z),iso(x+w,y,z),iso(x+w,y+d,z),iso(x,y+d,z)],color,shade(color,.17));
 void prism(Canvas c,double x,double y,double w,double d,double z,double h,Color col,{bool windows=true}){
  final a=iso(x,y,z),b=iso(x+w,y,z),e=iso(x+w,y+d,z),f=iso(x,y+d,z),u=Offset(0,-h);
  face(c,[a,a+u,b+u,b],shine(col,.19),col);face(c,[b,b+u,e+u,e],shade(col,.24),shade(col,.4));face(c,[e,e+u,f+u,f],col,shade(col,.17));face(c,[a+u,b+u,e+u,f+u],shine(col,.42),shine(col,.1));
  if(!windows)return;
  final rows=math.max(1,(h/8).floor()),cols=math.max(1,(w/7).floor()),sides=math.max(1,(d/7).floor());
  for(var r=0;r<rows;r++){final zz=z+2+r*h/rows;for(var j=0;j<cols;j++){final xx=x+1+j*w/cols,ww=w/cols*.56;final color=(r+j)%4==0?lamp:const Color(0xff274b59);face(c,[iso(xx,y+d+.05,zz),iso(xx+ww,y+d+.05,zz),iso(xx+ww,y+d+.05,zz+3.4),iso(xx,y+d+.05,zz+3.4)],color,shine(color,.18));}for(var j=0;j<sides;j++){final yy=y+1+j*d/sides,dd=d/sides*.56;final color=(r+j)%5==0?lamp:const Color(0xff20414f);face(c,[iso(x+w+.05,yy,zz),iso(x+w+.05,yy+dd,zz),iso(x+w+.05,yy+dd,zz+3.4),iso(x+w+.05,yy,zz+3.4)],color);}}
 }
 void tree(Canvas c,double x,double y){final p=iso(x,y,1);c.drawLine(p,p-const Offset(0,7),Paint()..color=const Color(0xff754c36)..strokeWidth=2);c.drawOval(Rect.fromCenter(center:p-const Offset(0,9),width:9,height:12),Paint()..shader=const LinearGradient(colors:[Color(0xff9be28a),Color(0xff278460)]).createShader(Rect.fromLTWH(p.dx-5,p.dy-15,10,12))); }
 void gable(Canvas c,double x,double y,double w,double d,double h){prism(c,x,y,w,d,1,h,stone);final z=1+h;face(c,[iso(x-2,y-2,z),iso(x+w/2,y-2,z+13),iso(x+w/2,y+d+2,z+13),iso(x-2,y+d+2,z)],shine(roofColor,.18),roofColor);face(c,[iso(x+w/2,y-2,z+13),iso(x+w+2,y-2,z),iso(x+w+2,y+d+2,z),iso(x+w/2,y+d+2,z+13)],roofColor,shade(roofColor,.3));face(c,[iso(x-2,y+d+2,z),iso(x+w/2,y+d+2,z+13),iso(x+w+2,y+d+2,z)],stone,shade(stone,.2));}
 @override void paint(Canvas c,Size size){
  c.save();c.scale(size.width/128,size.height/128);
  c.drawOval(const Rect.fromLTWH(9,97,110,23),Paint()..color=Colors.black.withValues(alpha:.3)..maskFilter=const MaskFilter.blur(BlurStyle.normal,4));
  final top=<Offset>[iso(-29,-18,0),iso(-18,-29,0),iso(18,-29,0),iso(29,-18,0),iso(29,18,0),iso(18,29,0),iso(-18,29,0),iso(-29,18,0)];
  final bottom=top.map((p)=>p+const Offset(0,5)).toList();face(c,bottom,const Color(0xff284a43));for(var i=0;i<top.length;i++)face(c,[top[i],top[(i+1)%top.length],bottom[(i+1)%top.length],bottom[i]],const Color(0xff375a50));face(c,top,const Color(0xff82ba77),const Color(0xff477c60));
  slab(c,-23,-23,46,46,1,const Color(0xffb5b9a4));
  if(level==1){slab(c,-19,-19,38,38,2,const Color(0xff79a46b));for(final x in [-19.0,19.0])for(final y in [-19.0,19.0]){c.drawLine(iso(x,y,2),iso(x,y,8),Paint()..color=const Color(0xffffdc8b)..strokeWidth=2.4);}slab(c,-4,-4,8,8,3,const Color(0xffefd18a));}
  if(level==2){gable(c,-14,-15,28,26,16);prism(c,7,-11,5,6,17,8,const Color(0xff8c513d),windows:false);slab(c,-3,11,7,12,2,const Color(0xffead7b0));tree(c,-22,18);tree(c,22,15);}
  if(level==3){prism(c,-20,-16,37,31,1,22,stone);prism(c,-19,-15,28,19,23,10,shine(stone,.2));slab(c,-21,-17,41,34,23,const Color(0xffebe0bc));slab(c,-20,15,17,9,2,const Color(0xff5ccdda));face(c,[iso(-19,16,2.2),iso(-4,16,2.2),iso(-4,22,2.2),iso(-19,22,2.2)],const Color(0xff76f4ed),const Color(0xff288eb1));tree(c,23,15);tree(c,20,-19);}
  if(level==4){prism(c,-22,-17,22,34,1,35,stone);prism(c,0,-15,19,30,1,29,shine(stone,.12));for(var j=0;j<4;j++){final z=7+j*7.0;slab(c,-23,13,24,5,z,const Color(0xffd3c7a8));}slab(c,-22,-17,22,34,36,const Color(0xff597d72));tree(c,21,22);}
  if(level==5){prism(c,-21,-18,42,36,1,13,stone);prism(c,-15,-13,30,26,14,49,glass);for(var j=0;j<5;j++){final z=17+j*9.0;c.drawLine(iso(-15,13,z),iso(15,13,z),Paint()..color=shine(glass,.5)..strokeWidth=1);}prism(c,-10,-9,20,18,63,5,shine(glass,.3),windows:false);slab(c,-6,-5,12,10,69,const Color(0xffe5c783));}
  if(level==6){prism(c,-23,-20,46,40,1,12,stone);prism(c,-17,-15,34,30,13,54,glass);prism(c,-12,-10,24,20,67,16,shine(glass,.12));prism(c,-6,-6,12,12,83,8,shine(glass,.35),windows:false);for(final x in [-17.0,17.0]){c.drawLine(iso(x,15,14),iso(x,15,67),Paint()..color=lamp..strokeWidth=1.6);}c.drawLine(iso(0,0,91),iso(0,0,99),Paint()..color=lamp..strokeWidth=2.0);c.drawCircle(iso(0,0,99),2.2,Paint()..color=lamp);}
  c.restore();
 }
 @override bool shouldRepaint(covariant _CityPainter old)=>old.level!=level||old.skin!=skin||old.roof!=roof||old.facade!=facade||old.light!=light;
}
