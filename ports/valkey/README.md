# valkey [![Build](https://github.com/qnx-ports/build-files/actions/workflows/valkey.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/valkey.yml)

**Note**: QNX ports are only supported from a **Linux host** operating system

[Valkey](https://github.com/valkey-io/valkey) is an open-source in-memory
key-value database. This port builds Valkey 9.2.1 for QNX 8.0.

Valkey needs two patches to build and run on QNX. They are in `patches/`
and are applied to a copy of the source in each variant's `build/`
directory; your Valkey checkout is not modified.

- `0001-qnx-build-support.patch`: the QNX branch of the Makefile and the
  header and libc differences.
- `0002-ae-qnx-backend.patch`: an event loop built on `ionotify()` and
  pulses. Without it Valkey falls back to `select()`, and since QNX's
  `FD_SETSIZE` is 256 the server only starts with `maxclients 127` or less.

If the source tree already contains `src/ae_qnx.c`, the patches are skipped.

jemalloc and TLS are not built (`MALLOC=libc`, `BUILD_TLS=no`).

Use `$(nproc)` instead of `4` after `-j` if you want to use the maximum number of cores to build this project.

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

# Clone valkey
git clone --branch 9.2.1 https://github.com/valkey-io/valkey.git

# Build valkey
make -C build-files/ports/valkey install -j4
```

# Compile the port for QNX on Ubuntu Host

```bash
# Clone the repositories
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone --branch 9.2.1 https://github.com/valkey-io/valkey.git

# Source qnxsdp-env.sh
source ~/qnx800/qnxsdp-env.sh

# Build valkey
make -C build-files/ports/valkey install -j4
```

`valkey-server`, `valkey-cli` and `valkey-benchmark` are installed to
`$QNX_TARGET/<cpu>/usr/local/bin`. To install to a staging directory
instead, add `INSTALL_ROOT_nto=<path> USE_INSTALL_ROOT=true`.

# How to run

Copy the binaries to the target, then:

```bash
./valkey-server --save '' --daemonize yes
./valkey-cli ping
./valkey-cli info server | grep multiplexing_api    # multiplexing_api:qnx
```

On a small target the number of clients is limited by io-sock's socket
table (`sysctl kern.ipc.maxsockets`, sized from RAM at boot) rather than
by the event loop.
