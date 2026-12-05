#!/usr/bin/env python3
"""Render the Nezha Cyber OS wallpaper.

The artwork is original: ember sun, wind-fire wheels, lotus, ribbon and a
faint circuit grid. The generator uses Pillow and NumPy only; the CJK brush
font is optional and loaded from /tmp/nezha-fonts when present.
"""

from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "config/includes.chroot/usr/share/backgrounds/nezha/nezha-lotus.png"
DOCS_WEBP = ROOT / "docs/assets/nezha-hero.webp"
DOCS_JPG = ROOT / "docs/assets/nezha-hero.jpg"

W, H = 2560, 1600
SS = 2
WS, HS = W * SS, H * SS

INK = (5, 4, 8)
EMBER = (255, 59, 31)
FLAME = (255, 122, 24)
GOLD = (245, 196, 81)
JADE = (45, 226, 230)
CREAM = (244, 232, 212)
MAROON = (42, 7, 16)

FONT_DIR = Path("/tmp/nezha-fonts")
BRUSH = FONT_DIR / "MaShanZheng-Regular.ttf"
MONO = FONT_DIR / "JetBrainsMono-Regular.ttf"


def rgba(size: tuple[int, int] = (WS, HS)) -> Image.Image:
    return Image.new("RGBA", size, (0, 0, 0, 0))


def final(layer: Image.Image) -> Image.Image:
    return layer.resize((W, H), Image.Resampling.LANCZOS)


def add(base: Image.Image, layer: Image.Image) -> Image.Image:
    return Image.alpha_composite(base, layer)


def font(path: Path, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(path), size)


def background() -> Image.Image:
    yy, xx = np.mgrid[0:H, 0:W]
    top = np.array([5, 4, 8], dtype=np.float32)
    bottom = np.array([13, 6, 10], dtype=np.float32)
    t = np.clip(yy / H, 0, 1)[..., None]
    canvas = top * (1 - t) + bottom * t

    for cx, cy, radius, color, weight in (
        (1750, 500, 760, np.array(EMBER, np.float32), 0.34),
        (1280, 1450, 760, np.array((120, 18, 12), np.float32), 0.26),
        (520, 1180, 520, np.array((80, 20, 18), np.float32), 0.15),
        (2080, 1180, 520, np.array((90, 16, 12), np.float32), 0.15),
    ):
        dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
        falloff = np.exp(-((dist / radius) ** 2))
        canvas += falloff[..., None] * color * weight

    canvas = np.clip(canvas, 0, 255).astype(np.uint8)
    return Image.fromarray(canvas, "RGB").convert("RGBA")


def circuit_grid() -> Image.Image:
    layer = rgba((W, H))
    draw = ImageDraw.Draw(layer)
    horizon = 1010
    vp = (1280, 760)

    for index in range(-24, 25):
        x = 1280 + index * 150
        draw.line((vp[0], vp[1], x, H), fill=(45, 226, 230, 14), width=1)
    for index in range(1, 15):
        y = horizon + int(((H - horizon) * (index / 14) ** 1.8))
        draw.line((0, y, W, y), fill=(45, 226, 230, 12), width=1)

    for x, y, s in ((120, 180, 1), (2320, 260, -1), (100, 760, 1), (2410, 900, -1)):
        points = [(x, y), (x + 110 * s, y), (x + 150 * s, y + 48), (x + 150 * s, y + 190)]
        draw.line(points, fill=(45, 226, 230, 46), width=2)
        for px, py in points:
            draw.ellipse((px - 3, py - 3, px + 3, py + 3), fill=(45, 226, 230, 90))

    return layer


def ink_clouds() -> Image.Image:
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    rng = random.Random(41)
    for _ in range(26):
        x = rng.randint(80, W - 80)
        y = rng.randint(480, 1380)
        rx = rng.randint(170, 560)
        ry = rng.randint(50, 160)
        color = rng.choice(((70, 8, 12, 38), (105, 15, 14, 30), (40, 5, 8, 52), (150, 30, 20, 18)))
        draw.ellipse((x - rx, y - ry, x + rx, y + ry), fill=color)
    return layer.filter(ImageFilter.GaussianBlur(130))


def watermark() -> Image.Image:
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    brush = font(BRUSH, 430)
    draw.text((150, 225), "哪吒", font=brush, fill=(255, 59, 31, 34))
    draw.text((168, 208), "哪吒", font=brush, fill=(245, 196, 81, 58))
    return layer.filter(ImageFilter.GaussianBlur(1.4))


def sun() -> tuple[Image.Image, Image.Image]:
    yy, xx = np.mgrid[0:H, 0:W]
    cx, cy, radius = 1780, 500, 330
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    t = np.clip(dist / radius, 0, 1)

    core = np.array((255, 224, 166), np.float32)
    edge = np.array((232, 54, 42), np.float32)
    theta = np.arctan2(yy - cy, xx - cx)
    striation = 1.0 + 0.045 * np.sin(theta * 21) * (t**1.3)
    color = (core * (1 - t[..., None] ** 0.55) + edge * t[..., None] ** 0.55) * striation[..., None]
    alpha = np.where(dist <= radius, 255, 0).astype(np.uint8)

    disc = np.dstack([np.clip(color, 0, 255), alpha]).astype(np.uint8)
    disc_img = Image.fromarray(disc, "RGBA")

    draw = ImageDraw.Draw(disc_img)
    for index in range(56):
        angle = 2 * math.pi * index / 56
        long_ray = index % 3 == 0
        inner = radius + 22
        outer = radius + (92 if long_ray else 52)
        draw.line(
            (
                cx + math.cos(angle) * inner,
                cy + math.sin(angle) * inner,
                cx + math.cos(angle) * outer,
                cy + math.sin(angle) * outer,
            ),
            fill=(245, 196, 81, 52 if long_ray else 24),
            width=2 if long_ray else 1,
        )

    for index in range(3):
        r = radius * (0.58 + index * 0.1)
        draw.arc(
            (cx - r, cy - r, cx + r, cy + r),
            start=196 + index * 18,
            end=330 + index * 18,
            fill=(255, 238, 200, 26),
            width=1,
        )

    for r, alpha_ring, width in ((radius + 14, 190, 3), (radius + 42, 80, 1), (radius + 95, 34, 1)):
        draw.ellipse(
            (cx - r, cy - r, cx + r, cy + r),
            outline=(GOLD[0], GOLD[1], GOLD[2], alpha_ring),
            width=width,
        )

    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow)
    glow_draw.ellipse(
        (cx - radius - 80, cy - radius - 80, cx + radius + 80, cy + radius + 80),
        fill=(255, 74, 30, 70),
    )
    glow = glow.filter(ImageFilter.GaussianBlur(70))
    return disc_img, glow


def wheel(cx: int, cy: int, radius: int) -> tuple[Image.Image, Image.Image]:
    layer = rgba()
    draw = ImageDraw.Draw(layer)
    outer = radius
    inner = radius * 0.76
    hub = radius * 0.14

    draw.ellipse(
        (cx - outer, cy - outer, cx + outer, cy + outer),
        outline=(255, 122, 24, 190),
        width=10,
    )
    draw.ellipse(
        (cx - outer + 22, cy - outer + 22, cx + outer - 22, cy + outer - 22),
        outline=(245, 196, 81, 120),
        width=3,
    )
    draw.ellipse(
        (cx - inner, cy - inner, cx + inner, cy + inner),
        outline=(255, 59, 31, 150),
        width=4,
    )

    for index in range(8):
        angle = math.radians(index * 45 + 22.5)
        x1 = cx + math.cos(angle) * hub
        y1 = cy + math.sin(angle) * hub
        x2 = cx + math.cos(angle) * inner
        y2 = cy + math.sin(angle) * inner
        draw.line((x1, y1, x2, y2), fill=(245, 196, 81, 160), width=4)

        fx = cx + math.cos(angle) * (outer - 6)
        fy = cy + math.sin(angle) * (outer - 6)
        spread = 0.18
        for side in (-1, 1):
            a1 = angle + side * spread
            a2 = angle + side * spread * 2.4
            tip = (cx + math.cos(a2) * (outer + 48), cy + math.sin(a2) * (outer + 48))
            draw.polygon(
                [
                    (fx, fy),
                    (cx + math.cos(a1) * (outer + 14), cy + math.sin(a1) * (outer + 14)),
                    tip,
                ],
                fill=(255, 98, 32, 170),
                outline=(255, 196, 90, 80),
            )

    draw.ellipse(
        (cx - hub * 1.4, cy - hub * 1.4, cx + hub * 1.4, cy + hub * 1.4),
        fill=(245, 196, 81, 220),
        outline=(255, 245, 220, 230),
        width=2,
    )

    for index in range(3):
        r = inner + 26 + index * 22
        draw.arc(
            (cx - r, cy - r, cx + r, cy + r),
            start=200 + index * 16,
            end=330 + index * 16,
            fill=(45, 226, 230, 80 - index * 18),
            width=2,
        )

    for index in range(6):
        start_angle = index * 60 + 12
        r = outer + 16
        draw.arc(
            (cx - r, cy - r, cx + r, cy + r),
            start=start_angle,
            end=start_angle + 24,
            fill=(255, 122, 24, 150),
            width=8,
        )

    glow = layer.filter(ImageFilter.GaussianBlur(32))
    halo = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    halo_draw = ImageDraw.Draw(halo)
    halo_draw.ellipse(
        (cx - outer - 40, cy - outer - 40, cx + outer + 40, cy + outer + 40),
        outline=(255, 86, 30, 90),
        width=24,
    )
    halo = halo.filter(ImageFilter.GaussianBlur(34))
    return layer, add(glow, halo)


def petal_points(
    cx: float, cy: float, angle: float, length: float, width: float, twist: float = 0.25
) -> list[tuple[float, float]]:
    points: list[tuple[float, float]] = []
    for t in np.linspace(0, 1, 72):
        along = length * t
        across = width * math.sin(math.pi * t) * (1 - 0.28 * t) + twist * length * t * t
        px = math.cos(angle) * across + math.sin(angle) * along
        py = math.sin(angle) * across - math.cos(angle) * along
        points.append((cx + px, cy + py))
    return points


def scaled(points: list[tuple[float, float]], cx: float, cy: float, scale: float) -> list[tuple[float, float]]:
    return [(cx + (x - cx) * scale, cy + (y - cy) * scale) for x, y in points]


def lotus() -> tuple[Image.Image, Image.Image]:
    layer = rgba()
    draw = ImageDraw.Draw(layer)
    cx, cy = 1280 * SS, 1440 * SS

    aura = rgba()
    aura_draw = ImageDraw.Draw(aura)
    aura_draw.ellipse((cx - 520 * SS, cy - 190 * SS, cx + 520 * SS, cy + 180 * SS), fill=(255, 59, 31, 62))
    aura = aura.filter(ImageFilter.GaussianBlur(100))

    outer = (-80, -55, -29, 0, 29, 55, 80)
    for index, deg in enumerate(outer):
        angle = math.radians(deg)
        pts = petal_points(cx, cy, angle, 390 * SS, 122 * SS, twist=0.28 if index % 2 else 0.14)
        draw.polygon(pts, fill=(44, 7, 11, 246), outline=(196, 44, 28, 230))
        draw.line((cx, cy, pts[-1][0], pts[-1][1]), fill=(245, 196, 81, 38), width=3)
        draw.line(pts, fill=(245, 196, 81, 65), width=3)
        wire = scaled(pts, cx, cy, 1.035)
        draw.line(wire + [wire[0]], fill=(45, 226, 230, 45), width=2)

    for index, deg in enumerate((-62, -32, 0, 32, 62)):
        angle = math.radians(deg)
        pts = petal_points(cx, cy, angle, 285 * SS, 88 * SS, twist=0.18 if index % 2 else 0.1)
        draw.polygon(pts, fill=(88, 14, 17, 248), outline=(236, 72, 38, 235))
        draw.line((cx, cy, pts[-1][0], pts[-1][1]), fill=(245, 196, 81, 68), width=3)
        draw.line(pts, fill=(245, 196, 81, 95), width=3)

    for index, deg in enumerate((-42, -14, 14, 42)):
        angle = math.radians(deg)
        pts = petal_points(cx, cy, angle, 195 * SS, 58 * SS, twist=0.12)
        draw.polygon(pts, fill=(142, 28, 22, 248), outline=(245, 196, 81, 230))
        draw.line((cx, cy, pts[-1][0], pts[-1][1]), fill=(255, 226, 170, 105), width=3)
        draw.line(pts, fill=(255, 226, 170, 130), width=3)

    draw.ellipse((cx - 56 * SS, cy - 56 * SS, cx + 56 * SS, cy + 56 * SS), fill=(245, 196, 81, 240), outline=(255, 244, 220, 240), width=3)
    draw.ellipse((cx - 26 * SS, cy - 26 * SS, cx + 26 * SS, cy + 26 * SS), fill=(255, 122, 24, 255))
    draw.ellipse((cx - 12 * SS, cy - 12 * SS, cx + 12 * SS, cy + 12 * SS), fill=(255, 244, 220, 255))

    glow = layer.filter(ImageFilter.GaussianBlur(30))
    return layer, add(aura, glow)


def bezier(points: list[tuple[float, float]], steps: int = 320) -> list[tuple[float, float]]:
    p0, p1, p2, p3 = points
    out = []
    for t in np.linspace(0, 1, steps):
        u = 1 - t
        x = u**3 * p0[0] + 3 * u**2 * t * p1[0] + 3 * u * t**2 * p2[0] + t**3 * p3[0]
        y = u**3 * p0[1] + 3 * u**2 * t * p1[1] + 3 * u * t**2 * p2[1] + t**3 * p3[1]
        out.append((x, y))
    return out


def ribbon(points: list[tuple[float, float]], width: int, alpha: int, colors: tuple[tuple[int, int, int], ...]) -> Image.Image:
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    path = bezier(points)
    for index in range(len(path) - 1):
        t = index / max(1, len(path) - 2)
        position = t * (len(colors) - 1)
        index_a = min(len(colors) - 1, int(position))
        index_b = min(len(colors) - 1, index_a + 1)
        blend = position - index_a
        color = tuple(int(colors[index_a][j] * (1 - blend) + colors[index_b][j] * blend) for j in range(3))
        w = max(1, int(width * (0.65 + 0.55 * math.sin(math.pi * t))))
        draw.line((path[index], path[index + 1]), fill=(24, 3, 6, int(alpha * 0.55)), width=int(w * 1.9))
        draw.line((path[index], path[index + 1]), fill=(*color, alpha), width=w)
    draw.line(path, fill=(255, 238, 200, int(alpha * 0.32)), width=max(1, width // 5))
    return layer


def circle_frame() -> Image.Image:
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    cx, cy = 1280, 880
    for radius, start_angle, end_angle, color, width in (
        (790, 198, 342, (245, 196, 81, 26), 2),
        (760, 8, 152, (45, 226, 230, 18), 1),
        (835, 210, 330, (255, 59, 31, 18), 1),
    ):
        draw.arc(
            (cx - radius, cy - radius, cx + radius, cy + radius),
            start=start_angle,
            end=end_angle,
            fill=color,
            width=width,
        )
    for angle in range(198, 343, 12):
        rad = math.radians(angle)
        x = cx + math.cos(rad) * 790
        y = cy + math.sin(rad) * 790
        draw.ellipse((x - 2, y - 2, x + 2, y + 2), fill=(245, 196, 81, 55))
    return layer


def seal(layer: Image.Image) -> None:
    if not BRUSH.exists() or not MONO.exists():
        return
    draw = ImageDraw.Draw(layer)
    x, y, size = 96, 1350, 160
    draw.rounded_rectangle(
        (x, y, x + size, y + size),
        radius=18,
        fill=(206, 36, 27, 235),
        outline=(245, 196, 81, 220),
        width=3,
    )
    draw.rounded_rectangle(
        (x + 10, y + 10, x + size - 10, y + size - 10),
        radius=10,
        outline=(255, 238, 214, 95),
        width=1,
    )

    brush = font(BRUSH, 54)
    for row, characters in enumerate(("哪吒", "网安")):
        for col, char in enumerate(characters):
            bbox = draw.textbbox((0, 0), char, font=brush)
            tw = bbox[2] - bbox[0]
            th = bbox[3] - bbox[1]
            draw.text(
                (x + 22 + col * 58 + (54 - tw) / 2, y + 20 + row * 62 + (56 - th) / 2 - bbox[1]),
                char,
                font=brush,
                fill=(255, 240, 220, 240),
            )

    mono = font(MONO, 18)
    draw.text((x, y - 32), "NEZHA CYBER OS", font=mono, fill=(45, 226, 230, 200))


def wordmark(layer: Image.Image) -> None:
    if not BRUSH.exists() or not MONO.exists():
        return
    draw = ImageDraw.Draw(layer)
    draw.text(
        (W / 2, 1518),
        "哪吒网络安全",
        anchor="mm",
        font=font(BRUSH, 30),
        fill=(245, 196, 81, 220),
    )
    draw.text(
        (W / 2, 1562),
        "NEZHA CYBER OS / FORGED IN EMBER",
        anchor="mm",
        font=font(MONO, 17),
        fill=(198, 178, 158, 175),
    )


def embers(seed: int = 20260301) -> tuple[Image.Image, Image.Image]:
    rng = random.Random(seed)
    sharp = rgba((W, H))
    glow = rgba((W, H))
    sharp_draw = ImageDraw.Draw(sharp)
    glow_draw = ImageDraw.Draw(glow)

    for _ in range(520):
        x = rng.uniform(0, W)
        y = rng.uniform(0, H)
        near = min(
            math.hypot(x - 1780, y - 500) - 500,
            math.hypot(x - 560, y - 1220) - 300,
            math.hypot(x - 2000, y - 1220) - 300,
            math.hypot(x - 1280, y - 1440) - 300,
        )
        if near > 0 and rng.random() < 0.62:
            continue
        size = rng.choice((1, 1, 1, 2, 2, 3, 4))
        color = rng.choice((EMBER, FLAME, GOLD, JADE))
        alpha = rng.randint(50, 220)
        sharp_draw.ellipse((x - size, y - size, x + size, y + size), fill=(*color, alpha))
        glow_draw.ellipse((x - size * 4, y - size * 4, x + size * 4, y + size * 4), fill=(*color, alpha // 5))

    glow = glow.filter(ImageFilter.GaussianBlur(16))
    return sharp, glow


def finish(base: Image.Image) -> Image.Image:
    arr = np.asarray(base.convert("RGB")).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    dist = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2)
    vignette = np.clip(1.0 - 0.38 * dist**2, 0.5, 1.0)[..., None]
    arr *= vignette

    scan = np.ones((H, W), np.float32)
    scan[::4, :] = 0.965
    arr *= scan[..., None]

    for block, amplitude in ((36, 3.2), (140, 2.0)):
        small = np.random.default_rng(block).normal(0, 1, (H // block + 3, W // block + 3))
        noise = Image.fromarray(((small - small.min()) / max(1e-6, small.max() - small.min()) * 255).astype(np.uint8), "L")
        noise = noise.resize((W, H), Image.Resampling.BICUBIC)
        arr += (np.asarray(noise, dtype=np.float32)[..., None] - 127.5) * (amplitude / 127.5)

    rng = np.random.default_rng(7)
    arr += rng.normal(0, 1.9, (H, W, 1))
    arr = np.clip(arr, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGB")


def main() -> None:
    if not BRUSH.exists() or not MONO.exists():
        raise SystemExit(
            "missing fonts: place MaShanZheng-Regular.ttf and JetBrainsMono-Regular.ttf in "
            f"{FONT_DIR}"
        )

    base = background()
    base = add(base, ink_clouds())
    base = add(base, watermark())
    base = add(base, circuit_grid())
    base = add(base, circle_frame())

    disc, disc_glow = sun()
    base = add(base, disc_glow)
    base = add(base, disc)

    back = rgba((W, H))
    back = add(back, ribbon(((80, 300), (700, 1180), (1560, 220), (2500, 980)), 26, 200, (EMBER, FLAME, GOLD)))
    back = add(back, ribbon(((2460, 240), (1540, 740), (960, 520), (120, 1010)), 15, 165, (GOLD, EMBER, FLAME)))
    back = add(back, back.filter(ImageFilter.GaussianBlur(22)))
    base = add(base, back)

    for cx, cy, r in ((560, 1220, 245), (2000, 1220, 245)):
        wheel_layer, wheel_glow = wheel(cx * SS, cy * SS, r * SS)
        base = add(base, final(wheel_glow))
        base = add(base, final(wheel_layer))

    lotus_layer, lotus_glow = lotus()
    base = add(base, final(lotus_glow))
    base = add(base, final(lotus_layer))

    front = rgba((W, H))
    front = add(front, ribbon(((260, 1510), (900, 1220), (1580, 1530), (2330, 1200)), 10, 145, (JADE, GOLD, EMBER)))
    base = add(base, front)

    sharp, glow = embers()
    base = add(base, glow)
    base = add(base, sharp)

    seal_layer = rgba((W, H))
    seal(seal_layer)
    wordmark(seal_layer)
    base = add(base, seal_layer)

    result = finish(base)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    DOCS_WEBP.parent.mkdir(parents=True, exist_ok=True)
    result.save(OUT, optimize=True)
    hero = result.resize((1920, 1200), Image.Resampling.LANCZOS)
    hero.save(DOCS_WEBP, "WEBP", quality=87, method=6)
    hero.save(DOCS_JPG, "JPEG", quality=88, optimize=True, progressive=True)
    print(f"wrote {OUT}, {DOCS_WEBP} and {DOCS_JPG}")


if __name__ == "__main__":
    main()
