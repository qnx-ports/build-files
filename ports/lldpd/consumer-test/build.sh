#!/bin/bash
# Build a program against the installed liblldpctl, shared and static.
# Usage (SDP sourced): build.sh <aarch64le|x86_64> <stage dir> <output dir>
# <stage dir> is INSTALL_ROOT_nto of the port build. Set PREFIX if the port was
# built with one other than /usr/local.
set -e
CPU=$1 STAGE=$2 OUT=$3
PREFIX=${PREFIX:-/usr/local}
HERE=$(dirname "$(readlink -f "$0")")
export PKG_CONFIG_SYSROOT_DIR=$STAGE/$CPU
export PKG_CONFIG_LIBDIR=$STAGE/$CPU$PREFIX/lib/pkgconfig
unset PKG_CONFIG_PATH
mkdir -p "$OUT"
qcc -Vgcc_nto$CPU -Wall $(pkg-config --cflags lldpctl) "$HERE/main.c" \
    -o "$OUT/consumer-shared" $(pkg-config --libs lldpctl)
qcc -Vgcc_nto$CPU -Wall $(pkg-config --cflags lldpctl) "$HERE/main.c" \
    -o "$OUT/consumer-static" "$STAGE/$CPU$PREFIX/lib/liblldpctl.a" -lsocket
