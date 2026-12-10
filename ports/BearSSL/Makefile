# Build file for the BearSSL port to QNX 8.0.
#
# BearSSL needs no source modifications for QNX. The port consists of a
# single build-configuration file, conf/QNX.mk (modelled on upstream's
# conf/Unix.mk), which:
#   * selects the QNX cross toolchain (ntox86_64-gcc / ntox86_64-ar),
#   * links the tools against libsocket (-lsocket),
#   * defines BR_USE_UNIX_TIME and BR_USE_URANDOM, completing BearSSL's
#     OS auto-detection for QNX (without them the X.509 validator has no
#     clock and the entropy seeder falls back to RDRAND only).
#
# Usage:
#   source ~/qnx800/qnxsdp-env.sh
#   git clone https://www.bearssl.org/git/BearSSL
#   QNX_PROJECT_ROOT="$(pwd)/BearSSL" make -C build-files/ports/BearSSL install

ifndef QNX_PROJECT_ROOT
$(error QNX_PROJECT_ROOT must point to a BearSSL checkout)
endif

.PHONY: all install clean check

all:
	cp conf/QNX.mk $(QNX_PROJECT_ROOT)/conf/QNX.mk
	$(MAKE) -C $(QNX_PROJECT_ROOT) CONF=QNX

install: all
	mkdir -p $(QNX_TARGET)/x86_64/usr/lib $(QNX_TARGET)/x86_64/usr/include $(QNX_TARGET)/x86_64/usr/bin
	cp $(QNX_PROJECT_ROOT)/build/libbearssl.a $(QNX_PROJECT_ROOT)/build/libbearssl.so $(QNX_TARGET)/x86_64/usr/lib/
	cp $(QNX_PROJECT_ROOT)/inc/bearssl.h $(QNX_PROJECT_ROOT)/inc/bearssl_*.h $(QNX_TARGET)/x86_64/usr/include/
	cp $(QNX_PROJECT_ROOT)/build/brssl $(QNX_TARGET)/x86_64/usr/bin/

check: all
	cd $(QNX_PROJECT_ROOT)/build && ./testcrypto all
	cd $(QNX_PROJECT_ROOT)/build && ./testx509

clean:
	$(MAKE) -C $(QNX_PROJECT_ROOT) CONF=QNX clean
