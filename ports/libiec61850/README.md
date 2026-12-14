# libiec61850 [![Build](https://github.com/qnx-ports/build-files/actions/workflows/libiec61850.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/libiec61850.yml)

[libiec61850](https://github.com/mz-automation/libiec61850) is an open source
implementation of IEC 61850 (MMS client and server, GOOSE, Sampled Values) and
IEC 61850 90 5 (R GOOSE, R SV), used in substation automation and protection.

The port builds release `v1.6.2.1` for QNX SDP 8.0 (x86_64 and aarch64le). It
uses the library's BSD socket layer and its BPF Ethernet layer, since io-sock
is derived from the FreeBSD network stack. GOOSE and Sampled Values are sent and
received as raw Ethernet frames through `/dev/bpf`.

**NOTE**: QNX ports are only supported from a Linux host operating system

Use `$(nproc)` instead of `4` after `JLEVEL=` if you want to use the maximum number of cores to build this project.

# Patches

The upstream source is patched before building. The patches are in `patches/`:

| Patch | What it does |
| --- | --- |
| `0001-cmake-add-QNX-target.patch` | Adds a QNX branch to the HAL CMake: BSD socket and BPF Ethernet layers, POSIX threads; links `socket` and `m` instead of `pthread` and `rt` |
| `0002-socket-bsd-use-POLLIN-poll-flag.patch` | Uses the poll flag `POLLIN` instead of `POLL_IN`, which is a `SIGPOLL` signal code |
| `0003-filesystem-QNX-directory-type-via-dirent-extra.patch` | Reads the directory flag from the `dirent_extra` stat record (`dircntl(D_FLAG_STAT)`), since QNX `struct dirent` has no `d_type` |
| `0004-ethernet-bsd-cloning-bpf-device-VLAN-aware-filter-fixes.patch` | Opens the cloning `/dev/bpf`, sets non blocking mode with `fcntl` correctly, accepts VLAN tagged GOOSE and SV frames in the BPF filter, and fixes the byte order of the destination address filter |
| `0005-ethernet-bsd-larger-BPF-buffer-and-drop-counters.patch` | Requests a 512 KiB BPF buffer so a 4000 frames per second SV stream is not dropped, and adds `Ethernet_getStatistics()` to read the BPF receive and drop counters |
| `0006-examples-never-pass-NULL-to-printf-s.patch` | Example servers print strings the stack can hand them as NULL; glibc prints `(null)`, the QNX C library faults. Four example servers crashed on their first client request in testing. The patch changes five example files to print `-` instead (no library change) |
| `0007-sntp-compare-the-host-part-of-the-reply-source.patch` | The SNTP client compared the reply's source, reported as `host:port` on every platform, with the bare server address, so it ignored every reply and never synchronized. The patch compares only the host part. With it, `sntp_example` synchronizes against a QNX `ntpd` |

Patches 0002 and 0004 fix bugs that affect every BSD style platform, not only
QNX, and patch 0007 fixes one that affects every platform. They are reported upstream in
[mz-automation/libiec61850#634](https://github.com/mz-automation/libiec61850/issues/634).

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

# source qnxsdp-env.sh in
source ~/qnx800/qnxsdp-env.sh

# Clone libiec61850 at the tested tag and apply the QNX patches
cd ~/qnx_workspace
git clone -b v1.6.2.1 https://github.com/mz-automation/libiec61850.git
cd libiec61850
git apply ../build-files/ports/libiec61850/patches/*.patch
cd ..

# Build libiec61850
make -C build-files/ports/libiec61850 install JLEVEL=4
```

# Compile the port for QNX on Ubuntu host

```bash
# Create a workspace
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git

# source qnxsdp-env.sh
source ~/qnx800/qnxsdp-env.sh

# Clone libiec61850 at the tested tag and apply the QNX patches
git clone -b v1.6.2.1 https://github.com/mz-automation/libiec61850.git
cd libiec61850
git apply ../build-files/ports/libiec61850/patches/*.patch
cd ..

# Build libiec61850
make -C build-files/ports/libiec61850 install JLEVEL=4
```

# Install

`make install` installs the headers (`include/libiec61850`), the shared and
static libraries and `share/pkgconfig/libiec61850.pc` into
`$QNX_TARGET/<cpu>/usr/local`. To install into a staging directory instead,
add `USE_INSTALL_ROOT=true INSTALL_ROOT_nto=<dir>`. `PREFIX` (default
`usr/local`) is the install prefix on the target.

| Variable | Default | Meaning |
| --- | --- | --- |
| `PREFIX` | `usr/local` | Install prefix on the target |
| `CMAKE_BUILD_TYPE` | `Release` | `Release` or `Debug` |
| `BUILD_EXAMPLES` | `ON` | Build the example programs |

The example programs are not installed. They are in
`build-files/ports/libiec61850/nto-<cpu>/build/examples/`, linked statically
against libiec61850, so each one needs only `libsocket`, `libm`, `libc` and
`libgcc_s` on the target.

# How to run tests

libiec61850 has no unit tests in its release source. The port is tested with
its GOOSE and Sampled Values examples, which send and receive raw Ethernet
frames. They were run on QNX 8.0 x86_64 under QEMU (`mkqnximage`, KVM, a
virtio-net card `vtnet0` bridged to `br0` on an Ubuntu host).

Raw Ethernet needs access to `/dev/bpf`, so run the examples as root, or give
the user an ACL entry with `setfacl -m u:<uid>:rw /dev/bpf`.

Copy the examples to the target:

```bash
TARGET_HOST=<target-ip-address-or-hostname>
B=build-files/ports/libiec61850/nto-x86_64-o/build/examples
scp $B/goose_publisher/goose_publisher_example \
    $B/goose_subscriber/goose_subscriber_example \
    $B/sv_publisher/sv_publisher_example \
    $B/sv_subscriber/sv_subscriber_example root@$TARGET_HOST:/tmp/
```

## Send GOOSE and Sampled Values from QNX

On the target:

```bash
cd /tmp
./goose_publisher_example vtnet0
./sv_publisher_example vtnet0     # stop with Ctrl+C
```

On a Linux host on the same network:

```bash
sudo tcpdump -i br0 -e -nn 'ether proto 0x88b8 or ether proto 0x88ba'
```

**Expected/sample output:**

```
52:54:00:46:6e:14 > 01:0c:cd:01:00:01, ethertype 802.1Q (0x8100), length 202: vlan 0, p 4, ethertype Unknown (0x88b8),
52:54:00:46:6e:14 > 01:0c:cd:01:00:01, ethertype 802.1Q (0x8100), length 202: vlan 0, p 4, ethertype Unknown (0x88b8),
52:54:00:46:6e:14 > 01:0c:cd:01:00:01, ethertype 802.1Q (0x8100), length 202: vlan 0, p 4, ethertype Unknown (0x88b8),
52:54:00:46:6e:14 > 01:0c:cd:01:00:01, ethertype 802.1Q (0x8100), length 205: vlan 0, p 4, ethertype Unknown (0x88b8),
52:54:00:46:6e:14 > 01:0c:cd:01:00:01, ethertype 802.1Q (0x8100), length 115: vlan 0, p 4, ethertype Unknown (0x88ba),
52:54:00:46:6e:14 > 01:0c:cd:01:00:01, ethertype 802.1Q (0x8100), length 115: vlan 0, p 4, ethertype Unknown (0x88ba),
```

The source address is the QNX target. GOOSE (`0x88b8`) and Sampled Values
(`0x88ba`) frames are VLAN tagged, as the standard expects.

## Receive GOOSE on QNX

Build the same libiec61850 tag natively on the Linux host and publish into the
network the target is on:

```bash
sudo ./goose_publisher_example br0
```

On the target:

```bash
cd /tmp
./goose_subscriber_example vtnet0
```

**Expected/sample output:**

```
Set interface id: vtnet0
GOOSE event:
  stNum: 1 sqNum: 0
  ...
  message is valid
  allData: {1234,19840101000000.000Z,5678}
GOOSE event:
  stNum: 1 sqNum: 1
  ...
```

If `tcpdump -i vtnet0` on the target shows the frames but the subscriber prints
nothing, the BPF filter is dropping the VLAN tagged frames: patch 0004 is
missing.

# Limitations

- Only QNX SDP 8.0 (io-sock) is supported.
- R GOOSE, R SV and TLS need mbedtls, which this port does not build.
- `Ethernet_getStatistics()` from patch 0005 is implemented only in the BSD
  Ethernet layer.
- The Python bindings are not built.
