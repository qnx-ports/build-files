#!/bin/bash
# Build programs against the installed check with pkg-config and CMake.
# Usage (SDP sourced): build.sh <aarch64le|x86_64> <install dir> <output dir>
# <install dir> is INSTALL_ROOT_nto of the port build.
set -e
CPU=$1 STAGE=$2 OUT=$3
HERE=$(dirname "$(readlink -f "$0")")
export PKG_CONFIG_SYSROOT_DIR=$STAGE/$CPU
export PKG_CONFIG_LIBDIR=$STAGE/$CPU/usr/local/lib/pkgconfig
unset PKG_CONFIG_PATH
mkdir -p "$OUT"
qcc -Vgcc_nto$CPU -Wall $(pkg-config --cflags check) "$HERE/main.c" \
    -o "$OUT/consumer-pc-shared" $(pkg-config --libs check)
qcc -Vgcc_nto$CPU -Wall $(pkg-config --cflags check) "$HERE/main.c" \
    -o "$OUT/consumer-pc-static" "$STAGE/$CPU/usr/local/lib/libcheck.a" -lm
cmake -S "$HERE" -B "$OUT/cmake" -DCMAKE_SYSTEM_NAME=QNX \
    -DCMAKE_C_COMPILER=qcc -DCMAKE_C_COMPILER_TARGET=gcc_nto$CPU \
    -DCMAKE_PREFIX_PATH="$STAGE/$CPU/usr/local"
cmake --build "$OUT/cmake"
cp "$OUT"/cmake/consumer-cmake-* "$OUT/"
