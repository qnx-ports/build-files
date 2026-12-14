# BearSSL

**NOTE**: QNX ports are only supported from a Linux host operating system

BearSSL is a small, constant-time, audit-friendly TLS library
(https://bearssl.org). This port targets QNX 8.0 and requires **no
upstream source modifications**: the port is a single build-configuration
file, `conf/QNX.mk` (plus its aarch64 twin `conf/QNXaarch64.mk`), modelled
on upstream's own `conf/Unix.mk`.

In addition to selecting the QNX cross toolchain and linking the tools
against `libsocket`, the configuration defines two macros that complete
BearSSL's OS auto-detection for QNX:

- `BR_USE_UNIX_TIME` — without it, the X.509 validator has no clock
  (the QNX compiler driver defines `__QNX__` but not `__unix__` /
  `__linux__` / `_POSIX_*`) and rejects valid certificates with
  `BR_ERR_X509_TIME_UNKNOWN`.
- `BR_USE_URANDOM` — without it, the entropy seeder silently falls back
  to RDRAND only, leaving targets without RDRAND with no seed source.

This recipe follows the standard build-files layout (`Makefile` +
`common.mk` + `nto-x86_64-o/` / `nto-aarch64-le/` variant directories,
installing into `INSTALL_ROOT_nto`), as requested in the review of
qnx-ports/build-files PR #371.

# Compile the port for QNX on an Ubuntu host

```bash
# Source your SDP
source ~/qnx800/qnxsdp-env.sh

# Create a workspace and clone the repos
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone https://www.bearssl.org/git/BearSSL
cd BearSSL && git checkout v0.6-39-g7bea48e && cd ..

# Build BearSSL for both variants and install into the staging area
QNX_PROJECT_ROOT="$(pwd)/BearSSL" make -C build-files/ports/BearSSL install
```

# Test the port

The upstream test programs run on the target (e.g. a QEMU guest booted
from an `mkqnximage` image). Stage `build/` and the sibling `test/`
directory together — `testx509` reads its fixtures relative to that
layout.

```bash
cd /path/on/target/bearssl/build
./testcrypto all    # 99 suites, 0 failures
./testx509          # 53 cases, all OK, exit 0
```

Verified results on QNX 8.0 (QEMU x86_64), 2026-12-10 and reproduced
2026-12-13: testcrypto 99/99 suites with 0 failures and testx509 53/53
OK, identical to the Linux host baseline. A mutual-TLS handshake between
two `brssl` endpoints on the guest (TLS 1.2,
ECDHE_ECDSA_WITH_CHACHA20_POLY1305_SHA256) also succeeds, and a client
without a certificate is rejected with `BR_ERR_NO_CLIENT_AUTH`.
The aarch64 variant is build-verified; its runtime verification needs a
board startup/BSP, which the free SDP does not ship for aarch64le.

Full write-up, logs and a step-by-step codelab:
https://github.com/ryosuke2011/bearssl-qnx
