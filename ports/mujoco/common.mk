ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

include $(MKFILES_ROOT)/qmacros.mk

NAME=mujoco

# Upstream source: https://github.com/google-deepmind/mujoco (tag 4.1.0),
# cloned next to build-files, with patches/ applied (see README).
QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../$(NAME)

INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))
PREFIX ?= usr/local
CMAKE_BUILD_TYPE ?= Release

ALL_DEPENDENCIES = $(NAME)_all
.PHONY: $(NAME)_all install check clean

CFLAGS += $(FLAGS)
LDFLAGS += -Wl,--build-id=md5

include $(MKFILES_ROOT)/qtargets.mk

CMAKE_FIND_ROOT_PATH := $(QNX_TARGET);$(QNX_TARGET)/$(CPUVARDIR);$(INSTALL_ROOT)/$(CPUVARDIR)
CMAKE_MODULE_PATH := $(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/lib/cmake;$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/cmake
CFLAGS += -I$(INSTALL_ROOT)/$(PREFIX)/include

BUILD_SHARED_LIBS ?= ON
BUILD_TESTING ?= OFF

# QNX notes:
#  -Dinline=__inline__  miniz builds as -std=c90; QNX <stdlib.h>/<time.h> use 'static inline'.
#  -D_QNX_SOURCE        abseil/googletest need POSIX decls that strict -std=c++NN hides.
#  LIBM_LIBRARY         libccd's FindLibM does not search QNX_TARGET.
#  -lregex              googletest uses POSIX regex, which lives in libregex on QNX.
#  PRE_TEST discovery   cross-built test binaries cannot run on the build host.
# MuJoCo pulls its small third-party deps (qhull, libccd, tinyxml2,
# tinyobjloader, lodepng, miniz, MarchingCubeCpp, TriangleMeshDistance, Eigen;
# googletest/abseil/benchmark for tests) through CMake FetchContent and builds
# them statically with the same QNX toolchain.
CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE=$(PROJECT_ROOT)/qnx.nto.toolchain.cmake \
             -DCMAKE_INSTALL_PREFIX="$(INSTALL_ROOT)" \
             -DCMAKE_INSTALL_LIBDIR="$(CPUVARDIR)/$(PREFIX)/lib" \
             -DCMAKE_INSTALL_BINDIR="$(CPUVARDIR)/$(PREFIX)/bin" \
             -DCMAKE_INSTALL_INCLUDEDIR="$(PREFIX)/include" \
             -DCMAKE_MODULE_PATH="$(CMAKE_MODULE_PATH)" \
             -DCMAKE_FIND_ROOT_PATH="$(CMAKE_FIND_ROOT_PATH)" \
             -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) \
             -DEXTRA_CMAKE_C_FLAGS="$(CFLAGS) -Dinline=__inline__" \
             -DEXTRA_CMAKE_CXX_FLAGS="$(CFLAGS) -D_QNX_SOURCE" \
             -DLIBM_LIBRARY=$(QNX_TARGET)/$(CPUVARDIR)/lib/libm.so \
             -DCMAKE_CXX_STANDARD_LIBRARIES=-lregex \
             -DCMAKE_GTEST_DISCOVER_TESTS_DISCOVERY_MODE=PRE_TEST \
             -DEXTRA_CMAKE_ASM_FLAGS="$(FLAGS)" \
             -DEXTRA_CMAKE_LINKER_FLAGS="$(LDFLAGS)" \
             -DBUILD_SHARED_LIBS=$(BUILD_SHARED_LIBS) \
             -DMUJOCO_BUILD_EXAMPLES=OFF \
             -DMUJOCO_BUILD_SIMULATE=OFF \
             -DMUJOCO_BUILD_STUDIO=OFF \
             -DMUJOCO_TEST_PYTHON_UTIL=OFF \
             -DMUJOCO_BUILD_TESTS=$(BUILD_TESTING) \
             -DMUJOCO_ENABLE_LTO=OFF \
             -DMUJOCO_ENABLE_AVX=OFF \
             -DMUJOCO_ENABLE_AVX_INTRINSICS=OFF \
             -DCPU=$(CPU) \
             -DEXT=$(EXT)

ifndef NO_TARGET_OVERRIDE
$(NAME)_all:
	@mkdir -p build
	@cd build && cmake $(CMAKE_ARGS) $(QNX_PROJECT_ROOT)
	@cd build && make VERBOSE=1 all $(MAKE_ARGS)

install check: $(NAME)_all
	@echo Installing...
	@cd build && make VERBOSE=1 install $(MAKE_ARGS)
	@echo Done.

clean iclean spotless:
	rm -rf build

uninstall quninstall huninstall cuninstall: clean
	@rm -rf $(INSTALL_ROOT)/$(PREFIX)/include/mujoco
	@rm -rf $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/libmujoco*
	@rm -rf $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/cmake/mujoco
endif
