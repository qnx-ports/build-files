# cpptrace

**Note**: QNX ports are only supported from a **Linux host** operating system.

Upstream: https://github.com/jeremy-rifkin/cpptrace (verified at commit `91b6b78e408a8b1c0b7146c9034a03156c082da2`, MIT license).
Upstream PR: https://github.com/jeremy-rifkin/cpptrace/pull/340 (closes issue `#235`).

Use `$(nproc)` instead of `4` after `JLEVEL=` if you want to use the maximum number of cores to build this project.

To install the library files at a specific location (e.g. `/tmp/staging`) use options `INSTALL_ROOT_nto=<staging-install-folder>` and `USE_INSTALL_ROOT=true` with the build command.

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

# Now you are in the Docker container
cd ~/qnx_workspace
source ~/qnx800/qnxsdp-env.sh

# Clone cpptrace at the verified upstream commit
git clone https://github.com/jeremy-rifkin/cpptrace.git
git -C cpptrace checkout 91b6b78e408a8b1c0b7146c9034a03156c082da2

# Build and install cpptrace (common.mk applies patches/0001-qnx-support.patch automatically)
QNX_PROJECT_ROOT="$(pwd)/cpptrace" make -C build-files/ports/cpptrace install JLEVEL=4
```

# Compile the port for QNX on Ubuntu Host

```bash
# Create a workspace and clone repositories
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone https://github.com/jeremy-rifkin/cpptrace.git
git -C cpptrace checkout 91b6b78e408a8b1c0b7146c9034a03156c082da2

# Source SDP 8.0 environment
source ~/qnx800/qnxsdp-env.sh

# Build and install cpptrace to $QNX_TARGET (or pass INSTALL_ROOT_nto=... USE_INSTALL_ROOT=true)
QNX_PROJECT_ROOT="$(pwd)/cpptrace" make -C build-files/ports/cpptrace install JLEVEL=$(nproc)

# To build with unit tests enabled for target verification:
QNX_PROJECT_ROOT="$(pwd)/cpptrace" make -C build-files/ports/cpptrace all BUILD_TESTING=ON CPPTRACE_BUILD_TESTING=ON JLEVEL=$(nproc)
```

# What the QNX 8.0 Patch Changes

`patches/0001-qnx-support.patch` (8 files, `+72/-3` lines) is a backport of the QNX support from upstream [cpptrace#340](https://github.com/jeremy-rifkin/cpptrace/pull/340) to the pinned upstream commit `91b6b78e408a8b1c0b7146c9034a03156c082da2`, plus the `#if` guard around the `<link.h>` include that upstream `dev` already carries:

1. `src/platform/platform.hpp`: enables the ELF + POSIX `IS_LINUX` path when `defined(__QNX__)`.
2. `cmake/has_unwind.cpp` and `src/unwind/unwind_with_unwind.cpp`: defines `_GNU_SOURCE` under `defined(__QNX__)` so QNX SDP 8.0 `<unwind.h>` exposes `_Unwind_Backtrace`.
3. `src/binary/elf.cpp`: switches `<elf.h>` to `<sys/elf.h>` under `defined(__QNX__)`.
4. `src/platform/program_name.hpp`: reads `/proc/self/exefile` instead of `readlink("/proc/self/exe", ...)` on QNX.
5. `src/platform/memory_mapping.cpp`: parses the QNX `/proc/self/pmap` CSV instead of `/proc/self/maps`.
6. `src/binary/object.cpp`: guards the `<link.h>` include with `CPPTRACE_HAS_DL_FIND_OBJECT || CPPTRACE_HAS_DLADDR1` (already the case on upstream `dev`), so on QNX, where both probes are off, the dladdr1 code path stays disabled.
7. `README.md`: adds QNX to the upstream platform support table (as in #340).

Once cpptrace#340 is merged and released, this port can pin the release and drop the patch.

# How to Run Tests on QNX 8.0 (QEMU / Target)

Build with `BUILD_TESTING=ON CPPTRACE_BUILD_TESTING=ON` (and `-ffile-prefix-map` pointing source paths to `/tmp/src` if you want `FormatterTest.Snippets` to load source lines on target), then copy `unittest` and `demo` to your QNX 8.0 target:

```bash
TARGET_HOST=<target-ip-address-or-hostname>

scp build-files/ports/cpptrace/nto-x86_64-o/build/unittest qnxuser@$TARGET_HOST:/tmp/
scp build-files/ports/cpptrace/nto-x86_64-o/build/demo qnxuser@$TARGET_HOST:/tmp/
# Optional (required for FormatterTest.Snippets source snippet check):
ssh qnxuser@$TARGET_HOST "mkdir -p /tmp/src/test/unit/lib"
scp cpptrace/test/unit/lib/formatting.cpp qnxuser@$TARGET_HOST:/tmp/src/test/unit/lib/
```

Run on the target:

```bash
ssh qnxuser@$TARGET_HOST
cd /tmp
./unittest
./demo
```

Verified result on QNX SDP 8.0.0 (build 141) `x86_64` QEMU (`logs/auto-cpptrace/qemu-tests3.log`, recorded for the initial revision of this port's patch):

```text
[==========] 155 tests from 24 test suites ran.
[  PASSED  ] 155 tests.
```

(Cross-build for `aarch64le` also verified cleanly across 177 Ninja targets with `error_lines=0` at the same revision, `logs/pr366-verify/make-install.log`; physical `aarch64le` board runtime tests were not run.)

Note: All test counts reflect `cpptrace`'s own upstream unit test suite running on QNX 8.0 and do not measure QNX software performance or functionality.
