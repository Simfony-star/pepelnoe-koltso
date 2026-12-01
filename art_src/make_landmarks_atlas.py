"""Generate 1024x1024 RGBA Russian architectural signage & detail atlas for HQ Moscow landmarks."""
import os
import math
from PIL import Image, ImageDraw, ImageFont

OUT_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\landmarks_hq_atlas.png"
os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)


def load_font(size: int, mono: bool = False):
    candidates = (
        [r"C:\Windows\Fonts\consolab.ttf", r"C:\Windows\Fonts\lucon.ttf", r"C:\Windows\Fonts\arialbd.ttf"]
        if mono
        else [r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\calibrib.ttf", r"C:\Windows\Fonts\seguisb.ttf"]
    )
    for p in candidates:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def draw_centered_text(draw, box, text, font, fill, stroke_fill=None, stroke_width=0):
    x0, y0, x1, y1 = box
    tb = draw.textbbox((0, 0), text, font=font, stroke_width=stroke_width)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    tx = x0 + (x1 - x0 - tw) * 0.5 - tb[0]
    ty = y0 + (y1 - y0 - th) * 0.5 - tb[1]
    draw.text((tx, ty), text, font=font, fill=fill, stroke_fill=stroke_fill, stroke_width=stroke_width)


def build_atlas():
    W, H = 1024, 1024
    img = Image.new("RGBA", (W, H), (22, 26, 34, 255))
    d = ImageDraw.Draw(img)

    # Row 0 (y=0..160):
    # [0,0..512,160] -> "ТЕЛЕЦЕНТР ОСТАНКИНО" (emerald/cyan broadcast header)
    d.rectangle([4, 4, 508, 156], fill=(16, 30, 38, 255), outline=(72, 240, 175, 255), width=5)
    d.rectangle([14, 14, 498, 146], outline=(52, 165, 145, 255), width=2)
    draw_centered_text(d, (16, 18, 496, 94), "ТЕЛЕЦЕНТР", load_font(46), (112, 255, 196, 255))
    draw_centered_text(d, (16, 86, 496, 144), "ОСТАНКИНО · АСК-1", load_font(30), (235, 248, 255, 255))

    # [512,0..1024,160] -> "ВДНХ" classical gold-on-cream frieze
    d.rectangle([516, 4, 1020, 156], fill=(236, 224, 198, 255), outline=(196, 152, 58, 255), width=6)
    d.rectangle([528, 16, 1008, 144], outline=(168, 128, 46, 255), width=3)
    draw_centered_text(d, (530, 18, 1006, 142), "В Д Н Х", load_font(78), (212, 162, 42, 255), stroke_fill=(110, 76, 20, 255), stroke_width=3)

    # Row 1 (y=160..320):
    # [0,160..512,320] -> "ЗИЛ · ЦЕХ №1" industrial red/cream stencil
    d.rectangle([4, 164, 508, 316], fill=(138, 38, 28, 255), outline=(232, 220, 198, 255), width=5)
    d.rectangle([16, 176, 496, 304], outline=(238, 186, 86, 255), width=2)
    draw_centered_text(d, (18, 182, 494, 300), "ЗИЛ · ЦЕХ №1", load_font(56), (246, 238, 220, 255))

    # [512,160..1024,320] -> "ЖК СЧАСТЬЕ · 40 ЭТ." orange construction banner
    d.rectangle([516, 164, 1020, 316], fill=(224, 114, 28, 255), outline=(24, 28, 34, 255), width=6)
    for sx in range(524, 1014, 36):
        d.polygon([(sx, 164), (sx + 18, 164), (sx + 6, 188), (sx - 12, 188)], fill=(28, 30, 34, 255))
        d.polygon([(sx, 292), (sx + 18, 292), (sx + 6, 316), (sx - 12, 316)], fill=(28, 30, 34, 255))
    draw_centered_text(d, (526, 188, 1010, 246), "ЖК СЧАСТЬЕ У МКАДА", load_font(36), (255, 250, 238, 255), stroke_fill=(30, 20, 12, 255), stroke_width=2)
    draw_centered_text(d, (526, 242, 1010, 292), "40 ЭТАЖЕЙ · СДАЧА 202...", load_font(28), (24, 26, 30, 255))

    # Row 2 (y=320..560):
    # [0,320..512,560] -> Neon audio equalizer backdrop + "ARBAT LIVE"
    d.rectangle([4, 324, 508, 556], fill=(14, 16, 30, 255), outline=(56, 232, 255, 255), width=4)
    bars = [0.35, 0.62, 0.85, 0.55, 0.94, 0.72, 0.48, 0.88, 0.96, 0.66, 0.42, 0.78, 0.60, 0.38]
    bw = 28
    for i, bh in enumerate(bars):
        bx0 = 26 + i * 33
        top_y = int(544 - bh * 165)
        for seg_y in range(538, top_y, -14):
            t = (538 - seg_y) / 165.0
            col = (int(50 + 200 * t), int(235 - 120 * t), int(255 - 80 * t), 255)
            d.rectangle([bx0, seg_y - 10, bx0 + bw, seg_y], fill=col)
    draw_centered_text(d, (16, 330, 496, 396), "ARBAT LIVE · 5G", load_font(44), (255, 238, 118, 255), stroke_fill=(20, 14, 42, 255), stroke_width=3)

    # [512,320..768,560] -> MSU Golden Clock Dial
    d.rectangle([516, 324, 764, 556], fill=(224, 212, 186, 255), outline=(140, 120, 88, 255), width=4)
    cx, cy, rad = 640, 440, 96
    d.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=(32, 42, 56, 255), outline=(228, 186, 74, 255), width=8)
    for h in range(12):
        ang = math.radians(h * 30 - 90)
        x0 = cx + math.cos(ang) * (rad - 24)
        y0 = cy + math.sin(ang) * (rad - 24)
        x1 = cx + math.cos(ang) * (rad - 8)
        y1 = cy + math.sin(ang) * (rad - 8)
        d.line([(x0, y0), (x1, y1)], fill=(242, 206, 98, 255), width=5 if h % 3 == 0 else 3)
    d.line([(cx, cy), (cx + 42, cy - 48)], fill=(252, 224, 124, 255), width=7)
    d.line([(cx, cy), (cx - 56, cy - 18)], fill=(252, 224, 124, 255), width=5)
    d.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=(242, 206, 98, 255))

    # [768,320..1024,560] -> "ВОСТОК" vertical/horizontal red stencil on white rocket fairing
    d.rectangle([772, 324, 1020, 556], fill=(238, 236, 228, 255), outline=(190, 48, 38, 255), width=5)
    d.rectangle([772, 336, 1020, 356], fill=(196, 44, 34, 255))
    d.rectangle([772, 524, 1020, 544], fill=(196, 44, 34, 255))
    draw_centered_text(d, (776, 364, 1016, 456), "ВОСТОК", load_font(52), (196, 44, 34, 255))
    draw_centered_text(d, (776, 454, 1016, 514), "СССР · 1961", load_font(30), (42, 48, 56, 255))

    # Row 3 (y=560..1024):
    # [0,560..512,1024] -> Soviet "ЕС ЭВМ · ГОСТ-74" oscilloscope + indicator lamp matrix
    d.rectangle([4, 564, 508, 1020], fill=(74, 96, 82, 255), outline=(44, 58, 48, 255), width=6)
    # Nameplate
    d.rectangle([28, 582, 484, 646], fill=(32, 38, 34, 255), outline=(196, 206, 192, 255), width=3)
    draw_centered_text(d, (32, 586, 480, 642), "ЕС ЭВМ · ГОСТ-74", load_font(38, mono=True), (156, 248, 168, 255))
    # Green CRT oscilloscope screen
    d.rectangle([28, 664, 300, 862], fill=(14, 36, 22, 255), outline=(168, 180, 166, 255), width=5)
    for gx in range(54, 294, 28):
        d.line([(gx, 670), (gx, 856)], fill=(26, 72, 42, 255), width=1)
    for gy in range(690, 856, 28):
        d.line([(34, gy), (294, gy)], fill=(26, 72, 42, 255), width=1)
    pts = []
    for px in range(36, 292, 4):
        t = (px - 36) / 256.0
        py = 763 + math.sin(t * math.tau * 3.0) * 52 * (0.65 + 0.35 * math.sin(t * math.pi * 2.0))
        pts.append((px, py))
    d.line(pts, fill=(104, 255, 132, 255), width=4)
    # Indicator lamps right of CRT
    for r in range(5):
        for c in range(4):
            lx = 330 + c * 38
            ly = 684 + r * 36
            lit = (r * 5 + c * 3) % 3 != 0
            col = (255, 76, 56, 255) if (r == 0 and lit) else ((255, 204, 62, 255) if (r < 3 and lit) else ((88, 244, 128, 255) if lit else (38, 48, 42, 255)))
            d.ellipse([lx - 11, ly - 11, lx + 11, ly + 11], fill=col, outline=(22, 28, 24, 255), width=2)
    # Toggle switch rows at bottom
    d.rectangle([28, 882, 484, 998], fill=(42, 52, 46, 255), outline=(140, 152, 138, 255), width=3)
    for i in range(12):
        sx = 50 + i * 36
        d.rectangle([sx - 5, 902, sx + 5, 934], fill=(208, 214, 204, 255))
        d.rectangle([sx - 8, 954, sx + 8, 976], fill=(224, 72, 48, 255) if i % 3 == 0 else (224, 184, 58, 255))

    # [512,560..1024,1024] -> "Д-6 · КОНТУР" server blade LED front panel
    d.rectangle([516, 564, 1020, 1020], fill=(20, 26, 34, 255), outline=(58, 216, 232, 255), width=5)
    d.rectangle([534, 580, 1002, 636], fill=(12, 18, 26, 255), outline=(44, 138, 160, 255), width=2)
    draw_centered_text(d, (538, 584, 998, 632), "МЕТРО-2 · Д-6 КОНТУР", load_font(32, mono=True), (88, 240, 255, 255))
    for row in range(8):
        ry = 652 + row * 44
        d.rectangle([534, ry, 1002, ry + 34], fill=(30, 38, 48, 255), outline=(52, 64, 78, 255), width=2)
        # Ventilation slots
        for vx in range(546, 790, 14):
            d.rectangle([vx, ry + 8, vx + 7, ry + 26], fill=(14, 18, 24, 255))
        # Glowing cyan/crimson blade status LEDs
        for li in range(7):
            lx = 816 + li * 25
            col = (255, 58, 96, 255) if (row + li) % 5 == 0 else ((64, 242, 255, 255) if (row * 3 + li) % 2 == 0 else (84, 255, 164, 255))
            d.rectangle([lx, ry + 11, lx + 14, ry + 23], fill=col)

    img.save(OUT_PNG, "PNG")
    print(f"LANDMARKS_ATLAS_OK {OUT_PNG} {W}x{H} ({os.path.getsize(OUT_PNG)} bytes)")


if __name__ == "__main__":
    build_atlas()
