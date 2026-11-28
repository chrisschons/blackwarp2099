# Painted clouds (plans/cloud-art.md)

`src/` holds the drawings (ignored by Godot); the packed images sit here and go in a `CloudDef`'s `art` (style ART).

## The packed format

One RGBA image per cloud. The channels are data, not colour:

| Channel | Meaning |
|---|---|
| **R: ink** | how much of the pixel is line (1 = full ink), measured against what's under the line |
| **G: tone** | how much shade (1 = full tone); feathered edges become halftone dots shrinking to nothing |
| **B: rim** | distance in from the silhouette's edge, 0 at the edge to 1 at 48 source px in |
| **A: coverage** | the silhouette (gaps between lines filled; soft only on the outer edge) |

The packer crops to the silhouette, so the image's width is the cloud's and its bottom row is the base.

## Painting rules

- Three values only: **pure black lines**, **white**, **one flat grey for tone** (`#c3c3c3`, or change `TONE_LUM` in the script). No gradients: soft edges come from `--tone-feather`.
- Transparent outside the cloud. Gaps between lines inside it are fine; the packer fills them.
- The **flat base at the bottom** (the sunset gradient runs bottom to top). Draw any tail on one side and set the def's `art_tail` to match.
- Big: about 3000–4000 px wide. The packer scales it down.
- Tone shapes narrower than about 3 px count as line edges and are dropped.

## Packing

Python 3 with numpy, Pillow and scipy:

```bash
python tools/pack_cloud.py img/clouds/src/cumulus.png img/clouds/cumulus.png preview.png
```

Options: `--tone-feather <px>` (default 40 source px), `--max-width <px>` (default 2048). The preview is the four channels as greys (ink, tone / rim, alpha).

## Import

Each packed image's `.import`: Compress **Lossless** (VRAM compression mangles the channels), **mipmaps on**, *Fix Alpha Border* on, detect 3D off. Copy `cumulus.png.import` (without its `uid` / `path` lines) for a new one, or set those in the Import dock and press Reimport.
