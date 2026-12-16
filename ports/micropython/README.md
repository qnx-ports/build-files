# MicroPython

Python for microcontrollers and constrained systems: a ~520 KB interpreter
with a fixed-size heap that starts in milliseconds. This port builds the
upstream `ports/unix` target for QNX Neutrino. Optionally, it also builds the
`qnx` module for message passing and resource managers from
[qnxpy](https://github.com/benji282007/qnxpy).

**Upstream:** https://github.com/micropython/micropython \
**Website:** https://micropython.org/ \
**Docs:** https://docs.micropython.org/

Tested with QNX SDP 8.0 on x86_64; aarch64le builds with the same recipe.
The upstream test-suite passes on target: all 938 test files, with 126 skipped
for missing optional features.

## Build
```bash
# 1. Clone repos into a workspace
mkdir -p workspace && cd workspace
git clone https://github.com/micropython/micropython.git
git clone https://github.com/qnx-ports/build-files.git

# 2. Pin the tested upstream commit and fetch the micropython-lib submodule
cd micropython
git checkout $(cat ../build-files/ports/micropython/UPSTREAM_COMMIT)
git submodule update --init --depth 1 lib/micropython-lib
cd ..

# 3. Source QNX SDP 8 and build (both architectures).
#    `make` applies patches/*.patch to the MicroPython tree first (idempotent).
source ~/qnx800/qnxsdp-env.sh
cd build-files/ports/micropython
make                       # or: make install, make micropython_tests
```

To also build in the `qnx` message-passing module from
[qnxpy](https://github.com/benji282007/qnxpy):
```bash
git clone https://github.com/benji282007/qnxpy.git ../../../qnxpy
make MICROPY_USER_C_MODULES=$PWD/../../../qnxpy/micropython
```

### The patches

| patch | what | upstream plan |
|---|---|---|
| `0001` | `sys.platform == "qnx"`, no `d_type`, and the `qnx` variant (selects `nto*-gcc` from `QNX_ARCH`) | platform bits upstream; the variant can stay in this recipe if upstream prefers |
| `0002` | `_thread` locks use semaphores on QNX (QNX mutexes are owner-checked) | upstream, as a correctness fix |
| `0003` | GC scans threads parked in blocking calls instead of signalling them (fixes a deadlock and spurious `EINTR`; not QNX-specific) | upstream, as a general unix-port fix (still needs an in-tree caller and a `tests/thread` case) |
| `0004` | A closed socket reports `POLLNVAL` from `select.poll` on ports without the POSIX poll fast path (it reported no events); an `.exp` file pins MicroPython's `POLLNVAL` value, which differs from QNX's native one | upstream, as a general unix-port fix with its test |

The optional `qnx` module requires the API from `0003` when threads are enabled
(`MP_THREAD_UNIX_HAVE_BLOCKING`); without it a same-process client/server pair could deadlock in GC.

Once they are merged upstream, the `patches/` directory can be dropped.

## Install and Run
```bash
scp nto-x86_64-o/build/micropython <user>@<target>:/usr/local/bin/      # or: make install
ssh <user>@<target> micropython -c "import sys; print(sys.platform)"    # -> qnx
```

## Run the upstream tests on target
```bash
make micropython_tests
scp -r nto-x86_64-o/test_staging <user>@<target>:~/micropython
ssh <user>@<target>
cd ~/micropython/tests && MICROPY_MICROPYTHON=../micropython python3 run-tests.py -j4
```
