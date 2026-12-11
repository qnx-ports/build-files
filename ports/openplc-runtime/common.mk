ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)
include $(MKFILES_ROOT)/qmacros.mk

NAME = openplc-runtime

QNX_PROJECT_ROOT ?= $(PRODUCT_ROOT)/../../$(NAME)

#$(INSTALL_ROOT_$(OS)) is pointing to $QNX_TARGET
#by default, unless it was manually re-routed to
#a staging area by setting both INSTALL_ROOT_nto
#and USE_INSTALL_ROOT
INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))

#A prefix path to use **on the target**. This is
#different from INSTALL_ROOT, which refers to a
#installation destination **on the host machine**.
#This prefix path may be exposed to the source code,
#the linker, or package discovery config files (.pc,
#CMake config modules, etc.). Default is /usr/local
PREFIX ?= usr/local

#Directory on the target for the control socket, the log socket and the
#watchdog fault marker. Upstream uses /run/runtime, which is not writable
#on a QNX target. Needs patches/0003. Create it on the target before starting.
OPENPLC_RUN_DIR ?= /var/run/openplc

#override 'all' target to bypass the default QNX build system
ALL_DEPENDENCIES = $(NAME)_all
.PHONY: $(NAME)_all install check clean

include $(MKFILES_ROOT)/qtargets.mk

#Upstream builds plc_main with CMake (core/src/CMakeLists.txt). That file
#needs pkg-config's python3-embed and links libdl and libpthread, none of
#which exist for QNX, so the same sources are compiled here directly.
#Keep this list in step with add_executable(plc_main ...) upstream.
OPENPLC_SRC = $(QNX_PROJECT_ROOT)/core/src
OPENPLC_C_SRCS = plc_app/plc_main.c plc_app/utils/log.c plc_app/utils/utils.c \
	plc_app/utils/watchdog.c plc_app/located_globals.c plc_app/journal_buffer.c \
	plc_app/plc_switch.c plc_app/plc_boot.c plc_app/plcapp_manager.c \
	plc_app/scan_cycle_manager.c plc_app/task_policy.c drivers/plugin_driver.c \
	drivers/plugin_config.c drivers/plugin_plc_requests.c drivers/vpp_plugin_seal.c \
	plc_app/unix_socket.c plc_app/debug_handler.c plc_app/client_tcp_udp.c
OPENPLC_CXX_SRCS = plc_app/image_tables.cpp plc_app/debug_write_journal.cpp \
	plc_app/plc_retain.cpp plc_app/plc_retain_file_store.cpp plc_app/plc_state_manager.cpp
OPENPLC_OBJS = $(addprefix build/,$(OPENPLC_C_SRCS:.c=.o) $(OPENPLC_CXX_SRCS:.cpp=.o))

OPENPLC_CC = qcc -Vgcc_nto$(CPUVARDIR)
OPENPLC_CXX = q++ -Vgcc_nto$(CPUVARDIR)_cxx
#The runtime embeds Python for its Python plugins. Use the SDP's Python
#(3.13 in SDP 8.0.6); PYTHON_VERSION=<x.y> picks another.
PYTHON_VERSION ?= $(patsubst python%,%,$(notdir $(lastword $(sort $(wildcard $(QNX_TARGET)/usr/include/python3.*)))))
OPENPLC_CPPFLAGS = -I$(OPENPLC_SRC)/plc_app -I$(OPENPLC_SRC)/plc_app/utils \
	-I$(QNX_TARGET)/usr/include/python$(PYTHON_VERSION) -D_QNX_SOURCE \
	-DOPENPLC_RUN_DIR='"$(OPENPLC_RUN_DIR)"'
#Same warnings and hardening as upstream, without -Werror.
OPENPLC_FLAGS = -O2 -fPIC -Wall -Wextra -Wformat -Werror=format-security \
	-fstack-protector-strong -D_FORTIFY_SOURCE=2
#-Wl,-E exports the runtime's symbols to the PLC program module it dlopen()s
#(upstream links with -rdynamic).
OPENPLC_LDFLAGS = -Wl,-E -Wl,--build-id=md5
OPENPLC_LIBS = -lpython$(PYTHON_VERSION) -lsocket

ifndef NO_TARGET_OVERRIDE
$(NAME)_all: plc_main

#Rebuild when a header changes (dependency files) or when the compile flags
#change, for example OPENPLC_RUN_DIR (build/flags.txt).
OPENPLC_DEPS = -Wp,-MMD,$(@:.o=.d),-MP,-MT,$@
OPENPLC_BUILD_FLAGS := $(OPENPLC_CC) $(OPENPLC_CXX) $(OPENPLC_CPPFLAGS) $(OPENPLC_FLAGS)
ifneq ($(file <build/flags.txt),$(OPENPLC_BUILD_FLAGS))
$(shell mkdir -p build)
$(file >build/flags.txt,$(OPENPLC_BUILD_FLAGS))
endif

build/%.o: $(OPENPLC_SRC)/%.c build/flags.txt
	@mkdir -p $(dir $@)
	$(OPENPLC_CC) $(OPENPLC_CPPFLAGS) $(OPENPLC_FLAGS) $(OPENPLC_DEPS) -std=gnu11 -c $< -o $@

build/%.o: $(OPENPLC_SRC)/%.cpp build/flags.txt
	@mkdir -p $(dir $@)
	$(OPENPLC_CXX) $(OPENPLC_CPPFLAGS) $(OPENPLC_FLAGS) $(OPENPLC_DEPS) -std=gnu++17 -c $< -o $@

-include $(OPENPLC_OBJS:.o=.d)

$(OPENPLC_OBJS): | patches_applied

plc_main: $(OPENPLC_OBJS)
	$(OPENPLC_CXX) $(OPENPLC_LDFLAGS) -o $@ $^ $(OPENPLC_LIBS)

#Stop early with a clear message if the source tree is missing or unpatched.
#A patch counts as applied when it reverses cleanly.
OPENPLC_PATCHES = $(sort $(wildcard $(PROJECT_ROOT)/patches/*.patch))
patches_applied:
	@test -f $(OPENPLC_SRC)/plc_app/plc_main.c || \
		{ echo "openplc-runtime source not found at $(QNX_PROJECT_ROOT)"; exit 1; }
	@for p in $(OPENPLC_PATCHES); do \
		git -C $(QNX_PROJECT_ROOT) apply --check -R $$p 2>/dev/null || \
		{ echo "Apply $$p to $(QNX_PROJECT_ROOT) first"; exit 1; }; \
	done
	@test -n "$(PYTHON_VERSION)" || \
		{ echo "No Python headers in $(QNX_TARGET)/usr/include: set PYTHON_VERSION"; exit 1; }

install: $(NAME)_all
	mkdir -p $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin
	cp -f plc_main $(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/

clean iclean spotless:
	rm -rf build plc_main

uninstall:
endif

.PHONY: patches_applied
