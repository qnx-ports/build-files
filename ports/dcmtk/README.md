# DCMTK port recipe

The package contains static libraries, public headers, command line tools,
data files and the upstream copyright notice. It builds the image, network,
encryption, archive and worklist modules along with their core libraries.
It uses OpenSSL from the QNX target kit, the pinned DCMTK release and the
checked probe answers in `cmake/qnx-tryrun-answers.cmake`.

The top Makefile, shared `common.mk`, toolchain file and CPU folders follow
Brotli, zlib and Google Benchmark in the QNX ports collection.
[Brotli](https://github.com/qnx-ports/build-files/tree/main/ports/brotli),
[zlib](https://github.com/qnx-ports/build-files/tree/main/ports/zlib),
[Google Benchmark](https://github.com/qnx-ports/build-files/tree/main/ports/benchmark).

The recipe fetches the source into `QNX_PROJECT_ROOT` for each CPU by
default. It checks the release tag and exact commit before it applies the
local patches. The source pin and local patches follow the layout of the
[METIS port](https://github.com/qnx-ports/build-files/tree/main/ports/METIS)
and the [Boost port](https://github.com/qnx-ports/build-files/tree/main/ports/boost).

Run from the port folder in WSL [Linux on Windows]. Install Git, Make,
CMake, Ninja and the QNX 8 kit. Keep the work folder on the Linux disk.

```bash
source ~/qnx800/qnxsdp-env.sh
work=$HOME/.cache/dcmtk-qnx-port
make CPULIST='x86_64 aarch64' \
    WORK_ROOT="$work" INSTALL_ROOT_nto="$work/stage" USE_INSTALL_ROOT=1 package
```

Use `all` to build the port or `install` to stage it. The `package` target
runs the CMake install and packs the files it installed. Set `CPULIST` to
one CPU to build only that target. Set `JLEVEL` to choose the number of
build jobs.

The files for each CPU go under `$work/stage/<CPU directory>/usr/local`.
The CPU directories are `x86_64` and `aarch64le`. Find both archives in
`$work/packages/`. Each archive records its target and source revision in
`BUILD-INFO`. Extract the archive for your target into a folder you own.
Set the dictionary path from that folder before using the tools.

```sh
export DCMDICTPATH="$PWD/share/dcmtk-3.7.1/dicom.dic"
bin/dcmdump input.dcm
```
