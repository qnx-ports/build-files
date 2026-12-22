ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)
include $(MKFILES_ROOT)/qmacros.mk

NAME=mujoco

QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../$(NAME)

#$(INSTALL_ROOT_$(OS)) is pointing to $QNX_TARGET
#by default, unless it was manually re-routed to
#a staging area by setting both INSTALL_ROOT_nto
#and USE_INSTALL_ROOT
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))

#A prefix path to use **on the target**. This is
#different from INSTALL_ROOT, which refers to a
#installation destination **on the host machine**.
PREFIX ?= usr/local

#choose Release or Debug
CMAKE_BUILD_TYPE ?= Release

#set the following to FALSE if generating .pinfo files is causing problems
GENERATE_PINFO_FILES ?= TRUE

#override 'all' target to bypass the default QNX build system
ALL_DEPENDENCIES = $(NAME)_all
.PHONY: $(NAME)_all install check clean

include $(MKFILES_ROOT)/qtargets.mk

#Where ports/muslflt was installed. Its README advises against installing it into the
#SDP, where other ports would link against it too, so it can have its own folder.
MUSLFLT_ROOT ?= $(INSTALL_ROOT)

#Search paths for all of CMake's find_* functions
CMAKE_FIND_ROOT_PATH := $(QNX_TARGET);$(QNX_TARGET)/$(CPUVARDIR);$(INSTALL_ROOT)/$(CPUVARDIR);$(MUSLFLT_ROOT)/$(CPUVARDIR)

#Path to CMake modules installed by other packages
CMAKE_MODULE_PATH := $(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/lib/cmake;$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/cmake

#MuJoCo adds -ffp-contract=off and -fno-math-errno for GCC and Clang, but CMake
#identifies qcc as "QCC", so they are added here. Without -ffp-contract=off the
#compiler may fuse a*b+c into one FMA instruction (part of the aarch64 base ISA),
#which changes results in the last bits and breaks MuJoCo's exact-value tests.
CFLAGS += $(FLAGS) \
          -I$(QNX_TARGET)/$(PREFIX)/include \
          -I$(INSTALL_ROOT)/$(PREFIX)/include \
          -D_QNX_SOURCE \
          -ffp-contract=off -fno-math-errno

#MuJoCo's own unit tests (googletest). Dependencies (qhull, tinyxml2, libccd,
#tinyobjloader, lodepng, MarchingCubeCpp, miniz; plus abseil, googletest and
#benchmark for the tests) are fetched at configure time by MuJoCo's CMake and
#built as static libraries with the QNX toolchain.
BUILD_TESTING ?= OFF
MUJOCO_BUILD_TESTS ?= $(BUILD_TESTING)

CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE=$(PROJECT_ROOT)/qnx.nto.toolchain.cmake \
             -DCMAKE_PROJECT_INCLUDE=$(PROJECT_ROOT)/project_hooks.cmake \
             -DCMAKE_INSTALL_PREFIX="$(INSTALL_ROOT)" \
             -DCMAKE_INSTALL_LIBDIR="$(CPUVARDIR)/$(PREFIX)/lib" \
             -DCMAKE_INSTALL_BINDIR="$(CPUVARDIR)/$(PREFIX)/bin" \
             -DCMAKE_INSTALL_INCLUDEDIR="$(PREFIX)/include" \
             -DCMAKE_INSTALL_DATADIR="$(PREFIX)/share" \
             -DCMAKE_PREFIX_PATH="$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)" \
             -DCMAKE_FIND_ROOT_PATH="$(CMAKE_FIND_ROOT_PATH)" \
             -DCMAKE_MODULE_PATH="$(CMAKE_MODULE_PATH)" \
             -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) \
             -DEXTRA_CMAKE_C_FLAGS="$(CFLAGS)" \
             -DEXTRA_CMAKE_CXX_FLAGS="$(CFLAGS)" \
             -DEXTRA_CMAKE_ASM_FLAGS="$(FLAGS)" \
             -DEXTRA_CMAKE_LINKER_FLAGS="$(LDFLAGS)" \
             -DCPU=$(CPU) \
             -DEXT=$(EXT) \
             -DBUILD_TESTING=$(BUILD_TESTING) \
             -DMUJOCO_BUILD_TESTS=$(MUJOCO_BUILD_TESTS) \
             -DMUJOCO_TEST_PYTHON_UTIL=OFF \
             -DMUJOCO_BUILD_EXAMPLES=OFF \
             -DMUJOCO_BUILD_SIMULATE=OFF \
             -DMUJOCO_BUILD_STUDIO=OFF \
             -DMUJOCO_WITH_USD=OFF \
             -DMUJOCO_USE_FILAMENT=OFF \
             -DMUJOCO_ENABLE_AVX=OFF \
             -DMUJOCO_ENABLE_AVX_INTRINSICS=OFF \
             -DMUJOCO_ENABLE_LTO=OFF \
             -DMUJOCO_ENABLE_RPATH=OFF \
             -DCMAKE_GTEST_DISCOVER_TESTS_DISCOVERY_MODE=PRE_TEST

#Notes on the options above:
# - AVX off: one binary for every x86_64 target, including QEMU CPU models without AVX.
# - LTO off: CMake has no IPO support for the QCC compiler id, and MuJoCo sets
#   policy CMP0069 to NEW, which turns an unsupported IPO request into an error.
# - DISCOVERY_MODE PRE_TEST: gtest_discover_tests would otherwise run every QNX
#   test binary on the Linux build host right after linking it.
# - Examples, simulate and studio need GLFW/OpenGL; the engine does not.

MAKE_ARGS ?= -j $(firstword $(JLEVEL) 1)

#With BUILD_TESTING=ON, install also puts the unit tests here, with the plugins and data
#files they read and the script that runs them (see README.md, "How to run tests").
TESTS_BUILD_DIR = build/$(CPUVARDIR)/$(PREFIX)
TESTS_INSTALL_DIR = $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/$(NAME)_tests

ifndef NO_TARGET_OVERRIDE
$(NAME)_all:
	@mkdir -p build
	@cd build && cmake $(CMAKE_ARGS) $(QNX_PROJECT_ROOT)
	@cd build && make VERBOSE=1 all $(MAKE_ARGS)

install check: $(NAME)_all
	@echo Installing...
	@cd build && make VERBOSE=1 install $(MAKE_ARGS)
ifeq ($(BUILD_TESTING),ON)
	@echo Installing the unit tests to $(TESTS_INSTALL_DIR)
	@rm -rf $(TESTS_INSTALL_DIR)
	@mkdir -p $(TESTS_INSTALL_DIR)/lib/package_uri
	@find $(TESTS_BUILD_DIR)/bin -name '*_test' ! -name '*_benchmark_test' ! -name '*_performance_test' \
	    -exec cp {} $(TESTS_INSTALL_DIR)/ \;
	@cp -r $(TESTS_BUILD_DIR)/lib/mujoco_plugin $(TESTS_INSTALL_DIR)/lib/
	@cp $(TESTS_BUILD_DIR)/lib/libpackage_uri.so $(TESTS_INSTALL_DIR)/lib/package_uri/
	@cp -r $(QNX_PROJECT_ROOT)/test $(QNX_PROJECT_ROOT)/model $(TESTS_INSTALL_DIR)/
	@cp $(PROJECT_ROOT)/qnxtests.sh $(TESTS_INSTALL_DIR)/
	@chmod 755 $(TESTS_INSTALL_DIR)/qnxtests.sh
endif
	@echo Done.

clean iclean spotless:
	rm -rf build

uninstall quninstall huninstall cuninstall: clean
	@rm -rf $(INSTALL_ROOT)/$(PREFIX)/include/mujoco
	@rm -rf $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/libmujoco.so*
	@rm -rf $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/cmake/mujoco
	@rm -rf $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/pkgconfig/mujoco.pc
	@rm -rf $(INSTALL_ROOT)/$(PREFIX)/share/mujoco
	@rm -rf $(TESTS_INSTALL_DIR)
endif
