#!/bin/bash
# Apply patches/<project>/*.patch to a LineageOS 24.0 tree. Safe to run again: already applied patches are skipped.
# usage: ./apply-patches.sh <lineage-24.0 source dir>
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); TOP=$(cd "$1" && pwd)
declare -A MAP=( [build_make]=build/make [external_libdisplay-info]=external/libdisplay-info
  [external_mesa3d]=external/mesa3d [external_skia]=external/skia [frameworks_base]=frameworks/base
  [frameworks_native]=frameworks/native [hardware_samsung_slsi-linaro_exynos]=hardware/samsung_slsi-linaro/exynos
  [hardware_samsung_slsi-linaro_graphics]=hardware/samsung_slsi-linaro/graphics
  [packages_apps_Launcher3]=packages/apps/Launcher3 [packages_apps_Settings]=packages/apps/Settings )
for r in "${!MAP[@]}"; do
  for p in "$HERE/patches/$r"/*.patch; do
    [ -f "$p" ] || continue
    cd "$TOP/${MAP[$r]}"
    if git apply --check -R "$p" 2>/dev/null; then echo "already  ${MAP[$r]}: $(basename "$p")"; continue; fi
    git -c user.name=builder -c user.email=builder@localhost am -3 "$p" >/dev/null \
      && echo "applied  ${MAP[$r]}: $(basename "$p")" \
      || { git am --abort; echo "FAILED   ${MAP[$r]}: $(basename "$p")"; exit 1; }
  done
done
