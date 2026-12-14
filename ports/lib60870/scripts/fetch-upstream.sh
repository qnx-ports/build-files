#!/usr/bin/env bash
set -euo pipefail
port=$(cd "$(dirname "$0")/.." && pwd -P)
dest=${1:?Pass the source folder as the first argument}
url=https://github.com/mz-automation/lib60870
tag=v2.4.1
commit=7a388e3e133999e1ca77ba7521d55d074b7cd2bc
if [[ ! -d "$dest/.git" ]]; then
    mkdir -p "$(dirname "$dest")"
    git -c advice.detachedHead=false clone --depth 1 --branch "$tag" "$url" "$dest"
fi
cd "$dest"
[[ $(git rev-parse HEAD) == "$commit" && $(git rev-parse "$tag^{commit}") == "$commit" ]] || {
    echo "Unexpected source revision, expected $tag at $commit" >&2
    exit 1
}
export LC_ALL=C
shopt -s nullglob
for patch in "$port"/patches/*.patch; do
    if git apply --reverse --check "$patch" 2>/dev/null; then
        continue
    fi
    git apply --check "$patch"
    git apply "$patch"
done
echo "$tag at $commit"
