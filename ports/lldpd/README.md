# lldpd [![Build](https://github.com/qnx-ports/build-files/actions/workflows/lldpd.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/lldpd.yml)

[lldpd](https://lldpd.github.io/) is an 802.1AB (LLDP) daemon with the `lldpcli`
client and the `liblldpctl` library. CDP, FDP, EDP and SONMP are also supported.

**NOTE**: QNX ports are only supported from a Linux host operating system

# Create a workspace
```bash
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone --recurse-submodules https://github.com/qnx-ports/lldpd.git
```

# Build

Pre-requisite: a QNX license and SDP (`~/.qnx` and `~/qnx800` by default), and
either Docker or a host with autoconf, automake, libtool, pkg-config, make, gcc
and git.

lldpd requires the `io-sock` network stack. SDP 8.0 uses it by default. For SDP
7.1, install the `io-sock` package (`com.qnx.qnx710.target.net.iosock`) with QNX
Software Center, and run `io-sock` on the target. The build uses it
automatically.

Optionally, build in the shared Docker image. Set `QNX_SDP_VERSION` if the SDP
directory in your home directory is not `qnx800`.
```bash
cd ~/qnx_workspace/build-files/docker
./docker-build-qnx-image.sh
./docker-create-container.sh
```

Then, in the container or on the host:
```bash
source ~/qnx800/qnxsdp-env.sh
cd ~/qnx_workspace/lldpd && ./autogen.sh && cd ..
make -C build-files/ports/lldpd install JLEVEL=4
```

`make install` installs into `$QNX_TARGET/<cpu>/usr/local`. To install into a
staging directory instead, add `USE_INSTALL_ROOT=true INSTALL_ROOT_nto=<dir>`.

## Options

| Variable | Default | Meaning |
| --- | --- | --- |
| `PREFIX` | `/usr/local` | Install prefix on the target |
| `LLDPD_CONFIGURE_ARGS` | empty | Extra `configure` options, which override the port's |

For example `LLDPD_CONFIGURE_ARGS="--with-privsep-user=lldpd --with-privsep-group=lldpd"`.

The project is configured only once. After changing an option or the SDP, remove
the generated files before building again:
```bash
make -C build-files/ports/lldpd distclean
```

# Install on the target

Copy the following from the install directory to the same paths under `PREFIX`
on the target: `sbin/lldpd`, `sbin/lldpcli`, `sbin/lldpctl` and
`lib/liblldpctl.so*`. If `PREFIX/lib` is not in the library search path, set
`LD_LIBRARY_PATH`. `lldpcli` also needs `libedit.so.0`.

lldpd separates privileges and needs an unprivileged user and group `_lldpd`:
```bash
sudo addgroup -S _lldpd
sudo adduser -S -D -H -s /bin/false -G _lldpd _lldpd
```

# Run
```bash
sudo lldpd                      # daemonizes; add -d to stay in the foreground
sudo lldpcli show neighbors
```
The control socket is `/var/run/lldpd.socket`, the pidfile `/var/run/lldpd.pid`,
the privilege separation chroot `/var/run/lldpd` and the configuration
`PREFIX/etc/lldpd.conf` and `PREFIX/etc/lldpd.d`. Messages go to the system log
(`slog2info`).

# Test

The unit tests need [check](https://github.com/qnx-ports/check). Install it
(`make -C build-files/ports/check install`) into the same SDP or staging
directory **before** configuring lldpd, then build the test programs:
```bash
make -C build-files/ports/lldpd install
make -C build-files/ports/lldpd check
```
`make check` only builds them. Without `check` it builds no unit tests. Copy
`nto-<cpu>*/tests/check_*` and, if the target has none, `libcheck.so*` to a
directory on the target and run them there:
```bash
for t in check_*; do LD_LIBRARY_PATH=. ./$t || echo "$t FAILED"; done
```

`consumer-test/` builds a program against the installed `liblldpctl`:
```bash
build-files/ports/lldpd/consumer-test/build.sh <aarch64le|x86_64> <install dir> <output dir>
./consumer-shared /var/run/lldpd.socket    # on the target, with a running lldpd
```

# Configuration of the QNX build and limitations
- libevent is the copy shipped with lldpd, linked statically.
- SNMP (AgentX), XML output and seccomp are disabled.
- There is no DMI inventory: LLDP-MED inventory fields are not filled in
  automatically.
- QNX has no `/etc/os-release`, so no OS release information is detected.
- The Linux integration tests in `tests/integration` do not apply.
- Linking `liblldpctl.a` statically also requires `-lsocket`.
