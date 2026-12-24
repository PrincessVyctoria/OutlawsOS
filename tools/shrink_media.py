#!/usr/bin/env python3
"""Make the addon's pictures smaller to download, with no difference to see.

Usage: python shrink_media.py <addon folder> [--check]

A .tga is stored raw, so the download is only as small as the zip can squeeze it, and tiny random differences between
neighbouring pixels squeeze badly. This rounds each colour to a nearby value: by at most 2 steps out of 255 in busy
areas and 1 step in smooth ones (skies, soft shadows), where rounding could show as bands. Fully clear, fully solid,
black and white stay exact. Sizes and names do not change. Pictures done before are left alone. --check only reports.
Needs numpy and scipy. Run it after adding new art, before release_check.py --zip.
"""
import os, struct, sys, zlib
import numpy as np
from scipy import ndimage


def rounded(a, step):
    q = ((a + step // 2) // step) * step
    q = np.clip(q, 0, 255)
    q[a == 255] = 255
    q[a == 0] = 0
    return q


def shrink(raw):
    """The smaller file's bytes, or None when there is nothing to do."""
    if len(raw) < 18 or raw[1] != 0 or raw[2] != 2 or raw[16] not in (24, 32):
        return None
    w, h = struct.unpack("<HH", raw[12:16])
    n, off = raw[16] // 8, 18 + raw[0]
    size = w * h * n
    if len(raw) < off + size:
        return None
    a = np.frombuffer(raw, np.uint8, size, off).reshape(h, w, n).astype(np.int16)
    if ((a % 2 == 0) | (a == 255)).all():
        return None                                     # done already (or flat art)
    grey = a[..., :3].mean(axis=2)
    mean = ndimage.uniform_filter(grey, 7)
    dev = np.sqrt(np.maximum(ndimage.uniform_filter(grey * grey, 7) - mean * mean, 0))
    busy = (dev > 4)[..., None]
    out = a.copy()
    out[..., :3] = np.where(busy, rounded(a[..., :3], 4), rounded(a[..., :3], 2))
    if n == 4:
        out[..., 3] = rounded(a[..., 3], 2)
    assert int(np.abs(out - a).max()) <= 2
    return raw[:off] + out.astype(np.uint8).tobytes() + raw[off + size:]


def main():
    if len(sys.argv) < 2 or not os.path.isdir(sys.argv[1]):
        raise SystemExit(__doc__)
    check, done, before, after = "--check" in sys.argv, 0, 0, 0
    for d, _, files in os.walk(os.path.join(sys.argv[1], "Media")):
        for f in sorted(files):
            if not f.lower().endswith(".tga"):
                continue
            p = os.path.join(d, f)
            with open(p, "rb") as fh:
                raw = fh.read()
            new = shrink(raw)
            b = len(zlib.compress(raw, 6))
            before += b
            after += len(zlib.compress(new, 6)) if new else b
            if new:
                done += 1
                if not check:
                    with open(p, "wb") as fh:
                        fh.write(new)
    print("%d pictures %s: %.0f MB zipped before, %.0f MB after" % (done, "to do" if check else "done", before / 1e6, after / 1e6))


if __name__ == "__main__":
    main()
