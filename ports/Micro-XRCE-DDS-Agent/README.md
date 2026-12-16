# Micro-XRCE-DDS-Agent [![Build](https://github.com/qnx-ports/build-files/actions/workflows/Micro-XRCE-DDS-Agent.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/Micro-XRCE-DDS-Agent.yml)

**Note**: QNX ports are only supported from a **Linux host** operating system
Supports QNX8.0

eProsima's Agent for DDS-XRCE: it bridges micro-ROS clients (over UDP, TCP or
a serial line) to DDS, so microcontrollers join a ROS 2 system. Version
v2.4.3, the one micro-ROS Jazzy pins, on the Fast-DDS 2.14 line. It builds a
shared library and the `MicroXRCEAgent` program. P2P discovery (which would
build the Client into the Agent) and SocketCAN (Linux's CAN API) are off.
The four patches in `patches/`:

- `0001`: QNX uses the POSIX transports and links libsocket;
- `0002`: the serial transport passes numeric baud rates above `B115200`,
  as QNX's termios expects;
- `0003`: `sys/select.h` for `fd_set`;
- `0004`: the serial transport sets the line speed with `c_ispeed` and
  `c_ospeed`, and flow control with `IHFLOW` and `OHFLOW`, on QNX.

Use `$(nproc)` instead of `4` after `JLEVEL=` and `-j` if you want to use the maximum number of cores to build this project.

To install the library files at a specific location (e.g. `/tmp/staging`) use options `INSTALL_ROOT_nto=<staging-install-folder>` and `USE_INSTALL_ROOT=true` with the build command.

# Dependency warning

You should compile and install its dependencies before proceeding (in order). If you specify `INSTALL_ROOT_nto` for any of the dependencies below, make sure you set the same one across the board.
+ [`Fast-DDS`](https://github.com/qnx-ports/build-files/tree/main/ports/Fast-DDS) (qnx-ports/Fast-DDS, branch `qnx_v2.14.4`) and its own dependencies, as in its README
+ spdlog v1.9.2, built as shown below
+ [`googletest`](https://github.com/qnx-ports/build-files/tree/main/ports/googletest), only to build the tests (`BUILD_TESTING=ON`)

spdlog has no port here; build it for each CPU with this port's toolchain file.
`_QNX_SOURCE` makes QNX's headers declare the POSIX calls spdlog uses, and the
SDP's `ar` and `ranlib` are named because spdlog is a C++-only project, for
which CMake does not pick them by itself:

```bash
git clone -b v1.9.2 https://github.com/gabime/spdlog.git
for CPU in x86_64 aarch64; do
  CPUVARDIR=$CPU
  if [ "$CPU" == "aarch64" ]; then
    CPUVARDIR=aarch64le
  fi
  cmake -S spdlog -B spdlog/build-$CPUVARDIR \
    -DCMAKE_TOOLCHAIN_FILE=$PWD/build-files/ports/Micro-XRCE-DDS-Agent/qnx.nto.toolchain.cmake \
    -DCMAKE_SYSTEM_PROCESSOR=$CPU \
    -DCMAKE_C_COMPILER_TARGET=gcc_nto$CPUVARDIR \
    -DCMAKE_CXX_COMPILER_TARGET=gcc_nto$CPUVARDIR \
    -DCMAKE_AR=$QNX_HOST/usr/bin/nto$CPU-ar \
    -DCMAKE_RANLIB=$QNX_HOST/usr/bin/nto$CPU-ranlib \
    -DCMAKE_CXX_FLAGS="-fPIC -D_QNX_SOURCE" \
    -DCMAKE_INSTALL_PREFIX=$QNX_TARGET/$CPUVARDIR/usr/local \
    -DCMAKE_BUILD_TYPE=Release \
    -DSPDLOG_BUILD_EXAMPLE=OFF
  cmake --build spdlog/build-$CPUVARDIR -j4
  cmake --install spdlog/build-$CPUVARDIR
done
```

To use a staging area, replace `$QNX_TARGET` in `CMAKE_INSTALL_PREFIX` with your `<staging-install-folder>`.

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

# Source qnxsdp-env.sh in
source ~/qnx800/qnxsdp-env.sh
cd ~/qnx_workspace

# Build the dependencies listed above, then
# clone Micro-XRCE-DDS-Agent and apply the patches
git clone -b v2.4.3 https://github.com/eProsima/Micro-XRCE-DDS-Agent.git
cd Micro-XRCE-DDS-Agent && git apply ../build-files/ports/Micro-XRCE-DDS-Agent/patches/*.patch && cd ..

# Build Micro-XRCE-DDS-Agent
JLEVEL=4 make -C build-files/ports/Micro-XRCE-DDS-Agent install
```

# Compile the port for QNX on Ubuntu host

```bash
# Clone the repos
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone -b v2.4.3 https://github.com/eProsima/Micro-XRCE-DDS-Agent.git
cd Micro-XRCE-DDS-Agent && git apply ../build-files/ports/Micro-XRCE-DDS-Agent/patches/*.patch && cd ..

# Source SDP environment
source ~/qnx800/qnxsdp-env.sh
cd ~/qnx_workspace

# Build the dependencies listed above, then build Micro-XRCE-DDS-Agent
JLEVEL=4 make -C build-files/ports/Micro-XRCE-DDS-Agent install
```

# Tests

Build with `BUILD_TESTING=ON`. Copy each test program from
`nto-<cpu>/build/test` to the target together with the `agent.refs` file
next to it, and run it in that folder, with `libmicroxrcedds_agent.so` on
`LD_LIBRARY_PATH`.

On QNX 8.0 x86_64 (QEMU), all 10 test programs pass (107 tests).
