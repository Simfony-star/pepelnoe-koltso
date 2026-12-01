"""Generate 4 crisp heraldic faction emblems using VectorCraft CLI (vectorcraft-cli.exe)
and assemble a visual preview sheet.
"""
import os
import subprocess
import tempfile
from PIL import Image, ImageDraw, ImageFont

VC_CLI = r"C:\Program Files\ArtCraft\VectorCraft\vectorcraft-cli.exe"
OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\icons\factions"
ART_DIR = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17"
OUT_SHEET = os.path.join(ART_DIR, "artcraft_emblems_sheet.png")

SVGS = {
    "emblem_syndicate": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <defs>
    <linearGradient id="bgS" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#0b2236"/>
      <stop offset="100%" stop-color="#07131e"/>
    </linearGradient>
    <linearGradient id="boltS" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#b8f7ff"/>
      <stop offset="100%" stop-color="#2ea8ff"/>
    </linearGradient>
  </defs>
  <polygon points="64,6 114,34 114,94 64,122 14,94 14,34" fill="url(#bgS)" stroke="#5cb8ff" stroke-width="4.5"/>
  <polygon points="64,14 106,38 106,90 64,114 22,90 22,38" fill="none" stroke="#2a74b8" stroke-width="1.8"/>
  <!-- Wi-Fi signal arcs -->
  <path d="M40,42 A34,34 0 0,1 88,42" fill="none" stroke="#5cb8ff" stroke-width="4.2" stroke-linecap="round"/>
  <path d="M48,51 A22,22 0 0,1 80,51" fill="none" stroke="#8de0ff" stroke-width="3.6" stroke-linecap="round"/>
  <!-- Speed lightning + scooter deck -->
  <polygon points="68,46 46,74 61,74 55,98 83,66 67,66" fill="url(#boltS)"/>
  <!-- Twin speed wings -->
  <polygon points="24,62 42,58 38,66 26,68" fill="#4ef2e0"/>
  <polygon points="104,62 86,58 90,66 102,68" fill="#4ef2e0"/>
  <circle cx="64" cy="105" r="4.2" fill="#4ef2e0"/>
</svg>""",

    "emblem_order": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <defs>
    <linearGradient id="bgO" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#2e1912"/>
      <stop offset="100%" stop-color="#170c08"/>
    </linearGradient>
    <linearGradient id="goldO" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#ffe1a8"/>
      <stop offset="100%" stop-color="#e88a38"/>
    </linearGradient>
  </defs>
  <!-- Heraldic shield -->
  <path d="M18,14 L110,14 L110,70 C110,98 84,114 64,122 C44,114 18,98 18,70 Z" fill="url(#bgO)" stroke="#ecad7e" stroke-width="4.5"/>
  <path d="M25,21 L103,21 L103,68 C103,92 81,106 64,113 C47,106 25,92 25,68 Z" fill="none" stroke="#8f4b28" stroke-width="1.8"/>
  <!-- Stalinist Vysotka skyscraper silhouette -->
  <rect x="34" y="76" width="60" height="18" fill="#c7642c"/>
  <rect x="44" y="56" width="40" height="22" fill="url(#goldO)"/>
  <rect x="52" y="40" width="24" height="18" fill="url(#goldO)"/>
  <polygon points="64,18 70,40 58,40" fill="#ffe6b5"/>
  <!-- Star on spire -->
  <circle cx="64" cy="23" r="4.2" fill="#ff5238"/>
  <!-- Architectural windows & mortgage key bar -->
  <rect x="49" y="61" width="5" height="12" fill="#2b140d"/>
  <rect x="61.5" y="61" width="5" height="12" fill="#2b140d"/>
  <rect x="74" y="61" width="5" height="12" fill="#2b140d"/>
  <rect x="38" y="96" width="52" height="5" rx="2" fill="#ecad7e"/>
</svg>""",

    "emblem_rkn": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <defs>
    <linearGradient id="bgR" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#2a0a1b"/>
      <stop offset="100%" stop-color="#11040b"/>
    </linearGradient>
    <linearGradient id="pinkR" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#ff85b3"/>
      <stop offset="100%" stop-color="#ff1f5a"/>
    </linearGradient>
  </defs>
  <!-- Octagonal firewall seal -->
  <polygon points="40,8 88,8 120,40 120,88 88,120 40,120 8,88 8,40" fill="url(#bgR)" stroke="#ff3578" stroke-width="4.5"/>
  <polygon points="44,16 84,16 112,44 112,84 84,112 44,112 16,84 16,44" fill="none" stroke="#8c1d45" stroke-width="1.8"/>
  <!-- Cyber censor eye + lock -->
  <path d="M24,62 Q64,30 104,62 Q64,94 24,62 Z" fill="none" stroke="url(#pinkR)" stroke-width="4.5"/>
  <circle cx="64" cy="62" r="16" fill="#ff2663"/>
  <circle cx="64" cy="62" r="8" fill="#18050f"/>
  <circle cx="64" cy="62" r="3.5" fill="#ffd1e3"/>
  <!-- Diagonal block slash -->
  <line x1="34" y1="92" x2="94" y2="32" stroke="#ffd1e3" stroke-width="4.2" stroke-linecap="round"/>
  <!-- Signal lock bars -->
  <rect x="44" y="96" width="40" height="5" rx="2" fill="#ff3578"/>
</svg>""",

    "emblem_locked": """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <polygon points="64,8 112,34 112,94 64,120 16,94 16,34" fill="#131b21" stroke="#4a5864" stroke-width="4.2"/>
  <polygon points="64,17 104,39 104,89 64,111 24,89 24,39" fill="none" stroke="#2d3a44" stroke-width="1.6"/>
  <!-- Padlock shackle + body -->
  <path d="M48,58 L48,46 A16,16 0 0,1 80,46 L80,58" fill="none" stroke="#7b8e9b" stroke-width="5.5" stroke-linecap="round"/>
  <rect x="40" y="56" width="48" height="36" rx="5" fill="#26333d" stroke="#7b8e9b" stroke-width="3.2"/>
  <circle cx="64" cy="71" r="5" fill="#9fb2bf"/>
  <rect x="61.5" y="74" width="5" height="10" rx="2" fill="#9fb2bf"/>
</svg>""",
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    rendered = []
    with tempfile.TemporaryDirectory(prefix="vc_emblems_") as tmp:
        for name, svg in SVGS.items():
            svg_path = os.path.join(tmp, f"{name}.svg")
            out_png = os.path.join(OUT_DIR, f"{name}.png")
            with open(svg_path, "w", encoding="utf-8") as f:
                f.write(svg)
            res = subprocess.run(
                [VC_CLI, "run", "--in", svg_path, "--export", out_png, "--scale", "2"],
                capture_output=True, text=True
            )
            if res.returncode != 0:
                raise RuntimeError(f"vectorcraft-cli failed on {name}: {res.stdout}\n{res.stderr}")
            im = Image.open(out_png).convert("RGBA")
            if im.size != (256, 256):
                im = im.resize((256, 256), Image.Resampling.LANCZOS)
                im.save(out_png, "PNG", optimize=True)
            rendered.append((name, im))
            print(f"EMBLEM_OK: {out_png} {im.size}")

    # Build preview sheet
    tile = 200
    pad = 20
    w = pad + len(rendered) * (tile + pad)
    h = tile + 66
    sheet = Image.new("RGBA", (w, h), (14, 20, 25, 255))
    draw = ImageDraw.Draw(sheet)
    labels = ["Синдикат Самоката", "Орден Ипотеки", "Роскомнадзор-тян", "Засекречено"]
    lbl_font = ImageFont.truetype(r"C:\Windows\Fonts\arialbd.ttf", 14) if os.path.exists(r"C:\Windows\Fonts\arialbd.ttf") else ImageFont.load_default()
    for i, (name, im) in enumerate(rendered):
        x = pad + i * (tile + pad)
        draw.rectangle([x - 4, 16, x + tile + 4, 16 + tile + 8], fill=(22, 30, 36, 255), outline=(66, 90, 102, 255), width=2)
        sheet.alpha_composite(im.resize((tile, tile), Image.Resampling.LANCZOS), (x, 20))
        draw.text((x + 10, tile + 32), labels[i], font=lbl_font, fill=(236, 232, 218, 255))
    sheet.convert("RGB").save(OUT_SHEET, "PNG")
    print(f"SHEET_OK: {OUT_SHEET}")


if __name__ == "__main__":
    main()
