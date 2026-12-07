#!/usr/bin/env bash
# Build from the existing port in a copy-on-write mount, including its Ninja outputs.
set -euo pipefail
phone=$(cd "$(dirname "$0")" && pwd)
port=$(realpath "${1:-$phone/../../chromium158-ohos}")
src=$(realpath "$port/src")
scratch=$(mktemp -d)
trap 'chmod -R u+rwX "$scratch/work" && rm -rf "$scratch"' EXIT
mkdir -p "$scratch"/{upper,work,merged} "$phone/build/runtime"
unshare -Urnm bash -euc '
  src=$1; scratch=$2; port=$3; phone=$4
  mount -t overlay overlay -o "lowerdir=$src,upperdir=$scratch/upper,workdir=$scratch/work" "$scratch/merged"
  mount --bind "$scratch/merged" "$src"
  cd "$src"
  patch --batch --fuzz=0 -p1 < "$phone/native/phone-ui.patch"
  "$port/tools/ninja" -C out/OHOS -j3 chrome_main_web resources.pak
  cp out/OHOS/resources.pak out/OHOS/lib{adapter,chrome_main_web}.so "$phone/build/runtime/"
' bash "$src" "$scratch" "$port" "$phone"
