# DynamixelSDK (C)

[ROBOTIS DynamixelSDK](https://github.com/ROBOTIS-GIT/DynamixelSDK), the C library for Dynamixel servos (Protocol
1.0 and 2.0: ping, read/write, sync and bulk read/write). Dynamixel servos drive many research and hobby arms,
including the Koch and ALOHA arms used with Hugging Face LeRobot.

Tested on QNX 8.0 (SDP 8.0, patchset 8.0.6), x86_64 in QEMU; also builds for aarch64le. The patch adds a QNX serial
port handler (`port_handler_qnx.c`, POSIX termios: QNX's `speed_t` is the numeric baud rate, so every Dynamixel rate
is set with `cfsetispeed`/`cfsetospeed`, with no custom-baud ioctl; packet timeouts use `CLOCK_MONOTONIC`), QNX
branches in the platform switches, and a QNX case in `c/CMakeLists.txt` (which also skips `-lrt`: on QNX
`clock_gettime` is in libc).

## Compile DynamixelSDK for QNX 8.0 on a Linux host

```bash
source ~/qnx800/qnxsdp-env.sh
# Clone the repository and check out the tested release
git clone https://github.com/ROBOTIS-GIT/DynamixelSDK
cd DynamixelSDK
git checkout 4.1.0
# Apply patch
patch -p1 < 0001-qnx-port.patch
# Build the C library with CMake (for a Raspberry Pi: aarch64le and gcc_ntoaarch64le)
cmake -S c -B build-qnx -DCMAKE_SYSTEM_NAME=QNX -DCMAKE_SYSTEM_PROCESSOR=x86_64 \
  -DCMAKE_C_COMPILER=qcc -DCMAKE_C_COMPILER_TARGET=gcc_ntox86_64
cmake --build build-qnx
# libdxl_c.so (soname libdxl_c.so.2) should be linked to ldqnx
file -L build-qnx/libdxl_c.so
```

## Test on the target

`dxl_qnx_test.c` pings IDs 1..N, reads each servo's Present Position, then does one Sync Read of all of them:

```bash
qcc -Vgcc_ntox86_64 -O2 -Ic/include/dynamixel_sdk dxl_qnx_test.c -o dxl_qnx_test -Lbuild-qnx -ldxl_c
# copy dxl_qnx_test and build-qnx/libdxl_c.so.2 to the target, then, e.g. with a U2D2 on USB (devc-serusb):
LD_LIBRARY_PATH=. ./dxl_qnx_test /dev/serusb1 1000000 9
```

Tested without hardware: the serial device was a QNX pseudo-terminal (`/dev/ttyp0`) whose master side was bridged
over TCP to an emulated bus of nine X-series servos (an independent Protocol 2.0 implementation). Result on QNX 8.0
x86_64:

```
id 1: model 1020, present position 2048
...
id 9: model 1020, present position 2331
9/9 servos answered a ping, 9/9 single reads, 9/9 in one Sync Read
```

Not tested: a real U2D2 (FTDI) on QNX's USB serial driver.
