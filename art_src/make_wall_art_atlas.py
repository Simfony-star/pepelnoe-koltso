import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT_WALL = r"C:\Users\Simfony\Desktop\ms\assets\textures\moscow_wall_art.png"
OUT_GROUND = r"C:\Users\Simfony\Desktop\ms\assets\textures\moscow_ground_decals.png"

FONT_DIR = r"C:\Windows\Fonts"


def load_font(name: str, size: int) -> ImageFont.FreeTypeFont:
    path = os.path.join(FONT_DIR, name)
    if not os.path.exists(path):
        path = os.path.join(FONT_DIR, "arialbd.ttf")
    return ImageFont.truetype(path, size)


def hex_rgba(h: str, alpha: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def draw_centered_text(
    draw: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    text: str,
    font: ImageFont.FreeTypeFont,
    fill: tuple[int, int, int, int],
    outline: tuple[int, int, int, int] | None = None,
    outline_w: int = 2,
) -> None:
    x0, y0, x1, y1 = box
    cx = (x0 + x1) * 0.5
    cy = (y0 + y1) * 0.5
    bbox = draw.textbbox((0, 0), text, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    tx = cx - tw * 0.5 - bbox[0]
    ty = cy - th * 0.5 - bbox[1]
    if outline is not None and outline_w > 0:
        for ox in range(-outline_w, outline_w + 1):
            for oy in range(-outline_w, outline_w + 1):
                if ox * ox + oy * oy <= outline_w * outline_w + 1:
                    draw.text((tx + ox, ty + oy), text, font=font, fill=outline)
    draw.text((tx, ty), text, font=font, fill=fill)


def fit_text(font_name: str, text: str, max_w: int, start_size: int, min_size: int = 16) -> ImageFont.FreeTypeFont:
    tmp = ImageDraw.Draw(Image.new("RGBA", (16, 16)))
    sz = start_size
    while sz >= min_size:
        f = load_font(font_name, sz)
        bb = tmp.textbbox((0, 0), text, font=f)
        if (bb[2] - bb[0]) <= max_w:
            return f
        sz -= 2
    return load_font(font_name, min_size)


def add_weathered_noise(tile: Image.Image, rng: random.Random, strength: int = 16) -> None:
    w, h = tile.size
    px = tile.load()
    for _ in range((w * h) // 16):
        x = rng.randrange(w)
        y = rng.randrange(h)
        r, g, b, a = px[x, y]
        if a < 80:
            continue
        d = rng.randint(-strength, strength)
        px[x, y] = (
            max(0, min(255, r + d)),
            max(0, min(255, g + d)),
            max(0, min(255, b + d)),
            a,
        )


def add_tape_corners(draw: ImageDraw.ImageDraw, rect: tuple[int, int, int, int]) -> None:
    x0, y0, x1, y1 = rect
    tape = (232, 218, 178, 225)
    edge = (180, 166, 128, 235)
    draw.polygon([(x0 - 4, y0 + 18), (x0 + 20, y0 - 4), (x0 + 30, y0 + 6), (x0 + 6, y0 + 28)], fill=tape, outline=edge)
    draw.polygon([(x1 - 22, y0 - 4), (x1 + 4, y0 + 18), (x1 - 6, y0 + 28), (x1 - 30, y0 + 6)], fill=tape, outline=edge)


def draw_fascia_base(w: int, h: int, bg: str, border: str, trim: str | None = None) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    tile = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    pad = 8
    d.rounded_rectangle((pad, pad, w - pad, h - pad), radius=12, fill=hex_rgba(bg), outline=hex_rgba(border), width=6)
    if trim:
        d.rounded_rectangle((pad + 9, pad + 9, w - pad - 9, h - pad - 9), radius=8, outline=hex_rgba(trim), width=2)
    return tile, d


def make_coffee_fascia(rng: random.Random) -> Image.Image:
    tile, d = draw_fascia_base(512, 128, "#123d32", "#e6b84c", "#8fc9a8")
    # Coffee cup motif on left
    d.rounded_rectangle((32, 46, 78, 92), radius=10, fill=hex_rgba("#f5edd6"))
    d.arc((70, 52, 92, 80), -90, 90, fill=hex_rgba("#f5edd6"), width=5)
    d.line([(46, 26), (42, 39)], fill=hex_rgba("#ffd980"), width=4)
    d.line([(60, 22), (56, 39)], fill=hex_rgba("#ffd980"), width=4)
    f = fit_text("impact.ttf", "КОФЕ · МАТЧА · РАФ", 368, 42)
    draw_centered_text(d, (104, 18, 488, 110), "КОФЕ · МАТЧА · РАФ", f, hex_rgba("#fff3cf"), hex_rgba("#09211a"), 3)
    add_weathered_noise(tile, rng, 10)
    return tile


def make_apteka_fascia(rng: random.Random) -> Image.Image:
    tile, d = draw_fascia_base(512, 128, "#eef9f1", "#169c52", "#88ddb0")
    # Bright green medical cross on left
    d.rounded_rectangle((28, 28, 96, 98), radius=10, fill=hex_rgba("#169c52"))
    d.rectangle((54, 38, 70, 88), fill=hex_rgba("#ffffff"))
    d.rectangle((38, 55, 86, 71), fill=hex_rgba("#ffffff"))
    f = fit_text("arialbd.ttf", "АПТЕКА 24/7", 365, 50)
    draw_centered_text(d, (108, 18, 488, 110), "АПТЕКА 24/7", f, hex_rgba("#0c6e38"), hex_rgba("#ffffff"), 2)
    add_weathered_noise(tile, rng, 8)
    return tile


def make_bakery_fascia(rng: random.Random) -> Image.Image:
    tile, d = draw_fascia_base(512, 128, "#6b1d24", "#e8b44c", "#c95f52")
    # Croissant / loaf motif
    d.ellipse((28, 42, 96, 86), fill=hex_rgba("#f0b84f"), outline=hex_rgba("#8c4a14"), width=3)
    d.arc((36, 46, 88, 82), 190, 350, fill=hex_rgba("#fff0c4"), width=3)
    f = fit_text("georgiaz.ttf", "БУЛОЧНАЯ · ХЛЕБ", 368, 42)
    draw_centered_text(d, (108, 18, 488, 110), "БУЛОЧНАЯ · ХЛЕБ", f, hex_rgba("#ffebc2"), hex_rgba("#380b10"), 3)
    add_weathered_noise(tile, rng, 11)
    return tile


def make_shaurma_fascia(rng: random.Random) -> Image.Image:
    tile, d = draw_fascia_base(512, 128, "#b8251e", "#ffd028", "#ffffff")
    # Grill flame badge
    d.polygon([(58, 26), (82, 62), (72, 98), (44, 98), (34, 62)], fill=hex_rgba("#ff9a1f"), outline=hex_rgba("#fff0a8"), width=3)
    f = fit_text("impact.ttf", "ШАУРМА ГОСТ 24ч", 368, 44)
    draw_centered_text(d, (100, 18, 490, 110), "ШАУРМА ГОСТ 24ч", f, hex_rgba("#ffe44d"), hex_rgba("#3b0704"), 3)
    add_weathered_noise(tile, rng, 12)
    return tile


def make_books_fascia(rng: random.Random) -> Image.Image:
    tile, d = draw_fascia_base(512, 128, "#193254", "#f0a646", "#5f88bf")
    # Vinyl disc + book icon
    d.ellipse((28, 30, 94, 96), fill=hex_rgba("#141920"), outline=hex_rgba("#f0a646"), width=3)
    d.ellipse((49, 51, 73, 75), fill=hex_rgba("#e84b3c"))
    d.ellipse((58, 60, 64, 66), fill=hex_rgba("#f5efe2"))
    f = fit_text("segoeuib.ttf", "КНИГИ · ВИНИЛ", 366, 46)
    draw_centered_text(d, (106, 18, 488, 110), "КНИГИ · ВИНИЛ", f, hex_rgba("#fff4de"), hex_rgba("#091529"), 3)
    add_weathered_noise(tile, rng, 10)
    return tile


def make_barber_fascia(rng: random.Random) -> Image.Image:
    tile, d = draw_fascia_base(512, 128, "#1e2228", "#dce4ed", "#55606e")
    # Classic barber pole stripes
    d.rounded_rectangle((28, 26, 70, 102), radius=8, fill=hex_rgba("#f5f7fa"))
    for k, col in enumerate(["#d9342b", "#205bc7", "#d9342b"]):
        yy = 32 + k * 24
        d.polygon([(30, yy), (68, yy - 10), (68, yy + 4), (30, yy + 14)], fill=hex_rgba(col))
    f = fit_text("impact.ttf", "БАРБЕРШОП · ЦЕНТР", 386, 42)
    draw_centered_text(d, (84, 18, 492, 110), "БАРБЕРШОП · ЦЕНТР", f, hex_rgba("#ffffff"), hex_rgba("#0a0c0e"), 3)
    add_weathered_noise(tile, rng, 10)
    return tile


def make_plaque(line1: str, line2: str, bg: str, border: str, text_col: str, rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    d.rounded_rectangle((8, 8, 248, 120), radius=14, fill=hex_rgba(bg), outline=hex_rgba(border), width=6)
    d.rounded_rectangle((16, 16, 240, 112), radius=9, outline=hex_rgba(border), width=2)
    f1 = fit_text("arialbd.ttf", line1, 206, 28)
    f2 = fit_text("impact.ttf", line2, 206, 36)
    draw_centered_text(d, (20, 20, 236, 62), line1, f1, hex_rgba(text_col))
    draw_centered_text(d, (20, 58, 236, 106), line2, f2, hex_rgba(text_col))
    add_weathered_noise(tile, rng, 8)
    return tile


def make_poster_tszh(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    d.rectangle((10, 10, 246, 246), fill=hex_rgba("#efe1c2"), outline=hex_rgba("#231f20"), width=6)
    # Soviet constructivist crimson wedge
    d.polygon([(16, 16), (240, 16), (240, 112), (16, 144)], fill=hex_rgba("#c92a22"))
    # Stylized megaphone on left
    d.polygon([(30, 160), (80, 146), (80, 202), (30, 186)], fill=hex_rgba("#1e1f22"))
    d.rectangle((16, 206, 240, 240), fill=hex_rgba("#1e1f22"))
    f1 = fit_text("impact.ttf", "ТИШИНА", 204, 52)
    f2 = fit_text("impact.ttf", "ПОСЛЕ 23:00!", 140, 30)
    f3 = fit_text("arialbd.ttf", "ШТРАФ ОТ ТСЖ", 204, 22)
    draw_centered_text(d, (20, 22, 236, 110), "ТИШИНА", f1, hex_rgba("#fff6df"), hex_rgba("#240706"), 3)
    draw_centered_text(d, (88, 136, 236, 202), "ПОСЛЕ 23:00!", f2, hex_rgba("#b81f18"))
    draw_centered_text(d, (20, 206, 236, 240), "ШТРАФ ОТ ТСЖ", f3, hex_rgba("#ffd23f"))
    add_tape_corners(d, (10, 10, 246, 246))
    add_weathered_noise(tile, rng, 15)
    return tile


def make_poster_sprint(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    d.rectangle((10, 10, 246, 246), fill=hex_rgba("#141b36"), outline=hex_rgba("#38ecff"), width=6)
    d.polygon([(16, 16), (240, 80), (240, 16)], fill=hex_rgba("#294596"))
    # Bold neon lightning bolt
    d.polygon([(142, 24), (104, 96), (132, 96), (112, 154), (168, 78), (136, 78)], fill=hex_rgba("#ffd438"), outline=hex_rgba("#ff38a8"), width=3)
    f1 = fit_text("impact.ttf", "ДОСТАВКА", 210, 40)
    f2 = fit_text("impact.ttf", "15 МИН!", 210, 48)
    draw_centered_text(d, (20, 146, 236, 192), "ДОСТАВКА", f1, hex_rgba("#52f0ff"), hex_rgba("#090d1f"), 3)
    draw_centered_text(d, (20, 188, 236, 236), "15 МИН!", f2, hex_rgba("#ffffff"), hex_rgba("#ff2696"), 3)
    add_tape_corners(d, (10, 10, 246, 246))
    add_weathered_noise(tile, rng, 12)
    return tile


def make_poster_flyers(rng: random.Random) -> Image.Image:
    # Alpha-transparent background with 4 overlapping pasted paper bills
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    specs = [
        (18, 20, 118, 92, -6, "#ffde4d", "#1c1c1e", "ПРОДАМ", "ГАРАЖ"),
        (114, 16, 124, 98, 5, "#f5efe0", "#b81d18", "ИПОТЕКА", "29%"),
        (24, 126, 118, 108, 4, "#a8e8ff", "#13294b", "СНИМУ", "КОЙКУ"),
        (124, 122, 114, 110, -5, "#ffd0a6", "#3d1e0a", "КОТ", "ПРОПАЛ"),
    ]
    for fx, fy, fw, fh, ang, bg, tc, l1, l2 in specs:
        bill = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
        bd = ImageDraw.Draw(bill)
        bd.rectangle((2, 2, fw - 3, fh - 3), fill=hex_rgba(bg), outline=hex_rgba("#302c28"), width=3)
        # Tear-off phone tabs along bottom
        for tx in range(10, fw - 12, 14):
            bd.line([(tx, fh - 16), (tx, fh - 3)], fill=hex_rgba("#444038"), width=2)
        bd.line([(4, fh - 16), (fw - 5, fh - 16)], fill=hex_rgba("#444038"), width=2)
        f1 = fit_text("impact.ttf", l1, fw - 16, 26)
        f2 = fit_text("impact.ttf", l2, fw - 16, 28)
        draw_centered_text(bd, (6, 8, fw - 6, int(fh * 0.44)), l1, f1, hex_rgba(tc))
        draw_centered_text(bd, (6, int(fh * 0.40), fw - 6, fh - 18), l2, f2, hex_rgba(tc))
        # Red tape top
        bd.rectangle((fw // 2 - 14, 0, fw // 2 + 14, 8), fill=hex_rgba("#d93c2e"))
        rot = bill.rotate(ang, resample=Image.Resampling.BILINEAR, expand=True)
        tile.alpha_composite(rot, (fx, fy))
    add_weathered_noise(tile, rng, 12)
    return tile


def make_poster_concert(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    d.rectangle((10, 10, 246, 246), fill=hex_rgba("#125b66"), outline=hex_rgba("#ff9838"), width=6)
    # Sunburst wedge & bold star
    d.polygon([(128, 128), (16, 16), (96, 16)], fill=hex_rgba("#ff6a2e"))
    d.polygon([(128, 128), (160, 16), (240, 16)], fill=hex_rgba("#f5b82e"))
    d.polygon([(128, 128), (240, 74), (240, 146)], fill=hex_rgba("#ff6a2e"))
    # Five-point star badge
    pts = []
    for i in range(10):
        ang = -math.pi * 0.5 + i * math.pi / 5.0
        r = 38 if i % 2 == 0 else 16
        pts.append((128 + math.cos(ang) * r, 76 + math.sin(ang) * r))
    d.polygon(pts, fill=hex_rgba("#fff4d6"), outline=hex_rgba("#1f1e24"), width=3)
    d.rectangle((16, 134, 240, 240), fill=hex_rgba("#142833"))
    f1 = fit_text("impact.ttf", "РОК-ФЕСТ", 210, 44)
    f2 = fit_text("arialbd.ttf", "НА ПАТРИКАХ!", 210, 26)
    draw_centered_text(d, (20, 140, 236, 196), "РОК-ФЕСТ", f1, hex_rgba("#ffd23f"), hex_rgba("#09141a"), 3)
    draw_centered_text(d, (20, 194, 236, 234), "НА ПАТРИКАХ!", f2, hex_rgba("#ffffff"))
    add_tape_corners(d, (10, 10, 246, 246))
    add_weathered_noise(tile, rng, 14)
    return tile


def spray_dots(draw: ImageDraw.ImageDraw, cx: float, cy: float, rx: float, ry: float, col: tuple[int, int, int, int], count: int, rng: random.Random) -> None:
    for _ in range(count):
        a = rng.random() * math.tau
        d = rng.random() ** 0.75
        px = cx + math.cos(a) * rx * d
        py = cy + math.sin(a) * ry * d
        rad = rng.uniform(1.5, 4.2)
        draw.ellipse((px - rad, py - rad, px + rad, py + rad), fill=col)


def make_graffiti_tsoi(rng: random.Random) -> Image.Image:
    # Alpha-transparent graffiti (crisp opaque stencil text + spray dots for clean ALPHA_SCISSOR)
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    spray_dots(d, 128, 124, 108, 76, hex_rgba("#181a1f", 230), 220, rng)
    spray_dots(d, 198, 56, 36, 34, hex_rgba("#d92929", 235), 75, rng)
    # Crimson 5-point star + spray drips
    pts = []
    for i in range(10):
        ang = -math.pi * 0.5 + i * math.pi / 5.0
        r = 28 if i % 2 == 0 else 12
        pts.append((200 + math.cos(ang) * r, 54 + math.sin(ang) * r))
    d.polygon(pts, fill=hex_rgba("#e62e2e"), outline=hex_rgba("#121316"), width=3)
    f1 = fit_text("impact.ttf", "ЦОЙ", 204, 72)
    f2 = fit_text("impact.ttf", "ЖИВ!", 208, 70)
    draw_centered_text(d, (16, 28, 192, 118), "ЦОЙ", f1, hex_rgba("#fff6ea"), hex_rgba("#121316"), 6)
    draw_centered_text(d, (20, 114, 236, 206), "ЖИВ!", f2, hex_rgba("#ff3b30"), hex_rgba("#121316"), 6)
    # Paint drips
    for dx, dl in [(44, 34), (102, 42), (168, 28), (206, 38)]:
        d.line([(dx, 192), (dx, 192 + dl)], fill=hex_rgba("#ff3b30"), width=5)
        d.ellipse((dx - 4, 192 + dl - 4, dx + 4, 192 + dl + 4), fill=hex_rgba("#ff3b30"))
    return tile


def make_graffiti_vibe(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    spray_dots(d, 128, 128, 110, 82, hex_rgba("#151421", 230), 210, rng)
    spray_dots(d, 74, 108, 62, 46, hex_rgba("#24e3ff", 220), 90, rng)
    spray_dots(d, 178, 152, 60, 44, hex_rgba("#ff2eb2", 220), 90, rng)
    # Stylized crown on top
    d.polygon([(74, 62), (92, 26), (118, 52), (138, 20), (158, 52), (182, 28), (192, 62)], fill=hex_rgba("#ffd52e"), outline=hex_rgba("#121218"), width=4)
    f1 = fit_text("impact.ttf", "ВАЙБ", 214, 66)
    f2 = fit_text("impact.ttf", "5G", 170, 62)
    draw_centered_text(d, (18, 66, 238, 152), "ВАЙБ", f1, hex_rgba("#38f2ff"), hex_rgba("#121218"), 6)
    draw_centered_text(d, (28, 144, 228, 224), "5G", f2, hex_rgba("#ff47c2"), hex_rgba("#121218"), 6)
    return tile


def make_mural_soviet(rng: random.Random) -> Image.Image:
    # Full-color weathered Soviet Constructivist Moscow gable mosaic mural
    tile = Image.new("RGBA", (256, 256), hex_rgba("#1c4a8a"))
    d = ImageDraw.Draw(tile)
    # Geometric sunbeams & orbital ring
    d.polygon([(128, 140), (16, 16), (92, 16)], fill=hex_rgba("#d93629"))
    d.polygon([(128, 140), (164, 16), (240, 16)], fill=hex_rgba("#f0b529"))
    d.polygon([(128, 140), (240, 84), (240, 156)], fill=hex_rgba("#d93629"))
    d.polygon([(128, 140), (16, 86), (16, 154)], fill=hex_rgba("#f0b529"))
    d.ellipse((40, 38, 216, 214), outline=hex_rgba("#f5edd8"), width=6)
    # Red sun disc
    d.ellipse((68, 66, 188, 186), fill=hex_rgba("#c92a22"), outline=hex_rgba("#fff0c4"), width=4)
    # Stylized rising silver rocket
    d.polygon([(128, 30), (150, 96), (144, 166), (112, 166), (106, 96)], fill=hex_rgba("#edf2f7"), outline=hex_rgba("#18202c"), width=4)
    d.polygon([(112, 128), (88, 168), (112, 162)], fill=hex_rgba("#ffd23f"), outline=hex_rgba("#18202c"), width=3)
    d.polygon([(144, 128), (168, 168), (144, 162)], fill=hex_rgba("#ffd23f"), outline=hex_rgba("#18202c"), width=3)
    # Dark blue city skyline base + mosaic tile grid lines
    d.rectangle((0, 186, 256, 256), fill=hex_rgba("#142847"))
    for bx, bw, bh in [(16, 32, 34), (56, 26, 48), (92, 34, 28), (140, 36, 44), (186, 28, 52), (220, 24, 30)]:
        d.rectangle((bx, 186 - bh, bx + bw, 196), fill=hex_rgba("#233c66"))
    d.polygon([(118, 212), (128, 196), (138, 212)], fill=hex_rgba("#ffd23f"))
    # Subtle mosaic grid seams
    for gx in range(0, 256, 32):
        d.line([(gx, 0), (gx, 256)], fill=(20, 24, 34, 48), width=2)
    for gy in range(0, 256, 32):
        d.line([(0, gy), (256, gy)], fill=(20, 24, 34, 48), width=2)
    d.rectangle((4, 4, 251, 251), outline=hex_rgba("#dfd4be"), width=8)
    add_weathered_noise(tile, rng, 16)
    return tile


def make_graffiti_nopark(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    spray_dots(d, 128, 128, 104, 96, hex_rgba("#241f1c", 230), 190, rng)
    # Red prohibition circle + crossed scooter bar
    d.ellipse((54, 24, 202, 168), fill=hex_rgba("#f5d028"), outline=hex_rgba("#d9261c"), width=14)
    # Simple scooter icon inside
    d.rectangle((86, 114, 164, 126), fill=hex_rgba("#1c1d22"))
    d.line([(154, 114), (142, 56)], fill=hex_rgba("#1c1d22"), width=9)
    d.line([(132, 56), (156, 56)], fill=hex_rgba("#1c1d22"), width=8)
    d.ellipse((78, 118, 102, 142), fill=hex_rgba("#1c1d22"))
    d.ellipse((150, 118, 174, 142), fill=hex_rgba("#1c1d22"))
    # Slash bar
    d.line([(72, 46), (184, 148)], fill=hex_rgba("#d9261c"), width=13)
    f = fit_text("impact.ttf", "НЕ СТАВИТЬ!", 218, 38)
    draw_centered_text(d, (16, 174, 240, 232), "НЕ СТАВИТЬ!", f, hex_rgba("#ffd528"), hex_rgba("#181514"), 5)
    return tile


def build_wall_atlas(rng: random.Random) -> None:
    atlas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    atlas.alpha_composite(make_coffee_fascia(rng), (0, 0))
    atlas.alpha_composite(make_apteka_fascia(rng), (512, 0))
    atlas.alpha_composite(make_bakery_fascia(rng), (0, 128))
    atlas.alpha_composite(make_shaurma_fascia(rng), (512, 128))
    atlas.alpha_composite(make_books_fascia(rng), (0, 256))
    atlas.alpha_composite(make_barber_fascia(rng), (512, 256))

    atlas.alpha_composite(make_plaque("УЛ. МАЛАЯ", "БРОННАЯ · 14", "#16468c", "#f5f7fa", "#ffffff", rng), (0, 384))
    atlas.alpha_composite(make_plaque("СПИРИДОНОВКА", "ДОМ 22", "#16468c", "#f5f7fa", "#ffffff", rng), (256, 384))
    atlas.alpha_composite(make_plaque("КОЗИХИНСКИЙ", "ПЕР. · ДОМ 8", "#16468c", "#f5f7fa", "#ffffff", rng), (512, 384))
    atlas.alpha_composite(make_plaque("ТСЖ «ТИШИНА»", "ПОДЪЕЗД 1", "#8f221e", "#f5edd8", "#fff5db", rng), (768, 384))

    atlas.alpha_composite(make_poster_tszh(rng), (0, 512))
    atlas.alpha_composite(make_poster_sprint(rng), (256, 512))
    atlas.alpha_composite(make_poster_flyers(rng), (512, 512))
    atlas.alpha_composite(make_poster_concert(rng), (768, 512))

    atlas.alpha_composite(make_graffiti_tsoi(rng), (0, 768))
    atlas.alpha_composite(make_graffiti_vibe(rng), (256, 768))
    atlas.alpha_composite(make_mural_soviet(rng), (512, 768))
    atlas.alpha_composite(make_graffiti_nopark(rng), (768, 768))

    os.makedirs(os.path.dirname(OUT_WALL), exist_ok=True)
    atlas.save(OUT_WALL, optimize=True)
    print("SAVED_WALL_ATLAS:", OUT_WALL, os.path.getsize(OUT_WALL))


def wear_alpha(tile: Image.Image, rng: random.Random, holes: int = 240) -> None:
    d = ImageDraw.Draw(tile)
    w, h = tile.size
    for _ in range(holes):
        x = rng.randrange(w)
        y = rng.randrange(h)
        r = rng.randint(1, 2)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(0, 0, 0, 0))


def make_road_arrow(rng: random.Random) -> Image.Image:
    # Points toward +X when yaw = 0
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    col = hex_rgba("#eaedf2", 215)
    d.rectangle((28, 106, 154, 150), fill=col)
    d.polygon([(142, 66), (228, 128), (142, 190)], fill=col)
    wear_alpha(tile, rng, 340)
    return tile


def make_road_bus_a(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    f = load_font("impact.ttf", 190)
    draw_centered_text(d, (16, 16, 240, 240), "А", f, hex_rgba("#f5c22c", 225), hex_rgba("#2b2618", 120), 3)
    wear_alpha(tile, rng, 320)
    return tile


def make_road_manhole(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    # Soft dark grime halo + cast iron disc
    halo = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    hd = ImageDraw.Draw(halo)
    hd.ellipse((24, 24, 232, 232), fill=(24, 22, 20, 110))
    halo = halo.filter(ImageFilter.GaussianBlur(10))
    tile.alpha_composite(halo)
    d = ImageDraw.Draw(tile)
    d.ellipse((42, 42, 214, 214), fill=hex_rgba("#2c3238", 242), outline=hex_rgba("#4c545c", 245), width=8)
    d.ellipse((62, 62, 194, 194), outline=hex_rgba("#1e2226", 245), width=5)
    d.ellipse((94, 94, 162, 162), outline=hex_rgba("#4c545c", 245), width=4)
    for k in range(8):
        ang = k * math.tau / 8.0
        d.line(
            [(128 + math.cos(ang) * 44, 128 + math.sin(ang) * 44), (128 + math.cos(ang) * 76, 128 + math.sin(ang) * 76)],
            fill=hex_rgba("#1c2024", 240),
            width=4,
        )
    add_weathered_noise(tile, rng, 10)
    return tile


def make_road_drain(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    halo = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    ImageDraw.Draw(halo).rounded_rectangle((28, 52, 228, 204), radius=14, fill=(22, 24, 26, 120))
    halo = halo.filter(ImageFilter.GaussianBlur(8))
    tile.alpha_composite(halo)
    d = ImageDraw.Draw(tile)
    d.rounded_rectangle((40, 66, 216, 190), radius=8, fill=hex_rgba("#383f47", 245), outline=hex_rgba("#58616b", 245), width=6)
    for sx in range(56, 204, 18):
        d.rectangle((sx, 82, sx + 9, 174), fill=hex_rgba("#14171a", 245))
    add_weathered_noise(tile, rng, 8)
    return tile


def make_walk_hopscotch(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    cols = ["#f5f2e6", "#7ae6ff", "#ff87c2", "#ffe66b", "#96f29b"]
    # Hopscotch squares left -> right
    cells = [
        (24, 104, 62, 152, "1", cols[0]),
        (64, 104, 102, 152, "2", cols[1]),
        (104, 72, 142, 124, "3", cols[2]),
        (104, 132, 142, 184, "4", cols[3]),
        (144, 104, 182, 152, "5", cols[4]),
        (184, 72, 222, 124, "6", cols[1]),
        (184, 132, 222, 184, "7", cols[2]),
    ]
    f = load_font("arialbd.ttf", 26)
    for x0, y0, x1, y1, lbl, c in cells:
        d.rectangle((x0, y0, x1, y1), outline=hex_rgba(c, 220), width=5)
        draw_centered_text(d, (x0, y0, x1, y1), lbl, f, hex_rgba(c, 225))
    wear_alpha(tile, rng, 460)
    return tile


def make_walk_leaves(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    palette = ["#e09d2c", "#c95b26", "#edb83b", "#a84422", "#9e882b", "#d97b24"]
    for _ in range(44):
        cx = rng.uniform(34, 222)
        cy = rng.uniform(34, 222)
        ang = rng.uniform(0, math.tau)
        l_len = rng.uniform(8, 16)
        l_wid = l_len * rng.uniform(0.45, 0.72)
        col = hex_rgba(rng.choice(palette), 235)
        ca, sa = math.cos(ang), math.sin(ang)
        pts = [
            (cx - ca * l_len, cy - sa * l_len),
            (cx - sa * l_wid, cy + ca * l_wid),
            (cx + ca * l_len, cy + sa * l_len),
            (cx + sa * l_wid, cy - ca * l_wid),
        ]
        # Soft drop offset
        sh_pts = [(px + 2, py + 2) for px, py in pts]
        d.polygon(sh_pts, fill=(38, 28, 18, 95))
        d.polygon(pts, fill=col, outline=(72, 40, 18, 180))
    return tile


def make_walk_papers(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    papers = [
        (36, 46, 78, 60, -18, "#f2ead7"),
        (114, 94, 82, 62, 24, "#fff0a8"),
        (68, 148, 72, 54, -8, "#d4f0ff"),
    ]
    for px, py, pw, ph, ang, bg in papers:
        sheet = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sheet)
        sd.rectangle((2, 2, pw - 3, ph - 3), fill=hex_rgba(bg, 232), outline=hex_rgba("#7a7368", 220), width=2)
        for ly in range(12, ph - 10, 10):
            sd.line([(10, ly), (pw - 12, ly)], fill=hex_rgba("#525860", 180), width=3)
        rot = sheet.rotate(ang, resample=Image.Resampling.BILINEAR, expand=True)
        tile.alpha_composite(rot, (px, py))
    return tile


def make_walk_scooter_zone(rng: random.Random) -> Image.Image:
    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    cyan = hex_rgba("#2ce6ff", 225)
    wh = hex_rgba("#f2f6fa", 230)
    # Dashed rectangle parking bay
    for x in range(28, 220, 26):
        d.line([(x, 32), (min(228, x + 16), 32)], fill=wh, width=6)
        d.line([(x, 224), (min(228, x + 16), 224)], fill=wh, width=6)
    for y in range(32, 220, 26):
        d.line([(28, y), (28, min(224, y + 16))], fill=wh, width=6)
        d.line([(228, y), (228, min(224, y + 16))], fill=wh, width=6)
    d.rounded_rectangle((72, 56, 184, 168), radius=16, fill=hex_rgba("#1275a8", 215), outline=wh, width=5)
    f_p = load_font("impact.ttf", 88)
    draw_centered_text(d, (72, 56, 184, 168), "P", f_p, wh)
    f_sub = fit_text("impact.ttf", "САМОКАТЫ", 176, 28)
    draw_centered_text(d, (34, 174, 222, 214), "САМОКАТЫ", f_sub, cyan, hex_rgba("#0c1c26", 190), 2)
    wear_alpha(tile, rng, 280)
    return tile


def build_ground_atlas(rng: random.Random) -> None:
    atlas = Image.new("RGBA", (1024, 512), (0, 0, 0, 0))
    atlas.alpha_composite(make_road_arrow(rng), (0, 0))
    atlas.alpha_composite(make_road_bus_a(rng), (256, 0))
    atlas.alpha_composite(make_road_manhole(rng), (512, 0))
    atlas.alpha_composite(make_road_drain(rng), (768, 0))

    atlas.alpha_composite(make_walk_hopscotch(rng), (0, 256))
    atlas.alpha_composite(make_walk_leaves(rng), (256, 256))
    atlas.alpha_composite(make_walk_papers(rng), (512, 256))
    atlas.alpha_composite(make_walk_scooter_zone(rng), (768, 256))

    os.makedirs(os.path.dirname(OUT_GROUND), exist_ok=True)
    atlas.save(OUT_GROUND, optimize=True)
    print("SAVED_GROUND_ATLAS:", OUT_GROUND, os.path.getsize(OUT_GROUND))


if __name__ == "__main__":
    rng = random.Random(20261128)
    build_wall_atlas(rng)
    build_ground_atlas(rng)
