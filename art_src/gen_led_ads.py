"""Generate crisp, seamless 1024x1024 Moscow LED ad atlas (4 horizontal 1024x256 bands).

Fixes missing '₽' tofu glyph ('690□' -> '690 РУБ.') and right-edge text clipping,
with clean horizontal padding so fract(UV.x) wraps seamlessly as a ticker on both
wide facade boards and narrow vertical Moscow cityformat pylons.
"""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

OUT_PATH = Path(__file__).resolve().parent.parent / "assets" / "textures" / "moscow_led_ads.png"

W, H = 1024, 1024
BAND_H = 256

FONT_BOLD_CANDIDATES = [
    "C:/Windows/Fonts/arialbd.ttf",
    "C:/Windows/Fonts/segoeuib.ttf",
    "C:/Windows/Fonts/calibrib.ttf",
]
FONT_REG_CANDIDATES = [
    "C:/Windows/Fonts/arial.ttf",
    "C:/Windows/Fonts/segoeui.ttf",
]


def load_font(candidates: list[str], size: int) -> ImageFont.FreeTypeFont:
    for p in candidates:
        if Path(p).exists():
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


BANDS = [
    {
        "bg_top": (8, 24, 38),
        "bg_bot": (14, 42, 66),
        "accent": (44, 242, 255),
        "accent_dim": (18, 96, 120),
        "badge_bg": (22, 180, 200),
        "badge_fg": (6, 18, 28),
        "badge": "ПРО",
        "kicker": "САМОКАТ ПРО  ·  СИНДИКАТ  ·  ЗАРЯД 100%",
        "headline": "ДОСТАВКА 15 МИН  ·  ПРОМО: ПАТРИКИ",
        "text_fg": (235, 252, 255),
    },
    {
        "bg_top": (34, 18, 8),
        "bg_bot": (58, 30, 12),
        "accent": (255, 186, 76),
        "accent_dim": (132, 74, 24),
        "badge_bg": (238, 152, 42),
        "badge_fg": (28, 14, 6),
        "badge": "24/7",
        "kicker": "КОФЕ-ХАБ  ·  СВЕЖАЯ ОБЖАРКА  ·  ЦЕНТР",
        "headline": "РАФ И МАТЧА-ЛАТТЕ 690 РУБ.",
        "text_fg": (255, 244, 224),
    },
    {
        "bg_top": (38, 8, 14),
        "bg_bot": (66, 12, 22),
        "accent": (255, 78, 106),
        "accent_dim": (138, 26, 44),
        "badge_bg": (232, 44, 72),
        "badge_fg": (255, 245, 248),
        "badge": "РКН",
        "kicker": "РОСКОМНАДЗОР-ТЯН  ·  ОФИЦИАЛЬНО  ·  ГОСТ",
        "headline": "СОХРАНЯЙТЕ СПОКОЙСТВИЕ  ·  VPN 403",
        "text_fg": (255, 236, 240),
    },
    {
        "bg_top": (8, 34, 24),
        "bg_bot": (14, 58, 40),
        "accent": (106, 242, 168),
        "accent_dim": (30, 118, 76),
        "badge_bg": (68, 212, 134),
        "badge_fg": (6, 26, 16),
        "badge": "ДОМ",
        "kicker": "ОРДЕН ИПОТЕКИ  ·  У МКАД  ·  КЛЮЧИ СЕГОДНЯ",
        "headline": "БЕЗ ПЕРВОГО ВЗНОСА  ·  29.9% ГОДОВЫХ",
        "text_fg": (236, 255, 244),
    },
]


def fit_font(draw: ImageDraw.ImageDraw, text: str, max_w: int, start_size: int, min_size: int = 24) -> ImageFont.FreeTypeFont:
    for sz in range(start_size, min_size - 1, -2):
        f = load_font(FONT_BOLD_CANDIDATES, sz)
        bbox = draw.textbbox((0, 0), text, font=f)
        if (bbox[2] - bbox[0]) <= max_w:
            return f
    return load_font(FONT_BOLD_CANDIDATES, min_size)


def draw_band(img: Image.Image, band_idx: int, spec: dict) -> None:
    y0 = band_idx * BAND_H
    draw = ImageDraw.Draw(img)

    # Vertical gradient fill
    r0, g0, b0 = spec["bg_top"]
    r1, g1, b1 = spec["bg_bot"]
    for dy in range(BAND_H):
        t = dy / float(BAND_H - 1)
        col = (
            int(r0 + (r1 - r0) * t),
            int(g0 + (g1 - g0) * t),
            int(b0 + (b1 - b0) * t),
            255,
        )
        draw.line([(0, y0 + dy), (W - 1, y0 + dy)], fill=col)

    # Subtle LED grid accents & top/bottom accent rails (seamless horizontally)
    accent = spec["accent"] + (255,)
    accent_dim = spec["accent_dim"] + (255,)
    draw.rectangle([0, y0 + 8, W - 1, y0 + 14], fill=accent)
    draw.rectangle([0, y0 + BAND_H - 15, W - 1, y0 + BAND_H - 9], fill=accent)
    for gx in range(0, W, 64):
        draw.line([(gx, y0 + 18), (gx, y0 + BAND_H - 19)], fill=accent_dim, width=1)

    # Left badge pill (with generous left padding >= 36px for seamless wrap)
    pad_left = 40
    badge_w = 112
    badge_h = 84
    by0 = y0 + (BAND_H - badge_h) // 2
    draw.rounded_rectangle(
        [pad_left, by0, pad_left + badge_w, by0 + badge_h],
        radius=14,
        fill=spec["badge_bg"] + (255,),
        outline=accent,
        width=3,
    )
    badge_font = fit_font(draw, spec["badge"], badge_w - 18, 42, 22)
    bb = draw.textbbox((0, 0), spec["badge"], font=badge_font)
    bw, bh = bb[2] - bb[0], bb[3] - bb[1]
    draw.text(
        (pad_left + (badge_w - bw) // 2 - bb[0], by0 + (badge_h - bh) // 2 - bb[1]),
        spec["badge"],
        font=badge_font,
        fill=spec["badge_fg"] + (255,),
    )

    # Text block with safe right margin (>= 52px before right edge separator)
    text_x = pad_left + badge_w + 30
    max_text_w = W - text_x - 56

    kicker_font = fit_font(draw, spec["kicker"], max_text_w, 30, 18)
    head_font = fit_font(draw, spec["headline"], max_text_w, 54, 28)

    # Kicker row
    ky = y0 + 50
    draw.text((text_x, ky), spec["kicker"], font=kicker_font, fill=accent)

    # Divider line between kicker and headline
    draw.rectangle([text_x, y0 + 96, W - 56, y0 + 100], fill=accent_dim)

    # Headline row with soft dark drop shadow for maximum readability on LED screens
    hy = y0 + 122
    draw.text((text_x + 3, hy + 3), spec["headline"], font=head_font, fill=(0, 0, 0, 220))
    draw.text((text_x, hy), spec["headline"], font=head_font, fill=spec["text_fg"] + (255,))

    # Right-edge subtle vertical ticker separator diamond (marks seamless loop boundary)
    cx = W - 20
    cy = y0 + BAND_H // 2
    draw.polygon([(cx, cy - 12), (cx + 9, cy), (cx, cy + 12), (cx - 9, cy)], fill=accent)


def main() -> None:
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    for i, spec in enumerate(BANDS):
        draw_band(img, i, spec)
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT_PATH, "PNG")
    print(f"Wrote {OUT_PATH} ({img.size[0]}x{img.size[1]})")


if __name__ == "__main__":
    main()
