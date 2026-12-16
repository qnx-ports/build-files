# Micro-CDR [![Build](https://github.com/qnx-ports/build-files/actions/workflows/Micro-CDR.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/Micro-CDR.yml)

**Note**: QNX ports are only supported from a **Linux host** operating system
Supports QNX8.0

eProsima's CDR serialization library in C, used by the Micro XRCE-DDS Client
(micro-ROS). Version v2.0.1, the one micro-ROS Jazzy pins. It builds without
changes, as a static library.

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

# Source qnxsdp-env.sh in
source ~/qnx800/qnxsdp-env.sh
cd ~/qnx_workspace

# Clone Micro-CDR
git clone -b v2.0.1 https://github.com/eProsima/Micro-CDR.git

# Build Micro-CDR
JLEVEL=4 make -C build-files/ports/Micro-CDR install
```

# Compile the port for QNX on Ubuntu host

```bash
# Clone the repos
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone -b v2.0.1 https://github.com/eProsima/Micro-CDR.git

# Source SDP environment
source ~/qnx800/qnxsdp-env.sh
cd ~/qnx_workspace

# Build Micro-CDR
JLEVEL=4 make -C build-files/ports/Micro-CDR install
```

The library, headers and CMake package install under
`<INSTALL_ROOT>/<cpu>/usr/local`, where the
[Micro-XRCE-DDS-Client](../Micro-XRCE-DDS-Client) port finds them.

# Tests

Micro-CDR's own tests need its superbuild, so this port does not build them.
The Micro-XRCE-DDS-Client port's tests exercise it.
