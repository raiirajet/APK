#!/usr/bin/env python3
"""Build a compact DACH administrative-boundary asset, no hazard allowlist."""
import json, time
from pathlib import Path
from urllib.request import Request, urlopen
from shapely.geometry import shape, Polygon, MultiPolygon
from shapely.ops import unary_union, transform
from pyproj import Transformer

def get(url):
    for attempt in range(3):
        try:
            with urlopen(Request(url,headers={"User-Agent":"CONQARO-region-build/1.0"}),timeout=90) as response:
                return json.load(response)
        except Exception:
            if attempt==2: raise
            time.sleep(2*(attempt+1))

forward=Transformer.from_crs("EPSG:4326","EPSG:3035",always_xy=True).transform
reverse=Transformer.from_crs("EPSG:3035","EPSG:4326",always_xy=True).transform
sources=[]; shapes=[]
for code in ("CHE","DEU","AUT"):
    metadata=get(f"https://www.geoboundaries.org/api/current/gbOpen/{code}/ADM0/")
    collection=get(metadata["gjDownloadURL"])
    geometries=[shape(f["geometry"]) for f in collection["features"]]
    if not geometries or any(g.is_empty or not g.is_valid or g.geom_type not in ("Polygon","MultiPolygon") for g in geometries):
        raise ValueError(f"Invalid {code} boundary")
    shapes.extend(transform(forward,g) for g in geometries)
    sources.append({"country":code,"url":metadata["gjDownloadURL"],"license":metadata.get("boundaryLicense"),"source":metadata.get("boundarySource"),"year":metadata.get("boundaryYearRepresented")})
# Union DACH so shared borders do not create dead strips. Inset the external
# border by 35m to compensate for the simplified representation (10m).
merged=unary_union(shapes).buffer(-35).simplify(10,preserve_topology=True)
polygons=[merged] if isinstance(merged,Polygon) else list(merged.geoms)
def ring(r):
    return [[round(x,6),round(y,6)] for x,y in r.coords]
out=[]
for poly in polygons:
    if poly.is_empty or poly.area<100: continue
    geo=transform(reverse,poly)
    out.append({"bounds":[round(x,6) for x in geo.bounds],"rings":[ring(geo.exterior),*[ring(h) for h in geo.interiors]]})
if not out: raise ValueError("No DACH geometry")
target=Path("assets/game/dach_region.json")
target.write_text(json.dumps({"schema":1,"sources":sources,"polygons":out},separators=(",",":")),encoding="utf-8")
print(f"DACH administrative geometry: {len(out)} polygons, {target.stat().st_size} bytes")
