#!/usr/bin/env python3
"""Copy the libfuse files QFuse uses from a libfuse checkout into QFuse's cache.

    copy-libfuse.py LIBFUSE_ROOT QFUSE_ROOT

QFuse's upstream.lock.json lists the files and a SHA-256 for each. A file that
does not match stops the build, so nothing is downloaded and nothing unpinned
is compiled.
"""
import hashlib
import json
from pathlib import Path
import shutil
import sys

libfuse, qfuse = Path(sys.argv[1]), Path(sys.argv[2])
if not libfuse.is_dir():
    sys.exit(f'No libfuse checkout at {libfuse}: see the README, or set LIBFUSE_ROOT')
lock = json.loads((qfuse / 'upstream.lock.json').read_text())
for name, expected in lock['files'].items():
    source = libfuse / name
    if not source.is_file() or hashlib.sha256(source.read_bytes()).hexdigest() != expected:
        sys.exit(f'{source} is not the file QFuse pins ({lock["tag"]})')
    dest = qfuse / '.cache/libfuse' / name
    dest.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, dest)
print(f'Copied {len(lock["files"])} pinned libfuse files ({lock["tag"]}) from {libfuse}')
