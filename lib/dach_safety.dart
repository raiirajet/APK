import 'dart:convert';
import 'package:flutter/services.dart';

/// Positive allow-list only. Unknown, expired and malformed packs deny access.
/// Country and hazard geometry is validated during offline pack generation.
class DachSafetyPack {
 static const asset='assets/game/dach_safety.json';
 static const countries={'CH','DE','AT'};
 static const maxAge=Duration(days:30);
 final Map<String,String> _cells;
 final DateTime? generated,expires;
 DachSafetyPack._(this._cells,this.generated,this.expires);
 factory DachSafetyPack.empty()=>DachSafetyPack._(const {},null,null);
 factory DachSafetyPack.parse(String raw){
  try{
   final data=jsonDecode(raw) as Map<String,dynamic>;
   if(data['schema']!=1||data['resolution']!=10||data['source']!='reviewed-dach-v1')return DachSafetyPack.empty();
   final generated=DateTime.parse(data['generated_at'] as String).toUtc();
   final expires=DateTime.parse(data['expires_at'] as String).toUtc();
   if(!expires.isAfter(generated)||expires.difference(generated)>maxAge)return DachSafetyPack.empty();
   final cells=<String,String>{};
   for(final e in (data['cells'] as Map<String,dynamic>).entries){
    final id=e.key;final country=e.value;
    if(!RegExp(r'^8a[0-9a-f]{13}$').hasMatch(id)||!countries.contains(country))return DachSafetyPack.empty();
    cells[id]=country as String;
   }
   return DachSafetyPack._(Map.unmodifiable(cells),generated,expires);
  }catch(_){return DachSafetyPack.empty();}
 }
 static Future<DachSafetyPack> load(AssetBundle bundle) async{
  try{return DachSafetyPack.parse(await bundle.loadString(asset));}catch(_){return DachSafetyPack.empty();}
 }
 String? restriction(String id,{DateTime? at}){
  final now=(at??DateTime.now()).toUtc();
  if(generated==null||expires==null||now.isBefore(generated!)||!now.isBefore(expires!))return 'Sicherheitsdaten fehlen oder sind abgelaufen';
  if(!_cells.containsKey(id))return 'Nicht freigegeben · DACH-Sicherheitsprüfung';
  return null;
 }
}
