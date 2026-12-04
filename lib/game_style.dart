import 'package:flutter/material.dart';
import 'premium.dart';
import 'game_assets.dart';
class GameStyle {
 static const ink=Color(0xff031c1a),deep=Color(0xff07312b),teal=Color(0xff08795e),mint=Color(0xff76f1d7),gold=Color(0xffffd271),rim=Color(0xffb7832e);
 static BoxDecoration panel({double radius=18,Color? accent})=>BoxDecoration(borderRadius:BorderRadius.circular(radius),gradient:const LinearGradient(colors:[Color(0xff0c3d35),Color(0xff031c1a)],begin:Alignment.topLeft,end:Alignment.bottomRight),border:Border.all(color:accent??rim,width:1.7),boxShadow:[BoxShadow(color:(accent??gold).withValues(alpha:.13),blurRadius:8)]);
}
const conqaroLogoAsset='assets/game/conqaro_logo_transparent.png';
const conqaroOriginalLogoAsset='assets/game/conqaro_logo.png';

class BrandMark extends StatelessWidget {
 final double logoSize;
 const BrandMark({super.key,this.logoSize=44});
 @override Widget build(BuildContext context)=>FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,child:Row(children:[Image.asset(conqaroLogoAsset,width:logoSize,height:logoSize,fit:BoxFit.contain,errorBuilder:(context,error,stack)=>Image.asset(conqaroOriginalLogoAsset,width:logoSize,height:logoSize,fit:BoxFit.contain,errorBuilder:(context,error,stack)=>const GemArt(size:32))),const SizedBox(width:6),const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('CONQARO',style:TextStyle(color:GameStyle.gold,fontSize:19,fontWeight:FontWeight.w900,letterSpacing:2.5)),Text('THE WORLD IS YOURS.',style:TextStyle(color:Colors.white70,fontSize:7,fontWeight:FontWeight.bold,letterSpacing:1))])]));
}
/// Compact header statistics, without nested cards or oversized padding.
class MapHeaderStats extends StatelessWidget {
 final int owned,level;
 final double hourly;
 const MapHeaderStats({super.key,required this.owned,required this.hourly,required this.level});
 Widget stat(IconData icon,String label,String value,Color accent)=>Expanded(child:Padding(
   padding:const EdgeInsets.symmetric(horizontal:5),
   child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
     Icon(icon,size:17,color:accent),const SizedBox(width:4),
     Flexible(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(label,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white70,fontSize:8,letterSpacing:.15,height:1.1)),
       FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,child:Text(value,style:TextStyle(color:accent,fontSize:15,fontWeight:FontWeight.w800,height:1.1))),
     ])),
   ]),
 ));
 @override Widget build(BuildContext context)=>Container(
   key:const ValueKey('newMapHud'),
   height:35,padding:const EdgeInsets.symmetric(horizontal:2),
   decoration:BoxDecoration(color:GameStyle.ink.withValues(alpha:.65),borderRadius:BorderRadius.circular(20),border:Border.all(color:GameStyle.rim,width:1)),
   child:Row(children:[
     stat(Icons.hexagon_outlined,'BESITZ','$owned',GameStyle.mint),
     const VerticalDivider(width:1,indent:6,endIndent:6,color:Colors.white24),
     stat(Icons.savings_outlined,'GOLD / STUNDE','+${hourly.toStringAsFixed(2)}',GameStyle.gold),
     const VerticalDivider(width:1,indent:6,endIndent:6,color:Colors.white24),
     stat(Icons.workspace_premium,'LEVEL','$level',GameStyle.mint),
   ]),
 );
}
class WalletPill extends StatelessWidget {
 final int amount;final bool gold;final VoidCallback? onTap;
 const WalletPill({super.key,required this.amount,this.gold=false,this.onTap});
 @override Widget build(BuildContext context)=>Material(color:Colors.transparent,child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(20),child:Container(padding:const EdgeInsets.symmetric(horizontal:7,vertical:5),decoration:GameStyle.panel(radius:20),child:Row(mainAxisSize:MainAxisSize.min,children:[CurrencyPrice(amount,master:gold),if(onTap!=null)...[const SizedBox(width:3),Icon(Icons.add_circle_outline,size:17,color:gold?GameStyle.gold:diamondColor)]]))));
}
class GameButton extends StatelessWidget{
 final Widget child;final VoidCallback? onPressed;final bool secondary,danger;
 const GameButton({super.key,required this.child,required this.onPressed,this.secondary=false,this.danger=false});
 @override Widget build(BuildContext context)=>Opacity(opacity:onPressed==null ? .45 : 1.0,child:Container(decoration:BoxDecoration(borderRadius:BorderRadius.circular(13),border:Border.all(color:GameStyle.gold,width:1.5),gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:danger?[const Color(0xffa0413d),const Color(0xff4f1519)]:secondary?[const Color(0xff14846f),GameStyle.deep]:[const Color(0xffffe69a),const Color(0xffd99118)]),boxShadow:[BoxShadow(color:GameStyle.gold.withValues(alpha:.18),blurRadius:6)]),child:FilledButton(style:FilledButton.styleFrom(backgroundColor:Colors.transparent,disabledBackgroundColor:Colors.transparent,foregroundColor:secondary||danger?Colors.white:GameStyle.ink,minimumSize:const Size(0,46),padding:const EdgeInsets.symmetric(horizontal:10,vertical:8),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13))),onPressed:onPressed,child:child)));
}
class GameHeading extends StatelessWidget {
 final String eyebrow,title,subtitle;final IconData icon;
 const GameHeading({super.key,required this.eyebrow,required this.title,required this.subtitle,required this.icon});
 @override Widget build(BuildContext context)=>Container(width:double.infinity,padding:const EdgeInsets.all(18),decoration:GameStyle.panel(radius:22),child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(eyebrow,style:const TextStyle(color:GameStyle.gold,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1.5)),const SizedBox(height:6),Text(title,style:const TextStyle(color:Colors.white,fontSize:26,fontWeight:FontWeight.w900)),const SizedBox(height:5),Text(subtitle,style:const TextStyle(color:Colors.white70,fontSize:12))])),const SizedBox(width:8),Icon(icon,color:GameStyle.mint,size:44)]));
}
