# Valkey 9.2.1 for QNX SDP 8.0

## Overview

This port builds [Valkey](https://github.com/valkey-io/valkey) `v9.2.1` (the Linux Foundation open-source in-memory key-value, Pub/Sub, and Streams data store) for **QNX OS 8.0** (`aarch64le` and `x86_64`).

- **Upstream Project**: https://github.com/valkey-io/valkey (Tag: `9.2.1`)
- **Upstream License**: BSD-3-Clause (see `LICENSE.md`)
- **Companion Port Repo & `/dev/valkey` Bridge**: https://github.com/breakneo/earn-valkey-qnx
- **Target Network Stack**: QNX `io-sock` (`-lsocket`)
- **Memory Allocator**: QNX native `libc` (`-DBUILD_MALLOC=libc`)
- **Event Multiplexing**: POSIX `poll(2)` via `ae_poll.c` (avoids QNX's default `FD_SETSIZE=256` limit while working seamlessly with `io-sock`), with optional `kqueue` toggle (`-DVALKEY_QNX_USE_KQUEUE=1`) when building against headers exposing `<sys/event.h>`
- **Lua 5.1 Module**: Statically linked (`BUILD_LUA=static`) with `-Wl,--export-dynamic` so `dlopen(NULL, RTLD_NOW)` resolves `ValkeyModule_OnLoad_lua`

## Build Instructions

From a Linux or Docker (`linux/amd64`) host with QNX SDP 8.0 sourced (`source qnxsdp-env.sh`) and CMake >= 3.24:

1. Clone or extract Valkey `v9.2.1` at `../valkey` (or set `QNX_PROJECT_ROOT` to the upstream checkout).
2. Run recursive `make install` — the `patch` target automatically applies `qnx.patch` (idempotently) before building both `aarch64le` and `x86_64`:

```bash
git clone --branch 9.2.1 --depth 1 https://github.com/valkey-io/valkey.git
QNX_PROJECT_ROOT="$(pwd)/valkey" make -C ports/valkey install JLEVEL="$(nproc)"
```

Artifacts installed into `${INSTALL_ROOT}/${CPUVARDIR}/${PREFIX}/bin`:
- `valkey-server` (with symlinks `valkey-sentinel`, `valkey-check-rdb`, `valkey-check-aof`)
- `valkey-cli`
- `valkey-benchmark`

## Verified on QNX 8.0 QEMU

- Cross-compiled for `aarch64le` (`gcc_ntoaarch64le`) and `x86_64` (`gcc_ntox86_64`), QCC `12.2.0`
- Verified live on `QNX noname 8.0.0 x86pc x86_64` under QEMU: `valkey-server 9.2.1` (`multiplexing_api:poll`, static Lua `EVAL`), `valkey-cli`, and `valkey-benchmark -t ping,set,get,incr,lpush,lpop -n 5000 -c 10 -q`
