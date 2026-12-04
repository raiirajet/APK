# CONQARO DACH Safety Engine

## Release policy

The real game reads an offline positive H3 resolution-10 allowlist. No cell may be acquired, upgraded, attacked, visited for rewards or earn passive income unless the current safety pack approves it. Country labels are CH, DE, AT only. The importer checks full-cell containment in reviewed public areas and conservatively inset country polygons, as well as intersection with buffered hazard geometry. Existing airport checks remain a second layer. Unknown, malformed, missing and expired packs deny access. A separate fictional training game is not a geographic approval.

The initial bundled pack is intentionally empty/expired: no verified operational DACH dataset has been imported. This is a **release blocker**, not a finished coverage map. Existing owned plots remain in the save, but blocked plots cannot generate passive gold or change ownership via duels. Local reports permanently block a cell on that device. No shared administrator service or server-side enforcement exists yet. Do not publish a multiplayer version until those controls exist. App Store/Play Store country selection must be done independently in the publisher consoles.

## Data preparation (offline, no per-action API requests)

1. Acquire full country boundary GeoJSON for CH, DE, AT (e.g. official surveying sources; geoBoundaries gbOpen ADM0 is a possible starting point, verify accuracy and attribution). Save them as CH.geojson, DE.geojson, AT.geojson. Do not substitute bounding boxes or Geofabrik extract outlines.
2. Obtain up-to-date regional hazard geometry from national data and OSM extracts (https://download.geofabrik.de/europe/dach/). Raw PBF needs GIS processing and completeness review; this tool consumes normalized WGS84 GeoJSON, not raw PBF. Retain source versions, licenses, attribution and update dates. OSM-derived packs must comply with ODbL; supply the required source/derived database access and attribution.
3. Normalize hazard features with properties.category matching BUFFERS in tool/build_dach_safety.py. Include roads, rail, water, restricted sites, private access, schools, emergency/temporary closures, and any locally identified hazards. Polygon, line and point geometry are supported. Ensure full coverage of reviewed areas plus surrounding buffers. Do not infer safety from missing features.
4. Create approved.geojson polygons representing positively reviewed accessible areas (properties.country = CH/DE/AT, reviewed = true). Independent review must verify public access, sufficient space and hazard coverage; do not mark entire countries as reviewed.
5. Install the processing dependencies and generate the pack:
   ```sh
   python -m pip install 'h3>=4,<5' 'shapely>=2,<3' 'pyproj>=3.6,<4'
   python tool/build_dach_safety.py --country-dir data/borders --approved data/approved.geojson --hazards data/hazards.geojson --source-date 2026-12-04T00:00:00Z
   ```
   Replace the example timestamp with the oldest actual source/review date. The generated file expires 30 days after that date. Commit only validated outputs; retain provenance and comply with redistribution terms. A pack with zero approved cells is not published by the importer.
6. Verify border cells, hazards, local reports, GPS errors and stale packs in tests and in field trials. Review the conservative setbacks (policy proposals, not statutory minima). Refresh before expiry; urgent hazards need an admin override channel before public launch.

For large coverage, partition the allowlist into regional tiles and distribute via a cacheable signed manifest; the current simple JSON asset is intended for small pilot areas. No guarantee of safety is made from map data. Players must observe real-world access rules and surroundings.

## Release checklist

- [x] DACH-only allowlist policy and central game-model gate
- [x] Complete-cell geometry screening tool; offline pilot format
- [x] Missing/expired data default deny; GPS uncertainty circle and movement gate
- [x] Local report/suspension mechanism (device only)
- [ ] Acquire, normalize and independently validate actual country/hazard datasets
- [ ] Build and verify pilot packs, then scale to all DACH regions
- [ ] Signed regional updates, admin emergency deny-list and server validation
- [ ] Publisher-console distribution restriction and legal/privacy review
- [ ] Successful app CI and real-device safety tests for this change

## Automated acquisition pilot

The workflow `.github/workflows/dach-data.yml` downloads the full ADM0 boundary files for all three countries and queries three bounded OSM pilot areas (one per country). It archives raw source geometry, hazard classifications, explicitly unreviewed candidate polygons and source metadata/hashes as a seven-day review artifact. It never commits or enables a safety pack. Boundary license metadata and OSM attribution are preserved. An import failure does not enable any cells. The pilot is intentionally small to avoid large downloads and public API load. For all DACH, migrate hazard acquisition to regional Geofabrik PBF extracts and audited normalization, and verify complete local coverage. Candidate polygons are not verified safe, including around bbox edges. Only after independent review and coverage checks may the separate approved pack builder be used.

Source references: https://www.geoboundaries.org/api and https://download.geofabrik.de/europe/dach/ and https://www.openstreetmap.org/copyright

## Full DACH acquisition (replaces automatic pilot import)

Workflow `.github/workflows/dach-full.yml` processes the CH and AT country extracts and all German states using 14 regional extracts; Brandenburg includes Berlin and Niedersachsen includes Bremen. Sources: https://download.geofabrik.de/europe/dach/ and https://download.geofabrik.de/europe/germany.html. The full country boundary job is independent. PBF inputs are checksum checked, filtered and streamed using Osmium/pyosmium. Each region publishes compressed hazard and unreviewed candidate layers, geometry issues and source metadata. A failed region must be rerun; even successful imports are not approval. The outputs need cross-region deduplication, hazard buffer union across borders, additional authoritative local datasets, access and completeness review, and conversion of reviewed areas into versioned H3 safety packs before gameplay. No automated import may write directly into the game allowlist. Store review artifacts outside Git history. Artifact retention is three days; archive required sources under ODbL and source licenses before expiry. This manual/one-time push workflow is not a periodic schedule. GitHub Actions minutes and artifact storage may consume account quotas or incur charges. Parallelism is limited to two extraction jobs; each has a 40 minute timeout. The full workflow has not been validated on the entire dataset.

## v0.8.7 policy revision
The user chose a 1 km capture radius and removal of the expanded hazard allowlist. The runtime no longer uses the reviewed safety pack. Administrative DACH region checks, original airport buffers, local blocks, GPS freshness/accuracy and original movement guard remain. A geographic data download at build time generates a simplified administrative border only, not a safety map. Capture distance is measured to the hexagon centre and includes GPS uncertainty. Rent and local duels retain their original physical-presence rules. The full hazard import workflow is manual only and does not control play. Do not describe this local test version as fully safety-reviewed or ready for public multiplayer release. Attribution/source metadata is embedded in the generated border asset.
