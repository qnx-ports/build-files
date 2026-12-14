# mcap [![Build](https://github.com/qnx-ports/build-files/actions/workflows/mcap.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/mcap.yml)

**Note**: QNX ports are only supported from a **Linux host** operating system

Use `$(nproc)` instead of `4` after `JLEVEL=` and `-j` if you want to use the maximum number of cores to build this project.
32GB of RAM is recommended for using `JLEVEL=$(nproc)` or `-j$(nproc)`.

To install the files at a specific location (e.g. `/tmp/staging`) use options `INSTALL_ROOT_nto=<staging-install-folder>` and `USE_INSTALL_ROOT=true` with the build command. Use the same options for lz4, zstd and mcap so mcap finds the two libraries.

This port builds the C++ library of [foxglove/mcap](https://github.com/foxglove/mcap) at commit `9207fbdd4630e3c0681c52ab8a223187a9084ce5` (library version 2.2.0). The library is header-only; the port installs:

- the headers to `<install-root>/<arch>/usr/local/include/mcap`
- a CMake package (`find_package(mcap CONFIG)`, target `mcap::mcap`) and `mcap.pc` for pkg-config
- `mcap_qnx_tests`: round-trip (none/LZ4/Zstd), crash-truncation recovery and throughput tests
- `qnx_mcap_info`: prints the header, channels and statistics of an MCAP file, and checks chunk CRC32s with `--verify-crc`; `--topic <name>` prints that topic's messages (`foxglove.Log` entries as plain text). `--recover <out.mcap> <file.mcap>` rebuilds a file whose writer never closed it (killed, or power lost): it keeps every complete chunk that passes its CRC, writes a new indexed file with a `flightrec_recovery` metadata record saying what was lost, and never overwrites an existing file
- `mcap_upstream_unit_tests`: upstream's `cpp/test/unit_tests.cpp`, only when the Catch2 v2 header is available (see below)

LZ4 and Zstd chunk compression are optional. The port uses the libraries installed by `build-files/ports/lz4` and `build-files/ports/zstd` when it finds them in `$QNX_TARGET` or the staging area. When one is missing, the CMake log says so and mcap is built with `MCAP_COMPRESSION_NO_LZ4` or `MCAP_COMPRESSION_NO_ZSTD`.

On `aarch64le` the port adds `-march=armv8-a+crc`, which turns on upstream's hardware CRC32 path. Build with `MCAP_ARM64_CRC32=OFF` for cores without the CRC extension.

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

# Clone lz4, zstd and mcap
git clone -b v1.10.0 https://github.com/lz4/lz4.git
git clone -b v1.5.6 https://github.com/facebook/zstd.git
git clone https://github.com/foxglove/mcap.git
git -C mcap checkout 9207fbdd4630e3c0681c52ab8a223187a9084ce5

# Build lz4 and zstd first, then mcap
make -C build-files/ports/lz4 install JLEVEL=4
make -C build-files/ports/zstd install JLEVEL=4
QNX_PROJECT_ROOT="$(pwd)/mcap" make -C build-files/ports/mcap install JLEVEL=4
```

# Compile the port for QNX on Ubuntu host

```bash
# Clone the repos
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone -b v1.10.0 https://github.com/lz4/lz4.git
git clone -b v1.5.6 https://github.com/facebook/zstd.git
git clone https://github.com/foxglove/mcap.git
git -C mcap checkout 9207fbdd4630e3c0681c52ab8a223187a9084ce5

# Source SDP environment
source ~/qnx800/qnxsdp-env.sh

# Build lz4 and zstd first, then mcap
make -C build-files/ports/lz4 install JLEVEL=4
make -C build-files/ports/zstd install JLEVEL=4
QNX_PROJECT_ROOT="$(pwd)/mcap" make -C build-files/ports/mcap install JLEVEL=4
```

Check the CMake output of the mcap build for these lines (one set per architecture):

```
-- qnx-mcap: LZ4 compression ENABLED (.../usr/local/lib/liblz4.so)
-- qnx-mcap: Zstd compression ENABLED (.../usr/local/lib/libzstd.so)
```

## Optional: upstream unit tests

Upstream's `cpp/test/unit_tests.cpp` uses the Catch2 v2 single header `catch2/catch.hpp`. The `build-files/ports/Catch2` port is Catch2 v3 and does not provide it. To build `mcap_upstream_unit_tests`, put the v2.13.10 header in a `catch2/include` folder next to the mcap clone before building mcap:

```bash
cd ~/qnx_workspace
mkdir -p catch2/include/catch2
curl -fsSL -o catch2/include/catch2/catch.hpp \
  https://github.com/catchorg/Catch2/releases/download/v2.13.10/catch.hpp
echo "3725c0f0a75f376a5005dde31ead0feb8f7da7507644c201b814443de8355170  catch2/include/catch2/catch.hpp" | sha256sum -c -
```

Without it the CMake log says `Catch2 v2 header catch2/catch.hpp not found ..., skipping mcap_upstream_unit_tests` and the rest of the port builds as usual.

## Build options

Pass these on the `make` command line or in the environment:

| Option | Default | Meaning |
|---|---|---|
| `MCAP_ENABLE_LZ4` | `AUTO` | `AUTO` uses liblz4 when found, `ON` fails without it, `OFF` never uses it |
| `MCAP_ENABLE_ZSTD` | `AUTO` | Same for libzstd |
| `MCAP_ARM64_CRC32` | `ON` | Adds `-march=armv8-a+crc` on `aarch64le` |
| `MCAP_BUILD_TESTS` | `ON` | Builds `mcap_qnx_tests` |
| `MCAP_BUILD_UPSTREAM_TESTS` | `ON` | Builds `mcap_upstream_unit_tests` when the Catch2 v2 header is found |

## Using the installed package

CMake projects use `find_package(mcap CONFIG)` and link `mcap::mcap`; other projects use `pkg-config mcap`. Both add `-llz4` / `-lzstd` when the port was built with them. The zstd port installs `zstd.h` to `<install-root>/usr/local/include` (no architecture folder), so a project that includes `<mcap/mcap.hpp>` with Zstd enabled needs `-I<install-root>/usr/local/include`, as other ports already add.

# How to run tests

The lz4 and zstd ports install shared libraries, so copy `liblz4.so.1` and `libzstd.so.1` to the target with the test binaries.

```bash
TARGET_HOST=<target-ip-address-or-hostname>
ARCH=aarch64le # or x86_64

# Set up directories
ssh qnxuser@$TARGET_HOST "mkdir -p /data/home/qnxuser/mcap"

# Move the test binaries and the shared libraries to the target
scp $QNX_TARGET/$ARCH/usr/local/bin/mcap_qnx_tests \
    $QNX_TARGET/$ARCH/usr/local/bin/qnx_mcap_info \
    $QNX_TARGET/$ARCH/usr/local/lib/liblz4.so.1 \
    $QNX_TARGET/$ARCH/usr/local/lib/libzstd.so.1 \
    qnxuser@$TARGET_HOST:/data/home/qnxuser/mcap/
# Only if you built the upstream unit tests
scp $QNX_TARGET/$ARCH/usr/local/bin/mcap_upstream_unit_tests qnxuser@$TARGET_HOST:/data/home/qnxuser/mcap/
```

If you used a staging area, replace `$QNX_TARGET` with it.

Run the tests on the target

```bash
# ssh into the target
ssh qnxuser@$TARGET_HOST

cd /data/home/qnxuser/mcap
export LD_LIBRARY_PATH=/data/home/qnxuser/mcap:$LD_LIBRARY_PATH

# Prints whether LZ4 and Zstd are enabled, then runs the tests.
# It writes and removes scratch .mcap files in /tmp.
./mcap_qnx_tests

./mcap_upstream_unit_tests --reporter compact
```

One upstream test case writes a sparse file larger than 2 GiB through `tmpfile()`, which on QNX always uses `/tmp` and ignores `TMPDIR`. On a target whose `/tmp` cannot hold it (the `mkqnximage` QEMU image's `/tmp` is a 64 MB qnx6 partition), point `/tmp` at RAM for the run with `ln -sP /dev/shmem /tmp` (undo with `rm /tmp`), or skip that case with `./mcap_upstream_unit_tests --reporter compact "~*2GiB*"`.

# Building from this repository (standalone layout)

In the repository this port comes from (`ports/mcap` inside a checkout that also has `scripts/`), upstream mcap is fetched into `third_party/mcap` and the port finds it there without `QNX_PROJECT_ROOT`:

```bash
source ~/qnx800/qnxsdp-env.sh
./scripts/fetch_mcap.sh          # pinned mcap + Catch2 v2.13.10 header
make -C ports/mcap install USE_INSTALL_ROOT=true INSTALL_ROOT_nto=/tmp/qnx-mcap-stage JLEVEL=4
```

`./scripts/build_qnx_compression.sh all` builds static liblz4 and libzstd for both architectures in the same repository; binaries linked against them do not need the `.so` copy step.

`ports/mcap/tests/test_dep_layouts.sh` checks on a Linux host, without an SDP, that the port finds LZ4 and Zstd both when they come from the build-files lz4/zstd ports and from staged static libraries, with and without a staging `INSTALL_ROOT`.
