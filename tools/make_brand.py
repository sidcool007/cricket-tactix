"""Builds the launcher icons (original drawing). Run: python3 tools/make_brand.py
Outputs: assets/icon.png (512), icon_192.png, icon_fg_432.png, icon_bg_432.png, icon_mono_432.png, store/icon_512.png"""
import math, os
from PIL import Image, ImageDraw, ImageFilter
S = 4
def grad_bg(N):
    im = Image.new("RGBA", (N, N)); d = ImageDraw.Draw(im)
    for y in range(N):
        t = y / N; d.line([(0, y), (N, y)], fill=(int(9 + 12 * t), int(18 + 22 * t), int(36 + 26 * t), 255))
    return im
def art(size, bg, scale, mono=False):
    N = size * S; im = grad_bg(N) if bg else Image.new("RGBA", (N, N), (0, 0, 0, 0)); d = ImageDraw.Draw(im); c = N / 2
    R = N * scale
    if mono:
        W = (255, 255, 255, 255)
        d.ellipse([c - R, c - R, c + R, c + R], outline=W, width=int(R * .09))
        d.rounded_rectangle([c - R * .09, c - R * .78, c + R * .09, c + R * .78], radius=R * .03, fill=W)
        br = R * .42; bx, by = c + R * .12, c + R * .10
        d.ellipse([bx - br, by - br, bx + br, by + br], fill=(0, 0, 0, 0), outline=W, width=int(R * .08))
        return im.resize((size, size), Image.LANCZOS)
    # outer gold rope, striped green ground
    d.ellipse([c - R, c - R, c + R, c + R], fill=(224, 186, 92, 255))
    d.ellipse([c - R * .93, c - R * .93, c + R * .93, c + R * .93], fill=(14, 58, 42, 255))
    for k in range(5):
        r = R * (.88 - k * .17); col = (28, 112, 72, 255) if k % 2 == 0 else (36, 132, 84, 255)
        d.ellipse([c - r, c - r, c + r, c + r], fill=col)
    # pitch with creases and stumps
    pw, ph = R * .24, R * 1.02
    d.rounded_rectangle([c - pw / 2, c - ph / 2, c + pw / 2, c + ph / 2], radius=pw * .1, fill=(216, 184, 128, 255))
    for yy in (-.40, .40): d.line([(c - pw * .7, c + R * yy), (c + pw * .7, c + R * yy)], fill=(250, 246, 236, 255), width=max(2, int(R * .02)))
    for yy in (-.46, .46):
        for xx in (-.07, 0, .07): d.line([(c + R * xx, c + R * yy - R * .05), (c + R * xx, c + R * yy + R * .05)], fill=(250, 240, 210, 255), width=max(2, int(R * .02)))
    # the ball, large, on the pitch
    br = R * .40; bx, by = c + R * .10, c + R * .06
    sh = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([bx - br + br * .10, by - br + br * .22, bx + br + br * .10, by + br + br * .22], fill=(0, 0, 0, 130))
    im = Image.alpha_composite(im, sh.filter(ImageFilter.GaussianBlur(N * .012))); d = ImageDraw.Draw(im)
    d.ellipse([bx - br, by - br, bx + br, by + br], fill=(205, 38, 48, 255))
    d.ellipse([bx - br, by - br, bx + br, by + br], outline=(140, 20, 30, 255), width=max(2, int(N * .006)))
    for sgn in (-1, 1):                       # seam: two rows of stitches following the ball's curvature
        for t in range(-7, 8):
            u = t / 7.0; yy = by + u * br * .80
            xx = bx + sgn * br * .15 + sgn * math.sin(u * 1.6) * br * .06
            rr = br * .05; d.ellipse([xx - rr, yy - rr, xx + rr, yy + rr], fill=(252, 246, 232, 255))
    d.arc([bx - br * .86, by - br * .86, bx + br * .86, by + br * .86], 200, 250, fill=(255, 255, 255, 90), width=int(N * .012))
    return im.resize((size, size), Image.LANCZOS)
os.makedirs("assets", exist_ok=True); os.makedirs("store", exist_ok=True)
full = art(1024, True, .47)
full.convert("RGB").resize((512, 512), Image.LANCZOS).save("assets/icon.png", optimize=True)
full.convert("RGB").resize((512, 512), Image.LANCZOS).save("store/icon_512.png", optimize=True)
full.convert("RGB").resize((192, 192), Image.LANCZOS).save("assets/icon_192.png", optimize=True)
art(432, False, .30).save("assets/icon_fg_432.png", optimize=True)         # adaptive: artwork inside the 66% safe zone
grad_bg(432).save("assets/icon_bg_432.png", optimize=True)
art(432, False, .30, mono=True).save("assets/icon_mono_432.png", optimize=True)  # themed (monochrome) icon
