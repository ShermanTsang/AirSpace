#!/usr/bin/env bash
cd "$(dirname "$0")/.."
source ./script/setup.sh

build_version='' # mandatory
app_path=''
output_path=''
codesign_identity='-'
while test $# -gt 0; do
    case $1 in
        --build-version) build_version="$2"; shift 2;;
        --app) app_path="$2"; shift 2;;
        --output) output_path="$2"; shift 2;;
        --codesign-identity) codesign_identity="$2"; shift 2;;
        *) echo "Unknown arg $1" > /dev/stderr; exit 1;;
    esac
done

if test -z "$build_version"; then echo "--build-version is mandatory" > /dev/stderr; exit 1; fi
if test -z "$app_path"; then app_path=".release/AirSpace-v$build_version/AirSpace.app"; fi
if test -z "$output_path"; then output_path=".release/AirSpace-v$build_version.dmg"; fi
if ! test -d "$app_path"; then echo "$app_path doesn't exist" > /dev/stderr; exit 1; fi

staging_dir="$(mktemp -d "${TMPDIR:-/tmp}/airspace-dmg.XXXXXX")"
trap 'rm -rf "$staging_dir"' EXIT

ditto "$app_path" "$staging_dir/AirSpace.app"
ln -s /Applications "$staging_dir/Applications"

mkdir -p "$(dirname "$output_path")"
rm -f "$output_path"
hdiutil create \
    -volname "AirSpace" \
    -srcfolder "$staging_dir" \
    -ov -format UDZO -quiet \
    "$output_path"
hdiutil verify -quiet "$output_path"

if [[ -n "$codesign_identity" && "$codesign_identity" != "-" ]]; then
    codesign --force --sign "$codesign_identity" --timestamp "$output_path"
    codesign --verify "$output_path"
fi
