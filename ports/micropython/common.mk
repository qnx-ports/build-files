ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)
##################################################

#### Project Options
NAME = micropython
QNX_PROJECT_ROOT ?= $(PROJECT_ROOT)/../../../micropython
PREFIX ?= /usr/local
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))
# Optional extra C modules, e.g. MICROPY_USER_C_MODULES=/path/to/qnxpy/micropython
MICROPY_USER_C_MODULES ?=

ALL_DEPENDENCIES = micropython_all
.PHONY: patch micropython_all install micropython_tests clean

include $(MKFILES_ROOT)/qtargets.mk
##################################################
#### Toolchain for the current CPU directory
ifneq (,$(findstring aarch64,$(CPUDIR)))
QNX_ARCH = aarch64le
endif
ifneq (,$(findstring x86_64,$(CPUDIR)))
QNX_ARCH = x86_64
endif

ifneq (,$(MICROPY_USER_C_MODULES))
USER_C_MODULES_ARG = USER_C_MODULES=$(MICROPY_USER_C_MODULES)
endif

# The qnx variant selects the nto*-gcc cross compiler from QNX_ARCH itself.
MP_ARGS = -C $(QNX_PROJECT_ROOT)/ports/unix VARIANT=qnx QNX_ARCH=$(QNX_ARCH) \
          BUILD=$(CURDIR)/build \
          $(USER_C_MODULES_ARG)

##################################################
#### Make Targets
# Apply the QNX patches once (skipped if already applied). The lock keeps
# parallel per-CPU builds from patching the shared tree at the same time.
PATCH_LOCK = $(QNX_PROJECT_ROOT)/.qnx-patch.lock
patch:
	@n=0; while ! mkdir $(PATCH_LOCK) 2>/dev/null; do \
	  n=$$((n+1)); [ $$n -eq 1 ] && echo "waiting for $(PATCH_LOCK)"; \
	  [ $$n -ge 120 ] && { echo "stale lock? delete the directory $(PATCH_LOCK)"; exit 1; }; \
	  sleep 1; done; \
	rc=0; for p in $(PROJECT_ROOT)/patches/*.patch; do \
	  if git -C $(QNX_PROJECT_ROOT) apply --reverse --check $$p 2>/dev/null; then \
	    echo "already applied: $$(basename $$p)"; \
	  elif git -C $(QNX_PROJECT_ROOT) apply $$p; then echo "applied: $$(basename $$p)"; \
	  else rc=1; break; fi; \
	done; rmdir $(PATCH_LOCK); exit $$rc

micropython_all: patch
	@echo "Building MicroPython for QNX $(QNX_ARCH)"
	$(MAKE) -C $(QNX_PROJECT_ROOT)/mpy-cross
	$(MAKE) $(MP_ARGS) -j $(firstword $(JLEVEL) 1)

install: micropython_all
	@mkdir -p $(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)/bin
	install -m 755 build/micropython $(INSTALL_ROOT)/$(CPUVARDIR)$(PREFIX)/bin/

# Stage the binary and the upstream test-suite for running on a target:
#   scp -r test_staging <user>@<target>:~/micropython
#   ssh <user>@<target> 'cd micropython/tests && MICROPY_MICROPYTHON=../micropython python3 run-tests.py'
micropython_tests: micropython_all
	@mkdir -p test_staging/tools test_staging/lib/micropython-lib/python-stdlib
	cp build/micropython test_staging/
	cp -r $(QNX_PROJECT_ROOT)/tests test_staging/
	cp $(QNX_PROJECT_ROOT)/tools/pyboard.py test_staging/tools/
	cp -r $(QNX_PROJECT_ROOT)/lib/micropython-lib/python-stdlib/unittest test_staging/lib/micropython-lib/python-stdlib/

clean:
	-rm -rf build test_staging
