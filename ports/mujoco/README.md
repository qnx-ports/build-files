# MuJoCo

[MuJoCo](https://github.com/google-deepmind/mujoco) 4.1.0, DeepMind's physics engine for robotics, on QNX 8.0.

Tested on QNX 8.0 x86_64 (QEMU): all 4,779 upstream tests pass across 66 test binaries, 0 fail, 2 skipped. aarch64le is cross-built only.

**NOTE**: QNX ports are only supported from a Linux host operating system

## Source changes

`qnx-port.patch` (5 files, +129 / -2) is applied to the upstream 4.1.0 tag:

- `localtime_r` and `<sys/link.h>` guards for QNX
- a correctly rounded `strtod` / `strtof` for model parsing. QNX 8.0 libc rounds 102,248 of 200,000 random doubles wrong on a print/parse round trip, which shifts model constants. Details and a portable test: https://github.com/darshanrajagoli/mujoco-qnx#bug-found-qnx-80-strtod-is-not-correctly-rounded

## Build

```bash
source ~/qnx800/qnxsdp-env.sh
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone --branch 4.1.0 --depth 1 https://github.com/google-deepmind/mujoco.git
git -C mujoco apply ../build-files/ports/mujoco/qnx-port.patch
make -C build-files/ports/mujoco install JLEVEL=$(nproc)
```

`common.mk` documents each QNX-specific flag (`-Dinline=__inline__` for miniz, `-D_QNX_SOURCE`, `LIBM_LIBRARY`, `-lregex`, gtest discovery at `PRE_TEST`).

## Run the tests

Copy `libmujoco.so`, the plugins, the test binaries and the `test/` and `model/` directories to the target, set `LD_LIBRARY_PATH` and `MUJOCO_PLUGIN_DIR`, and run each binary from `test/`. Two tests allocate more than 2 GB, so give a QEMU target 4 GB or more.

A full walkthrough, including a real-time robot demo using QNX message passing, is in the codelab: https://github.com/darshanrajagoli/mujoco-qnx/blob/main/docs/codelab/mujoco-realtime-qnx.md
