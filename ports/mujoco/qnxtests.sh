#!/bin/sh
# Run MuJoCo's unit tests on a QNX target and print pass/fail counts.
#
# This script's directory is <prefix>/bin/mujoco_tests, as installed by the port's Makefile
# with BUILD_TESTING=ON (see README.md, "How to run tests"):
#   *_test               the test programs
#   lib/                 copy libmujoco.so* here, or have it on LD_LIBRARY_PATH
#   lib/mujoco_plugin/   MuJoCo's plugin libraries
#   lib/package_uri/     libpackage_uri.so, the package:// resource provider; as upstream's
#                        CMake does, package_uri_test runs with MUJOCO_PLUGIN_DIR set to it
#   test/  model/        the test/ and model/ directories of the MuJoCo source tree
#
# Benchmark and performance targets (*_benchmark_test, *_performance_test) are skipped:
# this script reports pass/fail only, never timings.
# A program that exits 0 without running a single test counts as failed: an object file left
# empty by an interrupted build links without an error and gives exactly that.
# Uses shell built-ins only, so it runs on minimal images without sed or grep.

set -f                      # no globbing when splitting gtest output lines below
case "$0" in */*) cd "${0%/*}" || exit 2 ;; esac
ROOT=$(pwd)
export LD_LIBRARY_PATH="$ROOT/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export TEST_SRCDIR="$ROOT"                       # test/fixture.cc finds test/ and model/ here
mkdir -p "$ROOT/results"

bins_ok=0; bins_bad=0; cases_ok=0; cases_bad=0; cases_skip=0; skipped=0; failed=""
cd "$ROOT/test" || { echo "missing $ROOT/test (MuJoCo's test/ directory)"; exit 2; }

set +f
for t in "$ROOT"/*_test; do
    set -f
    [ -x "$t" ] || continue
    name=${t##*/}
    case "$name" in *_benchmark_test|*_performance_test) skipped=$((skipped + 1)); set +f; continue ;; esac
    log="$ROOT/results/$name.log"
    plugins="$ROOT/lib/mujoco_plugin"
    case "$name" in package_uri_test) plugins="$ROOT/lib/package_uri" ;; esac
    MUJOCO_PLUGIN_DIR="$plugins" "$t" --gtest_output="xml:$ROOT/results/$name.xml" > "$log" 2>&1
    rc=$?
    p=0; f=0; s=0
    while IFS= read -r line; do
        case "$line" in
            "[  PASSED  ] "*)                set -- $line; p=$4 ;;
            "[  FAILED  ] "*"listed below"*) set -- $line; f=$4 ;;
            "[  SKIPPED ] "*"listed below"*) set -- $line; s=$4 ;;
        esac
    done < "$log"
    cases_ok=$((cases_ok + p)); cases_bad=$((cases_bad + f)); cases_skip=$((cases_skip + s))
    if [ "$rc" -eq 0 ] && [ $((p + f + s)) -eq 0 ]; then
        bins_bad=$((bins_bad + 1)); failed="$failed $name"
        echo "FAIL $name (no tests ran: the program contains no test cases; rebuild it)"
    elif [ "$rc" -eq 0 ]; then
        extra=""; [ "$s" -gt 0 ] && extra=", $s skipped"
        bins_ok=$((bins_ok + 1)); echo "PASS $name ($p cases$extra)"
    else
        bins_bad=$((bins_bad + 1)); failed="$failed $name"
        echo "FAIL $name (exit $rc; $p passed, $f failed; see results/$name.log)"
    fi
    set +f
done
set -f

echo
echo "test binaries: $bins_ok passed, $bins_bad failed ($skipped benchmark/performance targets not run)"
echo "test cases:    $cases_ok passed, $cases_bad failed, $cases_skip skipped"
[ -n "$failed" ] && echo "failed binaries:$failed"
[ "$bins_bad" -eq 0 ]
