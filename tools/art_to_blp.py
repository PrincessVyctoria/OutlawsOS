#!/usr/bin/env python3
"""Turn the addon's pictures into the game's own compressed format (.blp), where no difference shows.

Usage: python art_to_blp.py <addon folder> [--check] [--part 1/2] [--min-db 27]

A .tga is read whole and sits in video memory uncompressed, 4 bytes a pixel. A .blp (DXT) is a quarter to an eighth of
that and goes to the video card as it is. Each picture is compressed, read back and compared as it looks on a dark and
on a light page; one that comes out worse than --min-db, smudges an 8 x 8 patch or tints a light page is tried with 256 colours of its own, and else stays a .tga, and loses its
transparency layer when every pixel is solid. Left alone too: small pictures (nothing to gain), sizes that are not a
power of two (the format wants that), and pictures done before. Paths in the code carry no extension, so the game
finds whichever is there. --check only reports. Needs numpy, Pillow and quicktex.
"""
import io, os, struct, sys
import numpy as np
from PIL import Image

MIN_BYTES = 4500


def blp(rgba, solid):
    """The .blp's bytes: BLP2, DXT1 for solid pictures and DXT5 for the others, one size (no smaller copies)."""
    from quicktex import RawTexture
    if solid:
        from quicktex.s3tc.bc1 import BC1Encoder as Enc
    else:
        from quicktex.s3tc.bc3 import BC3Encoder as Enc
    h, w = rgba.shape[:2]
    data = Enc(18).encode(RawTexture.frombytes(rgba.tobytes(), w, h)).tobytes()
    head = b"BLP2" + struct.pack("<I4B2I", 1, 2, 0 if solid else 8, 0 if solid else 7, 0, w, h)
    head += struct.pack("<16I", 148 + 1024, *[0] * 15) + struct.pack("<16I", len(data), *[0] * 15) + bytes(1024)
    return head + data


def blp256(rgba, solid):
    """The other kind the game reads: 256 colours chosen for this picture, a byte a pixel, and another for how solid it
    is. For light parchment, which DXT tints, and for small sharp art."""
    h, w = rgba.shape[:2]
    rgb = rgba[..., :3].copy()
    if not solid and (rgba[..., 3] > 0).any():
        rgb[rgba[..., 3] == 0] = np.median(rgb[rgba[..., 3] > 0], axis=0).astype(np.uint8)
    im = Image.fromarray(rgb)
    pal = im.quantize(256, method=Image.Quantize.MEDIANCUT, kmeans=3)
    idx = np.asarray(im.quantize(palette=pal, dither=Image.Dither.FLOYDSTEINBERG))
    c = np.array((pal.getpalette() + [0] * 768)[:768], np.uint8).reshape(256, 3)
    data = idx.tobytes() + (b"" if solid else rgba[..., 3].tobytes())
    head = b"BLP2" + struct.pack("<I4B2I", 1, 1, 0 if solid else 8, 0 if solid else 8, 0, w, h)
    head += struct.pack("<16I", 148 + 1024, *[0] * 15) + struct.pack("<16I", len(data), *[0] * 15)
    head += b"".join(bytes((int(x[2]), int(x[1]), int(x[0]), 255)) for x in c)
    return head + data, np.dstack([c[idx], rgba[..., 3]])


def looks(a, page):
    al = a[..., 3:].astype(np.float32) / 255
    return a[..., :3].astype(np.float32) * al + page * (1 - al)


def compare(a, b):
    """(quality in dB, worst 8 x 8 patch's average error) over both pages; higher and lower are better."""
    db, patch = 99.0, 0.0
    for page in (20, 200):
        e = (looks(a, page) - looks(b, page)) ** 2
        db = min(db, 10 * np.log10(65025 / max(float(e.mean()), 1e-6)))
        h, w = e.shape[0] // 8 * 8, e.shape[1] // 8 * 8
        if h and w:
            p = e[:h, :w].mean(axis=2).reshape(h // 8, 8, w // 8, 8).mean(axis=(1, 3))
            patch = max(patch, float(np.sqrt(p.max())))
    return db, patch


def tinted(a, b):
    """A light, smooth page (parchment under text) that comes out with a tint: the format rounds green finer than red
    and blue, which shows over a large even area."""
    h, w = a.shape[0] // 16 * 16, a.shape[1] // 16 * 16
    if not (h and w):
        return False
    cut = lambda x: x[:h, :w].reshape(h // 16, 16, w // 16, 16, 4).astype(np.float32)
    a, b = cut(a), cut(b)
    ma, mb = a.mean((1, 3)), b.mean((1, 3))
    even = (a[..., :3].std((1, 3)).max(-1) < 9) & (ma[..., 3] > 200)
    if even.mean() < 0.3 or ma[even][:, :3].mean() < 120:
        return False
    e = (mb - ma)[even]
    return float(np.percentile(np.abs(e[:, 1] - (e[:, 0] + e[:, 2]) / 2), 90)) > 1.5


def main():
    if len(sys.argv) < 2 or not os.path.isdir(sys.argv[1]):
        raise SystemExit(__doc__)
    check = "--check" in sys.argv
    least = float(sys.argv[sys.argv.index("--min-db") + 1]) if "--min-db" in sys.argv else 27.0
    before = after = done = kept = 0
    part, of = map(int, sys.argv[sys.argv.index("--part") + 1].split("/")) if "--part" in sys.argv else (1, 1)   # share the work
    at = 0
    pow2 = lambda n: n & (n - 1) == 0
    for d, f in [(d, f) for d, _, files in os.walk(os.path.join(sys.argv[1], "Media")) for f in sorted(files)]:
        if True:
            if not f.lower().endswith(".tga"):
                continue
            at += 1
            if at % of != part - 1:
                continue
            p = os.path.join(d, f)
            raw = open(p, "rb").read()
            before += len(raw)
            size = len(raw)
            im = Image.open(io.BytesIO(raw))
            a = np.asarray(im.convert("RGBA"))
            solid = bool((a[..., 3] == 255).all())
            h, w = a.shape[:2]
            if len(raw) >= MIN_BYTES and pow2(w) and pow2(h):
                new = blp(a, solid)
                back = np.asarray(Image.open(io.BytesIO(new)).convert("RGBA"))
                db, patch = compare(a, back)
                if not (db >= least and patch <= 36 and not tinted(a, back)):
                    new, back = blp256(a, solid)
                    db, patch = compare(a, back)
                if db >= least and patch <= 36 and not tinted(a, back):
                    size, done = len(new), done + 1
                    if not check:
                        with open(p[:-4] + ".blp", "wb") as fh:
                            fh.write(new)
                        os.remove(p)
                else:
                    kept += 1
                    print("stays %5.1f dB, patch %4.1f, %5d KB  %s" % (db, patch, len(raw) // 1024, os.path.relpath(p, sys.argv[1])))
            if size == len(raw) and solid and raw[2] == 2 and raw[16] == 32:
                n = w * h
                px = np.frombuffer(raw, np.uint8, n * 4, 18 + raw[0]).reshape(n, 4)[:, :3]
                new = bytearray(raw[:18 + raw[0]] + px.tobytes())
                new[16], new[17] = 24, new[17] & 0xF0
                size = len(new)
                if not check:
                    with open(p, "wb") as fh:
                        fh.write(new)
            after += size
    print("%d pictures to .blp, %d stay as they were for their looks; %.1f MB > %.1f MB" % (done, kept, before / 1e6, after / 1e6))


if __name__ == "__main__":
    main()
