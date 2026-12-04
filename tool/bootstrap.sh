#!/usr/bin/env bash
set -euo pipefail
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
flutter create --platforms=android,ios --org ch.conqaro.cards --project-name app --no-pub "$tmp/app"
for platform in android ios; do
  if [ ! -d "$platform" ]; then cp -R "$tmp/app/$platform" "$platform"; fi
done
python3 - <<'PY'
from pathlib import Path
p=Path('android/app/src/main/AndroidManifest.xml')
s=p.read_text()
for permission in ['INTERNET','ACCESS_FINE_LOCATION','ACCESS_COARSE_LOCATION']:
    if f'android.permission.{permission}' not in s:
        s=s.replace('<application', f'<uses-permission android:name="android.permission.{permission}"/>\n    <application',1)
s=s.replace('android:label="app"','android:label="CONQARO Karten"')
p.write_text(s)
for folder in ['drawable','drawable-v21']:
    q=Path('android/app/src/main/res')/folder/'launch_background.xml'
    if q.exists(): q.write_text('<layer-list xmlns:android="http://schemas.android.com/apk/res/android"><item android:drawable="@android:color/black"/></layer-list>')
for folder in ['values','values-night','values-v31','values-night-v31']:
    q=Path('android/app/src/main/res')/folder/'styles.xml'
    if q.exists():
        s=q.read_text().replace('@android:color/white','@android:color/black')
        q.write_text(s)
p=Path('ios/Runner/Info.plist')
s=p.read_text()
if 'NSLocationWhenInUseUsageDescription' not in s:
    s=s.replace('<dict>','<dict>\n\t<key>NSLocationWhenInUseUsageDescription</key>\n\t<string>Your location verifies territory claims while playing.</string>',1)
if 'NSPhotoLibraryUsageDescription' not in s:
    s=s.replace('<dict>','<dict>\n\t<key>NSPhotoLibraryUsageDescription</key>\n\t<string>Choose a local profile photo.</string>',1)
s=s.replace('<string>App</string>','<string>CONQARO</string>').replace('<string>app</string>','<string>CONQARO</string>')
p.write_text(s)
PY

# Native launcher artwork is generated after scaffolding both platforms.
if [ -f assets/game/conqaro_logo.png ]; then
  python3 tool/prepare_brand.py
  flutter pub get
  dart run flutter_launcher_icons
else
  echo 'Brand artwork not uploaded yet; retaining the default launcher icon.'
fi

# The region gate uses administrative boundaries only, not hazard allowlists.
if [ ! -s assets/game/dach_region.json ]; then
  python3 tool/prepare_dach_region.py
fi
