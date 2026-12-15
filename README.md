# LineageOS 24.0 for the Galaxy J3 2017 (SM-J330FN, j3y17lte)

Build files for the unofficial LineageOS 24.0 (Android 17) port to the Samsung Galaxy J3 2017 (Exynos 7570,
Mali-T720), on a Linux 4.19 kernel with the open-source **Panfrost** GPU driver and **Mesa**.
This branch holds the local manifest, the patches to LineageOS/AOSP projects and the build scripts.
The LineageOS 18.1 build files are on the `main` branch, and 16.0 on `lineage-16.0`.

| Repo | Branch | What |
|---|---|---|
| [android_device_samsung_j3y17lte](https://github.com/Lilobast/android_device_samsung_j3y17lte) | `lineage-24.0` | Device tree: build config, init/fstab, sepolicy, drm_hwcomposer (`hwc/`), audio HAL + TFA9896 amp, sensors, torch-only camera HAL, Mesa prebuilt module (`mesa/`), overlays |
| [android_kernel_samsung_exynos7570](https://github.com/Lilobast/android_kernel_samsung_exynos7570) | `lineage-24.0` | Kernel 4.19: LineageOS's Exynos 850 kernel ported to the 7570. Panfrost (backport) + DRM/DECON planes, DSIM + TD4100 panel, USB, audio, SCSC Wi-Fi/BT, NFC, sensors, fuel gauge, cpufreq, torch |
| this repo | `lineage-24.0` | `local_manifests/`, `patches/`, `apply-patches.sh`, `extract-stock-files.sh`, `build-kernel.sh`, `build-mesa.sh`, `build.sh`, `tools/` |

Samsung's files aren't published (Wi-Fi/BT firmware, amp tuning, NFC firmware): `extract-stock-files.sh` takes them
from the stock firmware.

## Status
Works: display (HWC planes, blur), GPU (Mesa Panfrost, GLES for 32- and 64-bit apps), audio (speaker, earpiece,
mic), Wi-Fi, Bluetooth (incl. audio), USB/adb, NFC (turns on, little tested), touchkeys, sensors (auto-rotate, proximity), vibrator,
flashlight, CPU frequency scaling, fuel gauge, sleep.

Not working: camera (torch only), mobile network (RIL), hardware video decoding (MFC). SELinux is permissive.

Kernel notes: the boot cmdline still has bring-up helpers (`exynos_reboot.force_recovery=1`: a reboot lands in TWRP,
which then shows `/proc/last_kmsg`; a root shell on the USB serial gadget, `androidboot.j3sh=1`).

## Building
Requirements: an Ubuntu 22.04/24.04 build host (or WSL2) with the usual Android build packages plus `rsync`,
`python3`, `curl`; about 350 GB free and 32 GB of RAM + swap (Soong analysis peaks near 50 GB).

1. Get LineageOS 24.0 with the local manifest:
   ```
   repo init -u https://github.com/LineageOS/android.git -b lineage-24.0 --git-lfs
   git clone -b lineage-24.0 https://github.com/Lilobast/android_j3y17lte_build
   mkdir -p .repo/local_manifests && cp android_j3y17lte_build/local_manifests/j3y17lte.xml .repo/local_manifests/
   repo sync -c -j8
   ```
2. Get the stock firmware **J330FNXXS4CUD5** (SM-J330FN, Android 9) and unpack its `system.img` into a folder
   (`simg2img system.img system.raw.img`, then mount or extract it). `/system/vendor` is inside it.
3. Get any LineageOS 18.1 zip for j3y17lte (see the `main` branch): `build.sh` takes its `update-binary`, because
   TWRP for this phone runs the stock 3.18 kernel and Android 17's updater aborts there.
4. Build:
   ```
   android_j3y17lte_build/build.sh <lineage source dir> <stock /system dump> <lineage-18.1 zip>
   ```
   It applies the patches, copies Samsung's files, builds the kernel into `device/samsung/j3y17lte-kernel/`, builds
   Mesa on the first run (Meson cross build, see below), then `m bacon` (test keys, `userdebug`).

The steps can also be run on their own: `apply-patches.sh <top>`, `extract-stock-files.sh <stock> <top>`,
`build-kernel.sh <top>`, `build-mesa.sh <top>`.

### Kernel
Built outside Soong with the tree's clang (`prebuilts/clang/host/linux-x86/clang-r584948`): `exynos850-a21snsxx_defconfig`
+ `j3y17lte_bringup.fragment` + `j3y17lte_panfrost.fragment`, DTB `exynos7570-j3y17lte-panfrost.dtb` packed as a
Samsung DTBH image (`tools/dtbh.py`). `tools/check_call26.py` stops the build if clang 22 mis-assembled a 4.19 object
(code out of sync with its relocations: seen with the arm64 alternatives). The kernel must end below 0x43000000,
where S-Boot puts the ramdisk.

### Mesa
Mesa 26.1 (`external/mesa3d` + `patches/external_mesa3d`) is cross-built with Meson, not Soong, and installed as
prebuilts in `device/samsung/j3y17lte/mesa/prebuilt/` (not in git). `build-mesa.sh` sets up a conda-forge toolchain
(LLVM 19, SPIR-V tools) in `~/mesa-host` for the host tools Panfrost needs at build time (`mesa_clc`, precomp
compiler), builds an Android sysroot from the tree's NDK sysroot, then builds libdrm + Mesa for arm64 and arm.

## Patches
| Project | Why |
|---|---|
| `build/make` | Warn instead of failing on duplicate host test-suite copies |
| `external/libdisplay-info` | Visible to the device tree's drm_hwcomposer |
| `external/mesa3d` | Panfrost/EGL performance on the Mali-T720: window-buffer image cache, BO cache pinning, texture CPU mirror for shadow copies, linear layout fit |
| `external/skia` | Blur at lower resolution (`debug.j3.blur_maxsigma`): the T720 is fill-rate bound |
| `frameworks/base` 0001 | hwui: uniform-scale overscroll stretch (`ro.hwui.uniform_scale_stretch`), cached vector drawable images |
| `frameworks/base` 0002 | SystemUI: Setup Wizard home-button block without a navigation bar, flashlight exception, batched notification height updates, physics toggle |
| `frameworks/base` 0003 | Boot image profile additions; 32-bit bootanimation |
| `frameworks/native` | RenderEngine blur cache and blur radius step (`debug.renderengine.j3_blur_cache`, `j3_blur_step`) |
| `hardware/samsung_slsi-linaro/exynos` | gralloc on the exynos DRM fbdev emulation; vendor modules without a vendor partition |
| `hardware/samsung_slsi-linaro/graphics` | Vendor modules without a vendor partition |
| `packages/apps/Launcher3` | Cheaper depth blur and all-apps scrim |
| `packages/apps/Settings` | Accessibility page crash without Bluetooth hearing-aid support |

## Install
From TWRP (the phone's TWRP runs the stock 3.18 kernel): wipe data on the first install from another ROM, flash the
zip. No GApps tested. Release zips are not published here.

These scripts reproduce the author's builds, but a full run on a fresh machine hasn't been tested end to end.
