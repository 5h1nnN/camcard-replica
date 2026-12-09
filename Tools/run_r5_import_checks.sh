#!/bin/bash
set -euo pipefail
project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"
r5_device="${1:?Pass the dedicated R5 simulator UDID}"
r5_output="${2:-$(mktemp -d /tmp/CardlyR5-ImportChecks.XXXXXX)}"
mkdir -p "$r5_output"
r5_output="$(cd "$r5_output" && pwd)"
if compgen -G "$r5_output/*.xcresult" > /dev/null; then
  echo "Choose a new output directory; existing evidence will not be overwritten" >&2
  exit 1
fi
python3 - "$r5_device" <<'PY'
import json, subprocess, sys
devices=json.loads(subprocess.check_output(['xcrun','simctl','list','devices','available','-j']))['devices']
flat=[d for rows in devices.values() for d in rows]
chosen=next(d for d in flat if d['udid']==sys.argv[1])
assert chosen['name']=='Cardly-R5-Validation' and chosen['state']=='Booted', 'Use the dedicated booted R5 simulator only'
assert all(d['state']!='Booted' or d['udid']==sys.argv[1] for d in flat), 'Do not boot multiple simulators'
PY
r5_build_args=(-quiet -project CamCardReplica.xcodeproj -scheme CamCardReplica
  -destination "platform=iOS Simulator,id=$r5_device" -derivedDataPath /tmp/CardlyR5DerivedData
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 CODE_SIGNING_ALLOWED=NO)
xcodebuild "${r5_build_args[@]}" build-for-testing > "$r5_output/SystemBuild.log" 2>&1
python3 Tools/prepare_r5_system_tests.py /tmp/CardlyR5DerivedData "$r5_device" "$r5_output/SystemIntegration.xctestrun"
r5_args=(-quiet -xctestrun "$r5_output/SystemIntegration.xctestrun"
  -destination "platform=iOS Simulator,id=$r5_device"
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1)

# Run after the full/limited/denied cases and cleanup. All inputs are synthetic.
xcrun simctl addmedia "$r5_device" TestData/SystemImportFormats/multi.heic
xcrun simctl privacy "$r5_device" reset contacts shinn.CamCardReplica
xcrun simctl privacy "$r5_device" reset contacts-limited shinn.CamCardReplica
xcodebuild "${r5_args[@]}" -resultBundlePath "$r5_output/RealUIFinal.xcresult" \
  -only-testing:CamCardReplicaUITests/RealSystemIntegrationUITests/testRealPhotoImportAndFirstContactsPermissionCreateThenUpdate \
  test-without-building > "$r5_output/RealUIFinal.log" 2>&1
xcodebuild "${r5_args[@]}" -resultBundlePath "$r5_output/RealUIFinalReadback.xcresult" \
  -only-testing:CamCardReplicaTests/SystemContactsIntegrationTests/testReadBackRealUIExportAndItsAutomaticFinalFieldChain \
  -only-testing:CamCardReplicaTests/SystemContactsIntegrationTests/testReadBackRealImportedHEIC \
  test-without-building > "$r5_output/RealUIFinalReadback.log" 2>&1
xcodebuild "${r5_args[@]}" -resultBundlePath "$r5_output/FinalContactCleanup.xcresult" \
  -only-testing:CamCardReplicaTests/SystemContactsIntegrationTests/testCleanUpOnlyTheRealUIFixture \
  test-without-building > "$r5_output/FinalContactCleanup.log" 2>&1

# Set a new import date so the known JPEG is the newest photo in the picker.
touch TestData/SystemImportFormats/multi.jpg
xcrun simctl addmedia "$r5_device" TestData/SystemImportFormats/multi.jpg
xcodebuild "${r5_args[@]}" -resultBundlePath "$r5_output/JPEGImport.xcresult" \
  -only-testing:CamCardReplicaUITests/RealSystemIntegrationUITests/testLatestRealPhotoFormatCanBeImportedAndSaved \
  test-without-building > "$r5_output/JPEGImport.log" 2>&1
xcodebuild "${r5_args[@]}" -resultBundlePath "$r5_output/JPEGReadback.xcresult" \
  -only-testing:CamCardReplicaTests/SystemContactsIntegrationTests/testReadBackRealImportedJPEG \
  test-without-building > "$r5_output/JPEGReadback.log" 2>&1
echo "Evidence: $r5_output"
