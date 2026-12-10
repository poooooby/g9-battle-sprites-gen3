"""Shrink a battle sheet's art inside its 96x96 frames, about the feet point (48, 88).

python tools/shrink_sheet.py <in.png> <out.png> <scale> [mode|avg]

Used on WoobleDex's Generation X middle stages (Brumpeak, Bonshin: 0.75, mode), which were
generated at the size of their final stages; the full-size sheets are kept in
1SpriteReferences/gen10/generated/full_size_sheets.
Each output pixel takes the colour covering most of its footprint in the source (mode), with
the sprite's darkest colours (the outline) weighted up so lines stay closed, or the
area-weighted average snapped to the nearest colour the sheet already has (avg). Alpha stays
hard (0 / 255); every colour is one of the sheet's own.
"""
import sys
import numpy as np
from PIL import Image

FRAME, AX, AY = 96, 48.0, 88.0


def shrink_frame(src, s, method, palette, dark):
    out = np.zeros((FRAME, FRAME, 4), np.uint8)
    for oy in range(FRAME):
        sy0, sy1 = AY + (oy - AY) / s, AY + (oy + 1 - AY) / s
        if sy1 <= 0 or sy0 >= FRAME:
            continue
        for ox in range(FRAME):
            sx0, sx1 = AX + (ox - AX) / s, AX + (ox + 1 - AX) / s
            if sx1 <= 0 or sx0 >= FRAME:
                continue
            votes = {}
            total = 0.0
            acc = np.zeros(4)
            for y in range(max(0, int(np.floor(sy0))), min(FRAME, int(np.ceil(sy1)))):
                wy = min(sy1, y + 1) - max(sy0, y)
                for x in range(max(0, int(np.floor(sx0))), min(FRAME, int(np.ceil(sx1)))):
                    wx = min(sx1, x + 1) - max(sx0, x)
                    w = wx * wy
                    if w <= 0:
                        continue
                    c = tuple(int(v) for v in src[y, x])
                    key = c if c[3] else (0, 0, 0, 0)
                    total += w
                    if method == "mode":
                        votes[key] = votes.get(key, 0.0) + w * (1.6 if key in dark else 1.0)
                    else:
                        acc += np.array(key, float) * w
            if total == 0:
                continue
            if method == "mode":
                out[oy, ox] = max(votes.items(), key=lambda kv: kv[1])[0]
            else:
                a = acc[3] / total
                if a < 127.5:
                    continue
                rgb = acc[:3] / max(acc[3], 1e-6) * 255.0      # un-premultiplied by coverage
                d = ((palette - rgb) ** 2).sum(1)
                out[oy, ox, :3] = palette[int(d.argmin())]
                out[oy, ox, 3] = 255
    return out


def main():
    src_path, out_path, s = sys.argv[1], sys.argv[2], float(sys.argv[3])
    method = sys.argv[4] if len(sys.argv) > 4 else "mode"
    im = np.array(Image.open(src_path).convert("RGBA"))
    opaque = im[im[..., 3] > 0][:, :3]
    palette = np.unique(opaque, axis=0).astype(float)
    lum = palette @ np.array([0.299, 0.587, 0.114])
    dark = {tuple(int(v) for v in palette[i]) + (255,) for i in np.argsort(lum)[:2]}
    if method == "avg":
        im = im.astype(float)
        im[..., :3] *= im[..., 3:4] / 255.0                   # premultiply
    frames = im.shape[1] // FRAME
    out = np.zeros((FRAME, frames * FRAME, 4), np.uint8)
    for f in range(frames):
        out[:, f * FRAME:(f + 1) * FRAME] = shrink_frame(im[:, f * FRAME:(f + 1) * FRAME], s, method, palette, dark)
    Image.fromarray(out, "RGBA").save(out_path)


if __name__ == "__main__":
    main()
