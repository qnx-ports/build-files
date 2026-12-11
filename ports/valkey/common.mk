ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)
include $(MKFILES_ROOT)/qmacros.mk

# Prevent qtargets.mk from re-including qmacros.mk
define VARIANT_TAG
endef

NAME=valkey

QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../valkey

# $(INSTALL_ROOT_$(OS)) points to $QNX_TARGET by default unless overridden
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))

# Runtime prefix on the QNX target
PREFIX ?= /usr/local

CMAKE_BUILD_TYPE ?= Release
BUILD_LUA ?= static
BUILD_ZSTD ?= no
BUILD_TLS ?= no
BUILD_MALLOC ?= libc

ALL_DEPENDENCIES = valkey_all
.PHONY: valkey_all install check clean iclean spotless cuninstall uninstall patch

FLAGS   += -O2 -g -D_QNX_SOURCE
LDFLAGS += -lsocket -lm

CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE=$(PROJECT_ROOT)/qnx.nto.toolchain.cmake \
             -DCMAKE_SYSTEM_PROCESSOR=$(CPUVARDIR) \
             -DCMAKE_INSTALL_PREFIX=$(INSTALL_ROOT) \
             -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) \
             -DCMAKE_INSTALL_BINDIR=$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin \
             -DCMAKE_INSTALL_INCLUDEDIR=$(INSTALL_ROOT)/$(PREFIX)/include \
             -DCMAKE_INSTALL_LIBDIR=$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib \
             -DCMAKE_INSTALL_SBINDIR=$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/sbin \
             -DCMAKE_MODULE_PATH=$(PROJECT_ROOT) \
             -DEXTRA_CMAKE_C_FLAGS="$(FLAGS)" \
             -DEXTRA_CMAKE_CXX_FLAGS="$(FLAGS)" \
             -DEXTRA_CMAKE_LINKER_FLAGS="$(LDFLAGS)" \
             -DCPUVARDIR=$(CPUVARDIR) \
             -DCXX_LIBTYPE=$(CXX_LIBTYPE) \
             -DGCC_VER=$(GCC_VER) \
             -DBUILD_LUA=$(BUILD_LUA) \
             -DBUILD_ZSTD=$(BUILD_ZSTD) \
             -DBUILD_TLS=$(BUILD_TLS) \
             -DBUILD_MALLOC=$(BUILD_MALLOC) \
             -DBUILD_UNIT_GTESTS=OFF

MAKE_ARGS ?= -j $(firstword $(JLEVEL) 1)

include $(MKFILES_ROOT)/qtargets.mk

ifndef NO_TARGET_OVERRIDE
patch:
	@cd $(QNX_PROJECT_ROOT) && if GIT_CEILING_DIRECTORIES="$(abspath $(QNX_PROJECT_ROOT)/..)" git apply --reverse --check $(PROJECT_ROOT)/qnx.patch >/dev/null 2>&1; \
		then echo "qnx.patch already applied"; \
		else GIT_CEILING_DIRECTORIES="$(abspath $(QNX_PROJECT_ROOT)/..)" git apply $(PROJECT_ROOT)/qnx.patch && echo "qnx.patch applied"; fi

valkey_all: patch
	@mkdir -p build
	@cd build && cmake $(CMAKE_ARGS) $(QNX_PROJECT_ROOT)
	@cd build && make valkey-server valkey-cli valkey-benchmark $(MAKE_ARGS)

install check: valkey_all
	@mkdir -p $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin
	@cp build/bin/valkey-server $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/
	@cp build/bin/valkey-cli $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/
	@cp build/bin/valkey-benchmark $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/
	@ln -sf valkey-server $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/valkey-sentinel
	@ln -sf valkey-server $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/valkey-check-rdb
	@ln -sf valkey-server $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/valkey-check-aof

clean iclean spotless:
	@rm -fr build

cuninstall uninstall:
	@rm -f $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/valkey-server \
	       $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/valkey-cli \
	       $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/valkey-benchmark \
	       $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/valkey-sentinel \
	       $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/valkey-check-rdb \
	       $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/valkey-check-aof
endif
