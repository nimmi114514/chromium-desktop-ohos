#!/usr/bin/env bash
# Build from the existing port in a copy-on-write mount, including its Ninja outputs.
set -euo pipefail
phone=$(cd "$(dirname "$0")" && pwd)
port=$(realpath "${1:-$phone/../../chromium158-ohos}")
src=$(realpath "$port/src")
studio=${2:-"/mnt/c/Program Files/Huawei/DevEco Studio"}
fido="$studio/sdk/default/hms/native/sysroot/usr/include/OnlineAuthenticationKit/fido2_api.h"
if [[ ! -f "$fido" ]]; then
  echo "Missing Online Authentication Kit headers in $studio (requires HarmonyOS SDK 20+)" >&2
  exit 1
fi
if [[ ! -r "$port/phone/phone-media.patch" ]]; then
  echo "Missing phone/phone-media.patch in $port. Update the Chromium OHOS port before building the phone engine." >&2
  exit 1
fi
scratch=$(mktemp -d)
trap 'chmod -R u+rwX "$scratch/work" && rm -rf "$scratch"' EXIT
mkdir -p "$scratch"/{upper,work,merged} "$phone/build/runtime"
unshare -Urnm bash -euc '
  src=$1; scratch=$2; port=$3; phone=$4
  mount -t overlay overlay -o "lowerdir=$src,upperdir=$scratch/upper,workdir=$scratch/work" "$scratch/merged"
  mount --bind "$scratch/merged" "$src"
  cd "$src"
  patch --batch --fuzz=0 -p1 < "$phone/native/phone-ui.patch"
  patch --batch --fuzz=0 -p1 < "$port/phone/phone-media.patch"
  # Keep the SDK header and phone provider inside the disposable overlay.
  cp "$5" content/browser/webauth/phone_fido2_sdk.h
  cp "$phone/native/phone_passkeys.h" content/browser/webauth/
  cp "$phone/native/phone_gpm_uv.h" chrome/browser/webauthn/
  cp "$phone/native/phone_passkey_policy.h" chrome/browser/ui/ohos/
  cp "$phone/native/phone_pdf."{cc,h} chrome/browser/ui/ohos/
  cp "$phone/native/phone_site_policy.h" chrome/browser/
  cp "$phone/native/phone_webui_policy.h" chrome/browser/
  cp "$phone/native/phone_discover.h" components/feed/core/v2/public/
  cp "$phone/native/phone_network_change.h" net/base/
  "$port/tools/ninja" -C out/OHOS -j3 chrome_main_web resources.pak
  cp out/OHOS/resources.pak out/OHOS/lib{adapter,chrome_main_web}.so "$phone/build/runtime/"
' bash "$src" "$scratch" "$port" "$phone" "$fido"
