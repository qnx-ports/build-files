ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)
include $(MKFILES_ROOT)/qmacros.mk

# Prevent qtargets.mk from re-including qmacros.mk
define VARIANT_TAG
endef

NAME=cpptrace

QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../$(NAME)
QNX_PATCH_FILE ?= $(PROJECT_ROOT)/patches/0001-portwright-qnx80.patch

INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))
PREFIX ?= /usr/local

CMAKE_BUILD_TYPE ?= Release
BUILD_TESTING ?= OFF
CPPTRACE_BUILD_TESTING ?= OFF

ifeq ($(CMAKE_BUILD_TYPE), Debug)
	DEBUG_F := -g
endif

ALL_DEPENDENCIES = cpptrace_all
.PHONY: cpptrace_all cpptrace_patch install check clean

CFLAGS += $(DEBUG_F) $(FLAGS)
LDFLAGS += $(DEBUG_F) -Wl,--build-id=md5

include $(MKFILES_ROOT)/qtargets.mk

CMAKE_FIND_ROOT_PATH := $(QNX_TARGET);$(QNX_TARGET)/$(CPUVARDIR);$(INSTALL_ROOT)/$(CPUVARDIR)
CMAKE_MODULE_PATH := $(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/lib/cmake;$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/cmake

CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE="$(PROJECT_ROOT)/qnx.nto.toolchain.cmake" \
             -DCMAKE_SYSTEM_PROCESSOR=$(CPUVARDIR) \
             -DCPU=$(CPU) \
             -DCMAKE_INSTALL_PREFIX="$(PREFIX)" \
             -DCMAKE_STAGING_PREFIX="$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)" \
             -DCMAKE_FIND_ROOT_PATH="$(CMAKE_FIND_ROOT_PATH)" \
             -DCMAKE_MODULE_PATH="$(CMAKE_MODULE_PATH)" \
             -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) \
             -DEXTRA_CMAKE_C_FLAGS="$(CFLAGS)" \
             -DEXTRA_CMAKE_CXX_FLAGS="$(CFLAGS) -ffile-prefix-map=$(QNX_PROJECT_ROOT)=/tmp/src" \
             -DEXTRA_CMAKE_ASM_FLAGS="$(FLAGS)" \
             -DEXTRA_CMAKE_LINKER_FLAGS="$(LDFLAGS)" \
             -DCPPTRACE_UNWIND_WITH_UNWIND=ON \
             -DCPPTRACE_GET_SYMBOLS_WITH_LIBDWARF=ON \
             -DCPPTRACE_DEMANGLE_WITH_CXXABI=ON \
             -DBUILD_TESTING=$(BUILD_TESTING) \
             -DCPPTRACE_BUILD_TESTING=$(CPPTRACE_BUILD_TESTING)

MAKE_ARGS ?= -j $(firstword $(JLEVEL) 1)

cpptrace_patch:
	@if [ -f "$(QNX_PATCH_FILE)" ] && ! grep -q "portwright_readlink_self_exe" "$(QNX_PROJECT_ROOT)/src/binary/object.cpp"; then \
		git -C "$(QNX_PROJECT_ROOT)" apply --whitespace=nowarn "$(QNX_PATCH_FILE)"; \
	fi

cpptrace_all: cpptrace_patch
	@mkdir -p build
	@cmake -B build -S "$(QNX_PROJECT_ROOT)" $(CMAKE_ARGS)
	@cmake --build build $(MAKE_ARGS)

install check: cpptrace_all
	@cmake --install build

clean iclean spotless:
	@rm -rf build
