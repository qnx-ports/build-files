# Micro XRCE-DDS Agent

eProsima's Agent for DDS-XRCE: it bridges micro-ROS clients (over UDP, TCP
or a serial line) to DDS, so microcontrollers join a ROS 2 system. Version
v2.4.3, the one micro-ROS Jazzy pins, on the Fast-DDS 2.14 line. Four small
patches in `patches/` (QNX uses the POSIX transports and links libsocket;
the serial transport learns QNX's termios: numeric baud rates above
B115200, `IHFLOW`/`OHFLOW`, and `c_ispeed`/`c_ospeed`; `sys/select.h` for
`fd_set`). It builds a shared library and the `MicroXRCEAgent` program; P2P
discovery and SocketCAN are off (Tributary's [DECISIONS.md](https://github.com/TitaniumDigitalHoldings/tributary/blob/main/DECISIONS.md), D6).

## What it needs first

Built and installed for the same CPU, where CMake can find them (for example
through `EXTRA_CMAKE_ARGS="-DCMAKE_PREFIX_PATH=..."`):

- asio, tinyxml2, Fast-CDR v2.2.x and foonathan_memory_vendor;
- Fast-DDS from qnx-ports/Fast-DDS, branch `qnx_v2.14.4`;
- spdlog v1.9.2 or newer, built with `-D_QNX_SOURCE` (or configure the Agent
  with `UAGENT_LOGGER_PROFILE=OFF`);
- googletest, only with `BUILD_TESTING=ON`.

qnx-ports/build-files has recipes for all but spdlog. On a static Fast-DDS,
also pass `-DCMAKE_CXX_STANDARD_LIBRARIES=-lsocket` (Tributary's [DECISIONS.md](https://github.com/TitaniumDigitalHoldings/tributary/blob/main/DECISIONS.md), D4).

## Building it

For QNX OS 8.0. The files are written for a Linux- or a Windows-hosted SDP
8.0; they were built and tested only from the Windows-hosted one, with the
SDP's own `make` ([`scripts/package-test.sh`](https://github.com/TitaniumDigitalHoldings/tributary/blob/main/scripts/package-test.sh) in Tributary).

```bash
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git   # with this port added to ports/
git clone -b v2.4.3 https://github.com/eProsima/Micro-XRCE-DDS-Agent.git
# This port's patches, until a qnx-ports fork carries them:
for p in build-files/ports/Micro-XRCE-DDS-Agent/patches/*.patch; do patch -d Micro-XRCE-DDS-Agent -p1 < "$p"; done
source ~/qnx800/qnxsdp-env.sh
make -C build-files/ports/Micro-XRCE-DDS-Agent QNX_PROJECT_ROOT="$(pwd)/Micro-XRCE-DDS-Agent" \
  INSTALL_ROOT=<staging-install-folder> USE_INSTALL_ROOT=1 JLEVEL=4 install
```

## The files

Written for [Tributary](https://github.com/TitaniumDigitalHoldings/tributary) in a clean room (Tributary's [DECISIONS.md](https://github.com/TitaniumDigitalHoldings/tributary/blob/main/DECISIONS.md), D18), from QNX's
public documentation of its recursive makefiles and CMake's documentation
for cross compiling to QNX:

- `Makefile`: the top of the tree; `make` here runs in every CPU folder
  below it, and `CPULIST` picks which (for example `CPULIST=x86_64`).
- `nto-x86_64-o/Makefile`, `nto-aarch64-le/Makefile`: one folder per CPU;
  each only includes `common.mk`.
- `common.mk`: configures the project with CMake (in `build` inside the CPU
  folder), builds it with `JLEVEL` jobs, installs it, and cleans it.
- `qnx-toolchain.cmake`: the CMake toolchain file for qcc and q++, for
  either CPU, on a Linux- or a Windows-hosted SDP.
- `project_hooks.cmake`: names the SDP's C header folder as built in, which
  a Windows-hosted SDP needs (Tributary's [DECISIONS.md](https://github.com/TitaniumDigitalHoldings/tributary/blob/main/DECISIONS.md), D4).

Variables: `QNX_PROJECT_ROOT` (the source folder, required), `INSTALL_ROOT`
(default: the SDP's target folder), `PREFIX` (default `/usr/local`),
`JLEVEL` (build jobs, default 1), `BUILD_TESTING` (`ON` builds the upstream
tests), `FLAGS` (extra compiler flags), `EXTRA_CMAKE_ARGS`.

Everything installs under `<INSTALL_ROOT>/<cpu>/usr/local`, with that folder
as CMake's install prefix, so the CMake package the project exports names
the folders where its files are, and the next port can use it from there.

## Tests

Build with `BUILD_TESTING=ON`. Copy each test program from `nto-<cpu>/build/test`
to the target together with the `agent.refs` file next to it, and run it in
that folder, with `libmicroxrcedds_agent.so` on `LD_LIBRARY_PATH`. On QNX 8.0
x86_64 (QEMU), all 10 port-built programs pass
([`results/qnx/port-agent-unit-tests.log`](https://github.com/TitaniumDigitalHoldings/tributary/blob/main/results/qnx/port-agent-unit-tests.log) in Tributary).
