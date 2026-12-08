#!/bin/sh
# Build yaft and tilem for the reMarkable Paper Pro (aarch64) with the official SDK for OS 3.29.1.0,
# in an arm64 Linux container. Binaries land in build-paperpro/{yaft,tilem} (stripped).
#   docker volume rmpp-sdk: the SDK installed under /opt/sdk/3.29
#   image rmweb-sdk: debian bookworm arm64 with cmake and ninja
#   LIBEVDEV_TARBALL: libevdev-1.13.6.tar.xz (freedesktop.org, sha256 73f215ec...1110). The SDK has
#   only a shared libevdev and the tablet has none, so rMlib links a static one built here.
# Needs `git lfs pull` first (the font and tilem's skin).
set -eu
cd "$(dirname "$0")/.."
: "${LIBEVDEV_TARBALL:=$HOME/remarkable/dl/libevdev/libevdev-1.13.6.tar.xz}"
echo "73f215eccbd8233f414737ac06bca2687e67c44b97d2d7576091aa9718551110  $LIBEVDEV_TARBALL" | shasum -a 256 -c
docker run --rm --platform linux/arm64 -v rmpp-sdk:/opt/sdk -v "$PWD":/work \
  -v "$LIBEVDEV_TARBALL":/libevdev.tar.xz:ro -w /work rmweb-sdk bash -c '
  set -e; export LC_ALL=C.UTF-8
  command -v xxd >/dev/null || { apt-get update -qq && apt-get install -y -qq xxd >/dev/null; }
  . /opt/sdk/3.29/environment-setup-cortexa53-crypto-remarkable-linux
  if [ ! -f build-paperpro/evdev/lib/libevdev.a ]; then
    rm -rf build-paperpro/evdev-src && mkdir -p build-paperpro/evdev-src
    tar -xJf /libevdev.tar.xz -C build-paperpro/evdev-src --strip-components=1
    (cd build-paperpro/evdev-src && ./configure -q --host=aarch64-remarkable-linux \
       --prefix=/work/build-paperpro/evdev --enable-static --disable-shared --disable-gcov \
       && make -s -C libevdev && make -s -C libevdev install)
  fi
  cmake -S . -B build-paperpro/cmake -G Ninja -DCMAKE_BUILD_TYPE=MinSizeRel \
    -DCMAKE_C_FLAGS="-Wno-psabi" -DCMAKE_CXX_FLAGS="-Wno-psabi" -DBUILD_TESTS=OFF \
    -DCMAKE_EXE_LINKER_FLAGS="-L/work/build-paperpro/evdev/lib"
  cmake --build build-paperpro/cmake -j"$(nproc)" --target yaft tilem
  $STRIP -o build-paperpro/yaft build-paperpro/cmake/apps/yaft/yaft
  $STRIP -o build-paperpro/tilem build-paperpro/cmake/apps/tilem/tilem
'
ls -l build-paperpro/yaft build-paperpro/tilem
