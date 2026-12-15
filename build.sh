#!/bin/bash
# Build LineageOS 24.0 for j3y17lte (userdebug, TWRP-flashable zip).
# usage: ./build.sh <lineage-24.0 source dir> <stock /system dump> <a LineageOS 18.1 zip>
#   - source dir: a LineageOS 24.0 tree synced with local_manifests/j3y17lte.xml
#   - stock /system dump: /system of the Samsung firmware J330FNXXS4CUD5 (Android 9), for Samsung's files
#   - LineageOS 18.1 zip (any j3y17lte or other arm64 18.1 build): its update-binary replaces Android 17's, which
#     aborts under TWRP's stock 3.18 kernel (bionic needs MADV_WIPEONFORK, 4.14+)
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); TOP=$(cd "$1" && pwd); STOCK=$(cd "$2" && pwd); Z18=$(cd "$(dirname "$3")" && pwd)/$(basename "$3")
"$HERE/apply-patches.sh" "$TOP"
"$HERE/extract-stock-files.sh" "$STOCK" "$TOP"
"$HERE/build-kernel.sh" "$TOP"
cd "$TOP"
export ALLOW_MISSING_DEPENDENCIES=true
set +u; source build/envsetup.sh; lunch lineage_j3y17lte-cp2a-userdebug; set -u
if [ ! -f device/samsung/j3y17lte/mesa/prebuilt/lib64/libgallium_dri.so ]; then
  # first pass: the NDK sysroot and bionic crt objects Mesa's cross build links against
  m ndk crtbegin_so crtend_so crtbegin_dynamic crtend_android
  "$HERE/build-mesa.sh" "$TOP"
fi
m bacon
Z=$(ls -t out/target/product/j3y17lte/lineage-24.0-*-UNOFFICIAL-j3y17lte.zip | head -1)
python3 - "$Z" "$Z18" <<'PY'
import os, sys, zipfile
z, z18 = sys.argv[1:]
UB = "META-INF/com/google/android/update-binary"
ub = zipfile.ZipFile(z18).read(UB)
tmp = z + ".tmp"
with zipfile.ZipFile(z) as zi, zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as zo:
    for it in zi.infolist():
        zo.writestr(it, ub if it.filename == UB else zi.read(it.filename))
os.replace(tmp, z)
print("18.1 update-binary in", z)
PY
sha256sum "$Z"
