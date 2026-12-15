#!/bin/bash
# Build LineageOS 16.0 for j3y17lte.
# usage: ./build.sh <lineage-16.0 source dir> <stock /system dump dir> [keys dir]
#   - source dir: a LineageOS 16.0 tree synced with local_manifests/j3y17lte.xml
#   - stock /system dump: /system of Samsung firmware J330FNXXS4CUD5 (Android 9), for the vendor blobs
#   - keys dir (optional): your own release keys (development/tools/make_key); without it: test-keys
set -e
HERE=$(cd "$(dirname "$0")" && pwd); TOP=$(cd "$1" && pwd); STOCK=$(cd "$2" && pwd); KEYS=${3:+$(cd "$3" && pwd)}
"$HERE/apply-patches.sh" "$TOP"
cd "$TOP"
(cd device/samsung/j3y17lte && ./extract-files.sh "$STOCK")
source build/envsetup.sh
lunch lineage_j3y17lte-user
P=out/target/product/j3y17lte
if [ -n "$KEYS" ]; then
  mka target-files-package otatools
  TF=$(ls $P/obj/PACKAGING/target_files_intermediates/*-target_files-*.zip | head -1)
  ./build/tools/releasetools/sign_target_files_apks -p out/host/linux-x86 -o -d "$KEYS" "$TF" signed-target_files.zip
  # The Samsung bootloader wants the SEANDROIDENFORCE footer; releasetools rebuild boot/recovery without it.
  rm -rf fix && mkdir fix && (cd fix && unzip -q ../signed-target_files.zip IMAGES/boot.img IMAGES/recovery.img || true
    for i in IMAGES/boot.img IMAGES/recovery.img; do [ -f $i ] || continue
      tail -c 16 $i | grep -q SEANDROIDENFORCE || printf SEANDROIDENFORCE >> $i; done
    zip -q ../signed-target_files.zip IMAGES/boot.img IMAGES/recovery.img || true); rm -rf fix
  ./build/tools/releasetools/ota_from_target_files -p out/host/linux-x86 -k "$KEYS/releasekey" --block \
    signed-target_files.zip lineage-16.0-$(date +%Y%m%d)-UNOFFICIAL-j3y17lte.zip
else
  mka bacon
fi
