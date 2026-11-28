"""Pack a black / white / grey-tone cloud drawing into shader channels.

R = ink amount (1 = full line)
G = tone amount (1 = full shade; soft edge = halftone fades out)
B = distance in from the silhouette edge (0 at edge, 1 at EDGE_PX in) for rims
A = coverage (original alpha)

Usage: python pack_cloud.py in.png out.png [preview.png]
"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

TONE_LUM = 195.0      # grey used for the tone in the source
TONE_TOL = 14.0       # how far from that grey still counts as tone
MIN_TONE_WIDTH = 3    # thinner grey than this is line anti-aliasing, not tone
EDGE_PX = 48.0        # rim distance range in pixels

src = np.asarray(Image.open(sys.argv[1]).convert("RGBA")).astype(np.float32)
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
# Close small holes left where lines crossed tone, then soften the edge by ~1px.
tone = ndi.binary_closing(tone, iterations=2)
tone_f = ndi.gaussian_filter(tone.astype(np.float32), 1.0)

# Ink: darkness relative to whatever the pixel would be without the line.
base = np.where(tone, TONE_LUM, 255.0)
ink = np.clip(1.0 - lum / base, 0.0, 1.0)
ink = np.where(src[..., 3] > 0, ink, 0.0)

# Rim distance from the silhouette edge.
dist = ndi.distance_transform_edt(solid)
rim = np.clip(dist / EDGE_PX, 0.0, 1.0)

out = np.stack([ink, tone_f * (alpha > 0), rim, alpha], -1)
Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").save(sys.argv[2], optimize=True)

if len(sys.argv) > 3:
    # Preview: four channels side by side as greyscale on dark grey, half size.
    def tile(ch):
        g = (ch * 255).astype(np.uint8)
        return Image.fromarray(g).resize((g.shape[1] // 3, g.shape[0] // 3), Image.LANCZOS)
    tiles = [tile(c) for c in (ink, tone_f, rim, alpha)]
    w, h = tiles[0].size
    sheet = Image.new("L", (w * 2, h * 2))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % 2) * w, (i // 2) * h))
    sheet.save(sys.argv[3])
