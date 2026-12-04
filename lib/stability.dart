import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
class BoundedCache<K,V>{
 final int capacity;final Map<K,V> _data={};
 BoundedCache(this.capacity):assert(capacity>0);
 V get(K key,V Function() create){if(_data.containsKey(key))return _data[key] as V;final value=create();if(_data.length>=capacity)_data.remove(_data.keys.first);_data[key]=value;return value;}
 int get length=>_data.length;
 void clear()=>_data.clear();
}
bool validMapCoordinate(LatLng p)=>p.latitude.isFinite&&p.longitude.isFinite&&p.latitude.abs()<=85.05112878&&p.longitude.abs()<=180;
class OwnedTextField extends StatefulWidget{
 final String initialValue,label;final ValueChanged<String> onChanged;final int? maxLength;final TextInputType? keyboardType;
 const OwnedTextField({super.key,required this.initialValue,required this.label,required this.onChanged,this.maxLength,this.keyboardType});
 @override State<OwnedTextField> createState()=>_OwnedTextFieldState();
}
class _OwnedTextFieldState extends State<OwnedTextField>{
 late final TextEditingController controller=TextEditingController(text:widget.initialValue);
 @override void dispose(){controller.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>TextField(controller:controller,onChanged:widget.onChanged,maxLength:widget.maxLength,keyboardType:widget.keyboardType,decoration:InputDecoration(labelText:widget.label));
}
