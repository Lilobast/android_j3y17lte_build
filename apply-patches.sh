#!/bin/bash
# Apply patches/<project>/*.patch to a LineageOS 18.1 tree. Safe to run again: already applied patches are skipped.
# usage: ./apply-patches.sh <lineage-18.1 source dir>
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); TOP=$(cd "$1" && pwd)
declare -A MAP=( [system_core]=system/core [hardware_libhardware]=hardware/libhardware [frameworks_av]=frameworks/av
  [hardware_interfaces]=hardware/interfaces [frameworks_base]=frameworks/base [frameworks_native]=frameworks/native
  [hardware_samsung]=hardware/samsung [packages_modules_NetworkStack]=packages/modules/NetworkStack
  [hardware_samsung_slsi_scsc_wifibt_wpa_supplicant_lib]=hardware/samsung_slsi/scsc_wifibt/wpa_supplicant_lib )
for r in "${!MAP[@]}"; do
  for p in "$HERE/patches/$r"/*.patch; do
    [ -f "$p" ] || continue
    cd "$TOP/${MAP[$r]}"
    subj=$(grep -m1 '^Subject:' "$p" | sed 's/^Subject: \(\[PATCH[^]]*\] \)\?//')
    if git log --oneline -50 | grep -qF "$subj"; then echo "already  ${MAP[$r]}: $(basename "$p")"; continue; fi
    git -c user.name=builder -c user.email=builder@localhost am -3 "$p" >/dev/null \
      && echo "applied  ${MAP[$r]}: $(basename "$p")" \
      || { git am --abort; echo "FAILED   ${MAP[$r]}: $(basename "$p")"; exit 1; }
  done
done
