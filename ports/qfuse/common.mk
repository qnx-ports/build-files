ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

NAME=qfuse

QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../$(NAME)

#A libfuse checkout at the release QFuse pins (fuse-3.16.2).
#QFuse uses 13 of its files and checks each against a SHA-256.
LIBFUSE_ROOT ?= $(PRODUCT_ROOT)/../../libfuse

#$(INSTALL_ROOT_$(OS)) is pointing to $QNX_TARGET
#by default, unless it was manually re-routed to
#a staging area by setting both INSTALL_ROOT_nto
#and USE_INSTALL_ROOT
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))

#A prefix path to use **on the target**. This is
#different from INSTALL_ROOT, which refers to a
#installation destination **on the host machine**.
#Default is /usr/local
PREFIX ?= /usr/local

#override 'all' target to bypass the default QNX build system
ALL_DEPENDENCIES = $(NAME)_all
.PHONY: $(NAME)_all install clean

include $(MKFILES_ROOT)/qtargets.mk

ifndef NO_TARGET_OVERRIDE

#QFuse's own build script compiles libfuse3.a, qfuse-mount and
#qfuse-unmount with qcc for this CPU, then installs them with the
#FUSE and QFuse headers and pkg-config files.
$(NAME)_all:
	python3 $(PROJECT_ROOT)/copy-libfuse.py $(LIBFUSE_ROOT) $(QNX_PROJECT_ROOT)
	$(QNX_PROJECT_ROOT)/scripts/build-native.sh build $(CPUVARDIR) $(CURDIR)/build

install: $(NAME)_all
	@echo Installing...
	$(QNX_PROJECT_ROOT)/scripts/build-native.sh install $(CPUVARDIR) $(CURDIR)/build $(INSTALL_ROOT)/$(CPUVARDIR) $(PREFIX)
	@echo Done.

clean:
	rm -rf build

endif
