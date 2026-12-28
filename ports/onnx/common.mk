ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)
include $(MKFILES_ROOT)/qmacros.mk

NAME=onnx

QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../$(NAME)

BUILD_TESTING ?= OFF

# We should really include this differently...
HOST_PROTOC_PATH ?= $(PRODUCT_ROOT)/protobuf/host_protoc/protoc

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
#CMake config modules, etc.). Default is usr/local
PREFIX ?= usr/local

#choose Release or Debug
CMAKE_BUILD_TYPE ?= Release

#set the following to FALSE if generating .pinfo files is causing problems
GENERATE_PINFO_FILES ?= TRUE

#override 'all' target to bypass the default QNX build system
ALL_DEPENDENCIES = $(NAME)_all
.PHONY: $(NAME)_all install check clean

CPPFLAGS += -D_QNX_SOURCE

LDFLAGS += -lregex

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
CPPFLAGS += -I$(INSTALL_ROOT)/$(PREFIX)/include -I$(QNX_TARGET)/$(PREFIX)/include

CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE=$(PROJECT_ROOT)/qnx.nto.toolchain.cmake \
             -DCMAKE_INSTALL_PREFIX="$(INSTALL_ROOT)" \
             -DCMAKE_INSTALL_LIBDIR="$(CPUVARDIR)/$(PREFIX)/lib" \
             -DCMAKE_INSTALL_BINDIR="$(CPUVARDIR)/$(PREFIX)/bin" \
             -DCMAKE_INSTALL_INCLUDEDIR="$(PREFIX)/include" \
             -DCMAKE_PREFIX_PATH="$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)" \
             -DCMAKE_FIND_ROOT_PATH="$(CMAKE_FIND_ROOT_PATH)" \
             -DCMAKE_MODULE_PATH="$(CMAKE_MODULE_PATH)" \
             -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) \
             -DEXTRA_CMAKE_C_FLAGS="$(CFLAGS) $(CPPFLAGS)" \
             -DEXTRA_CMAKE_CXX_FLAGS="$(CXXFLAGS) $(CPPFLAGS)" \
             -DEXTRA_CMAKE_ASM_FLAGS="$(ASFLAGS)" \
             -DEXTRA_CMAKE_LINKER_FLAGS="$(LDFLAGS)" \
             -DCMAKE_ASM_COMPILER_TARGET="gcc_nto${CPU}${EXT}" \
             -DCMAKE_C_COMPILER_TARGET="gcc_nto${CPU}${EXT}" \
             -DCMAKE_CXX_COMPILER_TARGET="gcc_nto${CPU}${EXT}" \
             -DBUILD_SHARED_LIBS=ON \
             -DBUILD_TESTING=$(BUILD_TESTING) \
             -DCPU="$(CPU)" \
             -DEXT="$(EXT)" \
             -DCMAKE_FIND_PACKAGE_PREFER_CONFIG=ON \
             -DONNX_CUSTOM_PROTOC_EXECUTABLE=$(HOST_PROTOC_PATH) \
             -DProtobuf_PROTOC_EXECUTABLE=$(HOST_PROTOC_PATH) \
             -DONNX_BUILD_TESTS=$(BUILD_TESTING)

MAKE_ARGS ?= -j $(firstword $(JLEVEL) 1)

#onnxruntime's unit tests look for onnx/onnx-ml.proto in the include
#directory to generate their own test protos, but upstream ONNX only
#installs headers. Install the .proto and .proto3 files next to them.
ONNX_PROTO_FILES = $(filter-out %.in.proto,$(wildcard $(QNX_PROJECT_ROOT)/onnx/*.proto $(QNX_PROJECT_ROOT)/onnx/*.proto3))

#ONNX exports INTERFACE_INCLUDE_DIRECTORIES as <prefix>/include (hardcoded
#$<INSTALL_INTERFACE:include> in its cmake/Utils.cmake), but this port
#installs headers to <prefix>/$(PREFIX)/include. Fix the path in the
#installed targets file so that find_package(ONNX) works downstream.
ONNX_TARGETS_FILE = $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/cmake/ONNX/ONNXTargets.cmake

ifndef NO_TARGET_OVERRIDE
$(NAME)_all:
	@mkdir -p build
	@cd build && cmake $(CMAKE_ARGS) $(QNX_PROJECT_ROOT)
	@cd build && make VERBOSE=1 all $(MAKE_ARGS)

install check: $(NAME)_all
	@echo Installing...
	@cd build && make VERBOSE=1 install $(MAKE_ARGS)
	@install -m 644 $(ONNX_PROTO_FILES) $(INSTALL_ROOT)/$(PREFIX)/include/onnx/
	@sed -i 's|"$${_IMPORT_PREFIX}/include"|"$${_IMPORT_PREFIX}/$(PREFIX)/include"|' $(ONNX_TARGETS_FILE)
	@echo Done.

clean iclean spotless:
	rm -rf build
endif
