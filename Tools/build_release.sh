#!/bin/bash
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
release_derived_data="${1:-/tmp/CardlyR5ReleaseDerivedData}"
cd "$project_root"
mkdir -p Artifacts
xcodebuild -quiet -project CamCardReplica.xcodeproj -scheme CamCardReplica \
  -configuration Release -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$release_derived_data" ONLY_ACTIVE_ARCH=NO \
  CURRENT_PROJECT_VERSION=2 CODE_SIGNING_ALLOWED=NO build

release_app="$release_derived_data/Build/Products/Release-iphonesimulator/CamCardReplica.app"
release_zip="$project_root/Artifacts/CamCardReplica-1.0-R5-iOS-Simulator.zip"
ditto -c -k --keepParent "$release_app" "$release_zip"
unzip -t "$release_zip"
python3 - "$project_root" "$release_app" "$release_zip" <<'PY'
import hashlib, json, plistlib, subprocess, sys
from datetime import datetime, timezone
from pathlib import Path

root, app, archive = map(Path, sys.argv[1:])
info = plistlib.loads((app/'Info.plist').read_bytes())
sources = sorted(p for p in (root/'CamCardReplica').rglob('*') if p.is_file() and p.name != '.DS_Store')
sources.append(root/'CamCardReplica.xcodeproj/project.pbxproj')
manifest = {
    'builtAtUTC': datetime.now(timezone.utc).isoformat(),
    'configuration': 'Release', 'platform': 'iOS Simulator', 'codeSigningAllowed': False,
    'marketingVersion': info['CFBundleShortVersionString'], 'buildNumber': info['CFBundleVersion'],
    'minimumOSVersion': info['MinimumOSVersion'], 'bundleIdentifier': info['CFBundleIdentifier'],
    'architectures': subprocess.check_output(['xcrun','lipo','-archs',str(app/info['CFBundleExecutable'])],text=True).strip().split(),
    'xcode': subprocess.check_output(['xcodebuild','-version'],text=True).strip(),
    'sdk': subprocess.check_output(['xcrun','--sdk','iphonesimulator','--show-sdk-version'],text=True).strip(),
    'baseCommit': subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip(),
    'builtFromWorkingTree': bool(subprocess.check_output(['git','status','--porcelain'],cwd=root,text=True).strip()),
    'archive': archive.name, 'bytes': archive.stat().st_size,
    'archiveSHA256': hashlib.sha256(archive.read_bytes()).hexdigest(),
    'sourceSHA256': {str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in sources},
    'runtimeValidation': 'Recorded separately in ProjectDocs/StageR5ValidationAndDelivery.md',
}
(root/'Artifacts/R5_BUILD_MANIFEST.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
archives=sorted((root/'Artifacts').glob('*.zip'))
(root/'Artifacts/SHA256SUMS').write_text(''.join(hashlib.sha256(p.read_bytes()).hexdigest()+'  '+p.name+'\n' for p in archives))
print(json.dumps({k:manifest[k] for k in ['archive','bytes','archiveSHA256','architectures','buildNumber']},indent=2))
PY
