#!/usr/bin/env python3
"""Acquire real DACH boundaries and a bounded pilot OSM dataset for review.
This never writes an approved game pack or asserts that mapped areas are safe.
"""
import argparse
import hashlib
import json
import subprocess
from datetime import datetime, timezone
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.parse import urlencode
from shapely.geometry import shape

ISO = {"CH": "CHE", "DE": "DEU", "AT": "AUT"}
# Small cross-country pilot samples; not exhaustive country coverage.
PILOTS = {
    "CH": (47.39, 9.08, 47.48, 9.20),
    "DE": (47.96, 7.79, 48.03, 7.90),
    "AT": (47.46, 9.70, 47.53, 9.80),
}
FILTERS = [
    '["highway"]', '["railway"]', '["aeroway"]', '["military"]',
    '["landuse"~"^(military|industrial|construction|cemetery|railway|reservoir|quarry|landfill)$"]',
    '["amenity"~"^(school|kindergarten|childcare|hospital|prison|parking|grave_yard|fire_station|police|university|college)$"]',
    '["leisure"~"^(park|playground|garden|nature_reserve)$"]',
    '["power"]', '["waterway"]', '["natural"~"^(water|cliff|wetland|glacier|sinkhole)$"]',
    '["access"]', '["foot"]', '["sac_scale"]', '["barrier"]',
    '["emergency"]', '["man_made"~"^(dyke|dam|works|wastewater_plant)$"]',
    '["hazard"]', '["construction"]', '["building"~"^(school|kindergarten|hospital|industrial|prison)$"]',
]

def fetch(url, body=None):
    req = Request(url, data=body, headers={"User-Agent": "CONQARO-DACH-safety-pilot/1.0 (offline data review)"})
    with urlopen(req, timeout=240) as response:
        return response.read()

def save(path, raw):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(raw)
    return hashlib.sha256(raw).hexdigest()

def collection(path, features):
    save(path, (json.dumps({"type":"FeatureCollection","features":features}, ensure_ascii=False)+"\n").encode())

def tags_of(feature):
    props = feature.get("properties") or {}
    return props.get("tags") or props

def categories(t):
    out = set()
    road=t.get("highway","")
    if road in {"motorway","motorway_link","trunk","trunk_link"}: out.add("motorway")
    elif road in {"primary","primary_link","secondary","secondary_link","tertiary","tertiary_link"}: out.add("main_road")
    elif road and road not in {"footway","pedestrian","path","steps","cycleway","corridor","platform","crossing","elevator","traffic_signals","street_lamp","bus_stop","bench"}: out.add("other_road")
    rail=t.get("railway","")
    if rail in {"level_crossing","crossing"}: out.add("rail_crossing")
    elif rail: out.add("railway")
    if t.get("aeroway"): out.add("airport")
    land=t.get("landuse","")
    if t.get("military") or land=="military": out.add("military")
    if land in {"industrial","quarry","landfill"}: out.add("industrial")
    if land=="construction" or t.get("construction") or road=="construction": out.add("construction")
    if land=="railway": out.add("railway")
    if land=="reservoir": out.add("water")
    if land=="cemetery": out.add("cemetery")
    amen=t.get("amenity","")
    amenmap={"school":"school","university":"school","college":"school","kindergarten":"childcare","childcare":"childcare","hospital":"hospital","prison":"prison","parking":"parking","grave_yard":"cemetery","fire_station":"emergency","police":"emergency"}
    if amen in amenmap: out.add(amenmap[amen])
    building=t.get("building","")
    if building in {"school","kindergarten","hospital","industrial","prison"}: out.add({"kindergarten":"childcare"}.get(building,building))
    if t.get("leisure")=="playground": out.add("playground")
    if t.get("power") not in {None,"pole","tower","minor_line"}: out.add("power")
    if t.get("waterway")=="dam" or t.get("man_made")=="dam": out.add("dam")
    elif t.get("waterway") or t.get("natural") in {"water","wetland","glacier"}: out.add("water")
    if t.get("natural") in {"cliff","sinkhole"} or t.get("sac_scale") not in {None,"hiking"}: out.add("dangerous_trail")
    if t.get("access") in {"no","private","customers","permit","delivery","destination","permissive"} or t.get("foot") in {"no","private","customers","permit","permissive"}: out.add("private")
    if t.get("barrier") in {"fence","wall","gate","lift_gate","block","retaining_wall"}: out.add("private")
    if t.get("hazard") or t.get("emergency") or t.get("access:conditional") or t.get("foot:conditional"): out.add("emergency")
    if t.get("man_made") in {"works","wastewater_plant"}: out.add("industrial")
    return out

def candidate(t):
    # Positive access evidence is necessary but never sufficient for approval.
    return (t.get("leisure") in {"park","garden"} or (t.get("highway")=="pedestrian" and t.get("area")=="yes")) and (t.get("foot") in {"yes","designated"} or t.get("access")=="yes") and not categories(t) and not t.get("opening_hours")

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,default=Path("data/import"))
    args=parser.parse_args()
    root=args.output
    manifest={"retrieved_at":datetime.now(timezone.utc).isoformat(),"coverage":"3 small pilot areas; not approved","sources":[],"osm_attribution":"© OpenStreetMap contributors; ODbL https://www.openstreetmap.org/copyright"}
    for country,iso in ISO.items():
        api=f"https://www.geoboundaries.org/api/current/gbOpen/{iso}/ADM0/"
        raw=fetch(api)
        meta=json.loads(raw)
        url=meta["gjDownloadURL"]
        boundary=fetch(url)
        data=json.loads(boundary)
        if data.get("type")!="FeatureCollection" or not data.get("features"): raise ValueError(f"invalid boundary {country}")
        for f in data["features"]:
            geom=shape(f["geometry"])
            if geom.is_empty or not geom.is_valid or geom.geom_type not in {"Polygon","MultiPolygon"}: raise ValueError(f"invalid {country} polygon")
        sha=save(root/"borders"/f"{country}.geojson",boundary)
        save(root/"metadata"/f"{country}-boundary.json",raw)
        manifest["sources"].append({"type":"country_boundary","country":country,"url":url,"sha256":sha,"license":meta.get("boundaryLicense"),"source":meta.get("boundarySource"),"year":meta.get("boundaryYearRepresented")})
    hazards=[]; candidates=[]
    for country,bbox in PILOTS.items():
        bounds=",".join(map(str,bbox))
        query="[out:json][timeout:150];("+"".join(f"nwr{f}({bounds});" for f in FILTERS)+");out geom;"
        endpoint="https://overpass-api.de/api/interpreter"
        raw=fetch(endpoint,urlencode({"data":query}).encode())
        data=json.loads(raw)
        if data.get("remark") or not data.get("elements") or not data.get("osm3s",{}).get("timestamp_osm_base"):
            raise ValueError(f"incomplete OSM response {country}")
        file=root/"raw"/f"{country}.json"
        sha=save(file,raw)
        converted=subprocess.check_output(["osmtogeojson",str(file)],timeout=180)
        geo=json.loads(converted)
        if geo.get("type")!="FeatureCollection" or not geo.get("features"): raise ValueError(f"invalid conversion {country}")
        save(root/"raw"/f"{country}.geojson",converted)
        for feature in geo["features"]:
            t=tags_of(feature)
            cat=categories(t)
            geom=shape(feature["geometry"])
            props=feature.get("properties") or {}
            if geom.is_empty or not geom.is_valid or props.get("tainted") or t.get("tainted"):
                if cat: raise ValueError(f"incomplete hazard geometry {country}: {feature.get('id')}")
                continue
            for c in cat:
                hazards.append({"type":"Feature","geometry":feature["geometry"],"properties":{"category":c,"country":country,"osm_id":feature.get("id")}})
            if candidate(t) and geom.geom_type in {"Polygon","MultiPolygon"}:
                candidates.append({"type":"Feature","geometry":feature["geometry"],"properties":{"country":country,"reviewed":False,"osm_id":feature.get("id"),"name":t.get("name","")}})
        manifest["sources"].append({"type":"pilot_osm","country":country,"bbox":bbox,"url":endpoint,"sha256":sha,"osm_timestamp":data["osm3s"]["timestamp_osm_base"]})
    if not hazards: raise ValueError("no hazard geometries extracted")
    collection(root/"hazards.geojson",hazards)
    collection(root/"candidates-unreviewed.geojson",candidates)
    manifest["hazards"]=len(hazards);manifest["unreviewed_candidates"]=len(candidates)
    save(root/"manifest.json",(json.dumps(manifest,indent=2)+"\n").encode())
    print(json.dumps({"hazards":len(hazards),"unreviewed_candidates":len(candidates)}))

if __name__=="__main__":
    main()
