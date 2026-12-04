import 'package:latlong2/latlong.dart';
/// Offline demonstration catalog. Not a worldwide land-use or real-estate dataset.
class PlotLocation {
 static const sites=<({double lat,double lon,double km,String zone})>[
 (lat:47.436,lon:9.137,km:0.45,zone:'Dorfzentrum'),
 (lat:47.436,lon:9.137,km:2.2,zone:'Wohnquartier'),
 (lat:47.423,lon:9.377,km:1.8,zone:'Stadtzentrum'),
 (lat:47.500,lon:8.729,km:1.8,zone:'Stadtzentrum'),
 (lat:47.3769,lon:8.5417,km:3.5,zone:'Grossstadt'),
 (lat:46.948,lon:7.447,km:2.5,zone:'Stadtzentrum'),
 (lat:47.5596,lon:7.5886,km:2.8,zone:'Grossstadt'),
 (lat:46.2044,lon:6.1432,km:2.8,zone:'Grossstadt'),
 (lat:48.8566,lon:2.3522,km:8,zone:'Grossstadt'),
 (lat:51.5072,lon:-0.1276,km:8,zone:'Grossstadt'),
 (lat:40.758,lon:-73.9855,km:8,zone:'Grossstadt'),
 (lat:48.8584,lon:2.2945,km:.22,zone:'Sehenswürdigkeit'),
 (lat:51.5007,lon:-0.1246,km:.18,zone:'Sehenswürdigkeit'),
 (lat:40.6892,lon:-74.0445,km:.15,zone:'Sehenswürdigkeit'),
 (lat:47.357,lon:8.558,km:.15,zone:'Sehenswürdigkeit'),
 (lat:47.423,lon:9.377,km:.12,zone:'Sehenswürdigkeit'),
 ];
 static const priority={'Land':0,'Wohnquartier':1,'Dorfzentrum':2,'Stadtzentrum':3,'Grossstadt':4,'Sehenswürdigkeit':5};
 static String zone(LatLng p){var z='Land';const distance=Distance();for(final s in sites){if(priority[s.zone]!>priority[z]!&&distance.as(LengthUnit.Kilometer,p,LatLng(s.lat,s.lon))<=s.km)z=s.zone;}return z;}
}
