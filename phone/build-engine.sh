#!/usr/bin/env bash
# Build from the existing port in a copy-on-write mount, including its Ninja outputs.
set -euo pipefail
phone=$(cd "$(dirname "$0")" && pwd)
port=$(realpath "${1:-$phone/../../chromium158-ohos}")
src=$(realpath "$port/src")
studio=${2:-"/mnt/c/Program Files/Huawei/DevEco Studio"}
runtime="$phone/build/runtime"
case "${3:-}" in
  '') ;;
  --probe-engine) runtime="$phone/build/probe-runtime" ;;
  --experimental-phone-fork) runtime="$phone/build/fork-runtime" ;;
  *) echo "Unknown phone engine configuration" >&2; exit 2 ;;
esac
case "${4:-}" in
  '') ;;
  --phone-v8-39bit)
    [[ "${3:-}" == "--experimental-phone-fork" ]] || exit 2
    runtime="$phone/build/fork-v8-39bit-runtime" ;;
  *) echo "Unknown V8 configuration" >&2; exit 2 ;;
esac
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
mkdir -p "$scratch"/{upper,work,merged} "$runtime"
unshare -Urnm bash -euc '
  src=$1; scratch=$2; port=$3; phone=$4
  mount -t overlay overlay -o "lowerdir=$src,upperdir=$scratch/upper,workdir=$scratch/work" "$scratch/merged"
  mount --bind "$scratch/merged" "$src"
  cd "$src"
  patch --batch --fuzz=0 -p1 < "$phone/native/phone-ui.patch"
  patch --batch --fuzz=0 -p1 < "$port/phone/phone-media.patch"
  if [[ "$6" != "--probe-engine" ]]; then
    patch --batch --fuzz=0 -p1 < "$port/phone/fork/adapter.patch"
    patch --batch --fuzz=0 -p1 < "$port/phone/fork/lifecycle.patch"
    patch --batch --fuzz=0 -p1 < "$port/phone/fork/renderer.patch"
    patch --batch --fuzz=0 -p1 < "$port/phone/fork/pressure.patch"
    patch --batch --fuzz=0 -p1 < "$port/phone/fork/recovery.patch"
    patch --batch --fuzz=0 -p1 < "$port/phone/fork/discard.patch"
    if [[ "$8" == "--phone-v8-39bit" ]]; then
      patch --batch --fuzz=0 -p1 < "$port/phone/fork/v8-sandbox.patch"
    fi
    cp "$port/phone/fork/discard/"*.h chrome/browser/performance_manager/policies/
    cp "$port/phone/fork/"*.{cc,h} ohos/adapter/multiprocess/
  fi
  patch --batch --fuzz=0 -p1 < "$phone/native/phone-multiprocess.patch"
  patch --batch --fuzz=0 -p1 < "$phone/native/phone-private.patch"
  patch --batch --fuzz=0 -p1 < "$phone/native/phone-private-window.patch"
  # Keep the SDK header and phone provider inside the disposable overlay.
  cp "$5" content/browser/webauth/phone_fido2_sdk.h
  cp "$phone/native/phone_passkeys.h" content/browser/webauth/
  cp "$phone/native/phone_gpm_uv.h" chrome/browser/webauthn/
  cp "$phone/native/phone_passkey_policy.h" chrome/browser/ui/ohos/
  cp "$phone/native/phone_pdf."{cc,h} chrome/browser/ui/ohos/
  cp "$phone/native/phone_site_policy.h" chrome/browser/
  cp "$phone/native/phone_webui_policy.h" chrome/browser/
  cp "$phone/native/phone_discover.h" components/feed/core/v2/public/
  "$port/tools/ninja" -C out/OHOS -j3 chrome_main_web resources.pak
  if [[ "$8" == "--phone-v8-39bit" ]]; then
    # The cross snapshot tool and all target consumers must use one layout.
    for target in obj/v8/v8_base_without_compiler clang_x64_v8_arm64/obj/v8/mksnapshot; do
      grep -Fqw -- "-DV8_OHOS_ARM64_39_BIT_VA" "out/OHOS/$target.ninja"
    done
    grep -Fq "BUILDFLAG_INTERNAL_USE_V8_CONTEXT_SNAPSHOT() (0)" \
      out/OHOS/gen/tools/v8_context_snapshot/buildflags.h
    # Capture a single Ninja output set, never a possibly mixed reuse directory.
    files=(libadapter.so libchrome_main_web.so resources.pak snapshot_blob.bin)
    cd out/OHOS
    sha256sum "${files[@]}" > "$scratch/v8-39bit.sha256"
    rm -f "$7/v8-39bit.sha256"
    cp "${files[@]}" "$7/"
    cp "$scratch/v8-39bit.sha256" "$7/"
  else
    cp out/OHOS/resources.pak out/OHOS/lib{adapter,chrome_main_web}.so "$7/"
  fi
' bash "$src" "$scratch" "$port" "$phone" "$fido" "${3:-}" "$runtime" "${4:-}"
