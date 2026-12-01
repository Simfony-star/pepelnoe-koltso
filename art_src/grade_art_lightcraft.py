"""Apply tasteful 55% LightCraft cinematic color grading passes to key Moscow artworks
and build a Before/After visual comparison sheet with crisp Cyrillic typography.
"""
import os
import subprocess
import tempfile
from PIL import Image, ImageDraw, ImageFont

LC_CLI = r"C:\Program Files\ArtCraft\LightCraft\lightcraft-cli.exe"
MS_ROOT = r"C:\Users\Simfony\Desktop\ms"
ART_DIR = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17"
OUT_SHEET = os.path.join(ART_DIR, "artcraft_lightcraft_sheet.jpg")

JOBS = [
    ("assets/menu_kremlin.jpg", "lc.cinematic", 0.50, "Главное меню (Cinematic)"),
    ("assets/campaign/briefings/briefing_z1_patriki.jpg", "lc.golden-hour", 0.45, "Z1 Патриаршие (Golden Hour)"),
    ("assets/campaign/briefings/briefing_z3_city.jpg", "lc.neon-night", 0.50, "Z3 Москва-Сити (Neon Night)"),
    ("assets/campaign/briefings/briefing_z5_ostankino.jpg", "lc.neon-night", 0.50, "Z5 Останкино (Neon Night)"),
    ("assets/campaign/briefings/briefing_m3_zil.jpg", "lc.gritty-street", 0.48, "M3 Промзона ЗИЛ (Gritty Street)"),
    ("assets/campaign/briefings/briefing_f7_finale.jpg", "lc.cinematic", 0.50, "F7 Финал Кремль (Cinematic)"),
]


def load_font(sz):
    for fp in (r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\segoeui.ttf", r"C:\Windows\Fonts\arial.ttf"):
        if os.path.exists(fp):
            return ImageFont.truetype(fp, sz)
    return ImageFont.load_default()


def main():
    pairs = []
    with tempfile.TemporaryDirectory(prefix="lc_grade_") as tmp:
        for rel, preset, alpha, label in JOBS:
            src = os.path.join(MS_ROOT, rel)
            orig = Image.open(src).convert("RGB")
            graded_tmp = os.path.join(tmp, os.path.basename(rel))
            res = subprocess.run(
                [LC_CLI, "render", src, "-o", graded_tmp, "--preset", preset, "--quality", "92"],
                capture_output=True, text=True
            )
            if res.returncode != 0:
                raise RuntimeError(f"lightcraft-cli failed on {rel}: {res.stdout}\n{res.stderr}")
            graded = Image.open(graded_tmp).convert("RGB")
            if graded.size != orig.size:
                graded = graded.resize(orig.size, Image.Resampling.LANCZOS)
            blended = Image.blend(orig, graded, alpha)
            blended.save(src, "JPEG", quality=88, optimize=True)
            pairs.append((label, orig.copy(), blended.copy()))
            print(f"GRADED_OK: {rel} ({preset} @ {int(alpha*100)}%)")

    # Build 2-column Before / After sheet (6 rows)
    tw, th = 420, 236
    pad = 16
    hdr = 36
    w = pad * 3 + tw * 2
    h = hdr + len(pairs) * (th + 30 + pad) + pad
    sheet = Image.new("RGB", (w, h), (14, 20, 25))
    draw = ImageDraw.Draw(sheet)
    f_hdr = load_font(16)
    f_lbl = load_font(14)
    draw.text((pad + 4, 10), "ДО (оригинал)", font=f_hdr, fill=(175, 195, 205))
    draw.text((pad * 2 + tw + 4, 10), "ПОСЛЕ (LightCraft грейдинг)", font=f_hdr, fill=(92, 224, 152))

    for i, (label, orig, new) in enumerate(pairs):
        y0 = hdr + i * (th + 30 + pad)
        draw.text((pad + 4, y0 + 4), label, font=f_lbl, fill=(246, 238, 217))
        y = y0 + 24
        sheet.paste(orig.resize((tw, th), Image.Resampling.LANCZOS), (pad, y))
        sheet.paste(new.resize((tw, th), Image.Resampling.LANCZOS), (pad * 2 + tw, y))
        draw.rectangle([pad, y, pad + tw - 1, y + th - 1], outline=(70, 88, 96), width=2)
        draw.rectangle([pad * 2 + tw, y, pad * 2 + tw * 2 - 1, y + th - 1], outline=(74, 224, 138), width=2)

    sheet.save(OUT_SHEET, "JPEG", quality=90)
    print(f"SHEET_OK: {OUT_SHEET}")


if __name__ == "__main__":
    main()
