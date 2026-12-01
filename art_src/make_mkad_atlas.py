"""Generate crisp 1024x1024 Russian signage & livery atlas for MKAD HQ 3D models.
Embedded directly inside the exported GLB files by make_mkad_assets_hq.py.
Layout (UV origin bottom-left in Blender, top-left in PIL):
  Row 0 (PIL y=0..256,   UV v=0.75..1.00): IKEA Belaya Dacha illuminated sign (x=0..1024)
  Row 1 (PIL y=256..512, UV v=0.50..0.75):
    Left  (x=0..512,   UV u=0.0..0.5): MKAD Green Motorway Sign 1 (MKAD 14 KM / BELAYA DACHA)
    Right (x=512..1024,UV u=0.5..1.0): MKAD Green Motorway Sign 2 (LYUBERTSY / VOLGOGRADSKY)
  Row 2 (PIL y=512..768, UV v=0.25..0.50):
    Left  (x=0..512,   UV u=0.0..0.5): VMS LED Matrix (100 KM/H / MKAD)
    Right (x=512..1024,UV u=0.5..1.0): Secret Lab BD-14 Hazard Sign
  Row 3 (PIL y=768..1024,UV v=0.00..0.25):
    Left  (x=0..700,   UV u=0.0..0.6836): Semi-Truck Trailer Livery (MKAD-EXPRESS)
    Right (x=700..1024,UV u=0.6836..1.0): DPS / KPP-14 Checkpoint Fascia
"""
import os
from PIL import Image, ImageDraw, ImageFont

OUT_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\mkad_hq_atlas.png"


def load_font(size: int, bold: bool = True):
    candidates = [
        r"C:\Windows\Fonts\arialbd.ttf" if bold else r"C:\Windows\Fonts\arial.ttf",
        r"C:\Windows\Fonts\segoeuib.ttf" if bold else r"C:\Windows\Fonts\segoeui.ttf",
        r"C:\Windows\Fonts\calibrib.ttf",
    ]
    for p in candidates:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def draw_centered(draw: ImageDraw.ImageDraw, box, text: str, font, fill):
    x0, y0, x1, y1 = box
    bb = draw.textbbox((0, 0), text, font=font)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    draw.text((x0 + (x1 - x0 - tw) * 0.5 - bb[0], y0 + (y1 - y0 - th) * 0.5 - bb[1]), text, font=font, fill=fill)


def main():
    os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)
    img = Image.new("RGBA", (1024, 1024), (24, 28, 34, 255))
    d = ImageDraw.Draw(img)

    # 1. Row 0: IKEA BELAYA DACHA (0, 0, 1024, 256)
    d.rectangle([0, 0, 1024, 256], fill=(12, 74, 162, 255))
    d.rectangle([10, 10, 1014, 246], outline=(248, 206, 26, 255), width=8)
    # Iconic yellow oval badge on left
    d.ellipse([48, 32, 412, 224], fill=(248, 206, 26, 255))
    draw_centered(d, (48, 32, 412, 224), "ИКЕА", load_font(112, True), (12, 74, 162, 255))
    draw_centered(d, (430, 36, 990, 148), "БЕЛАЯ ДАЧА", load_font(68, True), (255, 220, 48, 255))
    draw_centered(d, (430, 148, 990, 222), "МЕГА · МКАД 14 КМ · ВЫХОД 2", load_font(30, True), (230, 240, 255, 255))

    # 2. Row 1 Left: MKAD Green Motorway Sign 1 (0, 256, 512, 512)
    d.rectangle([0, 256, 512, 512], fill=(14, 114, 58, 255))
    d.rounded_rectangle([14, 270, 498, 498], radius=16, outline=(244, 248, 250, 255), width=8)
    d.rectangle([34, 294, 180, 344], fill=(244, 248, 250, 255))
    draw_centered(d, (34, 294, 180, 344), "МКАД", load_font(34, True), (14, 114, 58, 255))
    draw_centered(d, (190, 290, 482, 348), "14 КМ · ЮГ", load_font(40, True), (248, 250, 252, 255))
    draw_centered(d, (30, 364, 482, 424), "БЕЛАЯ ДАЧА   →", load_font(42, True), (248, 250, 252, 255))
    draw_centered(d, (30, 430, 482, 482), "↑  ЦЕНТР   ·   ↑  ЛЮБЕРЦЫ", load_font(28, True), (225, 245, 232, 255))

    # 3. Row 1 Right: MKAD Green Motorway Sign 2 (512, 256, 1024, 512)
    d.rectangle([512, 256, 1024, 512], fill=(14, 114, 58, 255))
    d.rounded_rectangle([526, 270, 1010, 498], radius=16, outline=(244, 248, 250, 255), width=8)
    d.rectangle([548, 294, 672, 344], fill=(224, 44, 38, 255))
    draw_centered(d, (548, 294, 672, 344), "М-5", load_font(34, True), (255, 255, 255, 255))
    draw_centered(d, (684, 290, 996, 348), "ВОЛГОГРАДСКИЙ", load_font(32, True), (248, 250, 252, 255))
    draw_centered(d, (540, 364, 996, 424), "←  ПРОМЗОНА БД-14", load_font(38, True), (255, 224, 72, 255))
    draw_centered(d, (540, 430, 996, 482), "↑   ВНЕШНЕЕ КОЛЬЦО   ↑", load_font(28, True), (225, 245, 232, 255))

    # 4. Row 2 Left: VMS Amber LED Matrix (0, 512, 512, 768)
    d.rectangle([0, 512, 512, 768], fill=(14, 16, 20, 255))
    d.rectangle([12, 524, 500, 756], outline=(58, 66, 76, 255), width=6)
    # Red speed-limit circle on left
    d.ellipse([36, 560, 196, 720], fill=(20, 20, 22, 255), outline=(255, 58, 42, 255), width=14)
    draw_centered(d, (36, 560, 196, 720), "100", load_font(64, True), (255, 236, 180, 255))
    draw_centered(d, (212, 554, 488, 632), "МКАД СВОБОДЕН", load_font(32, True), (255, 186, 38, 255))
    draw_centered(d, (212, 636, 488, 706), "КПП-14 · ДОСМОТР", load_font(28, True), (255, 134, 34, 255))
    # Subtle LED dot scanlines
    for y in range(524, 756, 6):
        d.line([(12, y), (500, y)], fill=(0, 0, 0, 75), width=2)

    # 5. Row 2 Right: Secret Lab BD-14 Hazard Placard (512, 512, 1024, 768)
    d.rectangle([512, 512, 1024, 768], fill=(28, 34, 38, 255))
    # Top & bottom yellow-black hazard stripes
    for sx in range(512, 1060, 44):
        d.polygon([(sx, 512), (sx + 22, 512), (sx + 6, 544), (sx - 16, 544)], fill=(242, 188, 26, 255))
        d.polygon([(sx, 736), (sx + 22, 736), (sx + 6, 768), (sx - 16, 768)], fill=(242, 188, 26, 255))
    d.rectangle([526, 552, 1010, 728], outline=(68, 238, 138, 255), width=5)
    draw_centered(d, (534, 560, 1002, 646), "ОБЪЕКТ БД-14", load_font(56, True), (96, 255, 158, 255))
    draw_centered(d, (534, 650, 1002, 718), "СЕКРЕТНАЯ ЛАБОРАТОРИЯ · РКН", load_font(26, True), (242, 206, 86, 255))

    # 6. Row 3 Left: Semi-Truck Trailer Livery (0, 768, 700, 1024)
    d.rectangle([0, 768, 700, 1024], fill=(224, 228, 234, 255))
    # Vertical corrugated trailer panel ribs
    for rx in range(20, 700, 32):
        d.line([(rx, 768), (rx, 1024)], fill=(196, 202, 210, 255), width=3)
    d.rectangle([0, 880, 700, 948], fill=(24, 78, 152, 255))
    d.rectangle([0, 948, 700, 968], fill=(242, 158, 28, 255))
    draw_centered(d, (20, 804, 680, 874), "МКАД-ЭКСПРЕСС", load_font(54, True), (22, 58, 118, 255))
    draw_centered(d, (20, 884, 680, 944), "ГРУЗОПЕРЕВОЗКИ · 24/7 · РФ", load_font(32, True), (245, 248, 252, 255))

    # 7. Row 3 Right: DPS / KPP-14 Fascia (700, 768, 1024, 1024)
    d.rectangle([700, 768, 1024, 1024], fill=(18, 62, 134, 255))
    d.rectangle([710, 778, 1014, 1014], outline=(242, 246, 252, 255), width=6)
    d.rectangle([710, 938, 1014, 968], fill=(230, 52, 42, 255))
    draw_centered(d, (716, 792, 1008, 874), "КПП-14", load_font(62, True), (255, 255, 255, 255))
    draw_centered(d, (716, 874, 1008, 932), "ДПС · ОРДЕН", load_font(34, True), (255, 214, 66, 255))
    draw_centered(d, (716, 972, 1008, 1010), "СТОП-КОНТРОЛЬ", load_font(24, True), (240, 246, 255, 255))

    img.save(OUT_PNG)
    print(f"MKAD_ATLAS_OK {OUT_PNG} {img.size}")


if __name__ == "__main__":
    main()
