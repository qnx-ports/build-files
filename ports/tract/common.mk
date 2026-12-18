ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

NAME=tract

#Where the prepared tract checkout is (see prepare.sh). Must be an absolute path.
QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../tract

#$(INSTALL_ROOT_$(OS)) is pointing to $QNX_TARGET
#by default, unless it was manually re-routed to
#a staging area by setting both INSTALL_ROOT_nto
#and USE_INSTALL_ROOT
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))

#A prefix path to use **on the target**.
PREFIX ?= /usr/local

#Also build tract's MobileNetV2 example, to check the port on a target
BUILD_TESTING ?= OFF

#override 'all' target to bypass the default QNX build system
ALL_DEPENDENCIES = tract_all
.PHONY: tract_all install check clean

include $(MKFILES_ROOT)/qtargets.mk

#The QNX 8.0 Rust targets are tier 3: a nightly compiler builds the standard
#library from source. This variable wins over tract's own rust-toolchain.toml.
RUST_TOOLCHAIN ?= nightly-2026-12-01

RUST_TARGET_x86_64 = x86_64-pc-qnx
RUST_TARGET_aarch64le = aarch64-unknown-qnx
RUST_TARGET = $(RUST_TARGET_$(CPUVARDIR))

BUILD_DIR = $(CURDIR)/build
RELEASE_DIR = $(BUILD_DIR)/$(RUST_TARGET)/release

CARGO_PACKAGES = -p tract-ffi
ifeq ($(BUILD_TESTING),ON)
CARGO_PACKAGES += -p example-onnx-mobilenet-v2
endif

#--no-default-features leaves out the CUDA and Metal backends
CARGO_ARGS = --release --locked --no-default-features \
             -Zbuild-std=std,panic_abort \
             --target $(RUST_TARGET) \
             --target-dir $(BUILD_DIR) \
             $(CARGO_PACKAGES)

ifndef NO_TARGET_OVERRIDE
tract_all:
	@test -d $(QNX_PROJECT_ROOT)/third_party/memmap2 || \
	    { echo "run prepare.sh on $(QNX_PROJECT_ROOT) first"; exit 1; }
	cd $(QNX_PROJECT_ROOT) && RUSTUP_TOOLCHAIN=$(RUST_TOOLCHAIN) cargo build $(CARGO_ARGS)

install check: tract_all
	@echo Installing...
	mkdir -p $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib $(INSTALL_ROOT)/$(PREFIX)/include
	cp $(RELEASE_DIR)/libtract.so $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/
	cp $(QNX_PROJECT_ROOT)/api/proxy/sys/tract.h $(INSTALL_ROOT)/$(PREFIX)/include/
ifeq ($(BUILD_TESTING),ON)
	mkdir -p $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/tract_tests
	cp $(RELEASE_DIR)/example-onnx-mobilenet-v2 \
	   $(QNX_PROJECT_ROOT)/examples/onnx-mobilenet-v2/grace_hopper.jpg \
	   $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/tract_tests/
endif
	@echo Done.

clean iclean spotless:
	rm -rf build

uninstall:
endif
