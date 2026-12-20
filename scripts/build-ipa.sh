#!/usr/bin/env bash
# Build HideSecond and package an ad-hoc signed IPA with the App Group
# entitlements embedded (adapted from GestaltX's GPL-3.0 build script).
# Re-signing tools such as AltStore / SideStore / Feather read the
# entitlements from the existing signature to decide which App Groups to
# register, so an unsigned IPA would end up without an App Group.
#
# Usage: scripts/build-ipa.sh [output-dir]   (default: build/ipa)
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="$(mkdir -p "${1:-$root/build/ipa}" && cd "${1:-$root/build/ipa}" && pwd)"
cd "$root"

version="$(sed -n 's/^[[:space:]]*MARKETING_VERSION = \(.*\);/\1/p' HideSecond.xcodeproj/project.pbxproj | sort -u)"
if [[ -z "$version" || "$(wc -l <<< "$version")" -ne 1 ]]; then
  echo "Error: expected one MARKETING_VERSION, found: ${version:-none}" >&2
  exit 1
fi
echo "==> Building HideSecond $version"

xcodebuild -quiet \
  -project HideSecond.xcodeproj \
  -target HideSecond \
  -configuration Release \
  -sdk iphoneos \
  ARCHS=arm64 \
  SYMROOT="$root/build" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  build

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/Payload" "$out"
cp -R "$root/build/Release-iphoneos/HideSecond.app" "$stage/Payload/"
app="$stage/Payload/HideSecond.app"

echo "==> Ad-hoc signing with entitlements"
codesign -f -s - --entitlements HideSecond/HideSecond.entitlements "$app"

codesign --verify --strict "$app"
python3 - "$app" <<'VERIFY_ENTITLEMENTS'
import plistlib, subprocess, sys
bundle = sys.argv[1]
subprocess.run(["codesign", "--verify", "--strict", bundle], check=True)
result = subprocess.run(["codesign", "-d", "--entitlements", "-", "--xml", bundle], capture_output=True, check=True)
entitlements = plistlib.loads(result.stdout)
groups = entitlements.get("com.apple.security.application-groups", [])
if not isinstance(groups, list) or not groups:
    raise SystemExit("Missing usable App Group entitlements in the signed bundle")
if entitlements.get("com.apple.developer.team-identifier"):
    raise SystemExit("A developer Team ID must not be embedded in the ad-hoc package")
metadata = subprocess.run(["codesign", "-dvv", bundle], capture_output=True, text=True, check=True).stderr
if "Signature=adhoc" not in metadata or "TeamIdentifier=not set" not in metadata:
    raise SystemExit("Expected an ad-hoc signature without a developer identity")
print("App retains App Group entitlements with an ad-hoc signature.")
VERIFY_ENTITLEMENTS

ipa="$out/HideSecond_$version.ipa"
(cd "$stage" && zip -qry "$stage/HideSecond_$version.ipa" Payload)
mv -f "$stage/HideSecond_$version.ipa" "$ipa"
echo "==> Wrote $ipa"

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  {
    echo "version=$version"
    echo "ipa=$ipa"
  } >> "$GITHUB_OUTPUT"
fi
