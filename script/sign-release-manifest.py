"""Generate and sign the Walnut manifest for the AirSpace release ZIP."""

import base64
import binascii
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile


def main():
    tag = os.environ["TAG"]
    repository_id = int(os.environ["REPOSITORY_ID"])
    key_id = os.environ["RELEASE_MANIFEST_KEY_ID"]
    match = re.fullmatch(
        r"v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z]+([.-][0-9A-Za-z]+)*)?",
        tag,
    )
    if not match or len(tag) > 128 or repository_id <= 0:
        raise SystemExit("Invalid release tag or GitHub repository ID")
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,127}", key_id):
        raise SystemExit("Invalid Walnut signing key ID")

    major, minor, patch = map(int, match.group(1, 2, 3))
    version_code = major * 1_000_000 + min(minor, 999) * 1_000 + min(patch, 999)
    if not 0 < version_code <= 2**63 - 1:
        raise SystemExit("Release version code must be a positive 64-bit integer")
    version = tag[1:]
    archive = Path(f"AirSpace-{tag}.zip")
    if not archive.is_file() or not archive.stat().st_size:
        raise SystemExit("The release ZIP is missing or empty")
    digest = hashlib.sha256()
    with archive.open("rb") as package:
        for chunk in iter(lambda: package.read(1024 * 1024), b""):
            digest.update(chunk)

    try:
        seed = base64.b64decode(os.environ["RELEASE_MANIFEST_SIGNING_KEY"].strip(), validate=True)
    except binascii.Error:
        raise SystemExit("The Walnut signing key must be a base64-encoded Ed25519 seed") from None
    if len(seed) != 32:
        raise SystemExit("The Walnut signing key must decode to a 32-byte Ed25519 seed")

    manifest = {
        "schema_version": 1,
        "app_code": "air-space",
        "repository_id": repository_id,
        "tag": tag,
        "version": version,
        "title": f"AirSpace {version}",
        "version_code": version_code,
        "channel": "beta" if match[4] else "stable",
        "issued_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "signing_key_id": key_id,
        "artifacts": [{
            "filename": archive.name,
            "platform": "macos",
            "arch": "universal",
            "package_type": "zip",
            "size_bytes": archive.stat().st_size,
            "sha256": digest.hexdigest(),
        }],
    }
    manifest_file = Path("manifest.json")
    manifest_file.write_bytes((json.dumps(manifest, indent=2) + "\n").encode("utf-8"))
    with tempfile.TemporaryDirectory() as directory:
        key_file = Path(directory) / "key.der"
        # RFC 8410 PKCS#8 encoding for a raw 32-byte Ed25519 private seed.
        key_file.write_bytes(bytes.fromhex("302e020100300506032b657004220420") + seed)
        subprocess.run([
            "openssl", "pkeyutl", "-sign", "-rawin", "-keyform", "DER", "-inkey", str(key_file),
            "-in", str(manifest_file), "-out", "manifest.json.sig",
        ], check=True, env={key: value for key, value in os.environ.items()
                            if key != "RELEASE_MANIFEST_SIGNING_KEY"})


if __name__ == "__main__":
    main()
