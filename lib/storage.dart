import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'game.dart';
class LocalRepository implements GameRepository {
 final SharedPreferences prefs;
 LocalRepository(this.prefs);
 static const key='conqaro-v1',backupKey='conqaro-v1-backup';
 Map<String,dynamic> decode(String value){final data=Map<String,dynamic>.from(jsonDecode(value));if(data['schema'] is! int)throw const FormatException('Ungültiger Spielstand');Game.fromJson(data);return data;}
 @override Future<Map<String,dynamic>?> load() async {
  final value=prefs.getString(key),backup=prefs.getString(backupKey);
  if(value==null&&backup==null)return null;
  if(value!=null){try{return decode(value);}catch(_){}}
  if(backup!=null){try{return decode(backup);}catch(_){}}
  throw const FormatException('Spielstand und Sicherung konnten nicht gelesen werden. Keine Daten wurden gelöscht.');
 }
 @override Future<void> save(Map<String,dynamic> data) async {
  final encoded=jsonEncode(data),previous=prefs.getString(key);
  if(previous==encoded)return;
  if(previous!=null&&prefs.getString(backupKey)!=previous){
   var valid=false;try{decode(previous);valid=true;}catch(_){}
   if(valid&&!await prefs.setString(backupKey,previous))throw StateError('Lokale Sicherung fehlgeschlagen');
  }
  if(!await prefs.setString(key,encoded))throw StateError('Local save failed');
 }
}
