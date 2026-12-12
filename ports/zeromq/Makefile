# Build file for the ZeroMQ (libzmq 4.3.5) port to QNX 8.0.
#
# The port consists of:
#   * the patch set in patches/ (the qnx:// transport, its
#     libzmq integration points, and the CMake/test wiring),
#     applied to a pristine libzmq v4.3.5 tree, and
#   * this Makefile, which drives the standalone CMake build
#     verified under SDP 8.0. The library builds with
#     upstream's build_qnx/qnx.nto.toolchain.cmake; upstream's
#     own build_qnx wrapper predates SDP 8.0 practice, so the
#     port drives CMake directly.
#
# Usage:
#   source <SDP>/qnxsdp-env.sh
#   make CPU=x86_64          # or CPU=aarch64le
#   make CPU=x86_64 install

PORT_NAME    = zeromq
PORT_VERSION = 4.3.5
PORT_URL     = https://github.com/zeromq/libzmq/releases/download/v$(PORT_VERSION)/zeromq-$(PORT_VERSION).tar.gz
PORT_LICENSE = MPL-2.0

CPU          ?= x86_64
PORT_DIR     ?= $(CURDIR)/zeromq-$(PORT_VERSION)
INSTALL_ROOT ?= $(QNX_TARGET)

# Options verified on QNX 8.0.0 (SDP 8.0):
#   WITH_LIBSODIUM=OFF  libsodium is not ported yet (no CURVE)
#   ENABLE_WS=OFF       WebSocket transport builds but is not
#                       guest-tested
#   ENABLE_DRAFTS=OFF   release configuration
CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE=$(PORT_DIR)/build_qnx/qnx.nto.toolchain.cmake \
             -DCMAKE_SYSTEM_PROCESSOR=$(CPU) \
             -DCMAKE_BUILD_TYPE=Release \
             -DWITH_LIBSODIUM=OFF \
             -DENABLE_WS=OFF \
             -DENABLE_DRAFTS=OFF

# aarch64le only: upstream's toolchain derives nto$(CPU)-ar =
# ntoaarch64le-ar, but SDP 8.0 ships ntoaarch64-ar.
ifeq ($(CPU),aarch64le)
CMAKE_ARGS += -DCMAKE_AR=ntoaarch64-ar -DCMAKE_RANLIB=ntoaarch64-ranlib
endif

.PHONY: all build install clean clone patch

all: build

clone:
	test -d $(PORT_DIR) || curl -L $(PORT_URL) | tar xz

patch: clone
	cd $(PORT_DIR) && for p in $(CURDIR)/patches/*.patch; do patch -p1 < $$p; done

build: patch
	cd $(PORT_DIR) && mkdir -p build-$(CPU) && cd build-$(CPU) && \
	cmake .. $(CMAKE_ARGS) && $(MAKE) -j

install: build
	cd $(PORT_DIR)/build-$(CPU) && $(MAKE) install DESTDIR=$(INSTALL_ROOT)

clean:
	rm -rf $(PORT_DIR)/build-$(CPU)
