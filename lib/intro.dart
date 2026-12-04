import 'package:flutter/material.dart';
import 'game_style.dart';

class BrandSplash extends StatelessWidget {
  const BrandSplash({super.key});
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:const Color(0xff050b14),
    body:SafeArea(child:Center(child:Padding(
      padding:const EdgeInsets.all(24),
      child:LayoutBuilder(builder:(context,space)=>Column(
        mainAxisSize:MainAxisSize.min,children:[
          Flexible(child:ConstrainedBox(
            constraints:const BoxConstraints(maxWidth:420),
            child:Image.asset(conqaroLogoAsset,fit:BoxFit.contain,
              errorBuilder:(context,error,stack)=>const FittedBox(
                fit:BoxFit.scaleDown,child:Text('CONQARO',style:TextStyle(color:Colors.white,fontSize:46,fontWeight:FontWeight.w700,letterSpacing:5)))))),
          const SizedBox(height:18),
          const FittedBox(fit:BoxFit.scaleDown,child:Text('THE WORLD IS YOURS.',style:TextStyle(color:Colors.white70,fontSize:16,fontWeight:FontWeight.w500,letterSpacing:2))),
        ],
      )),
    ))),
  );
}

class GuideCoach extends StatelessWidget {
 final int step;final VoidCallback next,skip;final bool canSkip;
 const GuideCoach({super.key,required this.step,required this.next,required this.skip,this.canSkip=true});
 static const titles=['Dein Standort','Erstes Grundstück auswählen','Erstes Grundstück','Erstes Haus','Passives Einkommen','Miete verdienen','Fremdes Grundstück','Grundstück kaufen','Eroberungsduell','Fernangriff','Gold & Diamanten','Dein Profil','Skins & Rahmen'];
 static const hints=['Starte die Standort-Demo. Dein echter Besitz bleibt unangetastet.','Tippe auf das gold umrandete freie Übungsgrundstück. Im echten Spiel kannst du freie Gebiete im Umkreis von 1 km erobern.','Tippe auf «Gebiet erobern» und warte den 5-Sekunden-Übungs-Countdown ab. Im echten Spiel sind es 30 Sekunden innerhalb des 1-km-Radius.','Tippe direkt auf «Haus bauen · 100 G». Damit steigt die Miete und das Einkommen.','Dein Haus verdient 0,25 Gold/h, auch offline. Der Wolkenkratzer verdient 3 Gold/h.','Ein Besucher bleibt 30 Sekunden auf deinem Grundstück. Wir simulieren seinen Besuch.','Rote Gebiete gehören anderen Spielern. Tippe darauf.','Du kannst ein Angebot ab dem Mindestpreis stellen. Wir simulieren eine Annahme.','Teste die drei echten Minispiele. Deine Ergebnisse hier zählen nicht für das echte Spiel.','Ein Fernangriff pro UTC-Tag kostet nur Gold. Weitere kosten zusätzlich 10 Diamanten.','Gold- und Diamantenpakete sind reine Testkäufe. Kein echtes Geld wird abgebucht.','Hier findest du Finanzen, Duelle, Angebote, Erfolge und Einstellungen.','Wähle Rahmen, Gebietsfarben und Gebäude-Designs. Das Tutorial-Guthaben wird verworfen.'];
 static const actions=['GPS starten','Übungsgrundstück auswählen','Gebiet erobern','Haus bauen','Weiter','Mietbesuch simulieren','Gegnerfeld wählen','Kauf simulieren','Minispiele starten','Weiter','Weiter','Weiter','Spiel starten'];
 @override Widget build(BuildContext context)=>Material(key:const ValueKey('guideCoachV3'),color:GameStyle.ink,elevation:8,child:Padding(padding:const EdgeInsets.fromLTRB(14,8,14,10),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Expanded(child:FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,child:Text('TRAINING ${step+1}/13',style:const TextStyle(color:Color(0xffeac577),fontSize:11,fontWeight:FontWeight.w800,letterSpacing:1)))),const SizedBox(width:4),if(canSkip)Expanded(child:TextButton(style:TextButton.styleFrom(minimumSize:const Size(0,40),padding:const EdgeInsets.symmetric(horizontal:2),tapTargetSize:MaterialTapTargetSize.shrinkWrap),onPressed:skip,child:const FittedBox(fit:BoxFit.scaleDown,child:Text('Spiel starten',style:TextStyle(color:Colors.white70,fontSize:12)))))]),
   Row(children:List.generate(13,(i)=>Expanded(child:Container(height:5,margin:const EdgeInsets.symmetric(horizontal:1),decoration:BoxDecoration(color:i<=step?GameStyle.mint:Colors.white24,borderRadius:BorderRadius.circular(4)))))),
   const SizedBox(height:6),Text(titles[step],style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:18)),
   Text(hints[step],style:const TextStyle(color:Colors.white70,fontSize:12,height:1.2)),
   const SizedBox(height:6),SizedBox(width:double.infinity,child:FilledButton(onPressed:next,style:FilledButton.styleFrom(backgroundColor:GameStyle.gold,foregroundColor:GameStyle.ink,minimumSize:const Size(0,38)),child:FittedBox(fit:BoxFit.scaleDown,child:Text(actions[step]))))
 ])));
}
