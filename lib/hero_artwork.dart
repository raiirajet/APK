import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'heroes.dart';

// Validate all eight files before committing any artwork. No extraction to disk.
Map<String,String> decodeHeroPack(Uint8List bytes){
  if(bytes.isEmpty||bytes.length>4*1024*1024)throw const FormatException('ZIP zu gross oder leer');
  final archive=ZipDecoder().decodeBytes(bytes,verify:true);
  if(archive.files.length>32)throw const FormatException('Zu viele Dateien');
  final expected={for(final k in heroKinds)'hero_${k.id}.webp':k.id};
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
  if(result.length!=heroKinds.length)throw const FormatException('Das Paket muss alle acht Originalkarten enthalten');
  return result;
}
