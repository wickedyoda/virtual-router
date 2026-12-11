#!/usr/bin/env python3
"""Repository checks that the shell and Docker linters cannot do.

Validates every data file in the tree (JSON, CSV/TSV, YAML), the shell scripts'
shebangs and executable bits, and that no firmware-sized binary has crept into
git. Runs in CI and locally: `python3 tools/check_repo.py`.
"""
from __future__ import annotations

import csv
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKIP_DIRS = {".git", "node_modules", "firmware/extracted", ".venv"}
MAX_TRACKED_BYTES = 5 * 1024 * 1024

failures: list[str] = []
notes: list[str] = []


def tracked_files() -> list[str]:
    try:
        out = subprocess.run(
            ["git", "-C", ROOT, "ls-files", "-z"],
            check=True, capture_output=True,
        ).stdout.decode()
        return [f for f in out.split("\0") if f]
    except (subprocess.CalledProcessError, FileNotFoundError):
        return [
            os.path.relpath(os.path.join(d, f), ROOT)
            for d, _, fs in os.walk(ROOT)
            if not any(part in SKIP_DIRS for part in d.split(os.sep))
            for f in fs
        ]


def check_json(path: str) -> None:
    try:
        with open(os.path.join(ROOT, path), "rb") as fh:
            json.load(fh)
    except Exception as exc:  # noqa: BLE001 - reported, not raised
        failures.append(f"{path}: invalid JSON ({exc})")


def check_csv(path: str, delimiter: str) -> None:
    with open(os.path.join(ROOT, path), newline="", encoding="utf-8") as fh:
        rows = list(csv.reader(fh, delimiter=delimiter))
    if not rows:
        failures.append(f"{path}: empty table")
        return
    width = len(rows[0])
    for n, row in enumerate(rows[1:], start=2):
        if len(row) != width:
            failures.append(
                f"{path}: line {n} has {len(row)} fields, header has {width}"
            )


def check_yaml(path: str) -> None:
    try:
        import yaml  # noqa: PLC0415 - optional dependency
    except ImportError:
        notes.append(f"{path}: PyYAML absent, YAML not parsed")
        return
    try:
        with open(os.path.join(ROOT, path), encoding="utf-8") as fh:
            list(yaml.safe_load_all(fh))
    except Exception as exc:  # noqa: BLE001
        failures.append(f"{path}: invalid YAML ({exc})")


def check_script(path: str) -> None:
    full = os.path.join(ROOT, path)
    if not os.access(full, os.X_OK):
        failures.append(f"{path}: not executable (chmod +x)")
    with open(full, "rb") as fh:
        head = fh.readline()
        data = head + fh.read(4096)
    if not head.startswith(b"#!"):
        failures.append(f"{path}: missing shebang")
    if b"\r\n" in data:
        failures.append(f"{path}: CRLF line endings")
    if b"\t" in data and b"*.sh" in head:  # tabs are legal; just note them
        notes.append(f"{path}: contains tab indentation")


def main() -> int:
    files = tracked_files()
    for rel in files:
        full = os.path.join(ROOT, rel)
        if not os.path.isfile(full):
            continue
        size = os.path.getsize(full)
        if size > MAX_TRACKED_BYTES:
            failures.append(f"{rel}: {size} bytes tracked (limit {MAX_TRACKED_BYTES})")
        ext = os.path.splitext(rel)[1].lower()
        if ext == ".json":
            check_json(rel)
        elif ext in (".yml", ".yaml"):
            check_yaml(rel)
        elif ext == ".csv":
            check_csv(rel, ",")
        elif ext == ".tsv":
            check_csv(rel, "\t")
        elif ext == ".sh":
            check_script(rel)

    print(f"checked {len(files)} tracked files")
    for note in notes:
        print(f"note: {note}")
    if failures:
        print()
        for failure in failures:
            print(f"FAIL: {failure}")
        return 1
    print("all repository checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
