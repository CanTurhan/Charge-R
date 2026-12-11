#!/bin/bash
# Run from the user's normal Terminal with their existing Xcode Apple account.
# Uploads a build to App Store Connect; does not submit a public App Store release.
set -euo pipefail
umask 077
charge_r_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$charge_r_root"
mkdir -p build/testflight

if ! python3 scripts/verify_testflight_archive.py; then
  charge_r_flutter="${CHARGER_FLUTTER_BIN:-$(command -v flutter || true)}"
  if [[ -z "$charge_r_flutter" ]]; then
    printf 'Flutter was not found. Set CHARGER_FLUTTER_BIN or add Flutter to PATH.\n' >&2
    exit 1
  fi
  printf 'Building the current Charge-R release archive.\n'
  "$charge_r_flutter" build ipa --release --no-codesign --no-pub \
    --dart-define-from-file=config/services.release.local.json \
    > build/testflight/archive-build.log 2>&1 || {
      printf 'Archive failed. See build/testflight/archive-build.log.\n' >&2
      exit 1
    }
  python3 scripts/verify_testflight_archive.py --write-manifest
fi

printf 'Signing and uploading the verified Charge-R archive using your Xcode account.\n'
xcodebuild -exportArchive \
  -archivePath "$charge_r_root/build/ios/archive/Runner.xcarchive" \
  -exportOptionsPlist "$charge_r_root/ios/ExportOptions-TestFlight.plist" \
  -exportPath "$charge_r_root/build/testflight/upload" \
  -allowProvisioningUpdates \
  > build/testflight/testflight-upload.log 2>&1 || {
    printf 'Apple signing/upload failed. See build/testflight/testflight-upload.log.\n' >&2
    exit 1
  }

python3 - <<'PY'
import json
from datetime import datetime, timezone
from pathlib import Path
path = Path('build/testflight/release-manifest.json')
data = json.loads(path.read_text())
data['uploaded'] = True
data['uploadCommandCompletedAt'] = datetime.now(timezone.utc).isoformat()
data['testflightProcessingVerified'] = False
path.write_text(json.dumps(data, indent=2) + '\n')
print(f"Upload command completed for Charge-R {data['version']} ({data['build']}).")
print('Check App Store Connect > Charge-R > TestFlight for Apple processing and tester availability.')
PY
