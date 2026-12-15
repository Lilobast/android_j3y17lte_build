#!/bin/bash
# Build the j3y17lte 4.19 kernel (kernel/samsung/exynos7570, branch lineage-24.0) with the tree's clang and put
# Image + the Samsung DTBH dt.img into device/samsung/j3y17lte-kernel/, where the ROM build packs boot.img from.
# usage: ./build-kernel.sh <lineage-24.0 source dir> [out dir]
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); TOP=$(cd "$1" && pwd)
K=$TOP/kernel/samsung/exynos7570; O=${2:-$TOP/out/j3-kernel}
CLANG=$TOP/prebuilts/clang/host/linux-x86/clang-r584948/bin
DTB=exynos/exynos7570-j3y17lte-panfrost.dtb
FRAGS="$K/arch/arm64/configs/j3y17lte_bringup.fragment $K/arch/arm64/configs/j3y17lte_panfrost.fragment"
# Release cmdline. Kept from the bring-up: last_kmsg ring (earlycon=j3ram), panic -> recovery, root shell on the
# USB gadget serial (androidboot.j3sh=1), permissive SELinux, every reboot into TWRP (exynos_reboot.force_recovery).
CMDLINE="earlycon=j3ram clk_ignore_unused loglevel=4 panic=3 sec_debug.base=0x100000@0x45100000 androidboot.selinux=permissive androidboot.j3sh=1 j3_permissive=1 j3_timeout=0 vt.global_cursor_default=0 androidboot.boot_devices=13540000.dwmmc0 exynos_reboot.force_recovery=1 androidboot.init_fatal_reboot_target=recovery printk.devkmsg=on j3_dsim_full_off=0"
[ -x "$CLANG/clang" ] || { echo "no clang at $CLANG"; exit 1; }
export PATH=$CLANG:/usr/bin:/bin
M="make -C $K O=$O ARCH=arm64 LLVM=1 LLVM_IAS=1 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy
   OBJDUMP=llvm-objdump STRIP=llvm-strip HOSTCC=clang HOSTCXX=clang++ HOSTLD=ld.lld
   CLANG_TRIPLE=aarch64-linux-gnu- CROSS_COMPILE=aarch64-linux-gnu- KBUILD_BUILD_USER=${KBUILD_BUILD_USER:-builder} KBUILD_BUILD_HOST=build"
# Samsung code compiled out by the minimal config leaves unused variables/functions
export KCFLAGS="-Wno-error=unused-variable -Wno-error=unused-function -Wno-error=unused-but-set-variable"
mkdir -p "$O"; rm -f "$O/.config"
$M exynos850-a21snsxx_defconfig >/dev/null
ARCH=arm64 "$K/scripts/kconfig/merge_config.sh" -m -O "$O" "$O/.config" $FRAGS >/dev/null
bash "$K/scripts/config" --file "$O/.config" --set-str CMDLINE "$CMDLINE"
$M olddefconfig >/dev/null
# every fragment line must survive Kconfig (later fragments override earlier ones)
miss=0
while IFS= read -r l; do
  o=$(echo "$l" | grep -oE "CONFIG_[A-Z0-9_]+" | head -1 || true); [ -n "$o" ] || continue
  [ "$o" = CONFIG_CMDLINE ] && continue
  last=$(grep -hE "^$o=|^# $o is not set" $FRAGS | tail -1); [ "$l" = "$last" ] || continue
  case "$l" in
    CONFIG_*) grep -qxF "$l" "$O/.config" || { echo "fragment not applied: $l"; miss=1; } ;;
    "# CONFIG_"*) grep -qE "^$o=(y|m)" "$O/.config" && { echo "fragment not applied: $l"; miss=1; } ;;
  esac
done < <(cat $FRAGS)
[ $miss = 0 ] || exit 1
rm -f "$O/arch/arm64/boot/Image" "$O/arch/arm64/boot/dts/$DTB"
$M -j"$(nproc)" Image $DTB > "$O/build.log" 2>&1 || { grep -E "error|Error" "$O/build.log" | sort -u | head -40; echo "BUILD FAILED"; exit 1; }
# clang 22 + 4.19: detect objects whose code is out of sync with their CALL26/JUMP26 relocations
python3 -I "$HERE/tools/check_call26.py" "$O/vmlinux.o" > "$O/call26.log" || { grep BAD "$O/call26.log" | head; echo "CORRUPT OBJECTS"; exit 1; }
# the kernel footprint must end below the ramdisk S-Boot loads at 0x43000000
isz=$(od -An -t u8 -j 16 -N 8 "$O/arch/arm64/boot/Image" | tr -d ' ')
[ $(( 0x40080000 + isz )) -lt $(( 0x43000000 )) ] || { echo "kernel footprint $isz overlaps the ramdisk"; exit 1; }
D=$TOP/device/samsung/j3y17lte-kernel; mkdir -p "$D"
python3 -I "$HERE/tools/dtbh.py" pack-dtbs "$D/dt.img" 0x50a6 0x217584da 7570 "$O/arch/arm64/boot/dts/$DTB"
cp "$O/arch/arm64/boot/Image" "$D/Image"
ls -la "$D"; sha256sum "$D/Image" "$D/dt.img"
