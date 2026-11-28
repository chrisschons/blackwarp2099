"""Pack a black / white / grey-tone cloud drawing into shader channels (plans/cloud-art.md).

R = ink amount (1 = full line)
G = tone amount (1 = full shade; feathered edge = the halftone shrinks to nothing)
B = distance in from the silhouette edge (0 at edge, 1 at EDGE_PX source px in) for rims
A = coverage (gaps between lines filled; soft only on the outer edge)

Usage: python tools/pack_cloud.py in.png out.png [preview.png] [--tone-feather 40] [--max-width 2048]
Needs Python 3 with numpy, Pillow and scipy. The format and painting rules: img/clouds/README.md.
"""
import argparse
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

TONE_LUM = 195.0      # grey used for the tone in the source (#c3c3c3)
TONE_TOL = 14.0       # how far from that grey still counts as tone
MIN_TONE_WIDTH = 3    # thinner grey than this is line anti-aliasing, not tone
EDGE_PX = 48.0        # rim distance range in source pixels

ap = argparse.ArgumentParser()
ap.add_argument("src")
ap.add_argument("out")
ap.add_argument("preview", nargs="?")
ap.add_argument("--tone-feather", type=float, default=40.0,
                help="source px over which the tone fades out past its painted edge")
ap.add_argument("--max-width", type=int, default=2048, help="packed image width cap (0: keep)")
args = ap.parse_args()

src = np.asarray(Image.open(args.src).convert("RGBA")).astype(np.float32)
lum = src[..., :3].mean(-1)
alpha = src[..., 3] / 255.0
# Coverage: fill enclosed gaps and seams inside the silhouette; keep the
# original soft alpha only on the outer edge.
filled = ndi.binary_fill_holes(alpha > 0.5)
alpha = np.maximum(alpha, ndi.binary_erosion(filled, iterations=2).astype(np.float32))
solid = alpha > 0.5

# Tone: pixels near the tone grey, minus thin anti-alias fringes along lines.
tone = solid & (np.abs(lum - TONE_LUM) < TONE_TOL)
tone = ndi.binary_opening(tone, iterations=MIN_TONE_WIDTH)
# Carry tone under the lines that cross or border it, so it stays continuous.
dark = solid & (lum < TONE_LUM - TONE_TOL)
grown = ndi.binary_dilation(tone, iterations=6) & (dark | (lum < 255 - 8))
tone = tone | grown
# Close small holes left where lines crossed tone, then soften the inner edge by ~1px.
tone = ndi.binary_closing(tone, iterations=2)
tone_f = ndi.gaussian_filter(tone.astype(np.float32), 1.0)

# Feather: past the painted tone, G ramps from 1 to 0 over --tone-feather px, so the halftone
# shrinks to nothing. It grows through the white only (never across an ink line into the next
# puff) and stays inside the silhouette.
feather = int(round(args.tone_feather))
if feather > 0:
    open_px = solid & ~dark
    reach = tone.copy()
    ramp = np.zeros_like(tone_f)
    for k in range(1, feather + 1):
        nxt = ndi.binary_dilation(reach, mask=open_px)
        ramp[nxt & ~reach] = 1.0 - k / (feather + 1.0)
        reach = nxt
    tone_f = np.maximum(tone_f, ramp)

# Ink: darkness relative to whatever the pixel would be without the line.
base = np.where(tone, TONE_LUM, 255.0)
ink = np.clip(1.0 - lum / base, 0.0, 1.0)
ink = np.where(src[..., 3] > 0, ink, 0.0)

# Rim distance from the silhouette edge.
dist = ndi.distance_transform_edt(solid)
rim = np.clip(dist / EDGE_PX, 0.0, 1.0)

chans = [ink, tone_f * (alpha > 0), rim, alpha]

# Crop to the silhouette (plus a few px), so the image's width is the cloud's and its bottom
# row is the cloud's base (the sunset gradient runs bottom to top of the image).
PAD = 4
ys, xs = np.nonzero(alpha > 0)
y0, y1 = max(0, ys.min() - PAD), min(alpha.shape[0], ys.max() + 1 + PAD)
x0, x1 = max(0, xs.min() - PAD), min(alpha.shape[1], xs.max() + 1 + PAD)
chans = [c[y0:y1, x0:x1] for c in chans]
alpha = alpha[y0:y1, x0:x1]

# Scale down after the channels are computed (each channel on its own, Lanczos, as floats).
h, w = alpha.shape
if args.max_width > 0 and w > args.max_width:
    size = (args.max_width, max(1, round(h * args.max_width / w)))
    chans = [np.asarray(Image.fromarray(c.astype(np.float32), "F").resize(size, Image.LANCZOS)) for c in chans]
chans = [np.clip(c, 0.0, 1.0) for c in chans]
out = (np.stack(chans, -1) * 255 + 0.5).astype(np.uint8)
# Nothing but coverage outside the silhouette (Lanczos rings a little past it).
out[out[..., 3] == 0, :3] = 0
Image.fromarray(out, "RGBA").save(args.out, optimize=True)
print("packed %s: %dx%d" % (args.out, out.shape[1], out.shape[0]))

if args.preview:
    # Preview: the four channels as greys in a 2 x 2 sheet (ink, tone / rim, alpha).
    tiles = [Image.fromarray(out[..., i]).resize((out.shape[1] // 2, out.shape[0] // 2), Image.LANCZOS)
             for i in range(4)]
    tw, th = tiles[0].size
    sheet = Image.new("L", (tw * 2, th * 2))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % 2) * tw, (i // 2) * th))
    sheet.save(args.preview)
