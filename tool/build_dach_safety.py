#!/usr/bin/env python3
"""Build a local, reviewed DACH H3 allowlist from WGS84 GeoJSON.
Never infer public access from absence of a mapped hazard.
"""
import argparse
import json
import os
from datetime import datetime, timedelta, timezone
from pathlib import Path

import h3
from pyproj import Transformer
from shapely.geometry import shape, Polygon, mapping
from shapely.ops import transform, unary_union
from shapely.strtree import STRtree

COUNTRIES = ("CH", "DE", "AT")
# Conservative game-policy buffers in metres, not statutory distances.
BUFFERS = {
    "motorway": 50, "main_road": 20, "railway": 30, "rail_crossing": 50,
    "airport": 100, "military": 100, "prison": 50, "power": 50,
    "construction": 30, "industrial": 50, "water": 15, "dam": 100,
    "dangerous_trail": 50, "school": 30, "childcare": 30,
    "playground": 20, "hospital": 30, "cemetery": 10,
    "private": 25, "parking": 20, "emergency": 100, "admin": 50,
    "other_road": 15,
}
FORWARD = Transformer.from_crs("EPSG:4326", "EPSG:3035", always_xy=True).transform
REVERSE = Transformer.from_crs("EPSG:3035", "EPSG:4326", always_xy=True).transform

def features(path):
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("type") != "FeatureCollection":
        raise ValueError(f"{path}: expected a WGS84 GeoJSON FeatureCollection")
    for feature in data["features"]:
        geom = shape(feature["geometry"])
        if geom.is_empty or not geom.is_valid:
            raise ValueError(f"{path}: invalid or empty geometry")
        x1, y1, x2, y2 = geom.bounds
        if not (-180 <= x1 <= x2 <= 180 and -90 <= y1 <= y2 <= 90):
            raise ValueError(f"{path}: coordinates are not WGS84 longitude/latitude")
        yield geom, feature.get("properties") or {}

def polygon(geom):
    if geom.geom_type not in ("Polygon", "MultiPolygon"):
        raise ValueError("country and reviewed public areas must be polygons")
    return geom

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--country-dir", type=Path, required=True, help="CH.geojson, DE.geojson, AT.geojson; full verified borders")
    parser.add_argument("--approved", type=Path, required=True, help="positively reviewed public-area polygons")
    parser.add_argument("--hazards", type=Path, required=True, help="normalized hazard geometries and category")
    parser.add_argument("--source-date", required=True, help="UTC timestamp of oldest source or review; not the export date")
    parser.add_argument("--output", type=Path, default=Path("assets/game/dach_safety.json"))
    args = parser.parse_args()
    now = datetime.now(timezone.utc)
    source = datetime.fromisoformat(args.source_date.replace("Z", "+00:00"))
    if source.tzinfo is None:
        raise ValueError("source-date needs a UTC offset")
    source = source.astimezone(timezone.utc)
    expires = source + timedelta(days=30)
    if source > now or expires <= now:
        raise ValueError("source data is stale or in the future")
    countries = {}
    for country in COUNTRIES:
        geoms = [transform(FORWARD, polygon(g)) for g, _ in features(args.country_dir / f"{country}.geojson")]
        if not geoms:
            raise ValueError(f"missing {country} boundary")
        countries[country] = unary_union(geoms).buffer(-110)
    hazards = []
    for geom, props in features(args.hazards):
        category = props.get("category")
        if category not in BUFFERS:
            raise ValueError(f"unknown hazard category: {category}")
        # Extra margin for source error and projected distances.
        hazards.append(transform(FORWARD, geom).buffer(BUFFERS[category] * 1.10 + 5))
    if not hazards:
        raise ValueError("hazard dataset must not be empty")
    index = STRtree(hazards)
    cells = {}
    for geom, props in features(args.approved):
        country = props.get("country")
        # A human reviewer must verify access and complete local hazard coverage.
        if country not in COUNTRIES or props.get("reviewed") is not True:
            raise ValueError("approved area needs country and reviewed=true")
        area = transform(FORWARD, polygon(geom)).buffer(-25).intersection(countries[country])
        if area.is_empty:
            continue
        if area.geom_type not in ("Polygon", "MultiPolygon"):
            area = unary_union([p for p in getattr(area, "geoms", []) if p.geom_type in ("Polygon", "MultiPolygon")])
        if area.is_empty:
            continue
        for cell in h3.geo_to_cells(mapping(transform(REVERSE, area)), 10):
            boundary = Polygon([(lon, lat) for lat, lon in h3.cell_to_boundary(cell)])
            projected = transform(FORWARD, boundary)
            if not area.covers(projected):
                continue
            if len(index.query(projected, predicate="intersects")):
                continue
            if cell in cells and cells[cell] != country:
                raise ValueError("conflicting country for H3 cell")
            cells[cell] = country
    if not cells:
        raise ValueError("no safe cells; no replacement pack written")
    pack = {
        "schema": 1, "resolution": 10, "source": "reviewed-dach-v1",
        "generated_at": now.isoformat(), "expires_at": expires.isoformat(),
        "source_date": source.isoformat(), "cells": cells,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    tmp = args.output.with_suffix(".tmp")
    tmp.write_text(json.dumps(pack, sort_keys=True, separators=(",", ":")) + "\n", encoding="utf-8")
    os.replace(tmp, args.output)
    print(f"Approved {len(cells)} H3 cells; expires {expires.isoformat()}")

if __name__ == "__main__":
    main()
