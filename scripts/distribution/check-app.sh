#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Run from the repository root, after copying the application off the installer.
set -euo pipefail
source scripts/distribution/version.sh
app="${1:?expected a path to Parsec Merchant.app}"
binary="$app/Contents/MacOS/$NAME"
info="$app/Contents/Info.plist"
codesign --verify --strict --verbose=2 "$app"
signing="$(codesign -dv --verbose=3 "$app" 2>&1)"
[[ "$signing" == *"Signature=adhoc"* && "$signing" == *"runtime)"* ]]
codesign -d --entitlements - --xml "$app" 2>/dev/null | /usr/bin/python3 -I -c '
import plistlib, sys
ent = plistlib.loads(sys.stdin.buffer.read())
assert ent.get("com.apple.security.app-sandbox") and ent.get("com.apple.security.files.user-selected.read-write")
assert not ent.get("com.apple.security.get-task-allow")
'
[[ "$(lipo -archs "$binary")" == arm64 ]]
[[ "$(plutil -extract CFBundleShortVersionString raw "$info")" == "$VERSION" ]]
[[ "$(plutil -extract CFBundleVersion raw "$info")" == "$BUILD_NUMBER" ]]
[[ "$(plutil -extract CFBundleIdentifier raw "$info")" == io.github.megatih.ParsecMerchant ]]
[[ "$(plutil -extract LSMinimumSystemVersion raw "$info")" == 27.0* ]]
sections="$(otool -l "$binary")"
[[ "$sections" != *"__llvm_prf"* && "$sections" != *"__DWARF"* ]]
/usr/bin/python3 -I - "$app" <<'PY'
import hashlib, pathlib, sys
app = pathlib.Path(sys.argv[1])
resources = app / "Contents/Resources"
for path in app.rglob("*"):
    if path.is_symlink() or path.name in (".DS_Store", "xcuserdata") or path.suffix in (".dSYM", ".xctest", ".swift", ".p12", ".pem", ".key", ".parsecsave"):
        sys.exit(f"Unexpected bundled file: {path.name}")
    if path.is_file():
        content = path.read_bytes()
        if any(item in content for item in (b"/Users/", b"/private/var/folders/", b"-----BEGIN PRIVATE KEY-----")):
            sys.exit(f"Private data in {path.name}")
for original, name in [("LICENSE", "License.txt"), ("CREDITS.md", "AppCredits.md")]:
    assert pathlib.Path(original).read_bytes() == (resources / name).read_bytes(), name
for src in pathlib.Path("SpaceTraderMac/Resources/Help").glob("*.md"):
    assert (resources / src.name).read_bytes() == src.read_bytes(), src.name
expected = {}
for line in pathlib.Path("docs/design/FlightArt.sha256").read_text().splitlines():
    digest, path = line.split("  ", 1)
    if path.startswith("SpaceTraderMac/Resources/FlightArt/"):
        expected[pathlib.Path(path).name] = digest
actual = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in resources.rglob("*") if p.suffix in (".png", ".fmesh")}
assert actual == expected and len(expected) == 64, "Missing or altered artwork"
assert (resources / "AppIcon.icns").is_file()
print(f"Verified {len(actual)} assets, Help, credits and license")
PY
echo "Verified $NAME $VERSION ($BUILD_NUMBER) for arm64"
