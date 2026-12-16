# LineageOS 18.1 for the Galaxy J3 2017 (SM-J330FN, j3y17lte)

Build files for the unofficial LineageOS 18.1 (Android 11) port to the Samsung Galaxy J3 2017, Exynos 7570.
This repo holds the local manifest, the patches to LineageOS projects and the build script. Other branches:
`lineage-24.0` (LineageOS 24.0 / Android 17 on a 4.19 kernel with Panfrost + Mesa) and `lineage-16.0` (the first
port, Android 9). The rest is in:

| Repo | Branch | What |
|---|---|---|
| [android_device_samsung_j3y17lte](https://github.com/Lilobast/android_device_samsung_j3y17lte) | `lineage-18.1` | Device tree: build config, init/fstab, sepolicy, shims, LiveDisplay HAL, overlays, blob list |
| [android_kernel_samsung_exynos7570](https://github.com/Lilobast/android_kernel_samsung_exynos7570) | `lineage-18.1` | Kernel 3.18.140: Samsung's J330FNXXS4CUD5 kernel (3.18.91, as packaged by the [Exynos7570](https://github.com/Exynos7570) community, `lineage-16.0` @ e8e87704), our changes, merged with linux-stable v3.18.140. Defconfig `exynos7570-j3y17lte_defconfig` |
| this repo | `main` | `local_manifests/`, `patches/`, `apply-patches.sh`, `build.sh`, `twrp-usb-fix/`, `gapps-helper/` |

Samsung's proprietary vendor files aren't published (they're Samsung's copyright): `extract-files.sh` takes them from
the stock firmware.

## Building
Requirements: an Ubuntu 20.04/22.04 build host (or WSL2) with the usual Android build packages, about 300 GB free, 16+ GB RAM.

1. Get LineageOS 18.1 with the local manifest:
   ```
   repo init -u https://github.com/LineageOS/android.git -b lineage-18.1
   git clone https://github.com/Lilobast/android_j3y17lte_build
   mkdir -p .repo/local_manifests && cp android_j3y17lte_build/local_manifests/j3y17lte.xml .repo/local_manifests/
   repo sync -c -j8
   ```
2. Get the stock firmware **J330FNXXS4CUD5** (SM-J330FN, Android 9) and unpack its `system.img` into a folder
   (`simg2img system.img system.raw.img`, then mount or extract it). This phone isn't Treble: `/system/vendor` is inside it.
3. Build:
   ```
   android_j3y17lte_build/build.sh <lineage source dir> <stock /system dump> [<your release keys dir>]
   ```
   It applies the patches, extracts the blobs and builds `lineage_j3y17lte-user`. With a keys dir (made with
   `development/tools/make_key`) it signs the build and makes an OTA zip; without one, `mka bacon` makes a test-keys zip.

`manifest-snapshot-lineage-18.1.xml` has the exact revisions of all LineageOS projects used for the 20261126 release
(`repo manifest -r`). Patched projects point to local commits there: use the upstream revision plus the patches.

Notes:
- The kernel builds with the GCC 4.9 aarch64 toolchain from LineageOS prebuilts (set in `BoardConfig.mk`).
- Lineage's kernel rule only rebuilds on a defconfig change. After editing kernel sources, delete
  `out/target/product/j3y17lte/obj/KERNEL_OBJ/arch/arm64/boot/Image`.
- The boot image needs Samsung's `SEANDROIDENFORCE` footer. `hardware/samsung` adds it, and `build.sh` re-adds it after signing.
- Install from TWRP. TWRP can't decrypt this ROM's encrypted /data (no TWRP for this phone supports keymaster 3).
- `twrp-usb-fix/`: init script that fixes "USB device not recognized" in TWRP 3.3.1 / 3.7.0 for this phone (add both files to the recovery ramdisk).
- `gapps-helper/`: GApps zips (MindTheGapps, ARM, Android 11) fail in TWRP on this phone: TWRP reports `uname -m` = armv8l
  (arm GApps then refuse to install), its recovery.fstab lists the mount point before the device, and it keeps system
  mounted read-only at /system_root and mounts it again after every zip. `build.sh` builds `j3y17lte-gapps-helper.zip`:
  put the GApps zip in the same folder, flash only the helper, and it works around all three for that TWRP session and
  runs the GApps installer itself.

## Open-source instead of stock
Built from source in place of Samsung's binaries (the kernel drivers are the stock ones):
- **Audio**: Samsung audio HAL (`hardware/audio-hal-samsung-hardware` in the device tree), TFA9896 speaker amplifier
  (`hardware/amplifier`, NXP TFA library `hardware/tfa98xx`, stock `Tfa9896.cnt` container), call audio through the
  open RIL client (`libvndsecril-client`), AOSP audio service, effects and policy. Mic gains come from stock `mixer_gains.xml`.
- **Sensors**: `sensors.j3` sub-HAL (accelerometer, proximity) under the AOSP 2.1 multihal.
- **NFC**: LineageOS Samsung NFC HAL (`hardware/samsung/nfc`); firmware and RF registers are stock data files.
- **DRM**: AOSP default and ClearKey services (Widevine stays stock).
- **Wi-Fi/Bluetooth**: LineageOS SCSC stack (firmware is stock).
- AOSP `libtinycompress`, `libalsautils`, USB audio HAL.
- AOSP HIDL services around the stock HALs: keymaster, gatekeeper, memtrack and configstore (the TEE, memtrack
  modules stay stock), vendor `toolbox`, feature permission and Google codec lists. The graphics allocator/mapper
  stay the stock Pie builds: the AOSP ones break the camera with the stock Mali gralloc.

Still stock (no open-source replacement for this hardware): Mali-T720 GLES, display composer (HWC), camera, RIL/modem,
GPS, keymaster/gatekeeper (TEE), video codecs (OMX), Widevine.

## Patches
| Project | Why |
|---|---|
| `system/core` | init: don't abort `reboot,recovery` when the BCB can't be written (no misc partition) |
| `hardware/libhardware` | hwcomposer.h: optional Samsung 100-byte `hwc_layer_1_t` |
| `hardware/interfaces` 0001, 0002 | hwc2on1adapter: SolidColor layers always client-composed (Exynos HWC crash); built with the Samsung 100-byte layer struct |
| `hardware/interfaces` 0003 | camera provider: optional HAL1-only device list (`ro.vendor.camera.hal1_only`). The stock HAL3 crashes in configureStreams, so camera2 apps (QR scanners) use the framework's HAL1 shim |
| `frameworks/av` | CameraSource: map the Exynos NV21 video frame format |
| `frameworks/base` 0001 | SystemUI ImageWallpaper: prefer an exact RGBA8888 EGL config, so the wallpaper stays on the HWC |
| `frameworks/base` 0002 | gps_debug.conf: Samsung SLSI XTRA (LTO) and SUPL servers (GPS fix) |
| `frameworks/native` | renderengine: cheap shaders for a colour matrix without colour management. Night Light (a diagonal matrix) is one vector multiply instead of the generic path, which nearly doubled GPU composition time on the single-core Mali-T720 |
| `hardware/samsung` | power HAL: `POWER_NO_INPUT_TOGGLE`, no touchscreen enable/disable on interactive changes (30 s hang on wake-up) |
| `hardware/samsung_slsi/scsc_wifibt/wpa_supplicant_lib` | log the errno of failed private driver commands |
| `packages/modules/NetworkStack` | TcpSocketTracker: skip TCP info polling on kernels < 4.2 (failed every 20 s) |

## Kernel changes (on top of e8e87704)
Before the linux-stable merge: default `PLATFORM_VERSION=9`; remove committed build artifacts; real SELinux enforce
status and `setenforce`; mDNIe `rgb_gain` node; DEFEX off on an unlocked bootloader (SD cards wouldn't mount);
Mali-T720 DVFS thresholds; zram LZ4; `fips_fmp_hmac` host helper with lld; bring-up config (non-user builds only);
SCSC Wi-Fi private commands from 32-bit userspace. Merge with linux-stable v3.18.140, then: ion handle fix;
v4l2-compat-ioctl32 `reserved` fields for 32-bit QBUF (panic when the HWC scaled a video layer). (An mDNIe gain layout
change was tried and reverted: the TD4100 panel stores but doesn't apply these registers.)

## Credits
- **The LineageOS Project, CyanogenMod and the Android Open Source Project**: the OS, `hardware/samsung`, the open-source SCSC Wi-Fi/BT stack.
- **Exynos7570 team** (https://github.com/Exynos7570): NotNoelChannel, DarkLord1731, deadman96385, lzzy12, Lukas0610 and others. The kernel is based on theirs.
- **Samsung**: kernel source (Samsung Open Source Release Center) and the stock firmware.
- **Greg Kroah-Hartman and the linux-stable maintainers**: the 3.18.y stable releases merged into this kernel.
- **ashyx**: TWRP 3.3.1 for the J3 2017.
- **Christopher N. Hesse and the LineageOS Project**: the Samsung audio HAL, amplifier module and RIL client the open audio stack is based on.
- **NXP Semiconductors**: TFA98xx host software (speaker amplifier library).
- **The LineageOS Project**: Samsung NFC HAL (`android_hardware_samsung_nfc`).
- **Christopher N. Hesse, j3y17lte-dev (Tri, marohinmark), RunningMango, OpenExynos (yEsPaP)**: earlier Exynos 7570 trees used as reference.

This port was developed with the help of an AI coding assistant. Everything was tested on an SM-J330FN.
