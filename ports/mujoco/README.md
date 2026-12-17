# mujoco [![Build](https://github.com/qnx-ports/build-files/actions/workflows/mujoco.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/mujoco.yml)

[MuJoCo](https://github.com/google-deepmind/mujoco) is a physics engine for robotics and
biomechanics: the `libmujoco` library and its plugins. This port builds MuJoCo 4.1.0 from the
upstream source for QNX SDP 8.0 (x86_64 and aarch64le).

**Note**: the build applies the patches in `patches/` to the MuJoCo source before configuring
(once; a patch that no longer applies stops the build). There are three:

- `0001`: MuJoCo's installed CMake package config requires OpenGL, which QNX doesn't have in
  desktop form. Only the simulate library needs it, and the port doesn't build simulate, so the
  patch requires OpenGL only when simulate is built. Without it, `find_package(mujoco)` fails on
  QNX. (MuJoCo's main branch has since dropped this requirement, so the patch can go with the
  next MuJoCo release.)
- `0002`: MuJoCo picks `localtime_r()` by platform macro. QNX has it, but QNX code is compiled
  with `_QNX_SOURCE`, not `_POSIX_C_SOURCE`, so no branch matched; the patch adds `__QNX__`.
- `0003`: MuJoCo's OpenGL loader includes `<link.h>` for `dl_iterate_phdr()`. QNX declares that
  function in `<sys/link.h>` instead, and passes the callback a `const` pointer, so the patch
  includes `<sys/link.h>` and makes the callback's parameter `const` on QNX. The loader's logic is
  unchanged. (The engine only loads OpenGL when a program renders.)

MuJoCo's XML reader needs no patch: it switches to the "C" locale with `newlocale()`/`uselocale()`.
QNX's C library doesn't have these, but QNX's libc++ supplies stand-ins that do nothing, which is
correct on QNX: it offers only its built-in C locales, so numbers are always written and read with
a `.`.

`project_hooks.cmake` also fixes two fetched dependencies without patching them: miniz is built
as GNU C90, because QNX's headers use `inline`, and googletest is linked with `libregex`, where
QNX keeps the POSIX regex functions.

**Note**: QNX ports are only supported from a **Linux host** operating system.

**Note**: MuJoCo 3.4 and later are C++20 code, so QNX SDP 8.0 is required (GCC 12, libc++).
The interactive viewer (`simulate`), the samples and the studio are not built: they need GLFW
and OpenGL. The engine, the XML parser and the plugins are built; the engine has no
dependency on a display.

MuJoCo's CMake fetches its dependencies at configure time (qhull, tinyxml2, libccd,
tinyobjloader, lodepng, MarchingCubeCpp, miniz; plus abseil, googletest and benchmark when the
tests are built) and builds them as static libraries with the QNX toolchain, so the build host
needs network access.

Before building MuJoCo and its tests, you might want to first build and install `muslflt` under
the same staging directory. MuJoCo writes and parses numbers with `printf`/`strtod` and its tests
compare the text exactly; without `muslflt`, some of those tests may fail.

You can optionally set up a staging area folder (e.g. `/tmp/staging`) for `<staging-install-folder>`.

Use `$(nproc)` instead of `4` after `JLEVEL=` if you want to use the maximum number of cores to
build this project. 16GB of RAM is recommended for `JLEVEL=4`.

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

# source qnxsdp-env.sh in
source ~/qnx800/qnxsdp-env.sh

cd ~/qnx_workspace
# Create staging directory, e.g. /tmp/staging
mkdir -p <staging-install-folder>

# Prerequisite: Install muslflt
git clone https://github.com/qnx-ports/muslflt.git
QNX_PROJECT_ROOT="$(pwd)/muslflt" make -C build-files/ports/muslflt/ INSTALL_ROOT_nto=<staging-install-folder> USE_INSTALL_ROOT=true install -j4

# Clone mujoco (upstream; the build applies build-files/ports/mujoco/patches to it)
git clone https://github.com/google-deepmind/mujoco.git --branch 4.1.0

# Build mujoco
QNX_PROJECT_ROOT="$(pwd)/mujoco" make -C build-files/ports/mujoco INSTALL_ROOT_nto=<staging-install-folder> USE_INSTALL_ROOT=true JLEVEL=4 install

# Build mujoco and its unit tests
BUILD_TESTING="ON" QNX_PROJECT_ROOT="$(pwd)/mujoco" make -C build-files/ports/mujoco INSTALL_ROOT_nto=<staging-install-folder> USE_INSTALL_ROOT=true JLEVEL=4 install
```

# Compile the port for QNX on Ubuntu host

```bash
# Clone the repos
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone https://github.com/google-deepmind/mujoco.git --branch 4.1.0
git clone https://github.com/qnx-ports/muslflt.git

# Create staging directory, e.g. /tmp/staging
mkdir -p <staging-install-folder>

# source qnxsdp-env.sh
source ~/qnx800/qnxsdp-env.sh

# Prerequisite: Install muslflt
QNX_PROJECT_ROOT="$(pwd)/muslflt" make -C build-files/ports/muslflt/ INSTALL_ROOT_nto=<staging-install-folder> USE_INSTALL_ROOT=true install -j4

# Build (add BUILD_TESTING="ON" in front to build the unit tests too)
QNX_PROJECT_ROOT="$(pwd)/mujoco" make -C build-files/ports/mujoco INSTALL_ROOT_nto=<staging-install-folder> USE_INSTALL_ROOT=true JLEVEL=4 install
```

# How to run tests

The test binaries need the MuJoCo library, its plugins, and the data files from the MuJoCo
source tree (`test/` and `model/`, about 30 MB). Copy them to the target in this layout
(x86_64 shown; use `nto-aarch64-le` and `aarch64le` for ARM targets):

```bash
TARGET_HOST=<target-ip-address-or-hostname>
BUILD=~/qnx_workspace/build-files/ports/mujoco/nto-x86_64-o/build/x86_64/usr/local

ssh qnxuser@$TARGET_HOST "mkdir -p mujoco/bin mujoco/lib/package_uri"
scp $BUILD/bin/*_test qnxuser@$TARGET_HOST:mujoco/bin
scp -r $BUILD/lib/libmujoco.so* $BUILD/lib/mujoco_plugin qnxuser@$TARGET_HOST:mujoco/lib
scp $BUILD/lib/libpackage_uri.so* qnxuser@$TARGET_HOST:mujoco/lib/package_uri
scp -r ~/qnx_workspace/mujoco/test ~/qnx_workspace/mujoco/model qnxuser@$TARGET_HOST:mujoco
scp ~/qnx_workspace/build-files/ports/mujoco/qnxtests.sh qnxuser@$TARGET_HOST:mujoco
```

Then run all test binaries on the target:

```bash
ssh qnxuser@$TARGET_HOST
cd mujoco
chmod +x qnxtests.sh
./qnxtests.sh
```

`qnxtests.sh` runs every `*_test` binary from MuJoCo's `test/` directory (the working
directory MuJoCo's CMake uses), writes a log and a googletest XML report per binary to
`results/`, and prints the number of passed and failed test binaries and test cases. A program
that exits 0 without running a single test counts as failed.
MuJoCo's benchmark and performance targets (`*_benchmark_test`, `*_performance_test`) are
skipped. `package_uri_test` runs with `MUJOCO_PLUGIN_DIR=lib/package_uri`, as MuJoCo's CMake
runs it.

Two tests allocate more than 2 GB on purpose, and QNX commits memory when it is allocated, so
give the target 6 GB (for QEMU, `mkqnximage --ram=6G`); with 4 GB,
`XMLReaderTest.LargeTextureAddressTest` runs out of memory. On QNX 8.0 x86_64 in QEMU,
all 66 test programs pass: 4,779 tests passed, 0 failed, and 2 skipped by MuJoCo's own platform
checks (page-protection access tracking, and the `de_DE.UTF-8` locale).
