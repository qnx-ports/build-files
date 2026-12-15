# Micro XRCE-DDS Client

eProsima's client library for DDS-XRCE, the protocol micro-ROS uses to put
microcontrollers on a ROS 2 network. Version v2.4.3, the one micro-ROS Jazzy
pins, built as a static library. Four small patches in `patches/` (QNX joins
the POSIX platform, links libsocket, POSIX header for the address families,
a Linux-only test call guarded, and the participant, topic and data-writer
create payloads zeroed so their CDR padding is not sent uninitialised).

## What it needs first

Built and installed for the same CPU:

- [Micro-CDR](../Micro-CDR), into the same `INSTALL_ROOT`;
- googletest, only with `BUILD_TESTING=ON` (qnx-ports/build-files has a
  recipe).

## Building it

For QNX OS 8.0. The files are written for a Linux- or a Windows-hosted SDP
8.0; they were built and tested only from the Windows-hosted one, with the
SDP's own `make` ([`scripts/package-test.sh`](https://github.com/TitaniumDigitalHoldings/tributary/blob/main/scripts/package-test.sh) in Tributary).

```bash
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git   # with this port added to ports/
git clone -b v2.4.3 https://github.com/eProsima/Micro-XRCE-DDS-Client.git
# This port's patches, until a qnx-ports fork carries them:
for p in build-files/ports/Micro-XRCE-DDS-Client/patches/*.patch; do patch -d Micro-XRCE-DDS-Client -p1 < "$p"; done
source ~/qnx800/qnxsdp-env.sh
make -C build-files/ports/Micro-XRCE-DDS-Client QNX_PROJECT_ROOT="$(pwd)/Micro-XRCE-DDS-Client" \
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

Build with `BUILD_TESTING=ON`, copy the test programs from `nto-<cpu>/build/test`
to the target and run each one. On QNX 8.0 x86_64 (QEMU), the port-built tests
pass 15 of 16 programs ([`results/qnx/port-client-unit-tests.log`](https://github.com/TitaniumDigitalHoldings/tributary/blob/main/results/qnx/port-client-unit-tests.log)
in Tributary). `SerialComm.FatigueTest` loses 2 of 8597 frames, the same 2 every
run; Tributary's [DECISIONS.md](https://github.com/TitaniumDigitalHoldings/tributary/blob/main/DECISIONS.md), D7, has what we found. The root cause is
not proven.
