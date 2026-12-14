# tract

[tract](https://github.com/sonos/tract) is Sonos' neural-network inference
engine, written in Rust. It reads ONNX and NNEF models and has no C++
runtime: the result is one static program with tract inside.

**Tested:** tract 0.23.11 on QNX SDP 8.0, `x86_64-pc-qnx` (QEMU/KVM) and
`aarch64-unknown-qnx` (QEMU and a Raspberry Pi 5). tract's own unit tests
were run on the target: 5,809 pass and 0 fail on x86-64, 5,355 pass and
0 fail on AArch64.

Sources, patches, scripts, logs and a step-by-step tutorial are in
https://github.com/YCrydev/tract-qnx.

## Toolchain

Current Rust nightlies name the QNX 8.0 targets `x86_64-pc-qnx` and
`aarch64-unknown-qnx`, with `target_os = "qnx"` (older toolchains used
`*-nto-qnx800` and `target_os = "nto"`). They are tier 3, so the standard
library is built from source with `-Zbuild-std`. No custom compiler build is
needed.

```bash
curl --proto '=https' --tlsv1.2 https://sh.rustup.rs -sSf | sh -s -- -y
source ~/.cargo/env
rustup toolchain install nightly-2026-12-01 --component rust-src
source ~/qnx800/qnxsdp-env.sh
```

## Two crates need a patch

| Crate | Problem on QNX 8.0 | Fix |
|---|---|---|
| `inventory 0.3.25` | tract registers its maths kernels before `main` through this crate, which only knows `target_os = "nto"`. On the `qnx` target nothing is registered: the build succeeds and tract fails at run time with no kernel. | add `target_os = "qnx"`; sent upstream as dtolnay/inventory#94 |
| `memmap2 0.9.12` | calls `madvise()`, which QNX does not have | use `posix_madvise()`; open upstream as RazrFalcon/memmap2-rs#182 |

`tract-linalg` assembles its SIMD kernels with the C compiler and works
unchanged once `qcc` is on `PATH`.

## Build and run

```bash
git clone https://github.com/YCrydev/tract-qnx.git && cd tract-qnx
scripts/build-qnx.sh x86_64        # or aarch64
scripts/run-qemu.sh                # boots QNX 8.0 in QEMU and runs an inference benchmark
scripts/run-mobilenet.sh           # MobileNetV2 on a photo: 74.4% military uniform
scripts/run-tests.sh               # tract's own unit tests, on QNX
```

The patched crates are wired in through `[patch.crates-io]`. To use tract in
your own project, copy those two entries and the `third_party/` directories,
or apply `patches/inventory-0.3.25-qnx.patch` and
`patches/memmap2-0.9.12-qnx.patch`.

## Tip for other Rust ports

After the `nto` to `qnx` rename, a crate that tests `target_os = "nto"` is
skipped without any error. Search the dependency tree for that string before
anything else:

```bash
grep -rn 'target_os = "nto"' ~/.cargo/registry/src/
```
