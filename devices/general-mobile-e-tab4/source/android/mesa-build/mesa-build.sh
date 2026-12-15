#!/bin/bash
# Reproduce the C5 Mesa build (host only). NDK r27d, libdrm 2.4.134 (92e145ce) static, Mesa 4be9918e.
# Meson 1.12.1 and mako come from the MK06 python-tools folder.
set -euo pipefail
P=$TOP; C=$P/build/A10-C5; S=$P/kaynaklar/_staging/MAINLINE-SOURCES
export PYTHONPATH=$P/build/MK06-GPU-VIDEO/python-tools
M="python3 -m mesonbuild.mesonmain"
cd $C
$M setup libdrm-build $S/libdrm --cross-file android-armv7-29.cross --prefix=$C/prefix --libdir=lib \
  -Dbuildtype=release -Ddefault_library=static -Dtests=false -Dinstall-test-programs=false -Dman-pages=disabled \
  -Dvalgrind=disabled -Dcairo-tests=disabled -Damdgpu=disabled -Dradeon=disabled -Dnouveau=disabled -Dintel=disabled \
  -Dvmwgfx=disabled -Domap=disabled -Dexynos=disabled -Dtegra=disabled -Detnaviv=disabled -Dvc4=disabled
$M compile -C libdrm-build && $M install -C libdrm-build
$M setup mesa-build $S/mesa --cross-file android-armv7-29.cross --prefix=/vendor --libdir=lib \
  -Dbuildtype=release -Db_ndebug=true -Dplatforms=android -Dplatform-sdk-version=29 -Dandroid-stub=true \
  -Dandroid-libbacktrace=disabled -Dgallium-drivers=lima,softpipe -Dvulkan-drivers= -Degl=enabled -Dgles1=enabled \
  -Dgles2=enabled -Dopengl=true -Dgbm=disabled -Dglx=disabled -Dllvm=disabled -Dxmlconfig=disabled -Dexpat=disabled \
  -Dzstd=disabled -Dvalgrind=disabled -Dlibunwind=disabled -Dlmsensors=disabled -Dbuild-tests=false \
  -Degl-lib-suffix=_mesa -Dgles-lib-suffix=_mesa -Dgallium-va=disabled -Dgallium-rusticl=false -Dteflon=false \
  -Dperfetto=false -Dvideo-codecs= -Dspirv-tools=disabled
$M compile -C mesa-build
# Then: llvm-strip --strip-unneeded into device/nvx/willow/mesa/ (see mesa/Android.bp)
