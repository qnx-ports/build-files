# ZeroMQ (libzmq) port for QNX 8.0

**NOTE**: QNX ports are only supported from a Linux host operating system

Port of **libzmq 4.3.5** for QNX 8.0 (SDP 8.0), prepared from
the working port in the project repository
(https://github.com/ryosuke2011/zeromq-qnx — its RESULTS.md
and logs/ hold the full measured record). The patch set lives
in `patches/` next to this file.

## What this port adds

1. A maintained CMake build of **libzmq 4.3.5** for QNX 8.0
   (x86_64 and aarch64le) under SDP 8.0. Upstream ships only a
   4.3.4-era build-system wrapper (`build_qnx/`) and one
   `ZMQ_HAVE_QNXNTO` ifdef.
2. A new first-class transport, **`qnx://`**, implemented on
   QNX native message passing (channels, `MsgSend`/`MsgReceive`,
   `_NTO_CHF_DISCONNECT` pulses, `name_attach` endpoints), plus
   the `ZMQ_QNX_PRIORITY` socket option (id 125).

## Verified (QNX 8.0.0, QEMU x86_64 guest)

- `qnx://` transport suite: **5/5 ALL PASS** — PAIR +
  multipart, REQ/REP, ROUTER/DEALER routing id, peer
  `kill -9` → `ZMQ_EVENT_DISCONNECTED`, and PUB/SUB topic
  filtering (case 5, added 2026-12-12; writing it found and
  fixed a real subscription-encoding bug)
- Upstream test suite: the inproc/tcp/ipc/common subset
  passes **27/27**; the full-width run of all 94 `test_*`
  binaries gives **88 PASS, 4 SKIP, 2 FAIL**. The skips are
  the fuzzer tests (rc=77, libzmq's skip convention — no fuzz
  corpus in this build); both failures are guest-environment
  issues in transports this port does not touch
  (`test_reconnect_ivl`'s IPC subtest fails at `zmq_unbind`
  with ENOENT; `test_zmq_poll_fd` gets EACCES on a UDP
  `sendto`). `test_system` passes once the shell fd limit is
  raised (`ulimit -n 4096`).
- aarch64le: cross-build succeeds; **execution not verified**
  (the free SDP cannot build an aarch64 guest image)

Full measured results and raw logs live in the project repo
(RESULTS.md / logs/).

## Build

```sh
source <SDP>/qnxsdp-env.sh
make CPU=x86_64        # or CPU=aarch64le
make CPU=x86_64 install
```

## Known limitations

- No CURVE support: libsodium is not ported
  (`WITH_LIBSODIUM=OFF`).
- WebSocket transport builds but is not guest-tested
  (`ENABLE_WS=OFF` in this port's default configuration).
- Benchmarks are measured (project repo RESULTS.md §6; QEMU
  guest, so only same-session transport-to-transport ratios
  are meaningful). Wave-3 session: at 64 B, `qnx://`
  throughput still trails TCP loopback (12,145 vs
  26,493 msg/s) and latency is slightly behind (2,719 vs
  2,592 µs average round trip); at 1 KiB, `qnx://`
  throughput is ahead of TCP (9,959 vs 4,404 msg/s). The
  wave-3 scatter/gather batch send was **neutral** — no
  measured improvement or regression; it is kept because it
  removes a marshalling copy and an allocation, not because
  it is faster.
