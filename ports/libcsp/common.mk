ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

NAME=libcsp

QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../libcsp

#$(INSTALL_ROOT_$(OS)) is pointing to $QNX_TARGET
#by default, unless it was manually re-routed to
#a staging area by setting both INSTALL_ROOT_nto
#and USE_INSTALL_ROOT
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))

#A prefix path to use **on the target**. This is
#different from INSTALL_ROOT, which refers to a
#installation destination **on the host machine**.
#This prefix path may be exposed to the source code,
#the linker, or package discovery config files (.pc,
#CMake config modules, etc.). Default is /usr/local
PREFIX ?= /usr/local

#ON also builds the examples and, if the check port is
#installed, the unit tests (csp_tests)
BUILD_TESTING ?= OFF

#ON builds libcsp.so instead of libcsp.a
BUILD_SHARED_LIBS ?= OFF

#choose Release or Debug
CMAKE_BUILD_TYPE ?= Release

MAKE_ARGS ?= -j $(firstword $(JLEVEL) 1)

#override 'all' target to bypass the default QNX build system
ALL_DEPENDENCIES = libcsp_all
.PHONY: patch libcsp_all install clean

include $(MKFILES_ROOT)/qtargets.mk

#libcsp looks for its optional dependencies (libzmq, libyaml, check)
#with pkg-config. Point pkg-config at the QNX install tree only, so
#that it can never pick up the libraries of the build host.
PKG_CONFIG_ENV = PKG_CONFIG_PATH="" \
                 PKG_CONFIG_LIBDIR=$(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)/lib/pkgconfig \
                 PKG_CONFIG_SYSROOT_DIR=$(INSTALL_ROOT)/$(CPUVARDIR)

CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE=$(PROJECT_ROOT)/qnx.nto.toolchain.cmake \
             -DCMAKE_INSTALL_PREFIX=$(PREFIX) \
             -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) \
             -DCMAKE_SYSTEM_PROCESSOR=$(CPU) \
             -DCMAKE_C_COMPILER_TARGET=gcc_nto$(CPUVARDIR) \
             -DEXTRA_CMAKE_C_FLAGS="$(CFLAGS)" \
             -DEXTRA_CMAKE_LINKER_FLAGS="$(LDFLAGS)" \
             -DBUILD_SHARED_LIBS=$(BUILD_SHARED_LIBS) \
             -DCSP_BUILD_SAMPLES=$(BUILD_TESTING)

ifndef NO_TARGET_OVERRIDE
# Apply the QNX patch series atomically once (skipped if already applied).
# The lock keeps parallel per-CPU builds from patching the shared source tree
# at the same time.
PATCH_LOCK = $(QNX_PROJECT_ROOT)/.qnx-patch.lock
PATCH_STAMP = $(QNX_PROJECT_ROOT)/.qnx-patched
patch:
	@[ -d "$(QNX_PROJECT_ROOT)" ] || { echo "Error: source directory not found: $(QNX_PROJECT_ROOT)"; exit 1; }; \
	n=0; while ! mkdir "$(PATCH_LOCK)" 2>/dev/null; do \
	  n=$$((n+1)); [ $$n -eq 1 ] && echo "waiting for $(PATCH_LOCK)"; \
	  [ $$n -ge 120 ] && { echo "stale lock? delete $(PATCH_LOCK)"; exit 1; }; \
	  sleep 1; done; \
	trap 'rmdir "$(PATCH_LOCK)" 2>/dev/null || true' EXIT INT TERM; \
	if [ -f "$(PATCH_STAMP)" ]; then \
	  echo "QNX patches already applied"; \
	else \
	  cat "$(PROJECT_ROOT)"/patches/*.patch | git -C "$(QNX_PROJECT_ROOT)" apply && \
	  touch "$(PATCH_STAMP)" && \
	  echo "applied QNX patch series"; \
	fi

libcsp_all: patch
	@mkdir -p build
	@cd build && $(PKG_CONFIG_ENV) cmake $(CMAKE_ARGS) "$(QNX_PROJECT_ROOT)"
	@cd build && make VERBOSE=1 all $(MAKE_ARGS)

install: libcsp_all
	@echo Installing...
	@cd build && make VERBOSE=1 install DESTDIR="$(INSTALL_ROOT)/$(CPUVARDIR)" $(MAKE_ARGS)
	@echo Done.

clean:
	rm -rf build
endif
