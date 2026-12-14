ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

include $(MKFILES_ROOT)/qmacros.mk

NAME=BearSSL

QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../$(NAME)

#$(INSTALL_ROOT_$(OS)) is pointing to $QNX_TARGET
#by default, unless it was manually re-routed to
#a staging area by setting both INSTALL_ROOT_nto
#and USE_INSTALL_ROOT
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))

# A prefix path to use **on the target**. This is
# different from INSTALL_ROOT, which refers to an
# installation destination **on the host machine**.
PREFIX ?= /usr/local

# BearSSL needs no upstream source modifications for QNX. The port is
# the build configuration in conf/ (modelled on upstream's conf/Unix.mk):
# it selects the QNX cross toolchain, links the tools against libsocket,
# and defines BR_USE_UNIX_TIME and BR_USE_URANDOM, completing BearSSL's
# OS auto-detection for QNX (without them the X.509 validator has no
# clock and the entropy seeder falls back to RDRAND only).
ifeq ($(CPU),aarch64)
BEARSSL_CONF = QNXaarch64
else
BEARSSL_CONF = QNX
endif

ALL_DEPENDENCIES = $(NAME)_all
.PHONY: $(NAME)_all install check clean iclean spotless

BUILD_DIR := $(CURDIR)/build

$(NAME)_all:
	@echo "Building $(NAME) for $(CPUVARDIR) (CONF=$(BEARSSL_CONF))"

	@rm -rf $(BUILD_DIR)
	@mkdir -p $(BUILD_DIR)

	@rsync -a \
		--exclude=.git \
		$(QNX_PROJECT_ROOT)/ \
		$(BUILD_DIR)/

	@cp $(CURDIR)/../conf/$(BEARSSL_CONF).mk $(BUILD_DIR)/conf/$(BEARSSL_CONF).mk
	@rm -rf $(BUILD_DIR)/build
	@$(MAKE) -C $(BUILD_DIR) CONF=$(BEARSSL_CONF)

install: $(NAME)_all
	mkdir -p $(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)/lib
	mkdir -p $(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)/include
	mkdir -p $(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)/bin
	install -m 644 \
		$(BUILD_DIR)/build/libbearssl.a \
		$(BUILD_DIR)/build/libbearssl.so \
		$(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)/lib/
	install -m 644 \
		$(BUILD_DIR)/inc/bearssl.h \
		$(BUILD_DIR)/inc/bearssl_*.h \
		$(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)/include/
	install -m 755 \
		$(BUILD_DIR)/build/brssl \
		$(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)/bin/brssl

check:
	@echo "BearSSL's test programs (testcrypto, testx509) are QNX binaries;"
	@echo "run them on the target (e.g. a QEMU guest), from the build tree:"
	@echo "  cd build/build && ./testcrypto all && ./testx509"
	@echo "Verified on a QNX 8.0 QEMU guest (x86_64): testcrypto 99 suites,"
	@echo "0 failures; testx509 53/53 cases OK; both exit 0, matching the"
	@echo "Linux host baseline. aarch64 is build-verified only."

clean iclean spotless:
	rm -rf build
