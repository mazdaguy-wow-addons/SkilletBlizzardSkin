"""Vendor Recipes logo (400x400 PNG, framed) and in-game icon (64x64 TGA, frameless). Original artwork:
a parchment recipe scroll with a red map pin (where to buy it), on Beast Trainer's forest green.
    python make_vr.py <pylibs> <out dir>"""
import math, os, sys
sys.path.insert(0, sys.argv[1])
from PIL import Image, ImageDraw, ImageFilter, ImageChops

OUT = sys.argv[2]


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def radial(size, inner, outer, cx=0.5, cy=0.45, power=1.4):
    small = 160
    img = Image.new("RGB", (small, small))
    px = img.load()
    for y in range(small):
        for x in range(small):
            d = math.hypot(x / small - cx, y / small - cy) / 0.75
            px[x, y] = lerp(inner, outer, min(1, d) ** power)
    return img.resize((size, size), Image.BICUBIC)


def gradient(W, top, bottom, horizontal=False):
    g = Image.new("RGB", (1, 256))
    for y in range(256):
        g.putpixel((0, y), lerp(top, bottom, y / 255))
    g = g.resize((W, W))
    return g.rotate(90) if horizontal else g


def shaded(W, S, mask, top, bottom, outline, width, shadow=True, highlight=0.45):
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    if shadow:
        sh = ImageChops.offset(mask.filter(ImageFilter.GaussianBlur(8 * S)), 0, max(1, int(6 * S))).point(lambda v: v * 0.7)
        layer.paste((0, 0, 0, 255), (0, 0), sh)
    if width:
        layer.paste(outline + (255,), (0, 0), mask.filter(ImageFilter.MaxFilter(int(width) * 2 + 1)))
    layer.paste(gradient(W, top, bottom), (0, 0), mask)
    if highlight:
        hi = ImageChops.subtract(mask, ImageChops.offset(mask, 0, max(1, int(5 * S)))).filter(ImageFilter.GaussianBlur(1.5 * S))
        layer.paste((255, 250, 225, 255), (0, 0), hi.point(lambda v: v * highlight))
    return layer


def emblem(size, framed):
    """Draws in a 400-unit space scaled to size*4, then downsamples."""
    S = size * 4 / 400
    W = int(400 * S)
    u = lambda v: int(v * S)
    canvas = radial(W, (44, 92, 60), (7, 20, 13)).convert("RGBA")

    if framed:
        tex = Image.new("L", (W, W), 0)
        td = ImageDraw.Draw(tex)
        for i in range(-W, W, u(22)):
            td.line([(i, 0), (i + W, W)], fill=14, width=max(1, u(3)))
        canvas = Image.composite(Image.new("RGBA", (W, W), (255, 255, 255, 255)), canvas, tex.filter(ImageFilter.GaussianBlur(S)))
        frame = Image.new("L", (W, W), 0)
        fd = ImageDraw.Draw(frame)
        fd.rounded_rectangle([u(10), u(10), W - u(10), W - u(10)], radius=u(56), fill=255)
        fd.rounded_rectangle([u(25), u(25), W - u(25), W - u(25)], radius=u(44), fill=0)
        canvas.alpha_composite(shaded(W, S, frame, (250, 214, 120), (150, 96, 30), (58, 34, 8), u(3), shadow=False))
        inner = Image.new("L", (W, W), 0)
        ImageDraw.Draw(inner).rounded_rectangle([u(34), u(34), W - u(34), W - u(34)], radius=u(38), outline=255, width=max(1, u(2)))
        canvas.paste((214, 170, 80, 255), (0, 0), inner.point(lambda v: v * 0.6))
        k = 0.84      # artwork scale inside the frame
        ox, oy = 0, 0
    else:
        k = 1.0        # fill the icon
        ox, oy = 0, 0
    P = lambda x, y: (u(200 + (x - 200) * k + ox), u(200 + (y - 200) * k + oy))

    def mask():
        return Image.new("L", (W, W), 0)
    def circle(cx, cy, r):
        m = mask(); a0, b0 = P(cx - r, cy - r); a1, b1 = P(cx + r, cy + r)
        ImageDraw.Draw(m).ellipse([a0, b0, a1, b1], fill=255); return m
    # portrait ring (Blizzard's profession window has the icon in a round frame)
    ring = ImageChops.subtract(circle(200, 200, 168), circle(200, 200, 146))
    canvas.alpha_composite(shaded(W, S, ring, (250, 214, 120), (150, 96, 30), (58, 34, 8), u(3 * k)))
    inside = circle(200, 200, 146)
    dark = Image.new("RGBA", (W, W), (0, 0, 0, 0)); dark.paste((14, 32, 22, 150), (0, 0), inside)
    canvas.alpha_composite(dark)
    # the skillet: handle, then pan
    handle = mask()
    ImageDraw.Draw(handle).polygon([P(244, 236), P(258, 222), P(334, 298), P(316, 316)], fill=255)
    knob = circle(326, 306, 17)
    handle = ImageChops.lighter(handle, knob)
    canvas.alpha_composite(shaded(W, S, handle, (150, 110, 70), (90, 60, 34), (30, 18, 8), u(3 * k)))
    rim = circle(182, 182, 92)
    canvas.alpha_composite(shaded(W, S, rim, (120, 124, 132), (54, 56, 62), (16, 16, 20), u(4 * k)))
    inner = circle(182, 182, 74)
    canvas.alpha_composite(shaded(W, S, inner, (40, 42, 48), (22, 22, 26), (10, 10, 12), 0, shadow=False, highlight=0))
    # a sizzling gold egg-yolk glint, the Blizzard-gold touch
    yolk = circle(176, 176, 26)
    canvas.alpha_composite(shaded(W, S, yolk, (255, 226, 132), (210, 140, 30), (90, 50, 8), u(2 * k), shadow=False, highlight=0.5))
    white = ImageChops.subtract(circle(182, 186, 52), circle(176, 176, 28))
    w = Image.new("RGBA", (W, W), (0, 0, 0, 0)); w.paste((246, 240, 226, 235), (0, 0), white.filter(ImageFilter.GaussianBlur(1.2 * S)))
    canvas.alpha_composite(w)
    canvas.alpha_composite(shaded(W, S, yolk, (255, 226, 132), (210, 140, 30), (90, 50, 8), u(2 * k), shadow=False, highlight=0.5))

    if framed:
        corner = Image.new("L", (W, W), 0)
        ImageDraw.Draw(corner).rounded_rectangle([0, 0, W, W], radius=u(64), fill=255)
        final = Image.new("RGBA", (W, W), (12, 26, 17, 255))
        final.paste(canvas, (0, 0), corner)
        canvas = final
    return canvas.resize((size, size), Image.LANCZOS)


logo = emblem(400, True).convert("RGB")
logo.save(os.path.join(OUT, "sbs-logo.png"), "PNG", optimize=True)
icon = emblem(64, False)
icon.save(os.path.join(OUT, "sbs-icon.tga"), "TGA", compression=None)
icon.save(os.path.join(OUT, "sbs-icon-preview.png"))
icon.resize((18, 18), Image.LANCZOS).resize((72, 72), Image.NEAREST).save(os.path.join(OUT, "sbs-icon-18px.png"))
print("saved sbs")
