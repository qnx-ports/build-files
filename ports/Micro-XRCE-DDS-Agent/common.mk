# SPDX-License-Identifier: Apache-2.0
# Rules that every variant folder of this project shares: configure, build,
# install and clean the project with CMake. Each variant folder's Makefile
# includes this file, and QNX's make files work out the OS and the CPU from
# that folder's name (nto-x86_64-o, nto-aarch64-le).
#
# Variables a caller may set:
#   QNX_PROJECT_ROOT  the project's source folder, with its top CMakeLists.txt
#   INSTALL_ROOT      root of the installed tree (default: the SDP's QNX_TARGET)
#   USE_INSTALL_ROOT  QNX's switch, left to QNX's make files
#   PREFIX            install prefix as seen on the target (default /usr/local)
#   JLEVEL            parallel jobs for the CMake build (default 1)
#   BUILD_TESTING     ON builds the project's upstream unit tests (default OFF)
#   FLAGS             extra flags for the C and the C++ compiler
#   EXTRA_CMAKE_ARGS  extra arguments for the CMake configure step, last on
#                     its command line, as they are (the shell removes quotes)

# Micro XRCE-DDS Agent's own CMake options. This block is the only part of
# this file that differs between the projects; the rest is the same in all
# of them.
#  - a shared library and the agent executable, installed straight under
#    the prefix;
#  - no superbuild: Fast-DDS, Fast-CDR and spdlog are used as found on the
#    system (CMAKE_PREFIX_PATH, given through EXTRA_CMAKE_ARGS);
#  - its unit tests when BUILD_TESTING is ON;
#  - the SocketCAN transport off (Linux's CAN API), and the P2P profile off
#    (it would build the Client into the Agent).
project_options = \
	-DBUILD_SHARED_LIBS=ON \
	-DUAGENT_BUILD_EXECUTABLE=ON \
	-DUAGENT_SUPERBUILD=OFF \
	-DUAGENT_ISOLATED_INSTALL=OFF \
	-DUAGENT_BUILD_TESTS=$(build_testing) \
	-DUAGENT_USE_SYSTEM_FASTDDS=ON \
	-DUAGENT_USE_SYSTEM_FASTCDR=ON \
	-DUAGENT_USE_SYSTEM_LOGGER=ON \
	-DUAGENT_SOCKETCAN_PROFILE=OFF \
	-DUAGENT_P2P_PROFILE=OFF

# all is the default goal. It is named before any of QNX's make files come
# in, because they may define targets of their own.
.PHONY: all install clean
all:

ifndef QCONFIG
QCONFIG = qconfig.mk
endif
include $(QCONFIG)

# The real work runs in one CMake build that takes JLEVEL jobs itself, so
# make runs the steps here one after another even when given -j.
.NOTPARALLEL:

# QNX's macros add to a variable named FLAGS for their own compile rules,
# so the caller's FLAGS is kept before they come in.
compiler_flags := $(strip $(FLAGS))

# QNX's macros: OS, CPU and CPUVARDIR (the SDP's folder name for the CPU,
# x86_64 or aarch64le) from the variant folder's name; PROJECT_ROOT, the
# folder holding this file; and INSTALL_ROOT_nto, QNX's install root.
include $(MKFILES_ROOT)/qrules.mk

# INSTALL_ROOT, when given, becomes QNX's install root for the OS. When it
# is not given, QNX's default (the SDP's target folder) stays.
ifdef INSTALL_ROOT
INSTALL_ROOT_$(OS) := $(INSTALL_ROOT)
endif

PREFIX ?= /usr/local
CMAKE ?= cmake

cmake_jobs = $(firstword $(JLEVEL) 1)
build_testing = $(if $(strip $(BUILD_TESTING)),$(strip $(BUILD_TESTING)),OFF)

# Each variant builds in its own folder, build, inside the variant folder.
build_dir = build

# Where the files install: <install root>/<CPU folder><prefix>, for example
# C:/x/staging/x86_64/usr/local. This full folder is CMake's install prefix
# (not /usr/local under a DESTDIR), so the CMake package files a project
# installs name the folders where its files really are, and the next
# project can use them from there.
install_prefix = $(INSTALL_ROOT_$(OS))/$(CPUVARDIR)$(PREFIX)

# The configure step. The toolchain file gets the variant's CPU. The install
# folder is also where packages are looked for, so a project installed
# earlier into the same tree is found. EXTRA_CMAKE_ARGS comes last, so it
# can add to or change any of the settings before it.
cmake_configure_args = \
	-G Ninja \
	"-DCMAKE_TOOLCHAIN_FILE=$(PROJECT_ROOT)/qnx-toolchain.cmake" \
	-DQNX_CPUVARDIR=$(CPUVARDIR) \
	-DCMAKE_BUILD_TYPE=Release \
	"-DCMAKE_PROJECT_INCLUDE=$(PROJECT_ROOT)/project_hooks.cmake" \
	"-DCMAKE_INSTALL_PREFIX=$(install_prefix)" \
	"-DCMAKE_PREFIX_PATH=$(install_prefix)" \
	$(if $(compiler_flags),"-DCMAKE_C_FLAGS=$(compiler_flags)" "-DCMAKE_CXX_FLAGS=$(compiler_flags)") \
	$(project_options) \
	$(EXTRA_CMAKE_ARGS)

# Configure only when the variant has no configured build folder yet:
# build.ninja is the last file CMake writes. Once it is there, the build
# step reruns CMake by itself when the project's CMake files change.
$(build_dir)/build.ninja:
	$(if $(strip $(QNX_PROJECT_ROOT)),,$(error QNX_PROJECT_ROOT is not set. Set it to the source folder of the project (the folder with its top CMakeLists.txt)))
	$(if $(wildcard $(QNX_PROJECT_ROOT)/CMakeLists.txt),,$(error QNX_PROJECT_ROOT is $(QNX_PROJECT_ROOT) but that folder has no CMakeLists.txt))
	$(CMAKE) -S "$(QNX_PROJECT_ROOT)" -B $(build_dir) $(cmake_configure_args)

all: $(build_dir)/build.ninja
	$(CMAKE) --build $(build_dir) --parallel $(cmake_jobs)

install: all
	$(CMAKE) --install $(build_dir)

clean:
	$(RM_HOST) -r $(build_dir)
