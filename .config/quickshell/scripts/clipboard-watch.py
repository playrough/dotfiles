#!/usr/bin/env python3
"""Watch the Wayland clipboard and emit one NSHCLIP-prefixed JSON line per change.

wl-paste --watch only reacts to text-capable selections, so a small dormant
poll keeps image-only selections (screenshots, copied images) working too.
"""

import hashlib
import json
import os
import pathlib
import subprocess
import sys
import time

state_dir = pathlib.Path(
    os.environ.get("XDG_STATE_HOME")
    or os.path.join(os.environ.get("HOME", ""), ".local", "state")
) / "nshell"
image_dir = state_dir / "clipboard" / "images"

IMAGE_EXTS = {
    "image/png": "png",
    "image/jpeg": "jpg",
    "image/jpg": "jpg",
    "image/webp": "webp",
}

origin_ppid = os.getppid()


def wl_paste(args, timeout=1.5):
    try:
        return subprocess.run(
            ["wl-paste", *args],
            capture_output=True,
            timeout=timeout,
            check=False,
        )
    except Exception:
        return None


def parent_alive():
    return os.getppid() == origin_ppid


def emit(payload):
    sys.stdout.write("NSHCLIP\t" + json.dumps(payload, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def save_image(data, mime):
    key = hashlib.sha256(data).hexdigest()
    ext = IMAGE_EXTS.get(mime, "img")
    image_dir.mkdir(parents=True, exist_ok=True)
    dest = image_dir / f"{key}.{ext}"
    if not dest.exists() or dest.stat().st_size != len(data):
        tmp = image_dir / f".incoming-{os.getpid()}-{key}"
        try:
            tmp.write_bytes(data)
            tmp.replace(dest)
        finally:
            try:
                tmp.unlink()
            except FileNotFoundError:
                pass
    return key, str(dest)


def main():
    last_key = None

    while parent_alive():
        types_proc = wl_paste(["--list-types"], timeout=1.0)
        types = []
        if types_proc and types_proc.returncode == 0:
            types = [
                line.strip()
                for line in types_proc.stdout.decode("utf-8", "replace").splitlines()
                if line.strip()
            ]

        image_mime = next((m for m in types if m in IMAGE_EXTS), None)
        if image_mime:
            res = wl_paste(["--no-newline", "--type", image_mime], timeout=2.0)
            data = res.stdout if res and res.returncode == 0 else b""
            if data:
                key = hashlib.sha256(data).hexdigest()
                if key != last_key:
                    saved_key, path = save_image(data, image_mime)
                    last_key = saved_key
                    emit(
                        {
                            "kind": "image",
                            "key": saved_key,
                            "path": path,
                            "mime": image_mime,
                            "bytes": len(data),
                        }
                    )
        else:
            text_mime = next((m for m in types if m.startswith("text/plain")), None)
            if text_mime:
                res = wl_paste(["--no-newline", "--type", text_mime], timeout=1.0)
                data = res.stdout if res and res.returncode == 0 else b""
                if data and len(data) <= 4_000_000:
                    key = hashlib.sha256(data).hexdigest()
                    if key != last_key:
                        text = data.decode("utf-8", "replace")
                        if len(text) <= 1_000_000:
                            last_key = key
                            emit(
                                {
                                    "kind": "text",
                                    "key": key,
                                    "text": text,
                                }
                            )
            else:
                last_key = None

        time.sleep(0.4)


if __name__ == "__main__":
    main()
