"""Builds every icon and the in-game logo from the owner-supplied logo (store/logo_source_user_supplied.webp).
Run: python3 tools/make_brand_from_logo.py   (needs Pillow + numpy)"""
from PIL import Image
import numpy as np
src = Image.open("store/logo_source_user_supplied.webp").convert("RGB")
a = np.asarray(src).astype(np.float32)
bg = np.median(np.concatenate([a[:12, :12].reshape(-1, 3), a[:12, -12:].reshape(-1, 3), a[-12:, :12].reshape(-1, 3), a[-12:, -12:].reshape(-1, 3)]), axis=0)
BG = tuple(int(v) for v in bg)
print("background colour", BG)
dist = np.sqrt(((a - bg) ** 2).sum(axis=2))
from scipy import ndimage
bgish = dist < 60                                   # dark, near the corner colour (includes the soft glow)
lab, n = ndimage.label(bgish)
border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
outside = np.isin(lab, list(border))                # background connected to the image border
solid = ~outside
solid = ndimage.binary_opening(solid, iterations=2)  # drop stray specks
lab2, n2 = ndimage.label(solid)                     # keep every real piece (outline, wickets, ball, banner), drop specks
sizes = ndimage.sum(solid, lab2, range(1, n2 + 1)); solid = np.isin(lab2, [i + 1 for i, v in enumerate(sizes) if v > 1500])
solid = ndimage.binary_closing(solid, structure=np.ones((3, 3)), iterations=28)   # seal tiny gaps in the outline
solid = ndimage.binary_fill_holes(solid)
alpha = ndimage.gaussian_filter(solid.astype(np.float32), 1.2)   # soft 1-2 px edge
rgba = np.dstack([a, alpha * 255]).astype(np.uint8)
keyed = Image.fromarray(rgba, "RGBA")
bbox = keyed.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
print("shield bounds", bbox)
shield = keyed.crop(bbox)
# in-game logo: transparent, 768 px on the long side
s = 768 / max(shield.size)
shield.resize((round(shield.width * s), round(shield.height * s)), Image.LANCZOS).save("assets/brand/logo.png", optimize=True)

def canvas(n, fill):
    return Image.new("RGBA", (n, n), fill)
def place(n, frac, img=shield):
    c = canvas(n, (0, 0, 0, 0)); k = frac * n / max(img.size)
    t = img.resize((round(img.width * k), round(img.height * k)), Image.LANCZOS)
    c.paste(t, ((n - t.width) // 2, (n - t.height) // 2), t); return c
# legacy / store icon: full-bleed square (the original artwork, background included)
src.resize((512, 512), Image.LANCZOS).save("assets/icon.png", optimize=True)
src.resize((512, 512), Image.LANCZOS).save("store/icon_512.png", optimize=True)
src.resize((192, 192), Image.LANCZOS).save("assets/icon_192.png", optimize=True)
# adaptive: shield inside the 66% safe zone on a flat background
place(432, 0.66).save("assets/icon_fg_432.png", optimize=True)
canvas(432, BG + (255,)).save("assets/icon_bg_432.png", optimize=True)
m = place(432, 0.66); rgb = np.asarray(m.convert("RGB")).astype(np.float32); lum = rgb @ np.array([0.299, 0.587, 0.114])
al = np.asarray(m.getchannel("A")).astype(np.float32) / 255 * np.clip((lum - 40) / 55, 0, 1)   # bright detail only: gold, white lettering, ball
mono = np.zeros((432, 432, 4), np.uint8); mono[..., :3] = 255; mono[..., 3] = (al * 255).astype(np.uint8)
Image.fromarray(mono, "RGBA").save("assets/icon_mono_432.png", optimize=True)
