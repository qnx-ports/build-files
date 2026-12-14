.DEFAULT_GOAL := all

ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)
include $(MKFILES_ROOT)/qmacros.mk

PORT_VERSION := 0.1.0
PORT_ROOT := $(realpath $(PROJECT_ROOT))
WORK_ROOT ?= $(HOME)/.cache/lib60870-qnx-port
QNX_PROJECT_ROOT ?= $(WORK_ROOT)/$(CPUVARDIR)/upstream
PREFIX ?= /usr/local
CMAKE_BUILD_TYPE ?= Release
JLEVEL ?= $(or $(CMAKE_BUILD_PARALLEL_LEVEL),4)
# ON also builds the upstream test program (tests/tests) and the examples.
LIB60870_TESTS ?= OFF

ifdef USE_INSTALL_ROOT
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))
else
INSTALL_ROOT ?= $(WORK_ROOT)/stage
endif
BUILD_DIR := $(WORK_ROOT)/$(CPUVARDIR)/build
STAGE_DIR := $(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)
PACKAGE_DIR := $(WORK_ROOT)/packages
PACKAGE := lib60870-qnx-$(PORT_VERSION)-$(CPU).tar.gz

CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE="$(PORT_ROOT)/qnx.nto.toolchain.cmake" \
             -DQNX_ARCH=$(CPU) -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) \
             -DCMAKE_INSTALL_PREFIX="$(PREFIX)" \
             -DBUILD_TESTS=$(LIB60870_TESTS) -DBUILD_EXAMPLES=$(LIB60870_TESTS)

.PHONY: all install package check-paths

check-paths:
	@set -eu; \
	checkout="$(PORT_ROOT)"; \
	ancestor="$$checkout"; \
	while test -n "$$ancestor"; do \
	    if test -e "$$ancestor/.git"; then checkout="$$ancestor"; break; fi; \
	    ancestor=$${ancestor%/*}; \
	done; \
	for folder in "$(QNX_PROJECT_ROOT)" "$(BUILD_DIR)" "$(STAGE_DIR)" "$(PACKAGE_DIR)"; do \
	    resolved=$$(realpath -m -- "$$folder"); \
	    case "$$resolved" in \
	        "$$checkout"|"$$checkout"/*) \
	            echo "Use a folder outside the checkout: $$resolved" >&2; exit 2 ;; \
	    esac; \
	done

all: check-paths
	bash "$(PORT_ROOT)/scripts/fetch-upstream.sh" "$(QNX_PROJECT_ROOT)"
	cmake -S "$(QNX_PROJECT_ROOT)/lib60870-C" -B "$(BUILD_DIR)" -G Ninja $(CMAKE_ARGS)
	cmake --build "$(BUILD_DIR)" --parallel "$(JLEVEL)"

install: all
	# lib60870 writes its pkg-config file under the absolute CMAKE_INSTALL_PREFIX, so stage with DESTDIR.
	DESTDIR="$(INSTALL_ROOT)/$(CPUVARDIR)" cmake --install "$(BUILD_DIR)"
	@set -eu; \
	commit=$$(git -C "$(QNX_PROJECT_ROOT)" rev-parse HEAD); \
	tag=$$(git -C "$(QNX_PROJECT_ROOT)" describe --tags --exact-match "$$commit"); \
	printf 'version=%s\narchitecture=%s\nupstream=%s %s\n' \
	    "$(PORT_VERSION)" "$(CPU)" "$$tag" "$$commit" > "$(STAGE_DIR)/BUILD-INFO"

package: install
	@set -eu; \
	mkdir -p "$(PACKAGE_DIR)"; \
	archive=$$(mktemp "$(PACKAGE_DIR)/.$(PACKAGE).XXXXXXXX"); \
	trap 'rm -f -- "$$archive"' EXIT; \
	tar -czf "$$archive" -C "$(STAGE_DIR)" .; \
	chmod 644 "$$archive"; \
	mv -fT -- "$$archive" "$(PACKAGE_DIR)/$(PACKAGE)"; \
	printf 'Package: %s\n' "$(PACKAGE_DIR)/$(PACKAGE)"
