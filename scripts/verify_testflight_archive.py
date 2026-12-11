#!/usr/bin/env python3
"""Check the current Charge-R archive without printing provider credentials."""
import argparse
import hashlib
import json
import plistlib
import re
import struct
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / 'build/ios/archive/Runner.xcarchive'
MANIFEST = ROOT / 'build/testflight/release-manifest.json'
CONFIG = ROOT / 'config/services.release.local.json'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def source_digest():
    files = list((ROOT / 'lib').rglob('*.dart')) + list((ROOT / 'assets').rglob('*'))
    files += [ROOT / name for name in [
        'pubspec.yaml', 'pubspec.lock', 'ios/Podfile', 'ios/Podfile.lock',
        'ios/Runner/Info.plist', 'ios/Runner/AppDelegate.swift',
        'ios/Runner/Runner-Bridging-Header.h', 'ios/Runner/GeneratedPluginRegistrant.m',
        'ios/Runner/GoogleService-Info.plist', 'ios/Runner.xcodeproj/project.pbxproj',
        'ios/Flutter/AppFrameworkInfo.plist',
    ]]
    result = hashlib.sha256()
    for path in sorted(set(p for p in files if p.is_file())):
        result.update(path.relative_to(ROOT).as_posix().encode())
        result.update(b'\0')
        result.update(path.read_bytes())
        result.update(b'\0')
    return result.hexdigest()


def is_arm64(path):
    with path.open('rb') as handle:
        header = handle.read(4096)
    if header[:4] == b'\xcf\xfa\xed\xfe':
        return struct.unpack_from('<I', header, 4)[0] == 0x0100000C
    if header[:4] == b'\xfe\xed\xfa\xcf':
        return struct.unpack_from('>I', header, 4)[0] == 0x0100000C
    if header[:4] in (b'\xca\xfe\xba\xbe', b'\xca\xfe\xba\xbf'):
        count = struct.unpack_from('>I', header, 4)[0]
        size = 32 if header[:4] == b'\xca\xfe\xba\xbf' else 20
        return any(struct.unpack_from('>I', header, 8 + i * size)[0] == 0x0100000C
                   for i in range(count))
    return False


def inspect():
    version = re.search(r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$',
                        (ROOT / 'pubspec.yaml').read_text(), re.MULTILINE)
    if version is None:
        raise ValueError('pubspec version must include a build number.')
    config = json.loads(CONFIG.read_text())
    if not config.get('CHARGER_GEOAPIFY_API_KEY'):
        raise ValueError('Release map configuration is missing.')
    if config.get('CHARGER_BACKEND_ENABLED') is not True:
        raise ValueError('The release configuration must enable the existing production backend.')
    if config.get('CHARGER_FIREBASE_EMULATOR_HOST'):
        raise ValueError('A TestFlight build cannot use local emulators.')
    info_path = ARCHIVE / 'Products/Applications/Runner.app/Info.plist'
    info = plistlib.loads(info_path.read_bytes())
    if info.get('CFBundleIdentifier') != 'com.can.charger':
        raise ValueError('The archive belongs to a different app.')
    if (info.get('CFBundleShortVersionString'), info.get('CFBundleVersion')) != version.groups():
        raise ValueError('The archive version/build is stale. Build the current release first.')
    if not {'en', 'tr'}.issubset(set(info.get('CFBundleLocalizations', []))):
        raise ValueError('The archive is missing the new language configuration.')
    executable = info_path.parent / info['CFBundleExecutable']
    framework = info_path.parent / 'Frameworks/App.framework/App'
    if not is_arm64(executable) or not is_arm64(framework):
        raise ValueError('The native app and Flutter release framework must support arm64.')
    return {
        'bundleIdentifier': 'com.can.charger',
        'version': version[1], 'build': version[2],
        'archive': str(ARCHIVE),
        'sourceSha256': source_digest(), 'releaseConfigSha256': digest(CONFIG),
        'nativeExecutableSha256': digest(executable),
        'flutterExecutableSha256': digest(framework),
        'localizations': info['CFBundleLocalizations'],
        'minimumIOS': info.get('MinimumOSVersion'),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--write-manifest', action='store_true',
                        help='Only use immediately after a successful fresh release archive.')
    args = parser.parse_args()
    try:
        current = inspect()
        if args.write_manifest:
            current['verifiedAt'] = datetime.now(timezone.utc).isoformat()
            current['signingStatus'] = 'pending-export'
            current['uploaded'] = False
            MANIFEST.parent.mkdir(parents=True, exist_ok=True)
            MANIFEST.write_text(json.dumps(current, indent=2) + '\n')
            MANIFEST.chmod(0o600)
        else:
            saved = json.loads(MANIFEST.read_text())
            if any(saved.get(key) != value for key, value in current.items()):
                raise ValueError('Source, release configuration or archive changed after validation.')
        print(f"Verified Charge-R {current['version']} ({current['build']}), arm64, TR/EN.")
    except (OSError, ValueError, KeyError, struct.error) as error:
        print('Archive verification failed:', error)
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
