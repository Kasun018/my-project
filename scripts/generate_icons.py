#!/usr/bin/env python3
"""Generate crisp, anti-aliased PNG icons for PulseRemind at 16, 32, 48, and 128 px."""
from pathlib import Path
from PIL import Image, ImageDraw

OUT_DIR = Path(__file__).resolve().parent.parent / "icons"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def draw_icon(size: int) -> Image.Image:
    # Render at 4x for smooth anti-aliasing
    scale = 4
    s = size * scale
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    pad = int(s * 0.04)
    radius = int(s * 0.24)

    # Rich ocean-teal squircle base with subtle vertical depth
    top_color = (14, 148, 178)    # #0e94b2
    bot_color = (11, 98, 128)     # #0b6280
    mask = Image.new("L", (s, s), 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle([pad, pad, s - pad - 1, s - pad - 1], radius=radius, fill=255)

    grad = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grad)
    for y in range(s):
        t = y / max(1, s - 1)
        r = int(top_color[0] * (1 - t) + bot_color[0] * t)
        g = int(top_color[1] * (1 - t) + bot_color[1] * t)
        b = int(top_color[2] * (1 - t) + bot_color[2] * t)
        gd.line([(0, y), (s, y)], fill=(r, g, b, 255))

    img.paste(grad, (0, 0), mask)

    # Subtle inner top highlight arc
    cx, cy = s / 2, s / 2
    ring_r = s * 0.31
    stroke = max(scale * 1.4, s * 0.068)

    # Outer reminder ring (white)
    d.ellipse(
        [cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r],
        outline=(255, 255, 255, 240),
        width=int(stroke),
    )

    # Small notification bell dot on top-right
    dot_r = s * 0.105
    dot_cx = cx + ring_r * 0.72
    dot_cy = cy - ring_r * 0.72
    # Halo cutout for separation
    halo = dot_r * 1.32
    d.ellipse([dot_cx - halo, dot_cy - halo, dot_cx + halo, dot_cy + halo], fill=(13, 126, 155, 255))
    d.ellipse([dot_cx - dot_r, dot_cy - dot_r, dot_cx + dot_r, dot_cy + dot_r], fill=(255, 196, 61, 255))

    # Crisp play triangle inside the ring (symbolizing auto-open & play)
    tri_size = s * 0.19
    tx = cx + s * 0.025
    ty = cy
    triangle = [
        (tx - tri_size * 0.58, ty - tri_size * 0.76),
        (tx - tri_size * 0.58, ty + tri_size * 0.76),
        (tx + tri_size * 0.86, ty),
    ]
    d.polygon(triangle, fill=(255, 255, 255, 255))

    return img.resize((size, size), Image.Resampling.LANCZOS)


def main() -> None:
    for size in (16, 32, 48, 128):
        icon = draw_icon(size)
        out_path = OUT_DIR / f"icon{size}.png"
        icon.save(out_path, format="PNG")
        print(f"Generated {out_path} ({size}x{size})")


if __name__ == "__main__":
    main()
