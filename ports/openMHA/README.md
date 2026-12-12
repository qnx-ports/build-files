# openMHA

**NOTE**: QNX ports are only supported from a Linux host operating system

[openMHA](https://github.com/HoerTech-gGmbH/openMHA) (open Master Hearing Aid) is a development and evaluation platform for real-time hearing-aid signal processing. It provides more than 100 plugins (filter banks, dynamic compression, beamforming, feedback cancellation, noise reduction) that are put together into a processing chain at run time. It is a research platform, not a medical device.

On QNX, openMHA plays and records through io-snd with its ALSA io plugin (`MHAIOalsa`), using QNX's ALSA-compatible `libasound`. QNX support is added by a `--platform=QNX` option in openMHA's `configure`. Until it is merged upstream ([HoerTech-gGmbH/openMHA](https://github.com/HoerTech-gGmbH/openMHA)), build from commit `c2c7502` of [usv240/openMHA](https://github.com/usv240/openMHA/tree/c2c7502fb1c1930af8283ede8b4d735a447d9079), the head of its `qnx-build` branch and the code offered upstream as [HoerTech-gGmbH/openMHA#76](https://github.com/HoerTech-gGmbH/openMHA/pull/76).

Tested with QNX SDP 8.0. This port builds both variants, x86_64 and aarch64le, one after the other in the same openMHA clone (`make install check`, no `CPULIST`). The x86_64 build was run on QNX 8.0 in QEMU (the `00-gain` example below, and 113 of 113 libopenmha unit tests). The aarch64le build was run on QNX 8.0 on QEMU's `virt` board (Cortex-A76), built outside this port from the same changes: its unit tests pass once one overlapadd test allows for fused multiply-add rounding ([HoerTech-gGmbH/openMHA#77](https://github.com/HoerTech-gGmbH/openMHA/pull/77)), which this branch does not have yet.

Use `$(nproc)` instead of `4` after `JLEVEL=` if you want to use the maximum number of cores to build this project.

You can optionally set up a staging area folder (e.g. /tmp/staging) for <staging-install-folder> using `USE_INSTALL_ROOT=true` and INSTALL_ROOT_nto to <staging-install-folder> in the `make` commands below.

## Dependencies

- `libsndfile` (required): build [ports/libsndfile](../libsndfile) first.
- `googletest` (only for `make check`): build [ports/googletest](../googletest).

openMHA builds its other dependencies (FFTW 2, asio and two small libraries) from its own `external_libs` directory.

# Compile the port for QNX on Ubuntu host

```bash
# Clone the repos
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git
git clone -b 1.2.2 https://github.com/libsndfile/libsndfile.git
git clone https://github.com/usv240/openMHA.git
git -C openMHA checkout c2c7502fb1c1930af8283ede8b4d735a447d9079

# source qnxsdp-env.sh
source ~/qnx800/qnxsdp-env.sh

# Build libsndfile, then openMHA (x86_64 only; drop CPULIST to build every variant,
# or use CPULIST=aarch64 for aarch64le)
QNX_PROJECT_ROOT="$(pwd)/libsndfile" make -C build-files/ports/libsndfile install JLEVEL=4 CPULIST=x86_64
make -C build-files/ports/openMHA install JLEVEL=4 CPULIST=x86_64
```

To build libopenmha's unit tests as well, build `ports/googletest` and run `make -C build-files/ports/openMHA check JLEVEL=4 CPULIST=x86_64`. This installs `bin/openmha-libmha-tests`. The runner looks for libopenmha at the relative path `<cpu>-QNX-gcc/libopenmha.so`, as openMHA's build links it, so on the target run it from a directory that has that link:

```bash
cd ~/openmha && mkdir -p x86_64-QNX-gcc && ln -sf $PWD/lib/libopenmha.so x86_64-QNX-gcc/
LD_LIBRARY_PATH=$PWD/lib ./bin/openmha-libmha-tests
```

## What is installed

Under `$INSTALL_ROOT_nto/<cpu>/usr/local`:

- `bin/mha`: the openMHA command-line host.
- `bin/analysemhaplugin`: prints a plugin's configuration variables.
- `lib/libopenmha.so`
- `lib/openmha/*.so`: the plugins, including `MHAIOalsa.so`.

# Running on the target

Copy the files and the libsndfile library to the target:

```bash
export TARGET_HOST=<target-ip-address-or-hostname>
CPU=x86_64   # or aarch64le
D=$QNX_TARGET/$CPU/usr/local

ssh qnxuser@$TARGET_HOST mkdir -p openmha/bin openmha/lib/openmha
scp $D/bin/mha $D/bin/analysemhaplugin qnxuser@$TARGET_HOST:~/openmha/bin/
scp $D/lib/libopenmha.so $D/lib/libsndfile.so* qnxuser@$TARGET_HOST:~/openmha/lib/
scp $D/lib/openmha/*.so qnxuser@$TARGET_HOST:~/openmha/lib/openmha/
scp -r ~/qnx_workspace/openMHA/examples/00-gain qnxuser@$TARGET_HOST:~/openmha/
```

On the target, this runs openMHA's first example: a gain of -10 dB on the left channel and +10 dB on the right, applied to a WAV file. It writes `1speaker_diffNoise_2ch_OUT.wav`.

```bash
cd ~/openmha
export LD_LIBRARY_PATH=$PWD/lib:$LD_LIBRARY_PATH
export MHA_LIBRARY_PATH=$PWD/lib/openmha
cd 00-gain && ../bin/mha "?read:gain_getting_started.cfg" cmd=start cmd=quit
```

For live audio, start io-snd with a sound driver. Then set `iolib = MHAIOalsa`, `io.in.device = default` and `io.out.device = default` (or a device such as `pcmC0D0p`). [openmha-qnx](https://github.com/usv240/openmha-qnx) has a complete QEMU setup with io-snd, the virtio-snd driver and a hearing-aid chain.
