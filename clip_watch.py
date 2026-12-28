#!/usr/bin/env python3
"""Event-driven Wayland clipboard watcher for Serpantinum yt-dlp Downloader.

Uses `wl-paste --watch` so CPU usage is zero while idle. Emits one JSON line
per clipboard change to stdout and cleans up its child process on SIGTERM.
"""

import json
import os
import shutil
import signal
import subprocess
import sys


def emit(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def run_emit_mode():
    try:
        data = sys.stdin.buffer.read(8192)
    except Exception:
        return 0
    if not data:
        return 0
    # Skip obvious binary payloads
    if b"\x00" in data:
        return 0
    text = data.decode("utf-8", errors="ignore").strip()
    if text:
        emit({"event": "clip", "text": text})
    return 0


def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "--emit":
        return run_emit_mode()

    wl_paste = shutil.which("wl-paste")
    if not wl_paste:
        emit({"event": "error", "code": "no_wl_paste"})
        return 0

    script = os.path.abspath(__file__)
    child = None

    def handle_term(_signum, _frame):
        if child and child.poll() is None:
            try:
                child.terminate()
                child.wait(timeout=1.5)
            except Exception:
                try:
                    child.kill()
                except Exception:
                    pass
        sys.exit(0)

    signal.signal(signal.SIGTERM, handle_term)
    signal.signal(signal.SIGINT, handle_term)

    try:
        child = subprocess.Popen(
            [
                wl_paste,
                "--no-newline",
                "--type",
                "text/plain",
                "--watch",
                sys.executable,
                script,
                "--emit",
            ],
            stdout=sys.stdout,
            stderr=subprocess.DEVNULL,
        )
        return child.wait()
    except Exception as exc:
        emit({"event": "error", "code": "watch_failed", "message": str(exc)})
        return 1


if __name__ == "__main__":
    sys.exit(main())
