# Micro-CDR

eProsima's CDR serialization library in C, used by the Micro XRCE-DDS Client.
Version v2.0.1, the one micro-ROS Jazzy pins. It builds for QNX 8.0 without
changes, as a static library.

## What it needs first

Nothing.

## Building it

For QNX OS 8.0. The files are written for a Linux- or a Windows-hosted SDP
8.0; they were built and tested only from the Windows-hosted one, with the
SDP's own `make` ([`scripts/package-test.sh`](https://github.com/TitaniumDigitalHoldings/tributary/blob/main/scripts/package-test.sh) in Tributary).

```bash
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git   # with this port added to ports/
git clone -b v2.0.1 https://github.com/eProsima/Micro-CDR.git
source ~/qnx800/qnxsdp-env.sh
make -C build-files/ports/Micro-CDR QNX_PROJECT_ROOT="$(pwd)/Micro-CDR" \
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

Micro-CDR's own tests were not run on QNX (they need its superbuild); the
Client's tests exercise it.
