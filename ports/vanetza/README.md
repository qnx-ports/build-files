# vanetza

QNX SDP 8.0 build files for [riebl/vanetza](https://github.com/riebl/vanetza), an open-source C++ implementation of the European ETSI C-ITS (Car2X / V2X) protocol suite (GeoNetworking, BTP, ASN.1 CAM/DENM, security).

Supported targets on QNX SDP 8.0:
- `nto-x86_64-o` (`x86_64`)
- `nto-aarch64-le` (`aarch64le`)

## Prerequisites

- QNX SDP 8.0 (`source ~/qnx800/qnxsdp-env.sh`)
- CMake >= 3.20 and GNU Make
- Boost >= 1.70 (`date_time`; optionally `program_options`) built with `gcc_nto<arch>_gpp` (`libstdc++`) and installed with CMake config files (`BoostConfig.cmake`) under `INSTALL_ROOT`
- Vanetza source including QNX 8.0 build support from [riebl/vanetza#342](https://github.com/riebl/vanetza/pull/342)

## Build & Install

```bash
source ~/qnx800/qnxsdp-env.sh

# Clone upstream Vanetza and fetch PR #342 (QNX 8.0 support) until merged
git clone https://github.com/riebl/vanetza.git vanetza
git -C vanetza fetch origin pull/342/head:qnx8-support
git -C vanetza checkout qnx8-support

# Build and install for both x86_64 and aarch64le (or a single target subdir)
QNX_PROJECT_ROOT="$(pwd)/vanetza" \
INSTALL_ROOT="$HOME/qnx-sysroot" \
JLEVEL="$(nproc)" \
make -C ports/vanetza install
```

### Build Options

- `PREFIX` (default: `usr/local`) — target prefix without leading slash: headers install to `$(INSTALL_ROOT)/$(PREFIX)/include`, libraries to `$(INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib`
- `BUILD_SHARED_LIBS` (default: `OFF`)
- `BUILD_TESTS` (default: `OFF`) — set `BUILD_TESTS=ON` to build native QNX `GTest_*` executables under `build/tests/`
- `VANETZA_WITH_OPENSSL` (default: `ON`)
- `VANETZA_WITH_GEOGRAPHICLIB` (default: `OFF`)

## Test Results

Tested on QNX OS 8.0.0 (`x86_64` QEMU KVM, `-DVANETZA_WITH_OPENSSL=ON -DVANETZA_WITH_GEOGRAPHICLIB=OFF`):
- All 16 static libraries (including `IoVector` in `libvanetza_net.a`), arch-independent headers (`$(PREFIX)/include/vanetza`), and `VanetzaConfig.cmake` built and installed cleanly for both `x86_64` and `aarch64le`.
- Native on-target GoogleTest suite: **116 / 117** suites passed; the sole failure (`GTest_CamFunctions`, `355.96 m` vs `300 m` tolerance over 105 km) reproduces identically on Ubuntu 24.04 Linux when `VANETZA_WITH_GEOGRAPHICLIB=OFF`.
