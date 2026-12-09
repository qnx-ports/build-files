ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

include $(MKFILES_ROOT)/qmacros.mk

NAME=mosquitto

#Builds upstream Eclipse Mosquitto 2.1.x (https://github.com/eclipse-mosquitto/mosquitto)
#with the small QNX patches in ./patches, applied to $(QNX_PROJECT_ROOT) before configuring
#(once; a tree that already has them is left alone).
#Depends on the cJSON port (Mosquitto 2.1 requires cJSON). With BUILD_TESTING=ON it also
#depends on the cunit and googletest ports.

QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../

#where to install mosquitto:
#$(INSTALL_ROOT_$(OS)) is pointing to $QNX_TARGET
#by default, unless it was manually re-routed to
#a staging area by setting both INSTALL_ROOT_nto
#and USE_INSTALL_ROOT
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))
MOSQUITTO_INSTALL_ROOT ?= $(INSTALL_ROOT)

#A prefix path to use **on the target**. Default is /usr/local
PREFIX ?= /usr/local

#choose Release or Debug
CMAKE_BUILD_TYPE ?= Release

BUILD_TESTING ?= OFF

#override 'all' target to bypass the default QNX build system
ALL_DEPENDENCIES = mosquitto_all
.PHONY: mosquitto_all patch install clean

#QNX keeps the BSD socket API in libsocket. dlopen() is in libc and QNX ships no libdl,
#but CMake's FindOpenSSL still adds -ldl: an empty libdl.a in the build tree satisfies it.
FLAGS   += -D_QNX_SOURCE
LDFLAGS += -Wl,--build-id=md5 -lsocket -L$(CURDIR)/build/qnx-libdl

include $(MKFILES_ROOT)/qtargets.mk

#Search paths for CMake's find_* functions and package config files (cJSON, CUnit, GTest),
#from inside SDP or from the staging area.
CMAKE_FIND_ROOT_PATH := $(QNX_TARGET);$(QNX_TARGET)/$(CPUVARDIR);$(INSTALL_ROOT)/$(CPUVARDIR)
CMAKE_PREFIX_PATH := $(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX);$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)
CMAKE_MODULE_PATH := $(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/lib/cmake;$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/cmake

#Headers from INSTALL_ROOT (cJSON, CUnit, googletest) need to be made available by default
FLAGS += -I$(INSTALL_ROOT)/$(PREFIX)/include

CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE=$(PROJECT_ROOT)/qnx.nto.toolchain.cmake \
             -DCMAKE_SYSTEM_PROCESSOR=$(CPUVARDIR) \
             -DCMAKE_INSTALL_PREFIX=$(MOSQUITTO_INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX) \
             -DCMAKE_INSTALL_INCLUDEDIR=$(MOSQUITTO_INSTALL_ROOT)/$(PREFIX)/include \
             -DCMAKE_FIND_ROOT_PATH="$(CMAKE_FIND_ROOT_PATH)" \
             -DCMAKE_PREFIX_PATH="$(CMAKE_PREFIX_PATH)" \
             -DCMAKE_MODULE_PATH="$(CMAKE_MODULE_PATH)" \
             -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) \
             -DEXTRA_CMAKE_C_FLAGS="$(FLAGS)" \
             -DEXTRA_CMAKE_CXX_FLAGS="$(FLAGS)" \
             -DEXTRA_CMAKE_LINKER_FLAGS="$(LDFLAGS)" \
             -DGCC_VER=${GCC_VER} \
             -DWITH_DOCS=OFF \
             -DWITH_LTO=OFF \
             -DWITH_CTRL_SHELL=OFF \
             -DWITH_TESTS=$(BUILD_TESTING)

MAKE_ARGS ?= -j $(firstword $(JLEVEL) 4)

ifndef NO_TARGET_OVERRIDE
patch:
	@for p in $(PROJECT_ROOT)/patches/*.patch; do \
		if git -C $(QNX_PROJECT_ROOT) apply --reverse --check $$p 2>/dev/null; then echo "already applied: $$(basename $$p)"; \
		else git -C $(QNX_PROJECT_ROOT) apply $$p && echo "applied: $$(basename $$p)" || exit 1; fi; done

mosquitto_all: patch
	@mkdir -p build/qnx-libdl
	@test -f build/qnx-libdl/libdl.a || $(QNX_HOST)/usr/bin/nto$(CPU)-ar rc build/qnx-libdl/libdl.a
	cd build && cmake $(CMAKE_ARGS) $(QNX_PROJECT_ROOT)
	cd build && make all $(MAKE_ARGS) VERBOSE=1

install: mosquitto_all
	@cd build && make install $(MAKE_ARGS)

clean iclean spotless:
	rm -fr build

cuninstall uninstall:

endif
