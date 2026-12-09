#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
DIST_DIR="$ROOT_DIR/dist"
STAGE_DIR="$BUILD_DIR/module"

FRAMEWORK_RES="${FRAMEWORK_RES:-/system/framework/framework-res.apk}"
FRAMEWORK_EXT_RES="${FRAMEWORK_EXT_RES:-/system_ext/framework/framework-ext-res/framework-ext-res.apk}"

KEYSTORE_PATH="${KEYSTORE_PATH:-$BUILD_DIR/debug-overlay.keystore}"
KEYSTORE_ALIAS="${KEYSTORE_ALIAS:-yunluo-overlay}"
KEYSTORE_PASS="${KEYSTORE_PASS:-yunluo-overlay-local}"

VERSION="$(grep '^version=' "$ROOT_DIR/module/module.prop" | cut -d= -f2)"
OUT_ZIP="$DIST_DIR/yunluo_brightness_fix-${VERSION}.zip"

for cmd in aapt2 apksigner keytool zip; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "Missing required tool: $cmd" >&2
        exit 1
    }
done

for apk in "$FRAMEWORK_RES" "$FRAMEWORK_EXT_RES"; do
    [ -f "$apk" ] || {
        echo "Missing target framework APK: $apk" >&2
        echo "Set FRAMEWORK_RES and FRAMEWORK_EXT_RES if building off-device." >&2
        exit 1
    }
done

rm -rf "$BUILD_DIR/res" "$STAGE_DIR"
mkdir -p "$BUILD_DIR/res" "$STAGE_DIR" "$DIST_DIR"

if [ ! -f "$KEYSTORE_PATH" ]; then
    echo "- Generating local signing keystore at $KEYSTORE_PATH"
    keytool -genkeypair -keystore "$KEYSTORE_PATH" -alias "$KEYSTORE_ALIAS" \
        -keyalg RSA -keysize 2048 -validity 10000 \
        -storepass "$KEYSTORE_PASS" -keypass "$KEYSTORE_PASS" \
        -dname "CN=YunluoOverlay, OU=Mod, O=Local, L=Local, ST=Local, C=US"
fi

echo "- Compiling and linking CcmMiuiFrameworkResOverlay (com.miui.rom)..."
aapt2 compile --dir "$ROOT_DIR/overlays/CcmMiuiFrameworkResOverlay/res" -o "$BUILD_DIR/res/miui_res.zip"
aapt2 link \
    -I "$FRAMEWORK_RES" \
    -I "$FRAMEWORK_EXT_RES" \
    --manifest "$ROOT_DIR/overlays/CcmMiuiFrameworkResOverlay/AndroidManifest.xml" \
    -o "$BUILD_DIR/CcmMiuiFrameworkResOverlay.unsigned.apk" \
    "$BUILD_DIR/res/miui_res.zip"

echo "- Compiling and linking YunluoDisplayConfigOverlay (android)..."
aapt2 compile --dir "$ROOT_DIR/overlays/YunluoDisplayConfigOverlay/res" -o "$BUILD_DIR/res/aosp_res.zip"
aapt2 link \
    -I "$FRAMEWORK_RES" \
    --manifest "$ROOT_DIR/overlays/YunluoDisplayConfigOverlay/AndroidManifest.xml" \
    -o "$BUILD_DIR/YunluoDisplayConfigOverlay.unsigned.apk" \
    "$BUILD_DIR/res/aosp_res.zip"

cp -a "$ROOT_DIR/module/." "$STAGE_DIR/"
mkdir -p "$STAGE_DIR/system/product/overlay"

echo "- Signing overlay APKs..."
apksigner sign --ks "$KEYSTORE_PATH" --ks-key-alias "$KEYSTORE_ALIAS" \
    --ks-pass "pass:$KEYSTORE_PASS" --key-pass "pass:$KEYSTORE_PASS" \
    --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true \
    --out "$STAGE_DIR/system/product/overlay/CcmMiuiFrameworkResOverlay.apk" \
    "$BUILD_DIR/CcmMiuiFrameworkResOverlay.unsigned.apk"

apksigner sign --ks "$KEYSTORE_PATH" --ks-key-alias "$KEYSTORE_ALIAS" \
    --ks-pass "pass:$KEYSTORE_PASS" --key-pass "pass:$KEYSTORE_PASS" \
    --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true \
    --out "$STAGE_DIR/system/product/overlay/YunluoDisplayConfigOverlay.apk" \
    "$BUILD_DIR/YunluoDisplayConfigOverlay.unsigned.apk"

apksigner verify "$STAGE_DIR/system/product/overlay/CcmMiuiFrameworkResOverlay.apk"
apksigner verify "$STAGE_DIR/system/product/overlay/YunluoDisplayConfigOverlay.apk"
rm -f "$STAGE_DIR/system/product/overlay/"*.idsig

chmod 0755 "$STAGE_DIR/customize.sh"
chmod 0644 "$STAGE_DIR/module.prop" \
    "$STAGE_DIR/system/product/overlay/"*.apk \
    "$STAGE_DIR/system/product/etc/displayconfig/"*.xml

rm -f "$OUT_ZIP"
(cd "$STAGE_DIR" && zip -r -9 "$OUT_ZIP" .)
(cd "$DIST_DIR" && sha256sum "$(basename "$OUT_ZIP")" > SHA256SUMS.txt)

echo "Built: $OUT_ZIP"
cat "$DIST_DIR/SHA256SUMS.txt"
