ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

include $(MKFILES_ROOT)/qmacros.mk

# qmacros.mk derives PROJECT_ROOT with $(dir), which splits paths that contain spaces
# (e.g. /mnt/c/Users/First Last/... on WSL2). This file always sits one level above the
# nto-* variant directory that make runs in, so resolve the path with the shell instead.
PROJECT_ROOT := $(shell cd "$(CURDIR)/.." && pwd)

NAME = mcap

# Support both qnx-ports/build-files layout ($(PRODUCT_ROOT)/../../$(NAME))
# and this repository's standalone layout ($(PROJECT_ROOT)/../../third_party/$(NAME)).
QNX_PROJECT_ROOT ?= $(if $(shell test -f "$(PROJECT_ROOT)/../../third_party/$(NAME)/cpp/mcap/include/mcap/writer.hpp" && echo yes),$(PROJECT_ROOT)/../../third_party/$(NAME),$(PRODUCT_ROOT)/../../$(NAME))

INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))
PREFIX ?= usr/local
CMAKE_BUILD_TYPE ?= Release

# Optional compression & ARMv8 CRC32 backends (auto-enabled when installed in $QNX_TARGET or INSTALL_ROOT)
MCAP_ENABLE_LZ4 ?= AUTO
MCAP_ENABLE_ZSTD ?= AUTO
MCAP_ARM64_CRC32 ?= ON
MCAP_BUILD_TESTS ?= ON
MCAP_BUILD_UPSTREAM_TESTS ?= ON

ALL_DEPENDENCIES = $(NAME)_all
.PHONY: $(NAME)_all install clean uninstall

include $(MKFILES_ROOT)/qtargets.mk

# $(INSTALL_ROOT) is a root for the same reason $(QNX_TARGET) is: Makefile-based ports
# such as build-files' ports/zstd install headers to $(INSTALL_ROOT)/usr/local/include,
# outside $(CPUVARDIR). It comes after the $(CPUVARDIR) roots so libraries still resolve
# from the arch directory, and before $(QNX_TARGET) so staged headers win over the SDP's.
CMAKE_FIND_ROOT_PATH := $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX);$(INSTALL_ROOT)/$(CPUVARDIR);$(INSTALL_ROOT);$(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX);$(QNX_TARGET)/$(CPUVARDIR);$(QNX_TARGET)
CMAKE_MODULE_PATH := $(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/lib/cmake;$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/cmake

CXXFLAGS += $(FLAGS) \
            -std=c++17 \
            -I$(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/include \
            -I$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/include \
            -D_QNX_SOURCE

LDFLAGS += -Wl,--build-id=md5

CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE="$(PROJECT_ROOT)/qnx.nto.toolchain.cmake" \
             -DCMAKE_SYSTEM_PROCESSOR=$(CPU) \
             -DCMAKE_CXX_FLAGS="$(CXXFLAGS)" \
             -DCMAKE_EXE_LINKER_FLAGS="$(LDFLAGS)" \
             -DCMAKE_CXX_COMPILER_TARGET=gcc_nto$(CPUVARDIR) \
             -DCMAKE_C_COMPILER_TARGET=gcc_nto$(CPUVARDIR) \
             -DCMAKE_INSTALL_PREFIX="$(INSTALL_ROOT)" \
             -DCMAKE_INSTALL_LIBDIR=$(CPUVARDIR)/$(PREFIX)/lib \
             -DCMAKE_INSTALL_BINDIR=$(CPUVARDIR)/$(PREFIX)/bin \
             -DCMAKE_INSTALL_INCLUDEDIR=$(CPUVARDIR)/$(PREFIX)/include \
             -DCMAKE_MODULE_PATH="$(CMAKE_MODULE_PATH)" \
             -DCMAKE_FIND_ROOT_PATH="$(CMAKE_FIND_ROOT_PATH)" \
             -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) \
             -DMCAP_UPSTREAM_DIR="$(QNX_PROJECT_ROOT)" \
             -DMCAP_ENABLE_LZ4=$(MCAP_ENABLE_LZ4) \
             -DMCAP_ENABLE_ZSTD=$(MCAP_ENABLE_ZSTD) \
             -DMCAP_ARM64_CRC32=$(MCAP_ARM64_CRC32) \
             -DMCAP_BUILD_TESTS=$(MCAP_BUILD_TESTS) \
             -DMCAP_BUILD_UPSTREAM_TESTS=$(MCAP_BUILD_UPSTREAM_TESTS)

MAKE_ARGS ?= -j $(firstword $(JLEVEL) 1)

ifndef NO_TARGET_OVERRIDE
$(NAME)_all:
	@mkdir -p build
	@cd build && cmake $(CMAKE_ARGS) "$(PROJECT_ROOT)"
	@cd build && make VERBOSE=1 all $(MAKE_ARGS)

install: $(NAME)_all
	@echo Installing foxglove/mcap QNX 8.0 port...
	@cd build && make VERBOSE=1 install $(MAKE_ARGS)
	@echo Done.

clean iclean spotless:
	rm -rf build

uninstall:
	rm -rf "$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/include/mcap"
	rm -rf "$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/cmake/mcap"
	rm -rf "$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/pkgconfig/mcap.pc"
	rm -rf "$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/mcap_qnx_tests"
	rm -rf "$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/qnx_mcap_info"
	rm -rf "$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/mcap_upstream_unit_tests"
endif
