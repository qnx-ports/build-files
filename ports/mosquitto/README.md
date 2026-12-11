# Mosquitto [![Build](https://github.com/qnx-ports/build-files/actions/workflows/mosquitto.yml/badge.svg)](https://github.com/qnx-ports/build-files/actions/workflows/mosquitto.yml)

**NOTE**: QNX ports are only supported from a Linux host operating system

This port builds upstream [Eclipse Mosquitto](https://github.com/eclipse-mosquitto/mosquitto) 2.1.x
(tested with v2.1.4 on QNX SDP 8.0, x86_64 and aarch64le). The small QNX changes it needs are in
`patches/` and are applied to the source tree by the build (a tree that already has them is left alone):

- `0001-broker-use-poll-mux-on-qnx.patch`: the broker uses its `poll()` multiplexer on QNX.
- `0002-db_dump-include-arpa-inet-for-ntohl.patch`: `mosquitto_db_dump` includes `<arpa/inet.h>` for `ntohl()`
  (also offered upstream).
- `0003-broker-never-pass-null-to-printf-s.patch`: the broker never passes a NULL string to a `%s` in its log
  messages (bridges, PROXY protocol clients, a will with an empty topic, anonymous `$CONTROL` users). glibc prints
  `(null)` there; QNX's C library faults, so the broker crashed in these cases. Also offered upstream.

Mosquitto 2.1 requires cJSON, so build the [cJSON port](../cJSON) first. With `BUILD_TESTING=ON` the
[cunit](../cunit) and [googletest](../googletest) ports are needed as well.

Use `$(nproc)` instead of `4` after `JLEVEL=` and `-j` if you want to use the maximum number of cores to build this project.
32GB of RAM is recommended for using `JLEVEL=$(nproc)` or `-j$(nproc)`.

# Compile the port for QNX in a Docker container

Pre-requisite: Install Docker on Ubuntu https://docs.docker.com/engine/install/ubuntu/
```bash
# Create a workspace
mkdir -p ~/qnx_workspace && cd ~/qnx_workspace
git clone https://github.com/qnx-ports/build-files.git

# Build the Docker image and create a container
cd build-files/docker
./docker-build-qnx-image.sh
./docker-create-container.sh

# source qnxsdp-env.sh in
source ~/qnx800/qnxsdp-env.sh

# Clone mosquitto and its dependencies
cd ~/qnx_workspace
git clone -b v2.1.4 https://github.com/eclipse-mosquitto/mosquitto.git
git clone https://github.com/qnx-ports/cJSON.git
git clone -b v2.1-3 https://github.com/jacklicn/CUnit.git
git clone https://github.com/qnx-ports/googletest.git

# Build the dependencies, then mosquitto
QNX_PROJECT_ROOT="$(pwd)/cJSON" make -C build-files/ports/cJSON install -j4
QNX_PROJECT_ROOT="$(pwd)/CUnit" make -C build-files/ports/cunit install -j4
BUILD_TESTING=OFF QNX_PROJECT_ROOT="$(pwd)/googletest" make -C build-files/ports/googletest install -j4
BUILD_TESTING=ON QNX_PROJECT_ROOT="$(pwd)/mosquitto" make -C build-files/ports/mosquitto install -j4
```

# Compile the port for QNX on Ubuntu host

```bash
# Clone the repos
git clone https://github.com/qnx-ports/build-files.git
git clone -b v2.1.4 https://github.com/eclipse-mosquitto/mosquitto.git
git clone https://github.com/qnx-ports/cJSON.git

# source qnxsdp-env.sh
source ~/qnx800/qnxsdp-env.sh

# Build (add the cunit and googletest ports as above for BUILD_TESTING=ON)
QNX_PROJECT_ROOT="$(pwd)/cJSON" make -C build-files/ports/cJSON install -j4
QNX_PROJECT_ROOT="$(pwd)/mosquitto" make -C build-files/ports/mosquitto install -j4
```

The broker is installed to `$QNX_TARGET/<cpu>/usr/local/sbin/mosquitto`, the clients
(`mosquitto_pub`, `mosquitto_sub`, `mosquitto_rr`, `mosquitto_ctrl`, `mosquitto_passwd`) to
`$QNX_TARGET/<cpu>/usr/local/bin` and `libmosquitto`/`libmosquittopp` to `$QNX_TARGET/<cpu>/usr/local/lib`.

# Run it on the target

```bash
TARGET_HOST=<target-ip-address-or-hostname>
CPU=x86_64   # or aarch64le

scp $QNX_TARGET/$CPU/usr/local/sbin/mosquitto $QNX_TARGET/$CPU/usr/local/bin/mosquitto_{pub,sub} qnxuser@$TARGET_HOST:/data/home/qnxuser/
scp $QNX_TARGET/$CPU/usr/local/lib/libmosquitto.so* $QNX_TARGET/$CPU/usr/local/lib/libcjson.so* qnxuser@$TARGET_HOST:/data/home/qnxuser/

# on the target
cd /data/home/qnxuser && export LD_LIBRARY_PATH=$PWD:$LD_LIBRARY_PATH
printf 'listener 1883 127.0.0.1\nallow_anonymous true\n' > m.conf
./mosquitto -c m.conf &
./mosquitto_sub -h 127.0.0.1 -t qnx/test -C 1 &
./mosquitto_pub -h 127.0.0.1 -t qnx/test -m "hello from QNX"
```

# How to run the upstream tests

With `BUILD_TESTING=ON`, Mosquitto 2.1 registers its test suite (CUnit unit tests and the Python 3
broker, client and library tests) with CTest in the build tree, `nto-<cpu>/build`.
`ctest -N -V` there lists the exact command of every test. Run those commands on the target against
the broker and clients from this build. On QNX SDP 8.0, `mkqnximage --python=yes` adds Python 3 to
the target image.

[asiyetajwa/mosquitto-for-qnx](https://github.com/asiyetajwa/mosquitto-for-qnx) has a script that
turns that CTest list into one shell script for the target (`scripts/make-target-suite.py`).
