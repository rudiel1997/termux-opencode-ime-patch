#!/usr/bin/env bash
# Verify a Termux arm64 APK built from the IME patch.
# Usage: scripts/verify-apk.sh /path/to/app.apk [expected_versionCode]
set -euo pipefail

APK="${1:?usage: $0 /path/to/app.apk [expected_versionCode]}"
EXPECTED_CODE="${2:-}"
EXPECTED_CERT="b6da01480eefd5fbf2cd3771b8d1021ec791304bdd6c4bf41d3faabad48ee5e1"

[ -f "$APK" ] || { echo "APK not found: $APK" >&2; exit 1; }
for tool in aapt apksigner unzip sha256sum; do
  command -v "$tool" >/dev/null 2>&1 || { echo "Missing tool: $tool" >&2; exit 1; }
done

echo "== badging =="
BADGING=$(aapt dump badging "$APK" 2>/dev/null)
printf '%s\n' "$BADGING" | grep -E "^package:|^sdkVersion:|^targetSdkVersion:|^native-code:" | head -6

PKG=$(printf '%s\n' "$BADGING" | grep -m1 "^package:" || true)
CODE=$(printf '%s\n' "$PKG" | sed -n "s/.*versionCode='\([0-9]*\)'.*/\1/p")
NAME=$(printf '%s\n' "$PKG" | sed -n "s/.*versionName='\([^']*\)'.*/\1/p")
echo "versionName=$NAME versionCode=$CODE"

if ! printf '%s\n' "$PKG" | grep -q "name='com.termux'"; then
  echo "FAIL: package is not com.termux" >&2; exit 1
fi
if [ -n "$EXPECTED_CODE" ] && [ "$CODE" != "$EXPECTED_CODE" ]; then
  echo "FAIL: versionCode $CODE != expected $EXPECTED_CODE" >&2; exit 1
fi
if ! printf '%s\n' "$BADGING" | grep -q "^native-code:.*arm64-v8a"; then
  echo "FAIL: native-code does not include arm64-v8a" >&2; exit 1
fi

echo "== ABIs in lib/ =="
ABIS=$(unzip -l "$APK" | awk '/ lib\// {print $4}' | cut -d/ -f2 | sort -u)
printf '%s\n' "$ABIS"
if ! printf '%s\n' "$ABIS" | grep -qx "arm64-v8a"; then
  echo "FAIL: arm64-v8a lib directory missing" >&2; exit 1
fi

echo "== signature =="
VERIFY=$(apksigner verify --verbose --print-certs "$APK" 2>&1 || true)
printf '%s\n' "$VERIFY" | grep -E 'Verifies|Verified using v[12] scheme|certificate (DN|SHA-256 digest):' | head -8 || true
if ! printf '%s\n' "$VERIFY" | grep -q "Verified using v1 scheme (JAR signing): true"; then
  echo "FAIL: v1 signature not verified" >&2; exit 1
fi
if ! printf '%s\n' "$VERIFY" | grep -q "Verified using v2 scheme (APK Signature Scheme v2): true"; then
  echo "FAIL: v2 signature not verified" >&2; exit 1
fi
CERT=$(printf '%s\n' "$VERIFY" | grep -oE '[0-9a-f]{64}' | head -1 || true)
if [ "$CERT" != "$EXPECTED_CERT" ]; then
  echo "FAIL: signer cert $CERT != expected $EXPECTED_CERT" >&2; exit 1
fi
echo "signer cert OK: $CERT"

echo "== IME + dashboard + Kitty renderer/layer code in DEX =="
for marker in isPromptPlaceholderLine mHiddenPromptUi findPastedTokens findPromptBorderPrefix isPromptShapeAt caretOffsetAtVisualColumn openDashboardSession session_detail KittyImageCache KittyPlacement TerminalRowCache readImageBytes ImeImageAttachment ImagePasteBridge Api25ImageContent AndroidFilePathResolver enqueuePickedFiles attachFilesFromPicker hasDisplayList; do
  if unzip -p "$APK" 'classes*.dex' 2>/dev/null | grep -a "$marker" >/dev/null; then
    echo "OK: $marker found in DEX"
  else
    echo "FAIL: $marker not found in DEX" >&2; exit 1
  fi
done

echo "== SHA-256 =="
SHA=$(sha256sum "$APK" | awk '{print $1}')
echo "$SHA  $APK"
