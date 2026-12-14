#!/usr/bin/env bash
set -euo pipefail

# Checks that ports/mcap/common.mk finds LZ4 and Zstd for every supported
# dependency layout, on a Linux host without a QNX SDP:
#
#   layouts : buildfiles - lz4 + zstd installed by qnx-ports/build-files'
#                          ports/lz4 (CMake, shared) and ports/zstd (zstd's own
#                          lib/Makefile via build-hooks; headers land outside
#                          $CPUVARDIR)
#             static     - static liblz4.a + libzstd.a and all their headers
#                          staged together in <root>/$CPUVARDIR/usr/local
#   modes   : default    - INSTALL_ROOT is $QNX_TARGET
#             staging    - USE_INSTALL_ROOT=true INSTALL_ROOT_nto=<stage>
#
# Real lz4/zstd are built for the host with the same install commands the
# build-files ports use. The port's own make recipe then runs unchanged, except
# that a stub stands in for the SDP's qconfig.mk/qmacros.mk/qtargets.mk and a
# cmake shim swaps qnx.nto.toolchain.cmake for a wrapper that includes it and
# only replaces qcc/q++ with the host compiler, so CMAKE_FIND_ROOT_PATH and the
# ONLY find modes are exactly what common.mk and the toolchain produce.
#
# Usage: ports/mcap/tests/test_dep_layouts.sh
#   MCAP_SRC=<foxglove/mcap checkout>
#     (default: ../../third_party/mcap from the port, or ../../../mcap, which is
#     the mcap clone next to build-files)
#   LZ4_SRC=<lz4 checkout> ZSTD_SRC=<zstd checkout>  (default: clone pinned tags)
#   KEEP_WORK=1 keeps the temporary workspace for inspection.

PORT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LZ4_TAG="v1.10.0"
ZSTD_TAG="v1.5.6"
JOBS="${JOBS:-$(nproc)}"

if [ -z "${MCAP_SRC:-}" ]; then
  for candidate in "${PORT_DIR}/../../third_party/mcap" "${PORT_DIR}/../../../mcap"; do
    if [ -f "${candidate}/cpp/mcap/include/mcap/writer.hpp" ]; then
      MCAP_SRC="$(cd "${candidate}" && pwd)"
      break
    fi
  done
fi
if [ ! -f "${MCAP_SRC:-}/cpp/mcap/include/mcap/writer.hpp" ]; then
  echo "ERROR: foxglove/mcap sources not found; run scripts/fetch_mcap.sh or set MCAP_SRC." >&2
  exit 1
fi

for tool in cmake make gcc g++ git readelf rsync; do
  command -v "${tool}" >/dev/null 2>&1 || { echo "ERROR: ${tool} is required" >&2; exit 1; }
done

case "$(uname -m)" in
  x86_64)  CPU="x86_64";  CPUVARDIR="x86_64";    VARIANT="nto-x86_64-o" ;;
  aarch64) CPU="aarch64"; CPUVARDIR="aarch64le"; VARIANT="nto-aarch64-le" ;;
  *) echo "ERROR: unsupported host CPU $(uname -m)" >&2; exit 1 ;;
esac

WORK="$(mktemp -d "${TMPDIR:-/tmp}/mcap-dep-layouts.XXXXXX")"
cleanup() {
  local rc=$?
  # The dependency builds log to ${WORK}; show them before the workspace is removed,
  # or a failed lz4/zstd build would exit with no output at all.
  if [ "${rc}" -ne 0 ]; then
    for f in "${WORK}"/*.log; do
      [ -f "${f}" ] || continue
      echo "--- last lines of ${f##*/} ---" >&2
      tail -n 20 "${f}" >&2
    done
  fi
  if [ "${KEEP_WORK:-0}" = "1" ]; then
    echo "Workspace kept at ${WORK}"
  else
    rm -rf "${WORK}"
  fi
}
trap cleanup EXIT

log() { echo "[test_dep_layouts] $*"; }

# --- dependency sources -------------------------------------------------------
if [ -z "${LZ4_SRC:-}" ]; then
  LZ4_SRC="${WORK}/src/lz4"
  git clone -q --depth 1 --branch "${LZ4_TAG}" https://github.com/lz4/lz4.git "${LZ4_SRC}"
fi
if [ -z "${ZSTD_SRC:-}" ]; then
  ZSTD_SRC="${WORK}/src/zstd"
  git clone -q --depth 1 --branch "${ZSTD_TAG}" https://github.com/facebook/zstd.git "${ZSTD_SRC}"
fi

# --- host builds of lz4 and zstd ----------------------------------------------
log "Building lz4 ${LZ4_TAG} (shared, ports/lz4 install dirs) and a static copy"
cmake -S "${LZ4_SRC}/build/cmake" -B "${WORK}/build/lz4-shared" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_LIBDIR="${CPUVARDIR}/usr/local/lib" \
  -DCMAKE_INSTALL_BINDIR="${CPUVARDIR}/usr/local/bin" \
  -DCMAKE_INSTALL_INCLUDEDIR="${CPUVARDIR}/usr/local/include" \
  -DWITH_STATIC_LIB=OFF -DWITH_SHARED_LIB=ON >"${WORK}/lz4-shared.log" 2>&1
cmake --build "${WORK}/build/lz4-shared" -j"${JOBS}" >>"${WORK}/lz4-shared.log" 2>&1
cmake -S "${LZ4_SRC}/build/cmake" -B "${WORK}/build/lz4-static" -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=OFF -DBUILD_STATIC_LIBS=ON -DLZ4_BUILD_CLI=OFF -DLZ4_BUILD_LEGACY_LZ4C=OFF \
  -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_INSTALL_INCLUDEDIR=include \
  -DCMAKE_INSTALL_PREFIX="${WORK}/build/lz4-static-install" >"${WORK}/lz4-static.log" 2>&1
cmake --build "${WORK}/build/lz4-static" -j"${JOBS}" >>"${WORK}/lz4-static.log" 2>&1
cmake --install "${WORK}/build/lz4-static" >>"${WORK}/lz4-static.log" 2>&1

# ports/zstd/build-hooks copies the source tree, then runs zstd's lib/Makefile
# with these exported variables.
log "Building zstd ${ZSTD_TAG} with zstd's lib/Makefile (ports/zstd build-hooks)"
ZSTD_BUILD="${WORK}/build/zstd"
mkdir -p "${ZSTD_BUILD}"
rsync -r --exclude=.git --exclude=.github --exclude=qnx "${ZSTD_SRC}/" "${ZSTD_BUILD}/"
make -C "${ZSTD_BUILD}/lib" -fMakefile -j"${JOBS}" lib-release >"${WORK}/zstd.log" 2>&1

install_buildfiles_deps() {
  local root="$1"
  cmake --install "${WORK}/build/lz4-shared" --prefix "${root}" >>"${WORK}/lz4-shared.log" 2>&1
  DESTDIR="${root}" PREFIX="/usr/local" EXEC_PREFIX="/${CPUVARDIR}//usr/local" \
    make -C "${ZSTD_BUILD}/lib" -fMakefile -j"${JOBS}" lib-release install >>"${WORK}/zstd.log" 2>&1
}

install_static_deps() {
  local root="$1"
  mkdir -p "${root}/${CPUVARDIR}/usr/local/include" "${root}/${CPUVARDIR}/usr/local/lib"
  cp -a "${WORK}/build/lz4-static-install/include/"* "${root}/${CPUVARDIR}/usr/local/include/"
  cp -a "${ZSTD_BUILD}/lib/zstd.h" "${ZSTD_BUILD}/lib/zstd_errors.h" "${ZSTD_BUILD}/lib/zdict.h" \
        "${root}/${CPUVARDIR}/usr/local/include/"
  cp -a "${WORK}/build/lz4-static-install/lib/liblz4.a" "${ZSTD_BUILD}/lib/libzstd.a" \
        "${root}/${CPUVARDIR}/usr/local/lib/"
}

# --- stand-ins for the SDP pieces the port's make recipe touches --------------
mkdir -p "${WORK}/qnxmk" "${WORK}/bin" "${WORK}/qnx_host"
cat >"${WORK}/qnxmk/qconfig.mk" <<EOF
# Only what ports/mcap/common.mk reads from the SDP's make framework.
MKFILES_ROOT := ${WORK}/qnxmk
OS := nto
CPU := ${CPU}
CPUVARDIR := ${CPUVARDIR}
INSTALL_ROOT_nto ?= \$(QNX_TARGET)
EOF
: >"${WORK}/qnxmk/qmacros.mk"
: >"${WORK}/qnxmk/qtargets.mk"

cat >"${WORK}/host.toolchain.cmake" <<'EOF'
# Cached so a re-run of cmake from the generated Makefiles still finds it.
if(DEFINED ENV{QNX_PORT_TOOLCHAIN})
  set(QNX_PORT_TOOLCHAIN "$ENV{QNX_PORT_TOOLCHAIN}" CACHE FILEPATH "Toolchain passed by common.mk")
endif()
include("${QNX_PORT_TOOLCHAIN}")
set(CMAKE_C_COMPILER gcc)
set(CMAKE_CXX_COMPILER g++)
# The fake QNX_TARGET has no libc to compile against. CMake also searches the
# sysroot as the last find root, so keep that root and drop only --sysroot.
list(APPEND CMAKE_FIND_ROOT_PATH "${CMAKE_SYSROOT}")
unset(CMAKE_SYSROOT)
EOF

REAL_CMAKE="$(command -v cmake)"
cat >"${WORK}/bin/cmake" <<EOF
#!/usr/bin/env bash
args=()
for a in "\$@"; do
  case "\${a}" in
    -DCMAKE_TOOLCHAIN_FILE=*)
      export QNX_PORT_TOOLCHAIN="\${a#-DCMAKE_TOOLCHAIN_FILE=}"
      args+=("-DCMAKE_TOOLCHAIN_FILE=${WORK}/host.toolchain.cmake") ;;
    *) args+=("\${a}") ;;
  esac
done
exec "${REAL_CMAKE}" "\${args[@]}"
EOF
chmod +x "${WORK}/bin/cmake"

# build-files workspace: the port copied into build-files/ports/mcap, and the
# mcap clone next to it without a Catch2 v2 header (the build-files default).
WS="${WORK}/ws"
mkdir -p "${WS}/build-files/ports"
rsync -a --exclude='nto-*/build' "${PORT_DIR}/" "${WS}/build-files/ports/mcap/"
ln -s "${MCAP_SRC}" "${WS}/mcap"

# --- run every layout x mode ----------------------------------------------------
FAILURES=()
SUMMARY=()

expect_log() {
  local label="$1" logfile="$2" pattern="$3"
  if grep -qF -- "${pattern}" "${logfile}"; then
    return 0
  fi
  echo "  FAIL ${label}: missing '${pattern}'"
  return 1
}

run_case() {
  local layout="$1" mode="$2"
  local case_dir="${WORK}/case-${layout}-${mode}"
  local qnx_target="${case_dir}/qnx_target"
  local install_root make_root_args=()
  mkdir -p "${qnx_target}"
  if [ "${mode}" = "staging" ]; then
    install_root="${case_dir}/stage"
    make_root_args=(USE_INSTALL_ROOT=true "INSTALL_ROOT_nto=${install_root}")
  else
    install_root="${qnx_target}"
  fi
  mkdir -p "${install_root}"

  if [ "${layout}" = "buildfiles" ]; then
    install_buildfiles_deps "${install_root}"
  else
    install_static_deps "${install_root}"
  fi

  local variant_dir="${WS}/build-files/ports/mcap/${VARIANT}"
  local logfile="${case_dir}/make.log"
  rm -rf "${variant_dir}/build"
  log "${layout}/${mode}: make -C build-files/ports/mcap/${VARIANT} install ${make_root_args[*]:-}"
  local rc=0
  PATH="${WORK}/bin:${PATH}" QNX_TARGET="${qnx_target}" QNX_HOST="${WORK}/qnx_host" \
    make -C "${variant_dir}" install \
      "QCONFIG=${WORK}/qnxmk/qconfig.mk" \
      "QNX_PROJECT_ROOT=${WS}/mcap" \
      "JLEVEL=${JOBS}" \
      "${make_root_args[@]}" >"${logfile}" 2>&1 || rc=$?

  local ok=1 libdir="${install_root}/${CPUVARDIR}/usr/local/lib"
  local bindir="${install_root}/${CPUVARDIR}/usr/local/bin"
  grep -E '^-- qnx-mcap:' "${logfile}" | sed 's/^/    /' || true
  if [ "${rc}" -ne 0 ]; then
    echo "  FAIL ${layout}/${mode}: make exited ${rc}; last lines:"
    tail -n 25 "${logfile}" | sed 's/^/    /'
    ok=0
  fi
  expect_log "${layout}/${mode}" "${logfile}" "qnx-mcap: LZ4 compression ENABLED (${install_root}/" || ok=0
  expect_log "${layout}/${mode}" "${logfile}" "qnx-mcap: Zstd compression ENABLED (${install_root}/" || ok=0
  expect_log "${layout}/${mode}" "${logfile}" "Catch2 v2 header catch2/catch.hpp not found" || ok=0

  if [ "${rc}" -eq 0 ]; then
    if ! grep -q -- '-llz4' "${libdir}/pkgconfig/mcap.pc" || ! grep -q -- '-lzstd' "${libdir}/pkgconfig/mcap.pc"; then
      echo "  FAIL ${layout}/${mode}: mcap.pc lacks -llz4 -lzstd"; ok=0
    fi
    local needed
    needed="$(readelf -d "${bindir}/mcap_qnx_tests" | grep NEEDED || true)"
    if [ "${layout}" = "buildfiles" ]; then
      if ! grep -q 'liblz4.so' <<<"${needed}" || ! grep -q 'libzstd.so' <<<"${needed}"; then
        echo "  FAIL ${layout}/${mode}: mcap_qnx_tests should need the shared liblz4/libzstd"; ok=0
      fi
      if ! LD_LIBRARY_PATH="${libdir}" ldd "${bindir}/mcap_qnx_tests" | grep -q "${libdir}/libzstd.so"; then
        echo "  FAIL ${layout}/${mode}: libzstd.so did not resolve from ${libdir}"; ok=0
      fi
    elif grep -q -e 'liblz4.so' -e 'libzstd.so' <<<"${needed}"; then
      echo "  FAIL ${layout}/${mode}: static layout linked a shared liblz4/libzstd"; ok=0
    fi
    if ! LD_LIBRARY_PATH="${libdir}" "${bindir}/mcap_qnx_tests" >"${case_dir}/run.log" 2>&1; then
      echo "  FAIL ${layout}/${mode}: mcap_qnx_tests failed:"; tail -n 20 "${case_dir}/run.log" | sed 's/^/    /'; ok=0
    else
      expect_log "${layout}/${mode}" "${case_dir}/run.log" "LZ4         : enabled" || ok=0
      expect_log "${layout}/${mode}" "${case_dir}/run.log" "Zstd        : enabled" || ok=0
      grep -E 'Roundtrip \((LZ4|Zstd)' "${case_dir}/run.log" | sed 's/^/    /' || true
    fi
  fi

  if [ "${ok}" -eq 1 ]; then
    SUMMARY+=("PASS ${layout}/${mode}")
  else
    SUMMARY+=("FAIL ${layout}/${mode}")
    FAILURES+=("${layout}/${mode}")
  fi
}

for layout in buildfiles static; do
  for mode in default staging; do
    run_case "${layout}" "${mode}"
  done
done

echo
printf '%s\n' "${SUMMARY[@]}"
if [ "${#FAILURES[@]}" -ne 0 ]; then
  echo "[test_dep_layouts] FAILED: ${FAILURES[*]}"
  exit 1
fi
echo "[test_dep_layouts] All dependency layouts detected LZ4 + Zstd."
