# LineageOS 16.0 for the Galaxy J3 2017 (SM-J330FN, j3y17lte)

Build files for the unofficial LineageOS 16.0 (Android 9) port to the Samsung Galaxy J3 2017, Exynos 7570: the
first port (released 2026-11-15). It runs the stock Pie `/system/vendor` HAL services under LineageOS's system,
on the stock 3.18 kernel. The later ports are on the other branches: `main` (18.1) and `lineage-24.0`.

| Repo | Branch | What |
|---|---|---|
| [android_device_samsung_j3y17lte](https://github.com/Lilobast/android_device_samsung_j3y17lte) | `lineage-16.0` | Device tree: build config, init/fstab, sepolicy (ported from stock), shims, overlays, blob list |
| [android_kernel_samsung_exynos7570](https://github.com/Lilobast/android_kernel_samsung_exynos7570) | `lineage-16.0-j3` | Kernel 3.18.91: Samsung's J330FNXXS4CUD5 kernel as packaged by the [Exynos7570](https://github.com/Exynos7570) community (`lineage-16.0` @ e8e87704), plus the j3y17lte changes (SELinux enforce status, DEFEX off on unlocked bootloaders, mDNIe RGB gain, Mali DVFS, zram LZ4) |
| this repo | `lineage-16.0` | `local_manifests/`, `patches/`, `apply-patches.sh`, `build.sh`, `manifest-snapshot-lineage-16.0.xml` |

Samsung's proprietary vendor files aren't published (they're Samsung's copyright): `extract-files.sh` takes them from
the stock firmware.

## Building
Requirements: an Ubuntu 18.04/20.04 build host (or WSL2) with the usual Android 9 build packages (OpenJDK 8), about
200 GB free, 16+ GB RAM.

1. Get LineageOS 16.0 with the local manifest:
   ```
   repo init -u https://github.com/LineageOS/android.git -b lineage-16.0
   git clone -b lineage-16.0 https://github.com/Lilobast/android_j3y17lte_build
   mkdir -p .repo/local_manifests && cp android_j3y17lte_build/local_manifests/j3y17lte.xml .repo/local_manifests/
   repo sync -c -j8
   ```
2. Get the stock firmware **J330FNXXS4CUD5** (SM-J330FN, Android 9) and unpack its `system.img` into a folder
   (`simg2img system.img system.raw.img`, then mount or extract it).
3. Build:
   ```
   android_j3y17lte_build/build.sh <lineage source dir> <stock /system dump> [<your release keys dir>]
   ```
   It applies the patches, extracts the blobs and builds `lineage_j3y17lte-user`. With a keys dir (made with
   `development/tools/make_key`) it signs the build and makes an OTA zip; without one, `mka bacon` makes a test-keys zip.

`manifest-snapshot-lineage-16.0.xml` has the exact revisions of all projects used for the 2026-11-15 release
(`repo manifest -r`). Patched projects point to local commits there: use the upstream revision plus the patches.

## Patches
| Project | Why |
|---|---|
| `frameworks/av` | CameraSource: map the Exynos "nv21" video frame format (camera recording) |
| `hardware/interfaces` | Camera provider: allow disabling the external camera provider |
| `packages/apps/Settings` | Show IMEI / IMEI SV without a SIM |

Install from TWRP; wipe data when coming from another ROM.
