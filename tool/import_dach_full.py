#!/usr/bin/env python3
"""Stream all selected Geofabrik extracts into compressed review layers.
Never turns OSM features into verified playable cells."""
import argparse
import gzip
import hashlib
import json
import os
import shutil
import subprocess
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path
from urllib.request import Request, urlopen
import osmium
from shapely import wkb
from shapely.geometry import mapping, Polygon
from import_dach_data import categories, candidate, fetch, save, ISO

STATES = ("baden-wuerttemberg", "bayern", "brandenburg", "hamburg", "hessen",
          "mecklenburg-vorpommern", "niedersachsen", "nordrhein-westfalen",
          "rheinland-pfalz", "saarland", "sachsen", "sachsen-anhalt",
          "schleswig-holstein", "thueringen")
# Brandenburg includes Berlin and Niedersachsen includes Bremen.
REGIONS = {"CH": ("CH", "switzerland"), "AT": ("AT", "austria")}
REGIONS.update({s: ("DE", "germany/"+s+"/"+s) for s in STATES})
BASE = "https://download.geofabrik.de/europe/"
KEYS = ["highway","railway","aeroway","military","landuse","amenity","leisure","power",
        "waterway","natural","access","foot","sac_scale","barrier","emergency","man_made",
        "hazard","construction","building","access:conditional","foot:conditional"]

def download(url, path):
    req = Request(url, headers={"User-Agent":"CONQARO-DACH-review/1.0"})
    sha = hashlib.sha256()
    md5 = hashlib.md5()
    with urlopen(req, timeout=180) as response, path.open("wb") as dest:
        while chunk := response.read(1024*1024):
            dest.write(chunk); sha.update(chunk); md5.update(chunk)
    expected = fetch(url+".md5").decode().split()[0].lower()
    if md5.hexdigest()!=expected:
        raise ValueError("PBF checksum mismatch; snapshot may have changed")
    return sha.hexdigest()

class ReviewHandler(osmium.SimpleHandler):
    def __init__(self, country, region, root, hazards, candidates, issues):
        super().__init__()
        self.country=country; self.region=region; self.root=root
        self.hazards=hazards; self.candidates=candidates; self.issues=issues
        self.factory=osmium.geom.WKBFactory()
        self.count=Counter(); self.relations=set(); self.areas=set()

    def emit(self, obj, kind, make):
        tags=dict(obj.tags); cats=categories(tags)
        is_candidate=kind=="area" and candidate(tags)
        if not cats and not is_candidate: return
        self.count["matched"]+=1
        ident=f"{kind}/{obj.id}"
        try:
            geom=wkb.loads(make(obj), hex=True)
            # A closed hazard way may represent an area: use its interior too.
            if kind=="way" and geom.geom_type=="LineString" and geom.is_ring:
                geom=Polygon(geom)
            if geom.is_empty or not geom.is_valid: raise ValueError("invalid geometry")
            geometry=mapping(geom)
        except Exception as exc:
            self.issue(ident, str(exc))
            return
        for cat in sorted(cats):
            self.write(self.hazards, geometry, {"category":cat,"country":self.country,"region":self.region,"osm_id":ident})
            self.count["hazards"]+=1
        if is_candidate and geom.geom_type in {"Polygon","MultiPolygon"}:
            self.write(self.candidates, geometry, {"country":self.country,"region":self.region,"reviewed":False,"osm_id":ident})
            self.count["unreviewed_candidates"]+=1

    def write(self, dest, geom, props):
        dest.write(json.dumps({"type":"Feature","geometry":geom,"properties":props},separators=(",",":"))+"\n")

    def issue(self, ident, reason):
        self.count["unresolved"]+=1
        self.issues.write(json.dumps({"osm_id":ident,"reason":reason[:300]})+"\n")

    def node(self,n):
        self.emit(n,"node",self.factory.create_point)
    def way(self,w):
        self.emit(w,"way",self.factory.create_linestring)
    def relation(self,r):
        if categories(dict(r.tags)):
            self.relations.add(r.id)
    def area(self,a):
        if not a.from_way():
            self.areas.add(a.orig_id())
        self.emit(a,"area",self.factory.create_multipolygon)

    def finish(self):
        for ident in self.relations-self.areas:
            self.issue(f"relation/{ident}","no assembled polygon; requires separate review")

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--region",required=True,choices=REGIONS)
    p.add_argument("--output",type=Path,default=Path("data/full"))
    a=p.parse_args()
    country, rel=REGIONS[a.region]
    root=a.output/a.region; root.mkdir(parents=True,exist_ok=True)
    work=Path(os.environ.get("RUNNER_TEMP","/tmp"))/("conqaro-"+a.region)
    work.mkdir(parents=True,exist_ok=True)
    raw=work/"source.osm.pbf"; filtered=work/"filtered.osm.pbf"
    url=BASE+rel+"-latest.osm.pbf"
    sha=download(url,raw)
    stamp=subprocess.check_output(["osmium","fileinfo","-g","header.option.osmosis_replication_timestamp",str(raw)],text=True).strip()
    if not stamp: raise ValueError("missing source replication timestamp")
    if datetime.fromisoformat(stamp.replace("Z","+00:00"))>datetime.now(timezone.utc): raise ValueError("future timestamp")
    subprocess.run(["osmium","tags-filter",str(raw),*[f"nwr/{key}" for key in KEYS],"-o",str(filtered),"--overwrite"],check=True)
    raw.unlink()
    with gzip.open(root/"hazards.geojsonl.gz","wt",encoding="utf-8") as hz, gzip.open(root/"candidates-unreviewed.geojsonl.gz","wt",encoding="utf-8") as ca, gzip.open(root/"geometry-issues.jsonl.gz","wt",encoding="utf-8") as issues:
        handler=ReviewHandler(country,a.region,root,hz,ca,issues)
        # A sparse on-disk node index limits RAM for large regional extracts.
        handler.apply_file(str(filtered),locations=True,idx="sparse_file_array,"+str(work/"nodeindex"))
        handler.finish()
    if not handler.count["hazards"]: raise ValueError("no hazards")
    manifest={"country":country,"region":a.region,"source":url,"source_sha256":sha,
        "osm_timestamp":stamp,"retrieved_at":datetime.now(timezone.utc).isoformat(),
        "status":"UNREVIEWED","approval":False,"counts":dict(handler.count),
        "attribution":"© OpenStreetMap contributors; ODbL https://www.openstreetmap.org/copyright",
        "limitations":"Extract clipping, missing tags, unresolved geometry, cross-region hazards and public access require validation."}
    (root/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n",encoding="utf-8")
    shutil.rmtree(work)
    print(json.dumps(manifest))
if __name__=="__main__":
    main()
