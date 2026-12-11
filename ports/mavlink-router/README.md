# mavlink-router [![Build](https://github.com/qnx-ports/build-files/actions/workflows/mavlink-router.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/mavlink-router.yml)

Supports QNX 8.0 (built for x86_64 and aarch64le; tested on x86_64)

**NOTE**: QNX ports are only supported from a Linux host operating system

[mavlink-router](https://github.com/mavlink-router/mavlink-router) routes
MAVLink between a flight controller and ground endpoints over serial ports,
UDP and TCP.

The QNX build needs mavlink-router's platform layer and its poll() backend
for epoll and timerfd, which are not in upstream mavlink-router yet
([mavlink-router/mavlink-router#510](https://github.com/mavlink-router/mavlink-router/pull/510)).
Until they are, build the `qnx-platform` branch of
https://github.com/Anshul-bajaj17/mavlink-router, as below.

Use `$(nproc)` instead of `4` after `JLEVEL=` if you want to use the maximum number of cores to build this project.

You can optionally set up a staging area folder (e.g. /tmp/staging) for <staging-install-folder> using `USE_INSTALL_ROOT=true` and `INSTALL_ROOT_nto=<staging-install-folder>` in the `make` command below.

# Compile the port for QNX in a Docker container or Ubuntu host

Pre-requisite: Install Docker on Ubuntu https://docs.docker.com/engine/install/ubuntu/
```bash
# Create a workspace
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace

# Obtain build tools and sources
git clone https://github.com/qnx-ports/build-files.git
git clone -b 1.7.0 https://github.com/mesonbuild/meson.git
git clone --recurse-submodules -b qnx-platform https://github.com/Anshul-bajaj17/mavlink-router.git mavlink-router

# Optionally Build the Docker image and create a container
cd build-files/docker
./docker-build-qnx-image.sh
./docker-create-container.sh

# source qnxsdp-env.sh in
source ~/qnx800/qnxsdp-env.sh
cd ~/qnx_workspace

# Build mavlink-router
QNX_PROJECT_ROOT="$(pwd)/mavlink-router" JLEVEL=4 make -C build-files/ports/mavlink-router install
```

`mavlink-routerd` is installed in `$QNX_TARGET/<cpu>/usr/local/bin`.

# Deploy binaries via SSH
```bash
#Set your target's IP here
TARGET_IP_ADDRESS=<target-ip-address-or-hostname>
TARGET_USER=<target-username>

scp ~/qnx800/target/qnx/x86_64/usr/local/bin/mavlink-routerd $TARGET_USER@$TARGET_IP_ADDRESS:~/bin
```

`mavlink-routerd` is linked against `libc++.so.2` and `libsocket.so.4`; copy
`libc++.so.2` from `$QNX_TARGET/<cpu>/usr/lib` to the target if its image
does not have it, and point `LD_LIBRARY_PATH` at it.

# Run
```bash
# serial port at 57600 baud to a ground station on UDP
mavlink-routerd -e <ground-station-ip>:14550 /dev/ser1:57600
```

or with a configuration file (`mavlink-routerd -c <file>`), as described in
mavlink-router's README.

# Tests
The tests (`mainloop_test`, `endpoints_test`, `eventloop_test`) are built
when Meson finds googletest through pkg-config: build and install
`ports/googletest` first, into the same `INSTALL_ROOT`. They are left in
`build-files/ports/mavlink-router/nto-x86_64-o/build/src` (or
`nto-aarch64-le/build/src`); copy them to the
target together with `libgtest.so*` and `libgtest_main.so*`, and run each one.

The results on QNX 8.0 x86_64 are in `tests.result`.
