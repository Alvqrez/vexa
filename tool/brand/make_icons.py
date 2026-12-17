"""Generates the Vexa app icon and native splash images.

Same mark as the in-app VxLogoMark: a rounded glass tile (radius 0.3 of its
side) lit by the Ion-blue aurora, with the check of VxCheckPainter drawn in
the centred half of the tile. Run from the repo root:

    python tool/brand/make_icons.py

then `dart run flutter_launcher_icons` and
`dart run flutter_native_splash:create`.
"""
import os
from PIL import Image, ImageDraw, ImageFilter, ImageChops

OUT = os.path.join('assets', 'icon')
BASE = (9, 9, 15)          # #09090F, native splash / adaptive background
ACCENT = (63, 140, 255)    # #3F8CFF, Ion blue (default accent)
SS = 4                     # supersampling factor


def radial(size, center, radius, stops, color=ACCENT):
    """RGBA layer: colour with alpha falling along `stops` [(t, a), ...]."""
    w, h = size
    layer = Image.new('L', size, 0)
    px = layer.load()
    cx, cy = center
    for y in range(h):
        for x in range(w):
            t = (((x - cx) ** 2 + (y - cy) ** 2) ** 0.5) / radius
            a = 0.0
            for (t0, a0), (t1, a1) in zip(stops, stops[1:]):
                if t0 <= t <= t1:
                    a = a0 + (a1 - a0) * (t - t0) / (t1 - t0)
                    break
            px[x, y] = int(max(0, min(1, a)) * 255)
    out = Image.new('RGBA', size, color + (0,))
    out.putalpha(layer)
    return out


def background(n):
    """Dark base with the aurora: a light from above and a glow behind the
    tile."""
    small = 256  # compute gradients small, then upscale (they are smooth)
    img = Image.new('RGBA', (small, small), BASE + (255,))
    img = Image.alpha_composite(img, radial(
        (small, small), (small * 0.5, -small * 0.08), small * 1.05,
        [(0, 0.62), (0.45, 0.20), (0.75, 0.0), (9, 0.0)]))
    img = Image.alpha_composite(img, radial(
        (small, small), (small * 0.5, small * 0.52), small * 0.55,
        [(0, 0.30), (1, 0.0), (9, 0.0)]))
    img = Image.alpha_composite(img, radial(
        (small, small), (0, small * 1.0), small * 0.8,
        [(0, 0.14), (1, 0.0), (9, 0.0)]))
    return img.resize((n, n), Image.BICUBIC)


def tile(n, side, check=True, shadow=True):
    """Transparent n×n canvas with the glass tile centred, `side` px wide."""
    N, S = n * SS, side * SS
    x0 = (N - S) // 2
    y0 = (N - S) // 2
    r = int(S * 0.3)
    box = (x0, y0, x0 + S, y0 + S)
    canvas = Image.new('RGBA', (N, N), (0, 0, 0, 0))

    mask = Image.new('L', (N, N), 0)
    ImageDraw.Draw(mask).rounded_rectangle(box, r, fill=255)

    if shadow:
        sh = Image.new('L', (N, N), 0)
        ImageDraw.Draw(sh).rounded_rectangle(
            (x0, y0 + int(S * 0.06), x0 + S, y0 + S + int(S * 0.06)),
            r, fill=150)
        sh = sh.filter(ImageFilter.GaussianBlur(S * 0.07))
        # Only outside the tile: glass must not show its own shadow.
        sh = ImageChops.subtract(sh, mask)
        layer = Image.new('RGBA', (N, N), (0, 0, 0, 0))
        layer.putalpha(sh)
        canvas = Image.alpha_composite(canvas, layer)

    # Glass fill: white, brighter at the top (inset highlight).
    grad = Image.new('L', (1, S), 0)
    for y in range(S):
        t = y / max(1, S - 1)
        grad.putpixel((0, y), int(255 * (0.20 - 0.12 * t)))
    grad = grad.resize((S, S))
    fill_a = Image.new('L', (N, N), 0)
    fill_a.paste(grad, (x0, y0))
    fill_a = ImageChops.multiply(fill_a, mask)
    fill = Image.new('RGBA', (N, N), (255, 255, 255, 0))
    fill.putalpha(fill_a)
    canvas = Image.alpha_composite(canvas, fill)

    # Rim: hairline, bright at the top, fading down.
    rim_w = max(SS, int(S * 0.012))
    rim = Image.new('L', (N, N), 0)
    ImageDraw.Draw(rim).rounded_rectangle(box, r, outline=255, width=rim_w)
    fade = Image.new('L', (1, N), 0)
    for y in range(N):
        t = min(1, max(0, (y - y0) / S))
        fade.putpixel((0, y), int(255 * (0.55 - 0.40 * t)))
    rim = ImageChops.multiply(rim, fade.resize((N, N)))
    rim_l = Image.new('RGBA', (N, N), (255, 255, 255, 0))
    rim_l.putalpha(rim)
    canvas = Image.alpha_composite(canvas, rim_l)

    if check:
        # VxCheckPainter in a box of half the tile, centred.
        cb = S * 0.5
        cx0 = x0 + (S - cb) / 2
        cy0 = y0 + (S - cb) / 2
        pts = [(0.17, 0.52), (0.41, 0.74), (0.81, 0.27)]
        pts = [(cx0 + u * cb, cy0 + v * cb) for u, v in pts]
        sw = cb * 0.092
        d = ImageDraw.Draw(canvas)
        d.line(pts, fill=(244, 244, 245, 255), width=int(round(sw)),
               joint='curve')
        for (px_, py_) in pts:
            d.ellipse((px_ - sw / 2, py_ - sw / 2, px_ + sw / 2, py_ + sw / 2),
                      fill=(244, 244, 245, 255))

    return canvas.resize((n, n), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    n = 1024
    bg = background(n)

    # Legacy / iOS icon: opaque, full bleed.
    icon = Image.alpha_composite(bg, tile(n, int(n * 0.56)))
    icon.convert('RGB').save(os.path.join(OUT, 'app_icon.png'))

    # Android adaptive icon: background + foreground (tile in the safe zone).
    bg.convert('RGB').save(os.path.join(OUT, 'app_icon_background.png'))
    tile(n, int(n * 0.48)).save(os.path.join(OUT, 'app_icon_foreground.png'))

    # Native splash: the tile alone (the app then draws the check), 92 dp at
    # xxxhdpi = 368 px, the size of the in-app mark.
    tile(400, 368, check=False, shadow=False).save(
        os.path.join(OUT, 'splash_tile.png'))
    # Android 12+: 1152 px canvas, the icon is masked to its inner circle.
    tile(1152, 368, check=False, shadow=False).save(
        os.path.join(OUT, 'splash_android12.png'))
    print('ok')


if __name__ == '__main__':
    main()
