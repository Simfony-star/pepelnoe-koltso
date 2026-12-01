import math
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT_DIR = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch"
FONT_BOLD = r"C:\Windows\Fonts\arialbd.ttf"
os.makedirs(OUT_DIR, exist_ok=True)


def draw_rkn_diamond(draw, cx, cy, r, blue=(22, 100, 216), bg=(238, 242, 248)):
    """Crisp Roskomnadzor interlocking diamond/circuit logo."""
    outer = [(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)]
    draw.polygon(outer, fill=blue)
    r2 = int(r * 0.60)
    inner = [(cx, cy - r2), (cx + r2, cy), (cx, cy + r2), (cx - r2, cy)]
    draw.polygon(inner, fill=bg)
    r3 = int(r * 0.30)
    core = [(cx, cy - r3), (cx + r3, cy), (cx, cy + r3), (cx - r3, cy)]
    draw.polygon(core, fill=blue)
    # Interlocking notch cuts matching the reference logo
    w = max(4, int(r * 0.14))
    draw.rectangle([cx - int(r * 0.86), cy - w, cx - int(r * 0.44), cy + w], fill=bg)
    draw.rectangle([cx + int(r * 0.44), cy - w, cx + int(r * 0.86), cy + w], fill=bg)
    draw.rectangle([cx - w, cy - int(r * 0.46), cx + w, cy - int(r * 0.14)], fill=bg)


def make_face():
    S = 512
    img = Image.new("RGBA", (S, S), (252, 232, 224, 255))
    d = ImageDraw.Draw(img)

    # Soft blush cheeks
    blush = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bd = ImageDraw.Draw(blush)
    bd.ellipse([108, 268, 196, 314], fill=(246, 170, 170, 88))
    bd.ellipse([316, 268, 404, 314], fill=(246, 170, 170, 88))
    blush = blush.filter(ImageFilter.GaussianBlur(14))
    img = Image.alpha_composite(img, blush)
    d = ImageDraw.Draw(img)

    # Eyes (cool authoritative anime eyes with glowing blue HUD-optic irises)
    for side in (-1, 1):
        cx = S // 2 + side * 86
        cy = 248
        # Sclera
        d.ellipse([cx - 50, cy - 34, cx + 50, cy + 32], fill=(248, 252, 255, 255))
        # Outer dark cobalt iris ring
        d.ellipse([cx - 32, cy - 30, cx + 32, cy + 30], fill=(12, 52, 138, 255))
        # Glowing electric-blue mid iris
        d.ellipse([cx - 26, cy - 24, cx + 26, cy + 24], fill=(26, 136, 255, 255))
        # Concentric HUD optic rings
        d.ellipse([cx - 21, cy - 21, cx + 21, cy + 21], outline=(115, 215, 255, 255), width=2)
        d.ellipse([cx - 13, cy - 13, cx + 13, cy + 13], outline=(170, 238, 255, 255), width=2)
        # Subtle HUD radial ticks
        for ang_deg in range(0, 360, 45):
            a = math.radians(ang_deg)
            d.line(
                [cx + math.cos(a) * 14, cy + math.sin(a) * 14,
                 cx + math.cos(a) * 23, cy + math.sin(a) * 23],
                fill=(150, 232, 255, 220), width=2
            )
        # Pupil
        d.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=(8, 22, 62, 255))
        # Specular highlights
        d.ellipse([cx - 19, cy - 20, cx - 5, cy - 7], fill=(240, 252, 255, 255))
        d.ellipse([cx + 9, cy + 9, cx + 17, cy + 17], fill=(180, 238, 255, 255))
        # Sharp dark upper eyelash & subtle lower line
        if side == -1:
            lash = [(cx - 55, cy - 6), (cx - 34, cy - 34), (cx + 12, cy - 38), (cx + 50, cy - 22),
                    (cx + 46, cy - 13), (cx + 10, cy - 26), (cx - 30, cy - 23), (cx - 49, cy + 2)]
        else:
            lash = [(cx + 55, cy - 6), (cx + 34, cy - 34), (cx - 12, cy - 38), (cx - 50, cy - 22),
                    (cx - 46, cy - 13), (cx - 10, cy - 26), (cx + 30, cy - 23), (cx + 49, cy + 2)]
        d.polygon(lash, fill=(18, 22, 34, 255))
        d.arc([cx - 44, cy - 24, cx + 44, cy + 34], start=25, end=155, fill=(58, 66, 86, 255), width=3)
        # Eyebrows (sleek silver-slate)
        bx0 = cx - side * 44
        bx1 = cx + side * 42
        d.line([(bx0, cy - 52), (cx, cy - 60), (bx1, cy - 50)], fill=(118, 126, 146, 255), width=5)

    # Delicate anime nose shadow
    d.line([(S // 2 - 2, 298), (S // 2 + 4, 314), (S // 2 - 2, 318)], fill=(214, 174, 162, 255), width=3)
    # Calm authoritative neutral mouth
    d.arc([S // 2 - 26, 336, S // 2 + 26, 362], start=18, end=162, fill=(176, 108, 106, 255), width=4)
    d.line([(S // 2 - 14, 366), (S // 2 + 14, 366)], fill=(232, 184, 176, 255), width=2)

    out = os.path.join(OUT_DIR, "rkn_mecha_face.png")
    img.convert("RGB").save(out, optimize=True)
    print("SAVED", out)


def make_hammer_ban():
    W, H = 768, 384
    img = Image.new("RGB", (W, H), (16, 19, 26))
    d = ImageDraw.Draw(img)
    # Armored recessed bezel
    d.rectangle([10, 10, W - 10, H - 10], outline=(52, 60, 74), width=8)
    d.rectangle([26, 26, W - 26, H - 26], fill=(10, 12, 18), outline=(140, 26, 36), width=4)
    # Subtle scanlines
    for y in range(32, H - 32, 8):
        d.line([(30, y), (W - 30, y)], fill=(20, 14, 20), width=1)

    font = ImageFont.truetype(FONT_BOLD, 232)
    txt = "БАН"
    bbox = d.textbbox((0, 0), txt, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (W - tw) // 2 - bbox[0]
    ty = (H - th) // 2 - bbox[1]

    # Glowing crimson bloom behind text
    glow = Image.new("RGB", (W, H), (0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.text((tx, ty), txt, font=font, fill=(255, 36, 48))
    glow = glow.filter(ImageFilter.GaussianBlur(14))

    img = Image.blend(img, glow, 0.55)
    d = ImageDraw.Draw(img)
    d.text((tx, ty), txt, font=font, fill=(255, 58, 66))
    d.text((tx, ty), txt, font=font, fill=(255, 118, 118))

    out = os.path.join(OUT_DIR, "rkn_hammer_ban.png")
    img.save(out, optimize=True)
    print("SAVED", out)


def make_hammer_nowifi():
    S = 512
    img = Image.new("RGB", (S, S), (14, 17, 24))
    d = ImageDraw.Draw(img)
    d.rectangle([12, 12, S - 12, S - 12], outline=(50, 58, 72), width=8)

    # Draw glowing red crossed-out Wi-Fi symbol
    glow = Image.new("RGB", (S, S), (0, 0, 0))
    for target, col, w_add in [(glow, (255, 30, 42), 10), (img, (255, 68, 76), 0)]:
        td = ImageDraw.Draw(target)
        cx, cy = S // 2, S // 2
        # Outer prohibition ring
        R = 176
        td.ellipse([cx - R, cy - R, cx + R, cy + R], outline=col, width=24 + w_add)
        # 3 Wi-Fi arcs
        wy = cy + 68
        for rad in (62, 112, 162):
            td.arc([cx - rad, wy - rad, cx + rad, wy + rad], start=228, end=312, fill=col, width=18 + w_add // 2)
        # Wi-Fi dot
        dr = 18 + w_add // 3
        td.ellipse([cx - dr, wy - dr - 6, cx + dr, wy + dr - 6], fill=col)
        # Diagonal prohibition slash
        td.line([(cx - 124, cy - 124), (cx + 124, cy + 124)], fill=col, width=26 + w_add)

    glow = glow.filter(ImageFilter.GaussianBlur(14))
    img = Image.blend(img, glow, 0.45)
    # Re-stamp crisp bright core
    d = ImageDraw.Draw(img)
    cx, cy = S // 2, S // 2
    R = 176
    col = (255, 76, 84)
    d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=col, width=20)
    wy = cy + 68
    for rad in (62, 112, 162):
        d.arc([cx - rad, wy - rad, cx + rad, wy + rad], start=228, end=312, fill=col, width=16)
    d.ellipse([cx - 16, wy - 22, cx + 16, wy + 10], fill=col)
    d.line([(cx - 124, cy - 124), (cx + 124, cy + 124)], fill=col, width=22)

    out = os.path.join(OUT_DIR, "rkn_hammer_nowifi.png")
    img.save(out, optimize=True)
    print("SAVED", out)


def make_emblem_blue():
    S = 512
    bg = (236, 241, 248)
    img = Image.new("RGB", (S, S), bg)
    d = ImageDraw.Draw(img)
    d.rectangle([16, 16, S - 16, S - 16], outline=(194, 204, 218), width=8)
    draw_rkn_diamond(d, S // 2, S // 2, 178, blue=(22, 100, 216), bg=bg)
    out = os.path.join(OUT_DIR, "rkn_emblem_blue.png")
    img.save(out, optimize=True)
    print("SAVED", out)


def make_cape_front():
    W, H = 512, 768
    bg = (238, 242, 248)
    blue = (22, 98, 214)
    img = Image.new("RGB", (W, H), bg)
    d = ImageDraw.Draw(img)
    # Clean mecha armor panel seam lines
    d.rectangle([14, 14, W - 14, H - 14], outline=(198, 206, 218), width=4)
    # Royal-blue bottom trim bars
    d.rectangle([14, H - 96, W - 14, H - 48], fill=blue)
    d.rectangle([14, H - 36, W - 14, H - 22], fill=(42, 152, 255))
    # Centered RKN diamond logo
    draw_rkn_diamond(d, W // 2, 270, 118, blue=blue, bg=bg)
    # Crisp "РОСКОМНАДЗОР" text below logo
    font = ImageFont.truetype(FONT_BOLD, 48)
    txt = "РОСКОМНАДЗОР"
    bbox = d.textbbox((0, 0), txt, font=font)
    tw = bbox[2] - bbox[0]
    d.text(((W - tw) // 2 - bbox[0], 438), txt, font=font, fill=(20, 82, 186))
    # Subtle side blue accents
    d.rectangle([20, 120, 34, H - 120], fill=blue)
    d.rectangle([W - 34, 120, W - 20, H - 120], fill=blue)

    out = os.path.join(OUT_DIR, "rkn_cape_front.png")
    img.save(out, optimize=True)
    print("SAVED", out)


def make_cape_back():
    W, H = 512, 768
    bg = (232, 237, 245)
    blue = (22, 98, 214)
    dark = (36, 42, 54)
    img = Image.new("RGB", (W, H), bg)
    d = ImageDraw.Draw(img)
    d.rectangle([14, 14, W - 14, H - 14], outline=(190, 198, 212), width=4)
    d.rectangle([14, H - 88, W - 14, H - 44], fill=blue)
    d.rectangle([14, H - 32, W - 14, H - 20], fill=(42, 152, 255))

    # Stylized heraldic cyber double-headed eagle silhouette in dark graphite
    cx, cy = W // 2, 345
    # Central shield & body
    d.polygon([(cx, cy - 88), (cx + 56, cy - 42), (cx + 46, cy + 48), (cx, cy + 92),
               (cx - 46, cy + 48), (cx - 56, cy - 42)], fill=dark)
    # Spread feathered mecha wings
    for s in (-1, 1):
        for fi in range(5):
            ang = math.radians(-26 + fi * 17)
            x0, y0 = cx + s * 42, cy - 28 + fi * 18
            x1 = cx + s * (168 - fi * 16)
            y1 = cy - 96 + fi * 38
            d.polygon([
                (x0, y0 - 10), (x1, y1 - 8), (x1 - s * 10, y1 + 12), (x0, y0 + 12)
            ], fill=dark)
        # Twin heads & crowns
        d.polygon([
            (cx + s * 14, cy - 72), (cx + s * 46, cy - 122),
            (cx + s * 66, cy - 114), (cx + s * 36, cy - 66)
        ], fill=dark)
        d.ellipse([cx + s * 36 - 14, cy - 134, cx + s * 36 + 14, cy - 106], fill=dark)
    # Top crown + tail feathers
    d.polygon([(cx - 26, cy - 142), (cx, cy - 168), (cx + 26, cy - 142), (cx + 18, cy - 124), (cx - 18, cy - 124)], fill=dark)
    d.polygon([(cx - 42, cy + 90), (cx, cy + 162), (cx + 42, cy + 90)], fill=dark)
    # Small blue inner diamond on chest shield
    draw_rkn_diamond(d, cx, cy + 4, 28, blue=blue, bg=bg)

    out = os.path.join(OUT_DIR, "rkn_cape_back.png")
    img.save(out, optimize=True)
    print("SAVED", out)


if __name__ == "__main__":
    make_face()
    make_hammer_ban()
    make_hammer_nowifi()
    make_emblem_blue()
    make_cape_front()
    make_cape_back()
    print("ALL_RKN_BOSS_TEXTURES_OK")
