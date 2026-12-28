#!/usr/bin/env python3
"""Structured yt-dlp download runner for Serpantinum yt-dlp Downloader.

Streams single-line JSON events (meta, progress, done, error) to stdout so QML
can display live progress without polling. On SIGTERM, terminates the entire
yt-dlp/ffmpeg process group cleanly.
"""

import argparse
import json
import os
import re
import shutil
import signal
import subprocess
import sys

ANSI_RE = re.compile(r"\x1b\[[0-9;?]*[ -/]*[@-~]")
PCT_RE = re.compile(r"(\d+(?:\.\d+)?)%")


def emit(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def clean_str(val):
    s = ANSI_RE.sub("", str(val or "")).strip()
    if s in ("NA", "N/A", "Unknown", "None", "~") or s.startswith("Unknown"):
        return ""
    return s


def build_video_format(quality):
    q = str(quality or "1080").lower()
    if q == "best":
        return "bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]/bv*+ba/b"
    if q in ("1080", "720", "480"):
        return (
            f"bv*[height<={q}][ext=mp4]+ba[ext=m4a]/"
            f"bv*[height<={q}]+ba/"
            f"b[height<={q}][ext=mp4]/"
            f"b[height<={q}]/b"
        )
    return "bv*[height<=1080][ext=mp4]+ba[ext=m4a]/bv*[height<=1080]+ba/b[height<=1080]/b"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--mode", choices=["video", "audio"], required=True)
    parser.add_argument("--dir", required=True)
    parser.add_argument("--quality", default="1080")
    parser.add_argument("--audio-format", default="mp3")
    parser.add_argument("--url", required=True)
    args = parser.parse_args()

    url = args.url.strip()
    if not (url.startswith("http://") or url.startswith("https://")):
        emit({"event": "error", "code": "invalid_url", "message": "Only http:// and https:// URLs are supported."})
        return 2

    ytdlp = shutil.which("yt-dlp")
    if not ytdlp:
        emit({"event": "error", "code": "no_ytdlp", "message": "yt-dlp is not installed."})
        return 127

    has_ffmpeg = shutil.which("ffmpeg") is not None
    if args.mode == "audio" and not has_ffmpeg:
        emit({"event": "error", "code": "no_ffmpeg", "message": "ffmpeg is required for audio conversion."})
        return 127

    out_dir = os.path.expanduser(args.dir.strip() or "~/Downloads")
    try:
        os.makedirs(out_dir, exist_ok=True)
    except OSError as exc:
        emit({"event": "error", "code": "dir_error", "message": f"Cannot create download folder: {exc.strerror or exc}"})
        return 1

    cmd = [
        ytdlp,
        "--no-playlist",
        "--no-color",
        "--newline",
        "--no-simulate",
        "--progress",
        "--progress-template",
        "download:YTDLP_PROG:%(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s|%(progress._total_bytes_str)s|%(progress._total_bytes_estimate_str)s",
        "--progress-template",
        "postprocess:YTDLP_PP:%(progress.status)s|%(progress.postprocessor)s",
        "--print",
        "before_dl:YTDLP_META:%(title)s",
        "--print",
        "after_move:YTDLP_FILE:%(filepath)s",
        "-P",
        out_dir,
        "-o",
        "%(title).120B [%(id)s].%(ext)s",
    ]

    if args.mode == "video":
        if has_ffmpeg:
            cmd += ["-f", build_video_format(args.quality), "--merge-output-format", "mp4"]
        else:
            q = args.quality if args.quality in ("1080", "720", "480") else ""
            if q:
                cmd += ["-f", f"b[height<={q}][ext=mp4]/b[height<={q}]/b"]
            else:
                cmd += ["-f", "b[ext=mp4]/b"]
    else:
        afmt = args.audio_format.lower()
        if afmt not in ("mp3", "opus", "m4a"):
            afmt = "mp3"
        cmd += ["-f", "bestaudio/best", "-x", "--audio-format", afmt, "--audio-quality", "0"]

    cmd += ["--", url]

    child = None
    cancelled = False

    def kill_child_group():
        if child and child.poll() is None:
            try:
                os.killpg(os.getpgid(child.pid), signal.SIGTERM)
            except Exception:
                try:
                    child.terminate()
                except Exception:
                    pass
            try:
                child.wait(timeout=3.0)
            except Exception:
                try:
                    os.killpg(os.getpgid(child.pid), signal.SIGKILL)
                except Exception:
                    pass

    def handle_term(_signum, _frame):
        nonlocal cancelled
        cancelled = True
        kill_child_group()
        emit({"event": "cancelled"})
        sys.exit(130)

    signal.signal(signal.SIGTERM, handle_term)
    signal.signal(signal.SIGINT, handle_term)

    try:
        child = subprocess.Popen(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            errors="replace",
            bufsize=1,
            start_new_session=True,
        )
    except Exception as exc:
        emit({"event": "error", "code": "spawn_failed", "message": str(exc)})
        return 1

    title = ""
    final_path = ""
    last_error = ""
    last_pct = -1.0

    assert child.stdout is not None
    for raw_line in child.stdout:
        line = clean_str(raw_line)
        if not line:
            continue

        if line.startswith("YTDLP_META:"):
            t = line[len("YTDLP_META:"):].strip()
            if t and t != "NA":
                title = t
                emit({"event": "meta", "title": title})
            continue

        if line.startswith("YTDLP_FILE:"):
            fp = line[len("YTDLP_FILE:"):].strip()
            if fp and fp != "NA":
                final_path = fp
            continue

        if line.startswith("YTDLP_PROG:"):
            parts = line[len("YTDLP_PROG:"):].split("|")
            pct_str = parts[0] if len(parts) > 0 else ""
            speed = clean_str(parts[1]) if len(parts) > 1 else ""
            eta = clean_str(parts[2]) if len(parts) > 2 else ""
            total = clean_str(parts[3]) if len(parts) > 3 else ""
            if not total and len(parts) > 4:
                total = clean_str(parts[4])
            m = PCT_RE.search(pct_str)
            pct = float(m.group(1)) if m else max(0.0, last_pct)
            pct = max(0.0, min(100.0, pct))
            last_pct = pct
            emit({
                "event": "progress",
                "phase": "downloading",
                "percent": round(pct, 1),
                "speed": speed,
                "eta": eta,
                "total": total,
            })
            continue

        if line.startswith("YTDLP_PP:"):
            emit({
                "event": "progress",
                "phase": "postprocessing",
                "percent": 100.0,
                "speed": "",
                "eta": "",
                "total": "",
            })
            continue

        if line.startswith("ERROR:"):
            last_error = line[len("ERROR:"):].strip()

    code = child.wait()
    if cancelled:
        return 130

    if code == 0:
        resolved_dir = os.path.dirname(final_path) if final_path else out_dir
        filename = os.path.basename(final_path) if final_path else ""
        emit({
            "event": "done",
            "title": title or filename,
            "filepath": final_path,
            "filename": filename,
            "dir": resolved_dir or out_dir,
        })
        return 0

    emit({
        "event": "error",
        "code": "ytdlp_failed",
        "message": last_error or f"yt-dlp exited with code {code}.",
    })
    return code if code != 0 else 1


if __name__ == "__main__":
    sys.exit(main())
