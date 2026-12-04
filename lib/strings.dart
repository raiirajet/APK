// Initial navigation localization. Full game-content localization remains open.
const translations = <String,List<String>>{
  'de':['Weltkarte','Rangliste','Shop','Profil','Erobern','Angriff','Fernangriff','Freies Gebiet','Eigene Gebiete','Suchen','Testversion','Goldtaler','Energie'],
  'en':['World map','Leaderboard','Shop','Profile','Claim','Attack','Remote attack','Free territory','Your territories','Search','Test edition','Gold','Energy'],
  'fr':['Carte','Classement','Boutique','Profil','Conquérir','Attaquer','Attaque à distance','Territoire libre','Vos territoires','Rechercher','Version test','Or','Énergie'],
  'it':['Mappa','Classifica','Negozio','Profilo','Conquista','Attacco','Attacco remoto','Territorio libero','I tuoi territori','Cerca','Versione test','Oro','Energia'],
  'sq':['Harta','Renditja','Dyqani','Profili','Pushto','Sulmo','Sulm në distancë','Territor i lirë','Territoret e tua','Kërko','Version testues','Ar','Energji'],
  'tr':['Dünya haritası','Sıralama','Mağaza','Profil','Fethet','Saldır','Uzaktan saldırı','Boş bölge','Bölgelerin','Ara','Test sürümü','Altın','Enerji'],
};
String tr(String language,int key)=>(translations[language]??translations['de']!)[key];
