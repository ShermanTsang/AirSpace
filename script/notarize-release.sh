#!/usr/bin/env bash
cd "$(dirname "$0")/.."
source ./script/setup.sh
set +x # Never print notarization credentials

zip_path=''
app_path=''
dmg_path=''
keychain_profile=''
while test $# -gt 0; do
    case $1 in
        --zip) zip_path="$2"; shift 2;;
        --app) app_path="$2"; shift 2;;
        --dmg) dmg_path="$2"; shift 2;;
        --keychain-profile) keychain_profile="$2"; shift 2;;
        *) echo "Unknown arg $1" > /dev/stderr; exit 1;;
    esac
done

if test -z "$zip_path" && test -z "$dmg_path"; then
    echo "--zip or --dmg is mandatory" > /dev/stderr; exit 1
fi
if test -n "$zip_path"; then
    if test -z "$app_path"; then echo "--app is mandatory when --zip is passed" > /dev/stderr; exit 1; fi
    if ! test -f "$zip_path"; then echo "$zip_path doesn't exist" > /dev/stderr; exit 1; fi
fi
if test -n "$app_path" && ! test -d "$app_path"; then echo "$app_path doesn't exist" > /dev/stderr; exit 1; fi
if test -n "$dmg_path" && ! test -f "$dmg_path"; then echo "$dmg_path doesn't exist" > /dev/stderr; exit 1; fi

check-developer-id-signature() {
    local path="$1"
    local require_runtime="${2:-true}"
    local details
    if ! details="$(codesign -dv --verbose=4 "$path" 2>&1)"; then
        echo "$path is not signed" > /dev/stderr
        exit 1
    fi
    if ! grep -q '^Authority=Developer ID Application' <<< "$details"; then
        echo "$path is not signed with a Developer ID Application certificate" > /dev/stderr
        exit 1
    fi
    if [[ "$require_runtime" == true ]] && ! grep -q 'runtime' <<< "$details"; then
        echo "$path does not have the hardened runtime enabled" > /dev/stderr
        exit 1
    fi
}

if test -n "$app_path"; then
    check-developer-id-signature "$app_path"
    cli_path="$(dirname "$app_path")/bin/airspace"
    if test -f "$cli_path"; then
        check-developer-id-signature "$cli_path"
    fi
fi
if test -n "$dmg_path"; then
    # Disk images are not executables and don't carry the hardened runtime flag.
    check-developer-id-signature "$dmg_path" false
fi

if [[ -n "$keychain_profile" ]]; then
    auth=(--keychain-profile "$keychain_profile")
else
    : "${APPLE_ID:?APPLE_ID is required when --keychain-profile is not passed}"
    : "${APPLE_APP_SPECIFIC_PASSWORD:?APPLE_APP_SPECIFIC_PASSWORD is required when --keychain-profile is not passed}"
    : "${APPLE_TEAM_ID:?APPLE_TEAM_ID is required when --keychain-profile is not passed}"
    auth=(--apple-id "$APPLE_ID" --password "$APPLE_APP_SPECIFIC_PASSWORD" --team-id "$APPLE_TEAM_ID")
fi

submit-for-notarization() {
    local artifact="$1"
    local result_file
    result_file="$(mktemp)"
    echo "Submitting $artifact to the Apple notary service..."
    if ! xcrun notarytool submit "$artifact" \
        --wait --timeout 30m --output-format json \
        "${auth[@]}" > "$result_file"; then
        rm -f "$result_file"
        echo "Notarization submission failed: $artifact" > /dev/stderr
        exit 1
    fi
    local status
    status="$(plutil -extract status raw -o - "$result_file")"
    local submission_id
    submission_id="$(plutil -extract id raw -o - "$result_file")"
    if [[ "$status" != "Accepted" ]]; then
        echo "Notarization failed with status: $status" > /dev/stderr
        xcrun notarytool log "$submission_id" "${auth[@]}" > /dev/stderr || true
        rm -f "$result_file"
        exit 1
    fi
    echo "Notarization accepted: $submission_id"
    rm -f "$result_file"
}

if test -n "$zip_path"; then
    submit-for-notarization "$zip_path"
    xcrun stapler staple "$app_path"
    xcrun stapler validate "$app_path"
    /usr/sbin/spctl --assess --type execute --verbose=4 "$app_path"
    echo "Stapled and verified: $app_path"
fi

if test -n "$dmg_path"; then
    submit-for-notarization "$dmg_path"
    xcrun stapler staple "$dmg_path"
    xcrun stapler validate "$dmg_path"
    /usr/sbin/spctl --assess --type open --context context:primary-signature --verbose=4 "$dmg_path"
    echo "Stapled and verified: $dmg_path"
fi
