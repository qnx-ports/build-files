ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

include $(MKFILES_ROOT)/qmacros.mk

NAME = onnxruntime

QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../$(NAME)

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
PREFIX ?= usr/local

#choose Release or Debug
CMAKE_BUILD_TYPE ?= Release

#override 'all' target to bypass the default QNX build system
ALL_DEPENDENCIES = $(NAME)_all
.PHONY: $(NAME)_all install check clean

include $(MKFILES_ROOT)/qtargets.mk

#Search paths for all of CMake's find_* functions --
#headers, libraries, etc.
#
#$(QNX_TARGET): for architecture-agnostic files shipped with SDP (e.g. headers)
#$(QNX_TARGET)/$(CPUVARDIR): for architecture-specific files in SDP
#$(INSTALL_ROOT)/$(CPUVARDIR): any packages that may have been installed in the staging area
CMAKE_FIND_ROOT_PATH := $(QNX_TARGET);$(QNX_TARGET)/$(CPUVARDIR);$(INSTALL_ROOT)/$(CPUVARDIR)

#Path to CMake modules; These are CMake files installed by other packages
#for downstreams to discover them automatically. We support discovering
#CMake-based packages from inside SDP or in the staging area.
#Note that CMake modules can automatically detect the prefix they are
#installed in.
CMAKE_MODULE_PATH := $(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/lib/cmake;$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/cmake

#Headers from INSTALL_ROOT need to be made available by default
#because CMake and pkg-config do not necessary add it automatically
#if the include path is "default"
CPPFLAGS += $(FLAGS) \
          -I$(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/include -I$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/include \
          -I$(QNX_TARGET)/$(PREFIX)/include -I$(INSTALL_ROOT)/$(PREFIX)/include \
          -isystem $(QNX_TARGET)/usr/include/c++/v1/ \
          -D_QNX_SOURCE

LDFLAGS += -Wl,--build-id=md5

BUILD_SHARED_LIB ?= ON
ENABLE_PYTHON ?= OFF
USE_FULL_PROTOBUF ?= ON
ENABLE_CPUINFO ?= OFF

# QNX's x86_64 GNU as treats '/' as a comment character unless --divide is given. MLAS's assembly kernels
# compute element counts as e.g. "32 / .LFgemmElementSize", which then silently assemble as 32 instead of 8,
# giving wrong SGEMM/DGEMM/QGEMM results (MatMul, Gemm, Conv). aarch64 isn't affected.
ifeq ($(CPU),x86_64)
ASM_DIVIDE_FLAGS = -DCMAKE_ASM_FLAGS="-Wa,--divide"
endif

CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE=$(PROJECT_ROOT)/qnx.nto.toolchain.cmake \
             -DCMAKE_SYSTEM_PROCESSOR=$(CPU) \
             -DCMAKE_EXE_LINKER_FLAGS="$(LDFLAGS)" \
             -DCMAKE_C_FLAGS="$(CFLAGS) $(CPPFLAGS)" \
             -DCMAKE_CXX_FLAGS="$(CXXFLAGS) $(CPPFLAGS)" \
             -DCMAKE_CXX_COMPILER_TARGET=gcc_nto$(CPUVARDIR) \
             -DCMAKE_C_COMPILER_TARGET=gcc_nto$(CPUVARDIR) \
             -DCMAKE_ASM_COMPILER_TARGET=gcc_nto$(CPUVARDIR) \
             -DCMAKE_INSTALL_PREFIX="$(INSTALL_ROOT)" \
             -DCMAKE_INSTALL_LIBDIR="$(CPUVARDIR)/$(PREFIX)/lib" \
             -DCMAKE_INSTALL_BINDIR="$(CPUVARDIR)/$(PREFIX)/bin" \
             -DCMAKE_INSTALL_INCLUDEDIR="$(PREFIX)/include" \
             -DCMAKE_MODULE_PATH="$(CMAKE_MODULE_PATH)" \
             -DCMAKE_FIND_ROOT_PATH="$(CMAKE_FIND_ROOT_PATH)" \
             -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) \
             -DPatch_EXECUTABLE="/usr/bin/patch" \
             -DCMAKE_UNAME="/usr/bin/uname" \
             -D$(NAME)_BUILD_SHARED_LIB=$(BUILD_SHARED_LIB) \
             -D$(NAME)_ENABLE_PYTHON=$(ENABLE_PYTHON) \
             -D$(NAME)_USE_FULL_PROTOBUF=$(USE_FULL_PROTOBUF) \
             -D$(NAME)_ENABLE_CPUINFO=$(ENABLE_CPUINFO) \
             -D$(NAME)_DISABLE_RTTI=OFF \
             $(ASM_DIVIDE_FLAGS)

MAKE_ARGS ?= -j $(firstword $(JLEVEL) 1)

ifndef NO_TARGET_OVERRIDE
$(NAME)_all:
	@mkdir -p build
	@cd build && cmake $(CMAKE_ARGS) $(QNX_PROJECT_ROOT)/cmake
	@cd build && make VERBOSE=1 all $(MAKE_ARGS)

install check: $(NAME)_all
	@echo Installing...
	@cd build && make VERBOSE=1 install $(MAKE_ARGS)
	@echo Done.

clean iclean spotless:
	rm -rf build

uninstall:
endif
