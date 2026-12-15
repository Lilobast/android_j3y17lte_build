#!/bin/bash
# Cross-build Mesa (external/mesa3d with patches/external_mesa3d applied: Panfrost, EGL/GLES for Android) with
# Meson outside Soong, for arm64 and arm, and install it as device/samsung/j3y17lte/mesa/prebuilt/.
# Needs a first ROM build pass (build.sh does it) for the NDK sysroot and bionic crt objects in out/soong.
# usage: ./build-mesa.sh <lineage-24.0 source dir>
#   MESA_HOST (default ~/mesa-host): conda env with LLVM 19 + SPIR-V tools for mesa_clc (Panfrost's precompiled
#   CL kernels), MESA_WORK (default ~/mesa-android): sysroot, cross files, build dirs, install prefixes.
set -euo pipefail
TOP=$(cd "$1" && pwd); H=${MESA_HOST:-$HOME/mesa-host}; W=${MESA_WORK:-$HOME/mesa-android}
C=$TOP/prebuilts/clang/host/linux-x86/clang-r596125
mkdir -p "$H" "$W"

# 1. host toolchain (once): micromamba + conda-forge, the build host's system is not touched
if [ ! -x "$H/env/bin/llvm-config" ]; then
  (cd "$H" && [ -x bin/micromamba ] || curl -sL https://micro.mamba.pm/api/micromamba/linux-64/latest | tar -xj bin/micromamba)
  MAMBA_ROOT_PREFIX=$H/root "$H/bin/micromamba" create -y -q -p "$H/env" -c conda-forge \
    python=3.12 meson ninja mako pyyaml packaging pkg-config bison flex \
    llvmdev=19 clangdev=19 libclang-cpp=19 llvm-spirv=19 spirv-tools spirv-headers \
    gcc_linux-64=13 gxx_linux-64=13 zlib zstd libxml2 libclc=19 libllvmspirv19 libllvmspirv=19
fi
E=$H/env
LIBDRM_OFF="-Dintel=disabled -Dradeon=disabled -Damdgpu=disabled -Dnouveau=disabled -Dvmwgfx=disabled -Domap=disabled
  -Dexynos=disabled -Dfreedreno=disabled -Dtegra=disabled -Dvc4=disabled -Detnaviv=disabled -Dcairo-tests=disabled
  -Dman-pages=disabled -Dvalgrind=disabled -Dtests=false -Dudev=false"
if [ ! -f "$E/lib/pkgconfig/libdrm.pc" ]; then   # host libdrm (core) for the host tools
  rm -rf "$H/libdrm-build"
  PATH=$E/bin:/usr/bin:/bin CC=$E/bin/x86_64-conda-linux-gnu-gcc meson setup "$H/libdrm-build" "$TOP/external/libdrm" \
    --prefix="$E" --libdir=lib -Dbuildtype=release $LIBDRM_OFF >/dev/null
  PATH=$E/bin:/usr/bin:/bin ninja -C "$H/libdrm-build" install >/dev/null
fi

# 2. host build of the Mesa tools (mesa_clc, vtn_bindgen2, Panfrost precomp compiler)
export PATH=$E/bin:/usr/bin:/bin
if [ ! -x "$W/host/prefix/bin/mesa_clc" ]; then
  rm -rf "$W/host/build"
  CC=$E/bin/x86_64-conda-linux-gnu-gcc CXX=$E/bin/x86_64-conda-linux-gnu-g++ \
  PKG_CONFIG_PATH=$E/lib/pkgconfig:$E/share/pkgconfig LDFLAGS="-Wl,-rpath,$E/lib -L$E/lib" \
  meson setup "$W/host/build" "$TOP/external/mesa3d" --prefix="$W/host/prefix" --libdir=lib -Dbuildtype=release \
    -Dstrip=true -Dplatforms= -Dgallium-drivers= -Dvulkan-drivers= -Dglx=disabled -Degl=disabled -Dgbm=disabled \
    -Dopengl=false -Dgles1=disabled -Dgles2=disabled -Dllvm=enabled -Dshared-llvm=enabled \
    -Dmesa-clc=enabled -Dinstall-mesa-clc=true -Dtools=panfrost \
    -Dprecomp-compiler=enabled -Dinstall-precomp-compiler=true \
    -Dbuild-tests=false -Dxmlconfig=disabled -Dzstd=disabled -Dvalgrind=disabled -Dlibunwind=disabled >/dev/null
  ninja -C "$W/host/build" install >/dev/null
fi
export PATH=$W/host/prefix/bin:$PATH

# 3. Android sysroot: the tree's NDK sysroot + bionic crt objects + NDK libc++ (static) from the platform clang
S=$W/sysroot
[ -d "$TOP/out/soong/ndk/sysroot" ] || { echo "no out/soong/ndk/sysroot: run a ROM build pass first"; exit 1; }
rsync -a --delete "$TOP/out/soong/ndk/sysroot/" "$S/"
for a in "aarch64-linux-android android_arm64_armv8-a_cortex-a53 aarch64" "arm-linux-androideabi android_arm_armv8-a_cortex-a53 arm"; do
  set -- $a; tri=$1; var=$2; arch=$3
  for o in crtbegin_so crtend_so crtbegin_dynamic crtend_android; do
    cp "$TOP/out/soong/.intermediates/bionic/libc/$o/$var/$o.o" "$S/usr/lib/$tri/35/"
  done
  cp "$C/android_libc++/ndk/$arch/lib/libc++_static.a" "$C/android_libc++/ndk/$arch/lib/libc++abi.a" "$S/usr/lib/$tri/"
  echo "INPUT(-lc++_static -lc++abi)" > "$S/usr/lib/$tri/libc++.a"
done
rm -rf "$S/usr/include/c++"; mkdir -p "$S/usr/include/c++"; cp -r "$C/include/c++/v1" "$S/usr/include/c++/v1"
rm -f "$S/usr/include/c++/v1/__config_site"   # a symlink in the prebuilt headers
cp "$C/android_libc++/ndk/aarch64/include/c++/v1/__config_site" "$S/usr/include/c++/v1/"

# 4. per ABI: Meson cross file, static libdrm, Mesa
for a in "aarch64 aarch64-linux-android aarch64 armv8" "arm armv7a-linux-androideabi arm armv7"; do
  set -- $a; name=$1; tgt=$2; fam=$3; cpu=$4
  extra=""; [ "$name" = arm ] && extra=", '-mfloat-abi=softfp', '-mfpu=neon', '-mthumb'"
  P=$W/$name/prefix; mkdir -p "$P/lib/pkgconfig"
  cat > "$W/cross-$name.ini" <<INI
[binaries]
c = ['$C/bin/clang', '--target=${tgt}35', '--sysroot=$S'$extra]
cpp = ['$C/bin/clang++', '--target=${tgt}35', '--sysroot=$S', '-stdlib=libc++', '-fno-exceptions', '-fno-unwind-tables', '-fno-asynchronous-unwind-tables', '--start-no-unused-arguments', '-static-libstdc++', '--end-no-unused-arguments'$extra]
c_ld = 'lld'
cpp_ld = 'lld'
ar = '$C/bin/llvm-ar'
strip = '$C/bin/llvm-strip'
pkg-config = '/usr/bin/pkg-config'
cmake = '/bin/false'

[properties]
pkg_config_libdir = ['$P/lib/pkgconfig']

[host_machine]
system = 'android'
cpu_family = '$fam'
cpu = '$cpu'
endian = 'little'
INI
  rm -rf "$W/$name/libdrm-build"
  meson setup "$W/$name/libdrm-build" "$TOP/external/libdrm" --cross-file "$W/cross-$name.ini" --prefix="$P" \
    --libdir=lib -Ddefault_library=static -Dbuildtype=release $LIBDRM_OFF -Dinstall-test-programs=false >/dev/null
  ninja -C "$W/$name/libdrm-build" install >/dev/null
  printf 'Name: zlib\nDescription: NDK zlib\nVersion: 1.2.13\nLibs: -lz\nCflags:\n' > "$P/lib/pkgconfig/zlib.pc"
  rm -rf "$W/$name/mesa-build"
  env -u CC -u CXX PKG_CONFIG_LIBDIR=$P/lib/pkgconfig PKG_CONFIG_PATH= PKG_CONFIG_SYSROOT_DIR= \
  meson setup "$W/$name/mesa-build" "$TOP/external/mesa3d" --cross-file "$W/cross-$name.ini" --prefix="$P" --libdir=lib \
    -Dbuildtype=release -Db_ndebug=true -Dplatforms=android -Dplatform-sdk-version=35 -Dandroid-stub=true \
    -Dandroid-libbacktrace=disabled -Dgallium-drivers=panfrost -Dvulkan-drivers= -Dglx=disabled -Degl=enabled \
    -Dgbm=disabled -Dopengl=false -Dgles1=enabled -Dgles2=enabled -Degl-lib-suffix=_mesa -Dgles-lib-suffix=_mesa \
    -Dllvm=disabled -Dmesa-clc=system -Dprecomp-compiler=system -Dspirv-tools=disabled -Dxmlconfig=disabled \
    -Dzstd=disabled -Dvalgrind=disabled -Dlibunwind=disabled -Dbuild-tests=false >/dev/null
  ninja -C "$W/$name/mesa-build" install >/dev/null
done

# 5. strip (the shipped libraries carry no symbol tables) and install as the device tree's prebuilts
find "$W/aarch64/prefix" "$W/arm/prefix" -name "*_mesa.so" -o -name "libgallium_dri.so" | while read -r f; do
  "$C/bin/llvm-strip" --strip-all "$f"; done
"$TOP/device/samsung/j3y17lte/mesa/update-prebuilts.sh" meson "$W"
