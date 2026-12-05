ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

include $(MKFILES_ROOT)/qmacros.mk

# Prevent qtargets.mk from re-including qmacros.mk
define VARIANT_TAG
endef

NAME = valkey

# Upstream source, cloned next to build-files (tag 9.2.1).
QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../valkey

#$(INSTALL_ROOT_$(OS)) is pointing to $QNX_TARGET
#by default, unless it was manually re-routed to
#a staging area by setting both INSTALL_ROOT_nto
#and USE_INSTALL_ROOT
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))

#A prefix path to use **on the target**.
PREFIX ?= /usr/local

#override 'all' target to bypass the default QNX build system
ALL_DEPENDENCIES = valkey_all
.PHONY: valkey_all install check clean

include $(MKFILES_ROOT)/qtargets.mk

# CPUVARDIR is x86_64 or aarch64le; the binutils are named after CPU
# (ntox86_64-ar, ntoaarch64-ar).
V_OPT = gcc_nto$(CPUVARDIR)

# Valkey's own Makefile does the work. uname_S=QNX selects the QNX branch
# that the patches add; jemalloc and TLS are left out.
VALKEY_MAKE_VARS = uname_S=QNX \
                   CC="$(QNX_HOST)/usr/bin/qcc -V$(V_OPT)" \
                   CXX="$(QNX_HOST)/usr/bin/q++ -V$(V_OPT)_cxx" \
                   AR=$(QNX_HOST)/usr/bin/nto$(CPU)-ar \
                   RANLIB=$(QNX_HOST)/usr/bin/nto$(CPU)-ranlib \
                   MALLOC=libc BUILD_TLS=no USE_SYSTEMD=no

VALKEY_PATCHES = $(sort $(wildcard $(PROJECT_ROOT)/patches/*.patch))
VALKEY_BINS = valkey-server valkey-cli valkey-benchmark

MAKE_ARGS ?= -j $(firstword $(JLEVEL) 1)

# The variables of the QNX recursive make (CPU, OS, CCFLAGS, ...) must not
# leak into Valkey's make through MAKEFLAGS.
VALKEY_MAKE = env -u MAKEFLAGS -u MFLAGS -u MAKEOVERRIDES make

ifndef NO_TARGET_OVERRIDE
# Valkey builds inside its source tree, so each variant builds its own copy.
# The patches go onto that copy, never onto $(QNX_PROJECT_ROOT). A tree that
# already has src/ae_qnx.c (the patches merged upstream, or applied by hand)
# is built as it is.
build/.prepared:
	@rm -rf build
	@mkdir -p build
	@cp -r $(QNX_PROJECT_ROOT)/. build/
	@rm -rf build/.git
	@if [ ! -f build/src/ae_qnx.c ]; then \
		for p in $(VALKEY_PATCHES); do \
			echo "applying $$p"; \
			(cd build && patch -p1 -N -i $$p) || exit 1; \
		done; \
	fi
	@touch build/.prepared

valkey_all: build/.prepared
	@cd build/src && $(VALKEY_MAKE) $(VALKEY_MAKE_VARS) $(MAKE_ARGS) $(VALKEY_BINS)

install check: valkey_all
	@echo Installing...
	@mkdir -p $(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)/bin
	@cd build/src && cp $(VALKEY_BINS) $(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)/bin/
	@echo Done.

clean iclean spotless:
	rm -rf build
endif
