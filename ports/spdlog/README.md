# spdlog for QNX

[spdlog](https://github.com/gabime/spdlog) `v1.17.0` with `patches/qnx.patch`, built for QNX 8.0 (x86_64 and aarch64le).

**NOTE**: QNX ports are only supported from a Linux host operating system

## Create a workspace

```bash
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone https://github.com/gabime/spdlog spdlog
git -C spdlog checkout v1.17.0
git -C spdlog apply $(pwd)/build-files/ports/spdlog/patches/qnx.patch
git clone https://github.com/qnx-ports/Catch2 Catch2   # dependency of the tests: the official Catch2 port
```

## Build

```bash
source ~/qnx800/qnxsdp-env.sh
cd ~/qnx_workspace
QNX_PROJECT_ROOT="$(pwd)/Catch2" make -C build-files/ports/Catch2 install JLEVEL=$(nproc)
BUILD_TESTING=ON QNX_PROJECT_ROOT="$(pwd)/spdlog" \
  make -C build-files/ports/spdlog install JLEVEL=$(nproc)
```

This installs into the SDP, as the other ports do. To use a staging area instead, add `INSTALL_ROOT_nto=$HOME/qnx-staging USE_INSTALL_ROOT=true` to every `make` line. Catch2 is only needed with `BUILD_TESTING=ON`.

With `BUILD_TESTING=ON`, the test program, `qnxtests.sh` and the shared libraries it needs (`libspdlog`, `libCatch2`, `libCatch2Main`) go to `<install root>/<arch>/usr/local/bin/spdlog_tests/`.

## Run the tests on the target

```bash
TARGET_HOST=<target-ip>        # QEMU: mkqnximage --getip
# x86_64 target (for aarch64, use aarch64le instead of x86_64)
scp -r $QNX_TARGET/x86_64/usr/local/bin/spdlog_tests qnxuser@$TARGET_HOST:/data/home/qnxuser/
ssh qnxuser@$TARGET_HOST "TIMEOUT_SCALE=3 sh /data/home/qnxuser/spdlog_tests/qnxtests.sh"
```

Each test prints a `PASS`/`FAIL`/`TIMEOUT` line, then a summary line. Logs are written to `spdlog_tests/logs/`.

## What is QNX-specific

| File | Change | Why (QNX behavior) |
|---|---|---|
| `include/spdlog/details/os-inl.h` | include `<sys/process.h>` for `getpid` on QNX | QNX declares `getpid` in `<sys/process.h>` |
| `CMakeLists.txt` | link `socket` publicly on QNX (`spdlog` and `spdlog_header_only`) | socket functions are in `libsocket.so.4`, not libc; the udp/tcp sinks call them from inline header code, so consumers need it too |
| `CMakeLists.txt` | `_QNX_SOURCE` as a public compile definition on QNX | spdlog builds with `CXX_EXTENSIONS OFF`, and QNX hides POSIX declarations in strict `-std=c++NN` mode without it |
