import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'heroes.dart';

// Accept a complete standard pack (8) or a complete tier pack (32). No extraction to disk.
const maxHeroPackBytes=20*1024*1024;
Map<String,String> decodeHeroPack(Uint8List bytes){
  if(bytes.isEmpty||bytes.length>maxHeroPackBytes)throw const FormatException('ZIP zu gross oder leer');
  final archive=ZipDecoder().decodeBytes(bytes,verify:true);
  if(archive.files.length>96)throw const FormatException('Zu viele Dateien');
  final expected={for(final k in allHeroKinds)'hero_${k.id}.webp':k.id};
  final result=<String,String>{};
  for(final file in archive.files){
    if(!file.isFile)continue;
    final name=file.name.replaceAll('\\','/').split('/').last;
    final id=expected[name];if(id==null)continue;
    if(result.containsKey(id)||file.size<12||file.size>512*1024)throw const FormatException('Ungültige Kartendatei');
    final data=file.content;
    if(data.length!=file.size||String.fromCharCodes(data.take(4))!='RIFF'||String.fromCharCodes(data.skip(8).take(4))!='WEBP')throw const FormatException('Keine WebP-Karte');
    result[id]=base64Encode(data);
  }
  final standardOnly=result.length==heroKinds.length&&heroKinds.every((k)=>result.containsKey(k.id));
  final complete=result.length==allHeroKinds.length&&allHeroKinds.every((k)=>result.containsKey(k.id));
  if(!standardOnly&&!complete)throw const FormatException('Das Paket muss alle 8 Standardkarten oder alle 32 Karten enthalten');
  return result;
}
