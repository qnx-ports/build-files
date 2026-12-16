# Micro-XRCE-DDS-Client [![Build](https://github.com/qnx-ports/build-files/actions/workflows/Micro-XRCE-DDS-Client.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/Micro-XRCE-DDS-Client.yml)

**Note**: QNX ports are only supported from a **Linux host** operating system
Supports QNX8.0

eProsima's client library for DDS-XRCE, the protocol micro-ROS uses to put
microcontrollers on a ROS 2 network. Version v2.4.3, the one micro-ROS Jazzy
pins, built as a static library. The four patches in `patches/`:

- `0001`: QNX joins the POSIX platform and links libsocket;
- `0002`: the POSIX header for the address families;
- `0003`: a Linux-only call in a test (`F_SETPIPE_SZ`) is guarded;
- `0004`: the participant, topic and data writer create payloads are zeroed,
  so their CDR padding is not sent uninitialised.

Use `$(nproc)` instead of `4` after `JLEVEL=` if you want to use the maximum number of cores to build this project.

To install the library files at a specific location (e.g. `/tmp/staging`) use options `INSTALL_ROOT_nto=<staging-install-folder>` and `USE_INSTALL_ROOT=true` with the build command.

# Dependency warning

You should compile and install its dependencies before proceeding. If you specify `INSTALL_ROOT_nto` for any of the dependencies below, make sure you set the same one across the board.
+ [`Micro-CDR`](https://github.com/qnx-ports/build-files/tree/main/ports/Micro-CDR)
+ [`googletest`](https://github.com/qnx-ports/build-files/tree/main/ports/googletest), only to build the tests (`BUILD_TESTING=ON`)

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

# Clone Micro-XRCE-DDS-Client and apply the patches
git clone -b v2.4.3 https://github.com/eProsima/Micro-XRCE-DDS-Client.git
cd Micro-XRCE-DDS-Client && git apply ../build-files/ports/Micro-XRCE-DDS-Client/patches/*.patch && cd ..

# Build Micro-XRCE-DDS-Client
JLEVEL=4 make -C build-files/ports/Micro-XRCE-DDS-Client install
```

# Compile the port for QNX on Ubuntu host

```bash
# Clone the repos
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone -b v2.4.3 https://github.com/eProsima/Micro-XRCE-DDS-Client.git
cd Micro-XRCE-DDS-Client && git apply ../build-files/ports/Micro-XRCE-DDS-Client/patches/*.patch && cd ..

# Source SDP environment
source ~/qnx800/qnxsdp-env.sh
cd ~/qnx_workspace

# Build Micro-XRCE-DDS-Client
JLEVEL=4 make -C build-files/ports/Micro-XRCE-DDS-Client install
```

# Tests

Build with `BUILD_TESTING=ON`, copy the test programs from
`nto-<cpu>/build/test` to the target, and run each one.

On QNX 8.0 x86_64 (QEMU), 15 of the 16 test programs pass (144 of 145 tests).
`SerialComm.FatigueTest` loses 2 of 8597 frames, the same 2 on every run.
QNX's FIFO holds 64 KiB, and the Client writes each frame in 42-byte pieces,
so a frame that meets a full FIFO can be left half-written. On Linux the test
first shrinks its FIFO to 4 KiB with `F_SETPIPE_SZ`, which QNX does not have.
The root cause is not proven.
