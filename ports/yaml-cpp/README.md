# yaml-cpp for QNX

[yaml-cpp](https://github.com/jbeder/yaml-cpp) `yaml-cpp-0.9.0`, built for QNX 8.0 (x86_64 and aarch64le).

**NOTE**: QNX ports are only supported from a Linux host operating system

## Create a workspace

```bash
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone https://github.com/jbeder/yaml-cpp yaml-cpp
git -C yaml-cpp checkout yaml-cpp-0.9.0
git clone https://github.com/qnx-ports/muslflt.git muslflt   # dependency: the official muslflt port
```

## Build

```bash
source ~/qnx800/qnxsdp-env.sh
cd ~/qnx_workspace
QNX_PROJECT_ROOT="$(pwd)/muslflt" make -C build-files/ports/muslflt install JLEVEL=$(nproc)
BUILD_TESTING=ON QNX_PROJECT_ROOT="$(pwd)/yaml-cpp" \
  make -C build-files/ports/yaml-cpp install JLEVEL=$(nproc)
```

This installs into the SDP, as the other ports do. To use a staging area instead, add `INSTALL_ROOT_nto=$HOME/qnx-staging USE_INSTALL_ROOT=true` to every `make` line.

With `BUILD_TESTING=ON`, the test program, `qnxtests.sh` and the shared libraries it needs (`libyaml-cpp`, and the bundled googletest's) go to `<install root>/<arch>/usr/local/bin/yaml-cpp_tests/`.

## Run the tests on the target

```bash
TARGET_HOST=<target-ip>        # QEMU: mkqnximage --getip
# x86_64 target (for aarch64, use aarch64le instead of x86_64)
scp -r $QNX_TARGET/x86_64/usr/local/bin/yaml-cpp_tests qnxuser@$TARGET_HOST:/data/home/qnxuser/
ssh qnxuser@$TARGET_HOST "TIMEOUT_SCALE=3 sh /data/home/qnxuser/yaml-cpp_tests/qnxtests.sh"
```

Each test prints a `PASS`/`FAIL`/`TIMEOUT` line, then a summary line. Logs are written to `yaml-cpp_tests/logs/`.

## What is QNX-specific

- **`-Wno-narrowing`** (in `common.mk`): char is unsigned on aarch64; the code puts negative constants in char arrays (same bytes).
- **muslflt** (in `project_hooks.cmake`): the tests expect glibc-style float output; QNX libc prints valid but different digits, so a double changes in a text round trip.
