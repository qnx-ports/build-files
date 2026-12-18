# tract [![Build](https://github.com/qnx-ports/build-files/actions/workflows/tract.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/tract.yml)

[tract](https://github.com/sonos/tract) is Sonos' neural network inference
engine, written in Rust. It reads ONNX and NNEF models. This port builds
upstream release **v0.23.11** for QNX SDP 8.0 and installs:

- `libtract.so` and `tract.h`, tract's C library
- with `BUILD_TESTING="ON"`, tract's MobileNetV2 example, to check the port on a target

**NOTE**: QNX ports are only supported from a Linux host operating system

| Target | Builds | MobileNetV2 example and `libtract.so` on QNX 8.0 |
|---|---|---|
| x86_64 | yes | pass (QEMU) |
| aarch64le | yes | not run yet for this recipe |

## QNX changes

| File | What it does |
|---|---|
| `tract-0.23.11-qnx.patch` | Changes `Cargo.toml` and `Cargo.lock` only. Uses the patched `memmap2` and pins releases that support the QNX 8.0 targets: `inventory` 0.3.27, `getrandom` 0.4.4 and `filetime` 0.2.30. |
| `memmap2-0.9.12-qnx.patch` | QNX has no `madvise()`, so use `posix_madvise()`. Open upstream as [RazrFalcon/memmap2-rs#182](https://github.com/RazrFalcon/memmap2-rs/pull/182). |
| `prepare.sh` | Applies both to a clean tract checkout. Downloads `memmap2` 0.9.12 from crates.io and verifies its SHA-256. |

tract's own source code is not modified.

## Rust toolchain

The QNX 8.0 targets, `x86_64-pc-qnx` and `aarch64-unknown-qnx`, are tier 3, so
there is no prebuilt standard library for them. A nightly compiler builds it
from source with `-Zbuild-std`. There is no need to build a custom compiler.

These targets set `target_os = "qnx"`. Older ones such as
`x86_64-pc-nto-qnx800` set `target_os = "nto"`, and a crate that only checks
for `nto` can be skipped on the new targets without any build error. tract
needs `inventory` 0.3.26 or later for this reason: with an older one it builds,
then fails at run time because its math kernels were never registered.

```bash
curl --proto '=https' --tlsv1.2 https://sh.rustup.rs -sSf | sh -s -- -y --profile minimal
source ~/.cargo/env
rustup toolchain install nightly-2026-12-01 --profile minimal --component rust-src
```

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

# Now you are in the Docker container: install Rust as shown above, then
# follow the steps for an Ubuntu host from ~/qnx_workspace
```

# Compile the port for QNX on Ubuntu host

```bash
# Clone the repos
git clone https://github.com/qnx-ports/build-files.git
git clone --branch v0.23.11 --depth 1 https://github.com/sonos/tract.git

# source qnxsdp-env.sh
source ~/qnx800/qnxsdp-env.sh

# Apply the QNX changes, then build and install
build-files/ports/tract/prepare.sh tract
BUILD_TESTING="ON" QNX_PROJECT_ROOT="$(pwd)/tract" make -C build-files/ports/tract install
```

On aarch64le, the log shows an assembler error for `dummy_fmla_no_pragma.S`.
That is tract's build script testing what the assembler supports, not a failure.

# How to run tests

The example classifies a photo with a MobileNetV2 ONNX model. Build with
`BUILD_TESTING="ON"`, then download the model and copy everything to the target
(note, mDNS is configured from /boot/qnx_config.txt and uses qnxpi.local by default).
Use `x86_64` in place of `aarch64le` for an x86-64 target.

```bash
TARGET_HOST=<target-ip-address-or-hostname>

curl -sSfLO https://tract-test-assets.tract.rs/mobilenetv2-7.onnx
echo "c1c513582d56afceff8516c73804e484c81c6a830712ab6d682253f4a3cd042f  mobilenetv2-7.onnx" | sha256sum -c -

scp -r $QNX_TARGET/aarch64le/usr/local/bin/tract_tests qnxuser@$TARGET_HOST:/data/home/qnxuser/
scp mobilenetv2-7.onnx qnxuser@$TARGET_HOST:/data/home/qnxuser/tract_tests/
```

Run it on the target.
```bash
# ssh into the target
ssh qnxuser@$TARGET_HOST

cd /data/home/qnxuser/tract_tests
./example-onnx-mobilenet-v2
```

The output is the best score and its line number in tract's
`examples/onnx-mobilenet-v2/imagenet_slim_labels.txt`. Line 654 is "military
uniform". The last digits of the score can differ between processors.
```
result: Some((12.30374, 654))
```
