# sockpp for QNX

[sockpp](https://github.com/fpagliughi/sockpp) `v1.0.0` with `patches/qnx.patch`, built for QNX 8.0 (x86_64 and aarch64le).

**NOTE**: QNX ports are only supported from a Linux host operating system

## Create a workspace

```bash
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone https://github.com/fpagliughi/sockpp sockpp
git -C sockpp checkout v1.0.0
git -C sockpp apply $(pwd)/build-files/ports/sockpp/patches/qnx.patch
git clone https://github.com/qnx-ports/Catch2 Catch2   # dependency: the official Catch2 port
```

## Build

```bash
source ~/qnx800/qnxsdp-env.sh
cd ~/qnx_workspace
QNX_PROJECT_ROOT="$(pwd)/Catch2" make -C build-files/ports/Catch2 install JLEVEL=$(nproc)
BUILD_TESTING=ON QNX_PROJECT_ROOT="$(pwd)/sockpp" \
  make -C build-files/ports/sockpp install JLEVEL=$(nproc)
```

This installs into the SDP, as the other ports do. To use a staging area instead, add `INSTALL_ROOT_nto=$HOME/qnx-staging USE_INSTALL_ROOT=true` to every `make` line.

With `BUILD_TESTING=ON`, the test program, `qnxtests.sh` and the shared libraries it needs (`libsockpp`, `libCatch2`) go to `<install root>/<arch>/usr/local/bin/sockpp_tests/`.

## Run the tests on the target

```bash
TARGET_HOST=<target-ip>        # QEMU: mkqnximage --getip
# x86_64 target (for aarch64, use aarch64le instead of x86_64)
scp -r $QNX_TARGET/x86_64/usr/local/bin/sockpp_tests qnxuser@$TARGET_HOST:/data/home/qnxuser/
ssh qnxuser@$TARGET_HOST "TIMEOUT_SCALE=3 sh /data/home/qnxuser/sockpp_tests/qnxtests.sh"
```

Each test prints a `PASS`/`FAIL`/`TIMEOUT` line, then a summary line. Logs are written to `sockpp_tests/logs/`.

## What is QNX-specific

- **`-DCMAKE_CATCH_DISCOVER_TESTS_DISCOVERY_MODE=PRE_TEST`** (in `common.mk`): test programs only run on the QNX target.
- **Unix socket paths come back resolved.** QNX returns the real path of a Unix socket, so `unix_acceptor::address().path()` for `/tmp/x.sock` is `/data/var/tmp/x.sock` on a target where `/tmp` links there.

| File | Change | Why (QNX behavior) |
|---|---|---|
| `src/inet_address.cpp`, `src/inet6_address.cpp` | set the sockaddr length field on QNX too | QNX's sockaddr has `sin_len`/`sin6_len` like BSD, but QNX defines neither `BSD` nor `__APPLE__` |
| `CMakeLists.txt` | `LIBS_SYSTEM socket` on QNX | socket functions are in `libsocket.so.4`, not libc; inline functions in the headers call them, so `Sockpp::sockpp` passes `socket` on to consumers |
| `CMakeLists.txt`, `src/CMakeLists.txt` | `_QNX_SOURCE` as a public compile definition | QNX hides `sockaddr_in6` in strict `-std=c++NN` mode without it |
| `include/sockpp/sock_address.h` | zero `addr_` in the `sock_address_any` constructors | on QNX, the length `getsockname()` returns for a Unix socket does not include the terminating NUL, so uninitialized bytes after the path showed up in `path()` |
