# lib60870 port recipe

[lib60870](https://github.com/mz-automation/lib60870) is the open source C library for IEC 60870-5-101 and
IEC 60870-5-104, the protocols that carry telecontrol data between substations, plants and grid control centres.
This recipe builds lib60870-C `v2.4.1` (commit `7a388e3e133999e1ca77ba7521d55d074b7cd2bc`) for QNX SDP 8.0 on
`x86_64` and `aarch64`. It installs the static and shared libraries, the public headers and the pkg-config file.

The top Makefile, shared `common.mk`, toolchain file and CPU folders follow the dcmtk, Brotli and zlib recipes in
this collection. The recipe fetches the source into `QNX_PROJECT_ROOT` for each CPU, checks the tag and the exact
commit, and then applies the patches in `patches/`.

## Patches

| Patch | Why |
| --- | --- |
| `0001-qnx-platform-layer.patch` | Selects the library's BSD socket and thread layer on QNX, as on FreeBSD. The Linux layer includes `linux/version.h`. Links `libsocket` and `libm` on QNX, which has no separate `libpthread` or `librt`. |
| `0002-poll-events-flag.patch` | The BSD socket layer asks `poll()` for `POLL_IN`, a `siginfo` code, in place of the `POLLIN` event flag. QNX does not define `POLL_IN`. On Linux and FreeBSD both names happen to be 1. |
| `0003-tests-bzero-fallback.patch` | The upstream tests call `bzero()`, which POSIX removed in 2008 and the QNX 8.0 headers do not declare. The tests already map it to `memset()` on Windows; the patch does the same on QNX. Only the test program changes. |

## Build

Run from this folder on a Linux host with the QNX 8.0 SDP. Keep the work folder outside the checkout.

```bash
source ~/qnx800/qnxsdp-env.sh
work=$HOME/.cache/lib60870-qnx-port
make CPULIST='x86_64 aarch64' WORK_ROOT="$work" install
```

The files for each CPU go under `$work/stage/<CPU directory>/usr/local`, with a `BUILD-INFO` file that records the
CPU and the source revision. Use `package` to also write `$work/packages/lib60870-qnx-0.1.0-<CPU>.tar.gz`.

## Tests

`LIB60870_TESTS=ON` also builds the upstream test program and the examples.

```bash
make CPULIST=x86_64 WORK_ROOT="$work" LIB60870_TESTS=ON all
```

Copy `$work/x86_64/build/tests/tests` and the upstream `lib60870-C/tests/certs` folder to one folder on the target
and run `./tests` there.

On a QNX 8.0 x86_64 guest in QEMU the upstream suite reported `94 Tests 0 Failures 0 Ignored`, the same as the same
source built for Linux. The `cs104_server` and `simple_client` examples also connected over `127.0.0.1:2404` on the
guest and exchanged data.
