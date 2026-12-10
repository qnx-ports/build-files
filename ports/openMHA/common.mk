ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

include $(MKFILES_ROOT)/qmacros.mk

NAME = openMHA

# Where the openMHA source lives (a clone with QNX support, see README.md)
QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../$(NAME)
PREFIX ?= usr/local
#$(INSTALL_ROOT_$(OS)) is pointing to $QNX_TARGET
#by default, unless it was manually re-routed to
#a staging area by setting both INSTALL_ROOT_nto
#and USE_INSTALL_ROOT
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))

# Override default QNX build
ALL_DEPENDENCIES = $(NAME)_all
.PHONY: $(NAME)_all install check clean iclean spotless

include $(MKFILES_ROOT)/qtargets.mk

# openMHA builds in its source tree, into one directory per architecture:
# x86_64-QNX-gcc or aarch64le-QNX-gcc. Its configure writes config.mk for
# the architecture being built, so each variant configures before building.
MHA_BUILD_DIR = $(CPUVARDIR)-QNX-gcc
MHA_JOBS = $(firstword $(JLEVEL) 1)

# libsndfile (ports/libsndfile) and, for "make check", googletest
# (ports/googletest), as installed by their ports.
# The QNX_TARGET paths find them when INSTALL_ROOT points at a staging area
# and the dependencies were installed into the SDP.
DEP_FLAGS = -isystem $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/include \
            -isystem $(INSTALL_ROOT)/$(PREFIX)/include \
            -isystem $(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/include \
            -isystem $(QNX_TARGET)/$(PREFIX)/include
DEP_LDFLAGS = -L$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib \
              -Wl,-rpath-link,$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib \
              -L$(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/lib \
              -Wl,-rpath-link,$(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/lib

# openMHA's makefiles append to CFLAGS, CXXFLAGS and LDFLAGS, so the
# dependency paths are passed through the environment. MAKEFLAGS is cleared
# so that variables given to this make are not passed on to openMHA's.
MHA_MAKE = cd $(QNX_PROJECT_ROOT) && MAKEFLAGS= \
           CFLAGS="$(DEP_FLAGS)" CXXFLAGS="$(DEP_FLAGS)" LDFLAGS="$(DEP_LDFLAGS)" \
           $(MAKE) -j$(MHA_JOBS)

# FFTW 2 builds in its own source directory (external_libs/fftw-2.1.5), which
# all variants share; only its install goes to external_libs/<build dir>.
# Objects left there by another CPU variant are cleaned before this one
# configures and builds FFTW.
MHA_EXTERNAL = $(QNX_PROJECT_ROOT)/external_libs
FFTW_CLEAN = if [ -f $(MHA_EXTERNAL)/fftw-2.1.5/Makefile ]; then \
                 MAKEFLAGS= $(MAKE) -C $(MHA_EXTERNAL)/fftw-2.1.5 clean > /dev/null; fi

$(NAME)_all:
	cd $(QNX_PROJECT_ROOT) && ./configure --platform=QNX --arch=$(CPUVARDIR) --nodebug --prefix=/$(PREFIX)
	if [ ! -f $(MHA_EXTERNAL)/$(MHA_BUILD_DIR)/fftw.is_installed ]; then $(FFTW_CLEAN); fi
	$(MHA_MAKE)

# mha and analysemhaplugin in bin, libopenmha.so in lib, plugins in
# lib/openmha. On the target, put lib on LD_LIBRARY_PATH and lib/openmha on
# MHA_LIBRARY_PATH.
MHA_DEST = $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)
install: $(NAME)_all
	mkdir -p $(MHA_DEST)/bin $(MHA_DEST)/lib/openmha
	cp $(QNX_PROJECT_ROOT)/mha/frameworks/$(MHA_BUILD_DIR)/mha \
	   $(QNX_PROJECT_ROOT)/mha/frameworks/$(MHA_BUILD_DIR)/analysemhaplugin $(MHA_DEST)/bin/
	cp $(QNX_PROJECT_ROOT)/mha/libmha/$(MHA_BUILD_DIR)/libopenmha.so $(MHA_DEST)/lib/
	find $(QNX_PROJECT_ROOT)/mha/plugins -path "*/$(MHA_BUILD_DIR)/*.so" -exec cp {} $(MHA_DEST)/lib/openmha/ \;

# Builds libopenmha's googletest runner and installs it as
# bin/openmha-libmha-tests. compiler_id_unit_tests.cpp needs Boost.Predef,
# which is not part of this build, so it is left out.
check: $(NAME)_all
	$(MHA_MAKE) -C mha/libmha $(MHA_BUILD_DIR)/unit-test-runner \
	    unit_tests_test_files="$$(cd $(QNX_PROJECT_ROOT)/mha/libmha && ls src/*_unit_tests.cpp | grep -v compiler_id | tr '\n' ' ')"
	mkdir -p $(MHA_DEST)/bin
	cp $(QNX_PROJECT_ROOT)/mha/libmha/$(MHA_BUILD_DIR)/unit-test-runner $(MHA_DEST)/bin/openmha-libmha-tests

clean iclean spotless:
	cd $(QNX_PROJECT_ROOT) && find . -type d -name $(MHA_BUILD_DIR) -prune -exec rm -rf {} +
	$(FFTW_CLEAN)
