# mujoco [![Build](https://github.com/qnx-ports/build-files/actions/workflows/mujoco.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/mujoco.yml)

[MuJoCo](https://github.com/google-deepmind/mujoco) is a physics engine for robotics and
biomechanics: the `libmujoco` library and its plugins. This port builds MuJoCo 4.1.0 for QNX SDP
8.0 (x86_64 and aarch64le).

**Note**: QNX ports are only supported from a **Linux host** operating system.

**Note**: MuJoCo 3.4 and later are C++20 code, so QNX SDP 8.0 is required (GCC 12, libc++).
The interactive viewer (`simulate`), the samples and the studio are not built: they need GLFW
and OpenGL. The engine, the XML parser and the plugins are built; the engine has no
dependency on a display.

The QNX changes to MuJoCo are three commits on the `qnx_v4.1.0` branch of
[qnx-ports/mujoco](https://github.com/qnx-ports/mujoco), on top of the upstream `4.1.0` tag:

- MuJoCo's installed CMake package config requires OpenGL, which QNX doesn't have in desktop form.
  The branch requires it only when simulate is built; without this, `find_package(mujoco)` fails
  on QNX. (MuJoCo's main branch has since dropped this requirement.)
- MuJoCo picks `localtime_r()` by platform macro, and no branch matched on QNX.
- MuJoCo's OpenGL loader includes `<link.h>` for `dl_iterate_phdr()`. QNX declares that function in
  `<sys/link.h>`, with a `const` callback parameter. (The engine only loads OpenGL when a program
  renders.)

`project_hooks.cmake` also handles two dependencies that MuJoCo's CMake fetches, without changing
them: miniz is built as GNU C90, because QNX's headers use `inline`, and googletest is linked with
`libregex`, where QNX keeps the POSIX regex functions.

MuJoCo's CMake fetches its dependencies at configure time (qhull, tinyxml2, libccd,
tinyobjloader, lodepng, MarchingCubeCpp, miniz; plus abseil, googletest and benchmark when the
tests are built) and builds them as static libraries with the QNX toolchain, so the build host
needs network access.

`muslflt` must be built first; the build stops without it. MuJoCo writes and parses numbers with
`printf`/`strtod`, and `muslflt` makes these conversions exact on QNX. Its README advises against
installing it into the SDP, so the commands below put it in its own folder,
`<muslflt-install-folder>` (e.g. `/tmp/muslflt`), and `MUSLFLT_ROOT` tells the MuJoCo build where
that is.

MuJoCo itself is installed to the QNX SDP (`$QNX_TARGET`). To install it somewhere else, add
`INSTALL_ROOT_nto=<staging-install-folder> USE_INSTALL_ROOT=true` to its `make` command.

The unit tests are built only with `BUILD_TESTING=ON`. They are then installed to
`$QNX_TARGET/<x86_64 or aarch64le>/usr/local/bin/mujoco_tests`.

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

# Clone the sources
git clone https://github.com/qnx-ports/muslflt.git
git clone https://github.com/qnx-ports/mujoco.git --branch qnx_v4.1.0

# Prerequisite: build muslflt
QNX_PROJECT_ROOT="$(pwd)/muslflt" make -C build-files/ports/muslflt INSTALL_ROOT_nto=<muslflt-install-folder> USE_INSTALL_ROOT=true install -j4

# Build and install mujoco and its unit tests (leave out BUILD_TESTING=ON to skip the tests)
BUILD_TESTING=ON QNX_PROJECT_ROOT="$(pwd)/mujoco" make -C build-files/ports/mujoco MUSLFLT_ROOT=<muslflt-install-folder> JLEVEL=4 install
```

# Compile the port for QNX on Ubuntu host

```bash
# Clone the repos
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone https://github.com/qnx-ports/muslflt.git
git clone https://github.com/qnx-ports/mujoco.git --branch qnx_v4.1.0

# source qnxsdp-env.sh
source ~/qnx800/qnxsdp-env.sh

# Prerequisite: build muslflt
QNX_PROJECT_ROOT="$(pwd)/muslflt" make -C build-files/ports/muslflt INSTALL_ROOT_nto=<muslflt-install-folder> USE_INSTALL_ROOT=true install -j4

# Build and install mujoco and its unit tests (leave out BUILD_TESTING=ON to skip the tests)
BUILD_TESTING=ON QNX_PROJECT_ROOT="$(pwd)/mujoco" make -C build-files/ports/mujoco MUSLFLT_ROOT=<muslflt-install-folder> JLEVEL=4 install
```

# How to run tests

`mujoco_tests` holds the test programs, the plugins and data files they read, and the script that
runs them. Copy it and the MuJoCo library to the target (x86_64 shown; use `aarch64le` for ARM
targets):

```bash
TARGET_HOST=<target-ip-address-or-hostname>

scp -r $QNX_TARGET/x86_64/usr/local/bin/mujoco_tests qnxuser@$TARGET_HOST:
scp $QNX_TARGET/x86_64/usr/local/lib/libmujoco.so.4.1.0 qnxuser@$TARGET_HOST:mujoco_tests/lib
```

Then run the tests on the target:

```bash
ssh qnxuser@$TARGET_HOST
./mujoco_tests/qnxtests.sh
```

`qnxtests.sh` runs every test program from MuJoCo's `test/` directory (the working directory
MuJoCo's CMake uses), writes a log and a googletest XML report per program to `results/`, and
prints the number of passed and failed programs and test cases. A program that exits 0 without
running a single test counts as failed. `package_uri_test` runs with
`MUJOCO_PLUGIN_DIR=lib/package_uri`, as MuJoCo's CMake runs it. MuJoCo's benchmark and performance
programs are not installed.

Two tests allocate more than 2 GB on purpose, and QNX commits memory when it is allocated, so
give the target 6 GB (for QEMU, `mkqnximage --ram=6G`); with 4 GB,
`XMLReaderTest.LargeTextureAddressTest` runs out of memory. On QNX 8.0 x86_64 in QEMU,
all 66 test programs pass: 4,779 tests passed, 0 failed, and 2 skipped by MuJoCo's own platform
checks (page-protection access tracking, and the `de_DE.UTF-8` locale).
