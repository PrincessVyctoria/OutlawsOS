#!/usr/bin/env python3
"""Make the addon's compressed pictures (.blp) smaller to download, with no difference to see.

Usage: python shrink_blp.py <addon folder> [--check]

A DXT picture is always the same size in the game, but the zip squeezes it better when its small blocks repeat. blp_rdo.c
uses an earlier block again wherever it looks the same there; smooth areas are held to a much smaller change. A picture that
comes out under MIN_DB is done again more gently. Each picture is done once: tools/blp_done.txt holds the finished ones, since
doing one again would add up. Run it after adding new art, before release_check.py --zip. Needs gcc, numpy and Pillow.
"""
import ctypes, glob, hashlib, io, os, struct, subprocess, sys, tempfile, zlib
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
DONE = os.path.join(HERE, "blp_done.txt")
SO = os.path.join(tempfile.gettempdir(), "blp_rdo.so")
STEPS = ((21, 180), (15, 130), (9, 80), (4, 50))     # how much a saved bit may cost, and the most a block may change
MIN_DB = 41.0


def look(b):
    return np.asarray(Image.open(io.BytesIO(b)).convert("RGBA")).astype(np.float32)


def quality(x, y):
    db = 99.0
    see = np.maximum(x[..., 3], y[..., 3]) > 4          # only where there is a picture
    if not see.any():
        return db
    for page in (20, 200):
        m = [a[..., :3] * a[..., 3:] / 255 + page * (1 - a[..., 3:] / 255) for a in (x, y)]
        db = min(db, 10 * np.log10(65025 / max(float(((m[0] - m[1])[see] ** 2).mean()), 1e-6)))
    return db


def one(path):
    lib = ctypes.CDLL(SO)
    lib.rdo.argtypes = [ctypes.c_void_p] + [ctypes.c_int] * 3 + [ctypes.c_double] * 2 + [ctypes.c_int]
    b = open(path, "rb").read()
    if b[:4] != b"BLP2" or b[8] != 2 or b[10] not in (0, 7):
        return path, len(b), len(b), 99.0, None
    w, h, off = struct.unpack("<3I", b[12:24])
    size, = struct.unpack("<I", b[84:88])
    x, was = look(b), len(zlib.compress(b, 9))
    for lam, cap in STEPS:
        buf = ctypes.create_string_buffer(b[off:off + size], size)
        lib.rdo(buf, w, h, int(b[10] == 7), lam, cap, 1500)
        n = b[:off] + buf.raw[:size] + b[off + size:]
        db = quality(x, look(n))
        if db >= MIN_DB:
            now = len(zlib.compress(n, 9))
            return path, was, min(was, now), db, n if now < was else None
    return path, was, was, 99.0, None


def main():
    if len(sys.argv) < 2 or not os.path.isdir(sys.argv[1]):
        raise SystemExit(__doc__)
    subprocess.check_call(["gcc", "-O3", "-march=native", "-shared", "-fPIC", "-o", SO, os.path.join(HERE, "blp_rdo.c")])
    done = set(open(DONE).read().split()) if os.path.exists(DONE) else set()
    sha = lambda p: hashlib.sha1(open(p, "rb").read()).hexdigest()[:16]
    todo = [p for p in sorted(glob.glob(os.path.join(sys.argv[1], "Media", "**", "*.blp"), recursive=True)) if sha(p) not in done]
    a = b = 0
    low = []
    with ProcessPoolExecutor() as ex, open(DONE, "a") as out:
        for p, was, now, db, n in ex.map(one, todo, chunksize=2):
            a, b = a + was, b + now
            low.append((db, os.path.basename(p)))
            if "--check" in sys.argv:
                continue
            if n:
                with open(p, "wb") as fh:
                    fh.write(n)
            out.write(sha(p) + "\n"); out.flush()
    low.sort()
    print(f"{len(todo)} pictures: {a / 1e6:.1f} MB zipped, now {b / 1e6:.1f} MB; the most changed: " + ", ".join(f"{n} {d:.1f} dB" for d, n in low[:6]))


if __name__ == "__main__":
    main()
