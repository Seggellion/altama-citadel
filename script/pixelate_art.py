"""Turn a photo into Win95-era pixel art: downscale, adaptive palette, ordered (Bayer) dither, nearest upscale."""
import sys
import numpy as np
from PIL import Image, ImageEnhance

src, dst = sys.argv[1], sys.argv[2]
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 320
ncolors = int(sys.argv[4]) if len(sys.argv) > 4 else 32
scale = int(sys.argv[5]) if len(sys.argv) > 5 else 6
spread = float(sys.argv[6]) if len(sys.argv) > 6 else 28.0

img = Image.open(src).convert("RGB")
# crop to 16:9
w, h = img.size
th = round(w * 9 / 16)
if th < h:
    top = (h - th) // 2
    img = img.crop((0, top, w, top + th))
rows = round(cols * 9 / 16)

# lift the night shadows a bit so detail survives quantisation
img = ImageEnhance.Brightness(img).enhance(1.18)
img = ImageEnhance.Contrast(img).enhance(1.12)
img = ImageEnhance.Color(img).enhance(1.25)

from PIL import ImageFilter
img = img.filter(ImageFilter.UnsharpMask(radius=2, percent=80, threshold=2))
small = img.resize((cols, rows), Image.LANCZOS)
arr = np.asarray(small, dtype=np.float32).copy()

# keep the starfield: max-pool the full-res image into the small grid and promote
# cells whose brightest source pixel stands well above the cell average
big = np.asarray(img.resize((cols * 6, rows * 6), Image.BILINEAR), dtype=np.float32)
lum_big = big.mean(-1).reshape(rows, 6, cols, 6).max(axis=(1, 3))
lum_small = arr.mean(-1)
star = (lum_big - lum_small > 85) & (lum_big > 175)
star[int(rows * 0.5):, :] = False
boost = np.clip(lum_big[star] * 0.85, 0, 255)
arr[star] = np.stack([boost, boost, np.clip(boost * 1.08, 0, 255)], -1)
small = Image.fromarray(arr.astype(np.uint8), "RGB")
pal_img = small.quantize(colors=ncolors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
palette = np.array(pal_img.getpalette()[: ncolors * 3], dtype=np.float32).reshape(-1, 3)
# cool star whites the warm photo palette would otherwise miss
palette = np.vstack([palette, [[236, 238, 255], [168, 178, 214]]]).astype(np.float32)
ncolors += 2

bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32)
bayer = (bayer + 0.5) / 16.0 - 0.5
thr = np.tile(bayer, (rows // 4 + 1, cols // 4 + 1))[:rows, :cols][..., None]
dithered = arr + thr * spread

d = ((dithered[:, :, None, :] - palette[None, None, :, :]) ** 2).sum(-1)
idx = d.argmin(-1)
out = palette[idx].astype(np.uint8)
out_img = Image.fromarray(out, "RGB").resize((cols * scale, rows * scale), Image.NEAREST)
out_img = out_img.quantize(colors=ncolors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
out_img.save(dst, optimize=True)
print(out_img.size, ncolors, "colors")
