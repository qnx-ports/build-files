# check [![Build](https://github.com/qnx-ports/build-files/actions/workflows/check.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/check.yml)

**NOTE**: QNX ports are only supported from a Linux host operating system

Use `$(nproc)` instead of `4` after `JLEVEL=` if you want to use the maximum number of cores to build this project.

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

# source qnxsdp-env.sh in
source ~/qnx800/qnxsdp-env.sh

# Clone check
cd ~/qnx_workspace
git clone https://github.com/qnx-ports/check.git

# Build check
make -C build-files/ports/check install JLEVEL=4
```

# Compile the port for QNX on Ubuntu host
```bash
# Create a workspace
mkdir -p ~/qnx_workspace && cd qnx_workspace
# Clone the repos
git clone https://github.com/qnx-ports/build-files.git
git clone https://github.com/qnx-ports/check.git

# source qnxsdp-env.sh
source ~/qnx800/qnxsdp-env.sh

# Build check
make -C build-files/ports/check install JLEVEL=4
```

# Install

`make install` installs into `$QNX_TARGET/<cpu>/usr/local`. To install into a
staging directory instead, add `USE_INSTALL_ROOT=true INSTALL_ROOT_nto=<dir>`.
`PREFIX` (default `/usr/local`) is the install prefix on the target.

The installed `check.pc` holds target paths. With `pkg-config`, set
`PKG_CONFIG_SYSROOT_DIR=<install dir>/<cpu>` and
`PKG_CONFIG_LIBDIR=<install dir>/<cpu>/usr/local/lib/pkgconfig`, where
`<install dir>` is `$QNX_TARGET` or your staging directory. With CMake, use
`find_package(check CONFIG)` and link `Check::check` (static) or
`Check::checkShared`.

# Test

Build the tests, then run `ctest` on the target. `ctest` refers to the build and
source directories by their host paths, so copy both to the same absolute paths
on the target:
```bash
make -C build-files/ports/check install BUILD_TESTING=ON JLEVEL=4

cd ~/qnx_workspace
tar -cf check-tests.tar --exclude=.git "$PWD/check" "$PWD/build-files/ports/check/nto-<cpu>"
scp check-tests.tar <user>@<target>:/tmp/
# on the target (the directories must be writable)
tar -C / -xf /tmp/check-tests.tar
cd <workspace path>/build-files/ports/check/nto-<cpu>/build
ctest --timeout 400
```
`check_check` and `check_check_export` each take several minutes.

`consumer-test/` builds programs against the installed library with
`pkg-config` and CMake (both must be available on the host):
```bash
build-files/ports/check/consumer-test/build.sh <aarch64le|x86_64> <install dir> <output dir>
```
Run the resulting `consumer-*` programs on the target. The shared variants need
`libcheck.so.0` in the library search path.
