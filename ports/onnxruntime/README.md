# onnxruntime [![Build](https://github.com/qnx-ports/build-files/actions/workflows/onnxruntime.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/onnxruntime.yml)

**NOTE**: QNX ports are only supported from Linux host operating system

Use `$(nproc)` instead of `4` after `JLEVEL=` and `-j` if you want to use the maximum number of cores to build this project.
32GB of RAM is recommended for using `JLEVEL=$(nproc)` or `-j$(nproc)`.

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
cd ~/qnx_workspace
source ~/qnx800/qnxsdp-env.sh

# Install dependencies
./build-files/ports/onnxruntime/install_all.sh
git clone -b qnx-v1.23.2 https://github.com/qnx-ports/onnxruntime && cd onnxruntime
git submodule update --init
cd -

# Build onnxruntime
make -C build-files/ports/onnxruntime install -j12
```

# Compile the port for QNX on Ubuntu Host

**NOTE**: This port needs CMake 3.28 or newer. Ubuntu 22.04 ships CMake 3.22.1, which stops the build with
`CMake 3.28 or higher is required`. The Docker image above already installs CMake 3.31.7. On an Ubuntu host you
can install a newer CMake for your user only, for example:

```bash
pip3 install --user "cmake==3.30.5"
export PATH="$HOME/.local/bin:$PATH"
cmake --version   # 3.28 or newer
```

```bash
# Source qnxsdp-env.sh in
cd ~/qnx_workspace
source ~/qnx800/qnxsdp-env.sh

# Install dependencies
./build-files/ports/onnxruntime/install_all.sh
git clone -b qnx-v1.23.2 https://github.com/qnx-ports/onnxruntime && cd onnxruntime
git submodule update --init
cd -

# Build onnxruntime
make -C build-files/ports/onnxruntime install -j12
```

# How to Run Tests and Applications

**NOTE**: Tests are performed on [RPi4 target image available via QNX-E](https://www.qnx.com/developers/docs/qnxeverywhere/com.qnx.doc.target_images/topic/qsti/intro.html)

Move the libraries and tests to the target

```bash
TARGET_HOST=<target-ip-address-or-hostname>

# Move libraries to the target
scp -r $QNX_TARGET/aarch64le/usr/local/lib qnxuser@$TARGET_HOST:~/lib

# Move test files to the target
scp -r build-files/ports/onnxruntime/nto-aarch64-le/build qnxuser@$TARGET_HOST:~/
```

Run the tests

```bash
export LD_LIBRARY_PATH=$LD_LIBRARY_PATH:/data/home/qnxuser/lib
cd build
./onnxruntime_test_all
```
