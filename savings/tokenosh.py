#!/usr/bin/env python3
# Tokenometro Native Savings Engine — command executor + output compacter
# Repo:    https://github.com/eacp1991/tokenometro
# License: MIT
# Version: 0.1.0 (CP6 prototype)
#
# Receives the original command (base64-encoded as argv[1]), runs it via
# /bin/bash -lc, captures stdout/stderr/exit, and compacts large outputs
# deterministically before printing.
#
# Token savings come from honest compaction, not from pretending to have read
# everything. The compact output explicitly shows what was kept and what was
# dropped, so the assistant downstream knows what it can trust.
#
# Stdlib only. No remote calls. No additional file reads. Exit code preserved.

import base64
import os
import subprocess
import sys

VERSION = "0.1.0"

DEFAULT_MAX_LINES = 200
DEFAULT_HEAD_LINES = 80
DEFAULT_TAIL_LINES = 40
DEFAULT_MAX_BYTES = 120_000


def env_int(name, default):
    val = os.environ.get(name, "")
    if not val:
        return default
    try:
        return max(1, int(val))
    except ValueError:
        return default


def compact_output(text):
    if text is None:
        return ""

    max_lines = env_int("TOKENOMETRO_NATIVE_MAX_LINES", DEFAULT_MAX_LINES)
    head_lines = env_int("TOKENOMETRO_NATIVE_HEAD_LINES", DEFAULT_HEAD_LINES)
    tail_lines = env_int("TOKENOMETRO_NATIVE_TAIL_LINES", DEFAULT_TAIL_LINES)
    max_bytes = env_int("TOKENOMETRO_NATIVE_MAX_BYTES", DEFAULT_MAX_BYTES)

    total_bytes = len(text.encode("utf-8", errors="replace"))
    lines = text.splitlines(keepends=False)
    total_lines = len(lines)

    if total_lines <= max_lines and total_bytes <= max_bytes:
        return text

    head_lines = min(head_lines, total_lines)
    tail_lines = min(tail_lines, max(0, total_lines - head_lines))
    dropped = total_lines - head_lines - tail_lines

    parts = [
        f"[tokenometro v{VERSION}: output compacted]",
        f"[total_lines={total_lines} total_bytes={total_bytes} "
        f"kept_head={head_lines} kept_tail={tail_lines} dropped={dropped}]",
        "",
    ]

    parts.extend(lines[:head_lines])

    if dropped > 0:
        parts.append(f"... [{dropped} lines omitted] ...")

    if tail_lines > 0:
        parts.extend(lines[-tail_lines:])

    parts.append("")
    parts.append(
        f"[tokenometro: rerun with TOKENOMETRO_NATIVE_MAX_LINES={total_lines}"
        f" to disable compaction]"
    )

    return "\n".join(parts) + "\n"


def main():
    if len(sys.argv) < 2:
        sys.stderr.write("tokenosh.py: missing base64-encoded command argument\n")
        sys.exit(2)

    try:
        cmd = base64.b64decode(sys.argv[1]).decode("utf-8")
    except Exception as e:
        sys.stderr.write(f"tokenosh.py: failed to decode command: {e}\n")
        sys.exit(2)

    result = subprocess.run(
        ["/bin/bash", "-lc", cmd],
        capture_output=True,
        text=True,
    )

    compacted_stdout = compact_output(result.stdout)
    sys.stdout.write(compacted_stdout)

    if result.stderr:
        sys.stderr.write("\n[tokenometro stderr]\n")
        sys.stderr.write(result.stderr)

    sys.exit(result.returncode)


if __name__ == "__main__":
    main()
