#!/bin/bash
# Apply the QNX changes to a clean checkout of sonos/tract v0.23.11.
# usage: prepare.sh <path to tract checkout>
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
cd "${1:?usage: prepare.sh <path to tract checkout>}"

if [ -e third_party/memmap2 ]; then
    echo "already prepared: $PWD"
    exit 0
fi

# tract: use the patched memmap2 below, and pin dependency releases that know QNX 8.0
git apply --check "$here/tract-0.23.11-qnx.patch"

# memmap2 0.9.12: QNX has posix_madvise() but no madvise()
crate=memmap2-0.9.12
sha256=6b0ca1155a9ecc25aa12e8313a119f32edf0255fea2f44839c4ac0a12b2ac157
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -sSfL --retry 3 -o "$tmp/$crate.crate" "https://static.crates.io/crates/memmap2/$crate.crate"
echo "$sha256  $tmp/$crate.crate" | sha256sum -c -
tar -xzf "$tmp/$crate.crate" -C "$tmp"
patch -p1 -d "$tmp/$crate" < "$here/$crate-qnx.patch"

git apply "$here/tract-0.23.11-qnx.patch"
mkdir -p third_party
mv "$tmp/$crate" third_party/memmap2
echo "prepared: $PWD"
