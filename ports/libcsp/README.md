# libcsp [![Build](https://github.com/qnx-ports/build-files/actions/workflows/libcsp.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/libcsp.yml)

[libcsp](https://github.com/libcsp/libcsp) is the CubeSat Space Protocol library: a small network stack used by many small satellites to connect their onboard subsystems to each other and to the ground.

This recipe pins upstream `libcsp/libcsp` at commit `5ba0ccf66ec0301e65160b41e035cb8a7c916949` and applies the QNX 8.0 patch series in `patches/` automatically on first `make` (idempotent across per-architecture builds). The same changes have been submitted upstream in [libcsp/libcsp#1062](https://github.com/libcsp/libcsp/pull/1062) and [libcsp/libcsp#1063](https://github.com/libcsp/libcsp/pull/1063).

**NOTE**: QNX ports are only supported from a Linux host operating system

Use `$(nproc)` instead of `4` after `JLEVEL=` if you want to use the maximum number of cores to build this project.

# Compile the port for QNX in a Docker container

Pre-requisite: Install Docker on Ubuntu https://docs.docker.com/engine/install/ubuntu/
```bash
# Create a workspace
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git

# Build the Docker image and create a container
cd build-files/docker
./docker-build-qnx-image.sh
./docker-create-container.sh

# source qnxsdp-env.sh in
source ~/qnx800/qnxsdp-env.sh

# Clone libcsp at the pinned commit
cd ~/qnx_workspace
git clone https://github.com/libcsp/libcsp.git
git -C libcsp checkout 5ba0ccf66ec0301e65160b41e035cb8a7c916949

# Build libcsp (applies patches/*.patch automatically)
make -C build-files/ports/libcsp install JLEVEL=4
```

# Compile the port for QNX on Ubuntu host
```bash
# Create a workspace
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
# Clone the repos and pin the tested libcsp commit
git clone https://github.com/qnx-ports/build-files.git
git clone https://github.com/libcsp/libcsp.git
git -C libcsp checkout 5ba0ccf66ec0301e65160b41e035cb8a7c916949

# source qnxsdp-env.sh
source ~/qnx800/qnxsdp-env.sh

# Build libcsp (applies patches/*.patch automatically)
make -C build-files/ports/libcsp install JLEVEL=4
```

# Install

`make install` installs `libcsp.a` and the headers into `$QNX_TARGET/<cpu>/usr/local`. To install into a staging directory instead, add `USE_INSTALL_ROOT=true INSTALL_ROOT_nto=<dir>`. `PREFIX` (default `/usr/local`) is the install prefix on the target. `BUILD_SHARED_LIBS=ON` builds `libcsp.so` instead of the static library.

Applications that use the UDP interface also link `libsocket`.

# Optional features

libcsp turns these on when it finds the library with `pkg-config` in the install tree. Install the port first, with the same `INSTALL_ROOT_nto` and `PREFIX`, then build libcsp:

| Feature | Needs |
|---|---|
| Unit tests (`csp_tests`) | the [check](../check/README.md) port |
| ZeroMQ interface | libzmq, with a `libzmq.pc` |
| YAML configuration | libyaml, with a `yaml-0.1.pc` |

The recipe points `pkg-config` at the QNX install tree only, so libraries of the build host are never picked up.

What is available on QNX: the core stack (routing, RDP, SFP, CMP, HMAC, CRC32), the loopback, UDP, KISS and ZeroMQ interfaces, the CAN and Ethernet framing layers and the POSIX USART driver. The SocketCAN and raw Ethernet drivers of libcsp are Linux only.

# Test

`BUILD_TESTING=ON` builds the examples and, when the check port is installed, the unit tests:
```bash
git clone https://github.com/qnx-ports/check.git
make -C build-files/ports/check install JLEVEL=4
make -C build-files/ports/libcsp install BUILD_TESTING=ON JLEVEL=4

cd build-files/ports/libcsp/nto-x86_64-o/build
scp unittests/csp_tests examples/csp_server_client examples/csp_server examples/csp_arch <user>@<target>:/tmp/
scp $QNX_TARGET/x86_64/usr/local/lib/libcheck.so.0 <user>@<target>:/tmp/
```
On the target:
```bash
cd /tmp
LD_LIBRARY_PATH=/tmp ./csp_tests
./csp_server_client -T 5
./csp_arch
```
Expected on QNX 8.0 x86_64: `csp_tests` reports `100%: Checks: 12, Failures: 0, Errors: 0` (18 checks when libzmq is also installed), and `csp_server_client` exits with status 0 after the client has pinged the server.

To talk to a Linux machine running stock libcsp over UDP:
```bash
# on QNX                                  # on Linux
./csp_server -u <linux-ip> -a 1           ./csp_client -u <qnx-ip> -a 2 -C 1
```
