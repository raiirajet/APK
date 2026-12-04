import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
class GoldCoin extends StatelessWidget{
 final double size;const GoldCoin({super.key,this.size=24});
 @override Widget build(BuildContext context)=>SvgPicture.asset('assets/game/coin.svg',width:size,height:size,semanticsLabel:'CONQARO Goldmünze');
}
class GemArt extends StatelessWidget{
 final double size;const GemArt({super.key,this.size=24});
 @override Widget build(BuildContext context)=>SvgPicture.asset('assets/game/diamond.svg',width:size,height:size,semanticsLabel:'Diamant');
}
class ChestArt extends StatelessWidget{
 final double size;const ChestArt({super.key,this.size=90});
 @override Widget build(BuildContext context)=>SvgPicture.asset('assets/game/chest.svg',width:size,height:size);
}
class GlobeArt extends StatelessWidget{
 final double size;const GlobeArt({super.key,this.size=150});
 @override Widget build(BuildContext context)=>SvgPicture.asset('assets/game/globe.svg',width:size,height:size);
}
