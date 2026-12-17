ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

include $(MKFILES_ROOT)/qmacros.mk

NAME := vanetza
QNX_PROJECT_ROOT ?= $(abspath $(PROJECT_ROOT)/../../../$(NAME))

# $(INSTALL_ROOT_$(OS)) points to $QNX_TARGET by default unless re-routed to a
# staging directory via INSTALL_ROOT_nto and USE_INSTALL_ROOT.
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))

# Target prefix (without leading slash, matching qnx-ports/build-files convention).
PREFIX ?= usr/local

CMAKE_BUILD_TYPE ?= Release
BUILD_SHARED_LIBS ?= OFF
BUILD_TESTS ?= OFF
VANETZA_WITH_OPENSSL ?= ON
VANETZA_WITH_GEOGRAPHICLIB ?= OFF
VANETZA_WITH_CRYPTOPP ?= OFF
VANETZA_WITH_RPC ?= OFF

ALL_DEPENDENCIES = $(NAME)_all
.PHONY: $(NAME)_all install check clean

include $(MKFILES_ROOT)/qtargets.mk

CMAKE_FIND_ROOT_PATH := $(QNX_TARGET);$(QNX_TARGET)/$(CPUVARDIR);$(INSTALL_ROOT);$(INSTALL_ROOT)/$(CPUVARDIR);$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)
CMAKE_PREFIX_PATH := $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX);$(INSTALL_ROOT)/$(PREFIX);$(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX);$(QNX_TARGET)/$(PREFIX)
CMAKE_MODULE_PATH := $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/cmake;$(QNX_TARGET)/$(CPUVARDIR)/$(PREFIX)/lib/cmake

CFLAGS += -D_QNX_SOURCE -fPIC -O2
CXXFLAGS += $(CFLAGS)
LDFLAGS += -Wl,--build-id=md5

CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE=$(PROJECT_ROOT)/qnx.nto.toolchain.cmake \
             -DCMAKE_SYSTEM_PROCESSOR=$(CPUVARDIR) \
             -DCMAKE_C_FLAGS="$(CFLAGS)" \
             -DCMAKE_CXX_FLAGS="$(CXXFLAGS)" \
             -DCMAKE_EXE_LINKER_FLAGS="$(LDFLAGS)" \
             -DCMAKE_INSTALL_PREFIX="$(INSTALL_ROOT)" \
             -DCMAKE_INSTALL_INCLUDEDIR="$(PREFIX)/include" \
             -DCMAKE_INSTALL_LIBDIR="$(CPUVARDIR)/$(PREFIX)/lib" \
             -DCMAKE_INSTALL_BINDIR="$(CPUVARDIR)/$(PREFIX)/bin" \
             -DCMAKE_INSTALL_DATADIR="$(PREFIX)/share" \
             -DCMAKE_FIND_ROOT_PATH="$(CMAKE_FIND_ROOT_PATH)" \
             -DCMAKE_PREFIX_PATH="$(CMAKE_PREFIX_PATH)" \
             -DCMAKE_MODULE_PATH="$(CMAKE_MODULE_PATH)" \
             -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) \
             -DBUILD_SHARED_LIBS=$(BUILD_SHARED_LIBS) \
             -DBUILD_TESTS=$(BUILD_TESTS) \
             -DBUILD_SOCKTAP=OFF \
             -DBUILD_CERTIFY=OFF \
             -DBUILD_BENCHMARK=OFF \
             -DVANETZA_WITH_OPENSSL=$(VANETZA_WITH_OPENSSL) \
             -DVANETZA_WITH_GEOGRAPHICLIB=$(VANETZA_WITH_GEOGRAPHICLIB) \
             -DVANETZA_WITH_CRYPTOPP=$(VANETZA_WITH_CRYPTOPP) \
             -DVANETZA_WITH_RPC=$(VANETZA_WITH_RPC) \
             -DBoost_NO_SYSTEM_PATHS=ON

MAKE_ARGS ?= -j $(firstword $(JLEVEL) 1)

ifndef NO_TARGET_OVERRIDE
$(NAME)_all:
	@if [ ! -f "$(QNX_PROJECT_ROOT)/CMakeLists.txt" ]; then \
	  echo "ERROR: Vanetza source not found at QNX_PROJECT_ROOT=$(QNX_PROJECT_ROOT)"; \
	  echo "Set QNX_PROJECT_ROOT=/path/to/vanetza (with QNX 8.0 support from riebl/vanetza#342)"; \
	  exit 1; \
	fi
	@mkdir -p build
	@cd build && cmake $(CMAKE_ARGS) "$(QNX_PROJECT_ROOT)"
	@cd build && make all $(MAKE_ARGS)

install check: $(NAME)_all
	@echo Installing...
	@cd build && make install $(MAKE_ARGS)
	@echo Done.

clean iclean spotless:
	rm -rf build
endif
