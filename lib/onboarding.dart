import 'package:flutter/material.dart';
import 'game.dart';
import 'game_style.dart';
import 'game_assets.dart';
import 'buildings.dart';
import 'package:latlong2/latlong.dart';

class AccountGate extends StatefulWidget{
 final Game game;final VoidCallback changed;final VoidCallback? demo;
 const AccountGate({super.key,required this.game,required this.changed,this.demo});
 @override State<AccountGate> createState()=>_AccountGateState();
}
class _AccountGateState extends State<AccountGate>{
 final name=TextEditingController(),email=TextEditingController(),password=TextEditingController(),confirmation=TextEditingController(),code=TextEditingController();
 bool obscure=true;
 String? error;
 Game get g=>widget.game;
 @override void dispose(){for(final c in [name,email,password,confirmation,code]){c.dispose();}super.dispose();}
 void submit(){final registering=!g.hasAccount;final ok=registering?(password.text==confirmation.text&&g.registerLocal(name.text,email.text,password.text)):g.signInLocal(email.text,password.text);if(!ok){setState(()=>error=registering?'Name (3–24 Zeichen), E-Mail und mindestens 8 Zeichen Passwort prüfen.':'Testkonto oder Passwort falsch.');return;}password.clear();confirmation.clear();setState(()=>error=null);widget.changed();}
 @override Widget build(BuildContext context){
  final verify=g.hasAccount&&g.signedIn&&!g.accountVerified,registering=!g.hasAccount;
  return Scaffold(backgroundColor:GameStyle.ink,body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:520),child:ListView(shrinkWrap:true,padding:const EdgeInsets.all(18),children:[
    const Center(child:BrandMark()),const SizedBox(height:12),
    const SizedBox(height:145,child:Stack(alignment:Alignment.center,children:[GlobeArt(size:145),GoldCoin(size:90)])),
    if(widget.demo!=null)...[
      GameButton(onPressed:widget.demo,child:const Row(key:ValueKey('startGuestDemo'),mainAxisAlignment:MainAxisAlignment.center,children:[
        Icon(Icons.play_circle_outline),SizedBox(width:8),Text('Demo'),
      ])),
      const SizedBox(height:6),
      const Text('Sofort spielen · ohne E-Mail, Passwort oder GPS-Freigabe. Separater Testspielstand.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white70,fontSize:12)),
      const SizedBox(height:14),
    ],
    Container(decoration:GameStyle.panel(),padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(verify?'Verifizierung':registering?'Registrieren':'Anmelden',textAlign:TextAlign.center,style:const TextStyle(color:GameStyle.gold,fontWeight:FontWeight.w900,fontSize:27)),
      const SizedBox(height:8),const Text('LOKALES TESTKONTO · Keine E-Mail wird versendet. Verwende nur erfundene Testdaten und ein Testpasswort.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white70,fontSize:12)),const SizedBox(height:14),
      if(verify)...[
        const Icon(Icons.verified_user_outlined,color:GameStyle.mint,size:58),
        const Text('Bevor du verifiziert bist, kannst du keine Gebiete erobern.',textAlign:TextAlign.center),
        const SizedBox(height:12),const Text('Demo-Code: 123456',textAlign:TextAlign.center,style:TextStyle(color:GameStyle.gold,fontWeight:FontWeight.bold)),
        TextField(key:const ValueKey('verifyCode'),controller:code,keyboardType:TextInputType.number,maxLength:6,decoration:const InputDecoration(labelText:'Verifizierungscode')),
        GameButton(onPressed:(){if(g.verifyLocal(code.text.trim())){widget.changed();}else{setState(()=>error='Ungültiger Demo-Code.');}},child:const Text('Code verifizieren')),
        TextButton(onPressed:(){g.signOutLocal();widget.changed();},child:const Text('Zur Anmeldung'))
      ]else...[
        if(registering)TextField(key:const ValueKey('registerName'),controller:name,maxLength:24,decoration:const InputDecoration(prefixIcon:Icon(Icons.person_outline),labelText:'Benutzername')),
        TextField(key:const ValueKey('registerEmail'),controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(prefixIcon:Icon(Icons.email_outlined),labelText:'E-Mail')),
        const SizedBox(height:8),
        TextField(key:const ValueKey('registerPassword'),controller:password,obscureText:obscure,decoration:InputDecoration(prefixIcon:const Icon(Icons.lock_outline),labelText:'Passwort',suffixIcon:IconButton(onPressed:()=>setState(()=>obscure=!obscure),icon:Icon(obscure?Icons.visibility:Icons.visibility_off)))),
        if(registering)...[const SizedBox(height:8),TextField(key:const ValueKey('registerConfirmation'),controller:confirmation,obscureText:obscure,decoration:const InputDecoration(labelText:'Passwort bestätigen'))],
        const SizedBox(height:16),GameButton(onPressed:submit,child:Text(registering?'Registrieren':'Anmelden')),
        if(registering)const Padding(padding:EdgeInsets.only(top:12),child:Text('Ein echtes bestehendes Online-Konto kann erst mit Firebase verbunden werden.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white60,fontSize:12)))
      ],
      if(error!=null)Padding(padding:const EdgeInsets.only(top:8),child:Text(error!,style:const TextStyle(color:Colors.orangeAccent),textAlign:TextAlign.center))
    ])),
    const SizedBox(height:12),const Text('Echte E-Mail-Verifizierung und Online-Sicherheit folgen mit Firebase.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white60,fontSize:11))
  ])))));
 }
}
class WelcomeGuide extends StatefulWidget{
 final Future<LatLng?> Function() locate;final ValueChanged<LatLng?> start;
 const WelcomeGuide({super.key,required this.locate,required this.start});
 @override State<WelcomeGuide> createState()=>_WelcomeGuideState();
}
class _WelcomeGuideState extends State<WelcomeGuide>{
 int stage=0;bool busy=false,failed=false;LatLng? position;
 Future<void> requestLocation() async{setState(()=>busy=true);final p=await widget.locate();if(!mounted)return;setState((){busy=false;position=p;failed=p==null;if(p!=null)stage=2;});}
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:GameStyle.ink,bottomNavigationBar:SafeArea(top:false,child:Center(heightFactor:1,child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),child:Padding(padding:const EdgeInsets.fromLTRB(18,8,18,12),child:SizedBox(width:double.infinity,child:GameButton(onPressed:stage==0?()=>setState(()=>stage=1):stage==1?(busy?null:requestLocation):()=>widget.start(position),child:Text(stage==0?'Weiter zum Standort':stage==1?(busy?'Standort wird ermittelt …':'Standort aktivieren'):'Demo starten'))))))),body:SafeArea(bottom:false,child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),child:ListView(padding:const EdgeInsets.all(18),children:[
  const Center(child:BrandMark()),const SizedBox(height:18),
  Row(children:List.generate(4,(i)=>Expanded(child:Column(children:[CircleAvatar(radius:15,backgroundColor:i<=stage?GameStyle.gold:GameStyle.deep,foregroundColor:i<=stage?GameStyle.ink:Colors.white,child:Text('${i+1}')),const SizedBox(height:4),FittedBox(child:Text(['Einführung','Standort','Demo','Start'][i],style:const TextStyle(fontSize:11)))])))),const SizedBox(height:18),
  Container(decoration:GameStyle.panel(),padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Text(stage==0?'Willkommen bei CONQARO!':stage==1?'Standort aktivieren':'Dein erstes Demo-Gebiet',textAlign:TextAlign.center,style:const TextStyle(color:GameStyle.gold,fontSize:24,fontWeight:FontWeight.w900)),const SizedBox(height:10),
   if(stage==0)...[
    const Text('Erobere reale Gebiete, baue Immobilien und erweitere dein Imperium.',textAlign:TextAlign.center),
    for(final item in <(Widget,String,String)>[(const BuildingArt(1,size:64),'Erobern','Erobere freie Gebiete im Umkreis von 1 km. Bleibe 30 Sekunden innerhalb des Radius. Du erhältst 24 Stunden Schutz.'),(const BuildingArt(5,size:64),'Bauen','Sechs Baustufen. Maximal 3 Gold pro Stunde je Gebäude.'),(const GoldCoin(size:58),'Miete verdienen','Besucher zahlen Miete nach 30 Sekunden; du erhältst auch passives Einkommen.'),(const ChestArt(size:64),'Expandieren','Kaufe bis zu zwei freie Gebiete täglich oder stelle Angebote und spiele Duelle.')])Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Row(children:[SizedBox(width:68,child:item.$1),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(item.$2,style:const TextStyle(color:GameStyle.gold,fontWeight:FontWeight.w900,fontSize:16)),Text(item.$3,style:const TextStyle(fontSize:12,color:Colors.white70))]))])),
   ]else if(stage==1)...[
    const Icon(Icons.location_on_rounded,color:GameStyle.gold,size:76),
    const Text('Aktiviere den Standort, um das Demo-Gebiet in deiner Umgebung zu sehen. Bleibe auf einem sicheren öffentlichen Weg.',textAlign:TextAlign.center),
    if(failed)...[const Text('GPS nicht verfügbar oder Berechtigung verweigert. Du kannst für das Training einen Beispielstandort nutzen.',style:TextStyle(color:Colors.orangeAccent)),TextButton(onPressed:()=>setState(()=>stage=2),child:const Text('Demo mit Beispielstandort'))]
   ]else...[
    const Center(child:BuildingArt(1,size:155)),const Text('Erobere ein markiertes Übungsgrundstück und baue dein erstes Haus. Alles bleibt in der Demo – auch wenn dort bereits ein echtes Gebiet liegt.',textAlign:TextAlign.center),const SizedBox(height:14),
   ]
  ])),const SizedBox(height:14),const Text('Dein echter Spielstand bleibt unverändert.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white70))
 ])))));
}
