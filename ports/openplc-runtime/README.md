# openplc-runtime [![Build](https://github.com/qnx-ports/build-files/actions/workflows/openplc-runtime.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/openplc-runtime.yml)

[OpenPLC Runtime v4](https://github.com/Autonomy-Logic/openplc-runtime) is an open-source IEC 61131-3 PLC runtime. These build files build its core, `plc_main`, for QNX 8.0 (x86_64 and aarch64le) from upstream tag `v4.4.0` (commit [`4bae930`](https://github.com/Autonomy-Logic/openplc-runtime/commit/4bae93003c001e04c1116d1149bdfac87add184a)), with three small patches.

Only the core is built. The Python web server, the Python plugins (Modbus, OPC UA and so on) and the native plugins (EtherCAT, S7, HMI) are not part of this port.

**NOTE**: QNX ports are only supported from a Linux host operating system

Built and tested with SDP 8.0 only. SDP 7.1 has not been tried, so the workflow builds for 8.0.

## Patches

| Patch | Why | Upstream |
| --- | --- | --- |
| `0001-sched-other-priority` | The state-transition thread asks for `SCHED_OTHER` priority 0. QNX reserves 0 for the idle thread, so `pthread_create()` fails with `EINVAL`. Use 10 on QNX, the priority ordinary threads run at; Linux keeps `sched_get_priority_min(SCHED_OTHER)`, which is 0. | [openplc-runtime#288](https://github.com/Autonomy-Logic/openplc-runtime/pull/288) |
| `0002-prctl-linux-only` | `<sys/prctl.h>` and `PR_SET_TIMERSLACK` are Linux-only. | Issue [openplc-runtime#287](https://github.com/Autonomy-Logic/openplc-runtime/issues/287), fix in [openplc-runtime#293](https://github.com/Autonomy-Logic/openplc-runtime/pull/293) |
| `0003-run-dir-build-option` | The control socket, the log socket and the watchdog marker are hard-coded under `/run/runtime`, which is not writable on QNX. Adds a build option, `OPENPLC_RUN_DIR`. The default stays `/run/runtime`. | Issue [openplc-runtime#287](https://github.com/Autonomy-Logic/openplc-runtime/issues/287), fix in [openplc-runtime#293](https://github.com/Autonomy-Logic/openplc-runtime/pull/293) |

Upstream status (2026-12-11): none of the three fixes is in a release yet. `v4.4.1` doesn't include them, so the port stays on `v4.4.0`. When a release includes a fix, the pin moves to that release and the matching patch is dropped.

If you write a native I/O plugin for this runtime, see [openplc-runtime#286](https://github.com/Autonomy-Logic/openplc-runtime/issues/286): the docs and example declare `void start_loop(void)`, but the driver calls it as `int (*)(void)` and checks the result.

`common.mk` sets `OPENPLC_RUN_DIR` to `/var/run/openplc`. To use another directory, pass `OPENPLC_RUN_DIR=<dir>` to `make`.

Upstream builds `plc_main` with CMake, but its `CMakeLists.txt` needs pkg-config's `python3-embed` and links `libdl` and `libpthread`, which QNX does not have. So `common.mk` compiles the same source files with `qcc` and links the SDP's Python (3.13 in SDP 8.0.6; `PYTHON_VERSION=<x.y>` picks another).

## Compile the port for QNX in a Docker container

Pre-requisite: Install Docker on Ubuntu https://docs.docker.com/engine/install/ubuntu/
```bash
# Create a workspace
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git

# Build the Docker image and create a container
cd build-files/docker
./docker-build-qnx-image.sh
./docker-create-container.sh

# Now you are in the Docker container
source ~/qnx800/qnxsdp-env.sh

# Clone openplc-runtime at the tested commit and apply the patches
cd ~/qnx_workspace
git clone https://github.com/Autonomy-Logic/openplc-runtime.git
cd openplc-runtime
git checkout 4bae93003c001e04c1116d1149bdfac87add184a
git apply ../build-files/ports/openplc-runtime/patches/*.patch
cd ..

# Build and install plc_main
make -C build-files/ports/openplc-runtime install
```

## Compile the port for QNX on Ubuntu host
```bash
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone https://github.com/Autonomy-Logic/openplc-runtime.git
cd openplc-runtime
git checkout 4bae93003c001e04c1116d1149bdfac87add184a
git apply ../build-files/ports/openplc-runtime/patches/*.patch
cd ..

source ~/qnx800/qnxsdp-env.sh

make -C build-files/ports/openplc-runtime install
```

`plc_main` is installed to `$QNX_TARGET/<cpu>/usr/local/bin/`. To build one architecture only, run make in its folder, e.g. `make -C build-files/ports/openplc-runtime/nto-aarch64-le install`.

## Run on the target

`plc_main` needs `libc++.so.2` and the SDP's `libpython3.<x>.so.1.0` (`libpython3.13.so.1.0` in SDP 8.0.6) on the target. The default QEMU image from `mkqnximage` has neither, so copy them from `$QNX_TARGET/<cpu>/usr/lib/` and set `LD_LIBRARY_PATH`, or add them to the image.

`plc_main` works from its current directory, like on Linux: it loads the PLC program from `./build/libplc_*.so` and the plugins listed in `./plugins.conf`.

```bash
# On the host
TARGET_HOST=<target-ip-or-hostname>
CPU=x86_64   # or aarch64le
ssh root@$TARGET_HOST "mkdir -p /var/run/openplc /data/openplc/build /data/openplc/lib"
scp $QNX_TARGET/$CPU/usr/local/bin/plc_main root@$TARGET_HOST:/data/openplc/
scp $QNX_TARGET/$CPU/usr/lib/libc++.so.2 $QNX_TARGET/$CPU/usr/lib/libpython3.13.so.1.0 root@$TARGET_HOST:/data/openplc/lib/
# also copy a program module, libplc_<name>.so, to /data/openplc/build/

# On the target
cd /data/openplc
LD_LIBRARY_PATH=/data/openplc/lib ./plc_main --print-logs
```

The run was tested as root on the QEMU target. Running as another user, such as `qnxuser`, has not been tested.

START, STOP and the other commands go over the Unix socket `/var/run/openplc/plc_runtime.socket`, as on Linux.

On Linux the program module is compiled on the device with `g++` (`scripts/compile.sh` and `scripts/Makefile.strucpp`). A QNX target usually has no compiler, so build the module on the host with `q++` for the target CPU, using the sources the OpenPLC Editor generates.

## Tests

Tested on QNX SDP 8.0.6 with the x86_64 QEMU target (`mkqnximage`). A one-rung ladder program, built with the OpenPLC Editor v4.4.0 and compiled on the host with `q++`, was loaded at start-up; then STOP, START, STOP, swap to a second program, START, all in the same `plc_main` process. Inputs and outputs went through a small native plugin that reads and writes files. The outputs followed the rung in each state, and the transition thread started without errors.

The aarch64le build compiles and links, but has not been run on hardware yet.
