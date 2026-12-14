.DEFAULT_GOAL := all

ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)
include $(MKFILES_ROOT)/qmacros.mk

PORT_VERSION := 0.1.0
PORT_ROOT := $(realpath $(PROJECT_ROOT))
WORK_ROOT ?= $(HOME)/.cache/dcmtk-qnx-port
QNX_PROJECT_ROOT ?= $(WORK_ROOT)/$(CPUVARDIR)/upstream
PREFIX ?= /usr/local
CMAKE_BUILD_TYPE ?= Release
JLEVEL ?= $(or $(CMAKE_BUILD_PARALLEL_LEVEL),4)

# Keep installations outside the kit by default.
ifdef USE_INSTALL_ROOT
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))
else
INSTALL_ROOT ?= $(WORK_ROOT)/stage
endif
BUILD_DIR := $(WORK_ROOT)/$(CPUVARDIR)/build
STAGE_DIR := $(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)
PACKAGE_DIR := $(WORK_ROOT)/packages
PACKAGE := dcmtk-qnx-$(PORT_VERSION)-$(CPU).tar.gz
DCMTK_MODULES := ofstd;oflog;oficonv;dcmdata;dcmimgle;dcmimage;dcmjpeg;dcmjpls;dcmtls;dcmnet;dcmqrdb;dcmwlm

CMAKE_ARGS = -DCMAKE_TOOLCHAIN_FILE="$(PORT_ROOT)/qnx.nto.toolchain.cmake" \
             -DQNX_ARCH=$(CPU) -C "$(PORT_ROOT)/cmake/qnx-tryrun-answers.cmake" \
             -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE) -DCMAKE_INSTALL_PREFIX="$(PREFIX)" \
             -DBUILD_SHARED_LIBS=OFF -DDCMTK_MODULES="$(DCMTK_MODULES)" \
             -DDCMTK_WITH_OPENSSL=ON -DDCMTK_ENABLE_CHARSET_CONVERSION=oficonv \
             -DDCMTK_WITH_ICONV=OFF -DDCMTK_WITH_STDLIBC_ICONV=OFF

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
	cmake -S "$(QNX_PROJECT_ROOT)" -B "$(BUILD_DIR)" -G Ninja $(CMAKE_ARGS)
	@grep -Fxq 'DCMTK_WITH_OPENSSL:BOOL=ON' "$(BUILD_DIR)/CMakeCache.txt" || { \
	    echo 'DCMTK requires OpenSSL from the QNX target kit' >&2; exit 1; \
	}
	cmake --build "$(BUILD_DIR)" --parallel "$(JLEVEL)"

install: all
	cmake --install "$(BUILD_DIR)" --prefix "$(STAGE_DIR)"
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
	awk -v prefix="$(STAGE_DIR)/" 'index($$0, prefix) == 1 { print substr($$0, length(prefix) + 1); next } { exit 1 }' \
	    "$(BUILD_DIR)/install_manifest.txt" > "$(BUILD_DIR)/package-files.txt"; \
	tar -czf "$$archive" -C "$(STAGE_DIR)" --no-recursion --verbatim-files-from \
	    -T "$(BUILD_DIR)/package-files.txt" BUILD-INFO; \
	chmod 644 "$$archive"; \
	mv -fT -- "$$archive" "$(PACKAGE_DIR)/$(PACKAGE)"; \
	printf 'Package: %s\n' "$(PACKAGE_DIR)/$(PACKAGE)"
