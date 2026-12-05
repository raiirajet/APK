import 'package:flutter/material.dart';
import 'heroes.dart';

const attackColor=Color(0xffefa18a),defenseColor=Color(0xff91caff);
String strengthNumber(double n)=>n.toStringAsFixed(n==n.roundToDouble()?0:2);
double attackShare(HeroBattle battle){
 final sum=battle.attack+battle.defense;
 return sum<=0 ? .5 :(battle.attack/sum).clamp(0.0,1.0).toDouble();
}
String strengthAssessment(HeroBattle battle,{bool playerAttacks=true}){
 final own=playerAttacks?battle.attack:battle.defense;
 final other=playerAttacks?battle.defense:battle.attack;
 if(own==other)return 'Gleichstand';
 if(other==0)return 'Deutlich überlegen';
 final ratio=own/other;
 if(ratio>=1.5)return 'Deutlich überlegen';
 if(ratio>=1.2)return 'Überlegen';
 if(ratio>1)return 'Knapp überlegen';
 if(ratio>=.8)return 'Knapp unterlegen';
 return 'Unterlegen';
}
class HeroStats extends StatelessWidget{
 final double attack,defense;
 const HeroStats({super.key,required this.attack,required this.defense});
 @override Widget build(BuildContext context){
  final dark=Theme.of(context).brightness==Brightness.dark;
  return Wrap(spacing:10,runSpacing:2,children:[
    Text('Angriff ${strengthNumber(attack)}',style:TextStyle(color:dark?attackColor:const Color(0xff983b25),fontSize:12,fontWeight:FontWeight.w600)),
    Text('Verteidigung ${strengthNumber(defense)}',style:TextStyle(color:dark?defenseColor:const Color(0xff145785),fontSize:12,fontWeight:FontWeight.w600)),
  ]);
 }
}
class FormationChange extends StatelessWidget{
 final HeroBattle before,after;
 const FormationChange({super.key,required this.before,required this.after});
 @override Widget build(BuildContext context)=>Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Text('Zielgarnison · vorher → nachher',style:Theme.of(context).textTheme.titleSmall),
  _line(context,'Verteidigung',before.defense,after.defense,Icons.shield_outlined,defenseColor),
  _line(context,'Angriffsreserve',before.attack,after.attack,Icons.gavel,attackColor),
  const Text('Gesamte Formation inkl. Boni, ohne gegnerabhängige Effekte.',style:TextStyle(fontSize:11)),
 ])));
 Widget _line(BuildContext c,String title,double from,double to,IconData icon,Color color)=>Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Row(children:[
  Icon(icon,size:18,color:Theme.of(c).brightness==Brightness.dark?color:Theme.of(c).colorScheme.primary),
  const SizedBox(width:6),Expanded(child:Text(title,style:const TextStyle(fontSize:12))),
  Text('${strengthNumber(from)} → ${strengthNumber(to)}',style:const TextStyle(fontWeight:FontWeight.bold)),
 ]));
}
class PowerComparison extends StatelessWidget{
 final HeroBattle battle;
 final int attackCount,defenseCount;
 final bool playerAttacks,showOutcome,forceDark;
 final String attackTitle,defenseTitle;
 final double progress;
 final HeroPowerBreakdown? breakdown;
 const PowerComparison({super.key,required this.battle,required this.attackCount,required this.defenseCount,
   this.playerAttacks=true,this.showOutcome=true,this.forceDark=false,this.attackTitle='Angreifer',this.defenseTitle='Verteidiger',this.progress=1,this.breakdown});
 @override Widget build(BuildContext context){
  final dark=forceDark||Theme.of(context).brightness==Brightness.dark;
  final a=dark?attackColor:const Color(0xff983b25),d=dark?defenseColor:const Color(0xff145785);
  final ink=dark?Colors.white:Theme.of(context).colorScheme.onSurface;
  final share=attackShare(battle),own=playerAttacks?battle.attack:battle.defense,other=playerAttacks?battle.defense:battle.attack;
  final wins=playerAttacks?battle.attackerWins:!battle.attackerWins;
  final delta=own-other;
  final status=dark?(wins?const Color(0xff8cd4ad):attackColor):(wins?const Color(0xff236a3c):const Color(0xff983b25));
  return Material(key:const ValueKey('powerComparison'),
    color:dark?const Color(0xff15352b):Theme.of(context).colorScheme.surfaceContainerHigh,
    borderRadius:BorderRadius.circular(12),clipBehavior:Clip.antiAlias,
    child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        Expanded(child:_power(attackTitle,'Angriffskraft',battle.attack*progress,attackCount,a,Icons.gavel,ink)),
        const SizedBox(width:8),
        Expanded(child:_power(defenseTitle,'Verteidigungskraft',battle.defense*progress,defenseCount,d,Icons.shield_outlined,ink)),
      ]),
      const SizedBox(height:8),
      Semantics(label:'Anteil an der gemeinsamen Kampfkraft, keine Gewinnwahrscheinlichkeit',child:ClipRRect(borderRadius:BorderRadius.circular(6),child:LayoutBuilder(builder:(c,b)=>Row(children:[
        SizedBox(width:b.maxWidth*share*progress,height:10,child:ColoredBox(color:a)),
        SizedBox(width:b.maxWidth*(1-share)*progress,height:10,child:ColoredBox(color:d)),
      ])))),
      if(progress>=1)Text(battle.attack+battle.defense==0?'Keine Kampfkraft vorhanden.':'${(share*100).toStringAsFixed(1)} % / ${((1-share)*100).toStringAsFixed(1)} % · Kraftanteile, keine Gewinnchance',style:TextStyle(color:ink.withValues(alpha:.75),fontSize:11)),
      if(showOutcome)...[
        const SizedBox(height:6),
        Text(strengthAssessment(battle,playerAttacks:playerAttacks),style:TextStyle(color:status,fontWeight:FontWeight.bold,fontSize:18)),
        Text(delta==0?'Gleichstand: Die Verteidigung gewinnt.':'${delta>0?'+':''}${strengthNumber(delta)} Kampfkraft · ${wins?'Sieg nach Berechnung':'Niederlage nach Berechnung'}',
          style:TextStyle(color:ink,fontSize:12)),
        if(other>0&&delta!=0)Text('${(delta.abs()/other*100).toStringAsFixed(1)} % ${delta>0?'stärker':'schwächer'} als der Gegner.',style:TextStyle(color:ink,fontSize:12)),
      ],
      if(breakdown!=null)Theme(data:Theme.of(context).copyWith(dividerColor:Colors.transparent),child:ExpansionTile(
        tilePadding:EdgeInsets.zero,childrenPadding:EdgeInsets.zero,
        textColor:ink,collapsedTextColor:ink,iconColor:ink,collapsedIconColor:ink,
        title:const Text('So wird gerechnet',style:TextStyle(fontSize:13)),
        children:[
          _detail('Grundwerte',breakdown!.baseAttack,breakdown!.baseDefense,ink),
          _detail('Klassenkonter',breakdown!.counterAttack,breakdown!.counterDefense,ink),
          _detail('Kommandant',breakdown!.commanderAttack,breakdown!.commanderDefense,ink),
          _detail('Gebäudebonus',0,breakdown!.fortDefense,ink),
          _detail('Gesamt',battle.attack,battle.defense,ink),
          Text('Boni werden in der Reihenfolge der Kampfberechnung angewendet. Magier halbieren den Gebäudebonus. Rundung auf zwei Nachkommastellen.',style:TextStyle(color:ink,fontSize:11)),
        ])),
    ])));
 }
 Widget _power(String owner,String title,double value,int count,Color color,IconData icon,Color ink)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Row(children:[Icon(icon,color:color,size:17),const SizedBox(width:4),Expanded(child:Text(owner,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:ink,fontSize:12)))]),
  Text(title,style:TextStyle(color:ink,fontSize:11)),
  FittedBox(fit:BoxFit.scaleDown,child:Text(strengthNumber(value),style:TextStyle(color:color,fontSize:28,fontWeight:FontWeight.w800))),
  Text('$count Helden',style:TextStyle(color:ink,fontSize:11)),
 ]);
 Widget _detail(String name,double a,double d,Color ink)=>Padding(padding:const EdgeInsets.symmetric(vertical:3),child:Row(children:[
  Expanded(child:Text(name,style:TextStyle(color:ink,fontSize:11))),
  Expanded(child:Text(strengthNumber(a),textAlign:TextAlign.end,style:TextStyle(color:ink,fontSize:12))),
  Expanded(child:Text(strengthNumber(d),textAlign:TextAlign.end,style:TextStyle(color:ink,fontSize:12))),
 ]));
}
class ResultMetric extends StatelessWidget{
 final IconData icon;final String label,value;
 const ResultMetric({super.key,required this.icon,required this.label,required this.value});
 @override Widget build(BuildContext context)=>Container(width:120,padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:const Color(0xff204438),borderRadius:BorderRadius.circular(8)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Icon(icon,color:const Color(0xffe5cb8a),size:18),
  Text(value,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),
  Text(label,style:const TextStyle(color:Colors.white70,fontSize:11)),
 ]));
}
