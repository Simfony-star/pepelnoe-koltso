"""Generate bespoke 960x200 dark-slate & copper author banner for https://simfony-star.itch.io/."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO = "C:/Users/Simfony/Desktop/ms"
KEY_ART = f"{REPO}/assets/menu_kremlin.jpg"
OUT_PATH = f"{REPO}/export/itch_webgl/media/itch_profile_banner.jpg"

BG_SLATE = (11, 17, 21)      # #0b1115
PAPER = (246, 238, 217)      # #f6eed9
COPPER = (236, 173, 126)     # #ecad7e
MINT = (92, 184, 255)        # #5cb8ff
MUTED = (198, 209, 203)      # #c6d1cb


def _font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont:
    candidates = (
        ["C:/Windows/Fonts/Rubik-Bold.ttf", "C:/Windows/Fonts/segoeuib.ttf", "C:/Windows/Fonts/arialbd.ttf"]
        if bold
        else ["C:/Windows/Fonts/segoeui.ttf", "C:/Windows/Fonts/arial.ttf"]
    )
    for fp in candidates:
        if os.path.exists(fp):
            return ImageFont.truetype(fp, size=size)
    return ImageFont.load_default()


def _bahnschrift_bold(size: int) -> ImageFont.FreeTypeFont:
    p = "C:/Windows/Fonts/bahnschrift.ttf"
    if os.path.exists(p):
        f = ImageFont.truetype(p, size=size)
        try:
            f.set_variation_by_axes([700, 100])
        except Exception:
            pass
        return f
    return _font(size, bold=True)


def build_profile_banner(out_path: str) -> None:
    W, H = 960, 200
    im = Image.open(KEY_ART).convert("RGB")
    iw, ih = im.size
    # Wide cinematic slice framing skyline & embers on the right
    crop_h = int(round(iw * (H / W)))
    y0 = max(0, min(ih - crop_h, int(ih * 0.24)))
    cropped = im.crop((0, y0, iw, y0 + crop_h)).resize((W, H), Image.Resampling.LANCZOS)

    arr = np.array(cropped, dtype=np.float32)
    xx = np.linspace(0.0, 1.0, W, dtype=np.float32)[None, :]
    yy = np.linspace(0.0, 1.0, H, dtype=np.float32)[:, None]
    # Heavy dark-slate gradient on left for razor-sharp typography, warm ember glow visible on right
    left_mask = np.clip((0.68 - xx) / 0.68, 0.0, 1.0) ** 1.15 * 0.92
    edge_mask = np.maximum(np.clip((0.18 - yy) / 0.18, 0.0, 1.0), np.clip((yy - 0.82) / 0.18, 0.0, 1.0)) * 0.55
    blend = np.clip(np.maximum(left_mask, edge_mask) + 0.18, 0.0, 0.94)[:, :, None]
    slate = np.array(BG_SLATE, dtype=np.float32).reshape((1, 1, 3))
    comp = np.clip(arr * (1.0 - blend) + slate * blend, 0, 255).astype(np.uint8)

    canvas = Image.fromarray(comp, mode="RGB").convert("RGBA")
    draw = ImageDraw.Draw(canvas)

    # Copper-to-mint accent bar on left
    draw.rectangle([(36, 38), (40, 162)], fill=COPPER + (255,))

    f_kicker = _bahnschrift_bold(15)
    f_title = _font(44, bold=True)
    f_sub = _bahnschrift_bold(18)

    def shadow_text(pos, text, font, fill):
        x, y = pos
        for ox, oy, a in [(2, 3, 210), (-1, -1, 140)]:
            draw.text((x + ox, y + oy), text, font=font, fill=(6, 10, 13, a))
        draw.text((x, y), text, font=font, fill=fill + (255,))

    shadow_text((56, 36), "AMVFEED.COM  ·  INDIE GAMES & WEBGL RTS", f_kicker, COPPER)
    shadow_text((54, 62), "SIMFONY", f_title, PAPER)

    # Gradient rule
    for x in range(360):
        t = x / 359.0
        col = tuple(int(COPPER[i] * (1.0 - t) + MINT[i] * t) for i in range(3))
        draw.line([(56 + x, 118), (56 + x, 120)], fill=col + (255,))

    shadow_text((56, 132), "Пепельное кольцо (Ashen Ring)  ·  Godot 4 · WebGL · Desktop", f_sub, MUTED)

    # Subtle framing border
    draw.rectangle([(0, 0), (W - 1, H - 1)], outline=(44, 62, 70, 255), width=2)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    canvas.convert("RGB").save(out_path, format="JPEG", quality=93, optimize=True)
    print(f"SAVED {out_path} ({os.path.getsize(out_path)} bytes)")


if __name__ == "__main__":
    build_profile_banner(OUT_PATH)
