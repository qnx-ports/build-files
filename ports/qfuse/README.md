# qfuse [![Build](https://github.com/qnx-ports/build-files/actions/workflows/qfuse.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/qfuse.yml)

[QFuse](https://github.com/gowtham0992/qfuse) lets filesystems written for Linux's
high-level FUSE 3 API run on QNX 8.0 as native resource managers: one process per
mounted filesystem, no kernel module. This recipe builds `libfuse3.a`, the
`qfuse-mount` and `qfuse-unmount` tools, and the FUSE and QFuse headers with
pkg-config files. Ports built against it include the exFAT driver, SSHFS, bindfs
and s3fs; see the QFuse repository for those and for its test results.

**NOTE**: QNX ports are only supported from a Linux host operating system

# Supported QNX versions
- QNX SDP 8.0 (x86_64 and aarch64le)

# Git commit:
- QFuse `fc6ede9e663a65ecc77ef0d4f3f7aa0706cf4371` (tag v0.9.3; the workflow builds this commit)
- libfuse `7a92727d97c10290b3501d86a194738973edb61d` (tag fuse-3.16.2)

## Dependencies
- python3 on the host.
- A libfuse checkout at fuse-3.16.2 beside the QFuse one (or anywhere, with
  `LIBFUSE_ROOT=<path>`). QFuse uses 13 of its files: headers, the option parser,
  the logger, examples and licence texts. The build copies them from the checkout and stops
  if one does not match the SHA-256 pinned in QFuse. Nothing is downloaded.

**NOTE**: The installed `fuse3.pc` and `qfuse-dirent.pc` use `PREFIX`, the path on
the target. Set `PKG_CONFIG_SYSROOT_DIR` to the install root for your CPU (for
example `$QNX_TARGET/aarch64le`) when building a FUSE filesystem against them.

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

# Clone qfuse
cd ~/qnx_workspace
git clone https://github.com/gowtham0992/qfuse.git
git -C qfuse checkout fc6ede9e663a65ecc77ef0d4f3f7aa0706cf4371
git clone --branch fuse-3.16.2 --depth 1 https://github.com/libfuse/libfuse.git

# Build and install qfuse
make -C build-files/ports/qfuse install
```

# Compile the port for QNX on Ubuntu host
```bash
# Clone the repos
mkdir -p ~/qnx_workspace && cd qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone https://github.com/gowtham0992/qfuse.git
git -C qfuse checkout fc6ede9e663a65ecc77ef0d4f3f7aa0706cf4371
git clone --branch fuse-3.16.2 --depth 1 https://github.com/libfuse/libfuse.git

# source qnxsdp-env.sh
source ~/qnx800/qnxsdp-env.sh

# Build and install qfuse
make -C build-files/ports/qfuse install
```

To install into a staging directory instead of the SDP, add
`INSTALL_ROOT_nto=<staging directory> USE_INSTALL_ROOT=1`.

# Use it

On the QNX target, as root, with a FUSE filesystem built against this library:
```bash
qfuse-mount start /data/view -- /usr/local/bin/myfs /data/view
qfuse-mount status /data/view
qfuse-mount stop /data/view
```
