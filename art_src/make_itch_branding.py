"""Generate bespoke itch.io storefront branding art & normalized 16:9 screenshots.

Outputs in export/itch_webgl/media/:
  itch_cover_630x500.jpg   - 630x500 cover card (Spaskaya ruins + burning scooter + Cyrillic title)
  itch_banner_960x240.jpg  - 960x240 wide dark slate header banner for itch.io Theme Editor
  itch_bg_1600x900.jpg     - 1600x900 dark atmospheric background backdrop (#0b1115 vignette)
  shot_1_menu.jpg          - 1280x720 live main menu
  shot_2_campaign.jpg      - 1280x720 Moscow 13-mission Campaign Map
  shot_3_city.jpg          - 1280x720 Zaryadye Moscow Center base & city skirmish
  shot_4_patriki.jpg       - 1280x720 Z1 Patriki battle
  shot_5_finale.jpg        - 1280x720 F7 Kremlin finale key art

Run:
  python "C:/Users/Simfony/Desktop/ms/art_src/make_itch_branding.py" --patriki <path_to_patriki_png>
"""
import argparse
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

REPO = "C:/Users/Simfony/Desktop/ms"
OUT_DIR = f"{REPO}/export/itch_webgl/media"
BRAIN_EV = "C:/Users/Simfony/.gemini/antigravity/brain/5b0d9c6e-7598-47c6-8093-6e9486cbdd17/browser_evidence"

MENU_SRC = f"{BRAIN_EV}/60e3cd0d-a03f-4e13-a6af-90b829a91192/final_step_75.png"
CAMPAIGN_SRC = f"{BRAIN_EV}/ea47e530-579b-4f50-91b9-8315d43ac37c/final_step_141.png"
CITY_SRC = f"{BRAIN_EV}/2cd078ef-d49c-419d-a120-2e1d3940fccf/final_step_124.png"
PATRIKI_DEFAULT = f"{BRAIN_EV}/ea47e530-579b-4f50-91b9-8315d43ac37c/final_step_162.png"
FINALE_SRC = f"{REPO}/assets/campaign/briefings/briefing_f7_finale.jpg"
KEY_ART = f"{REPO}/assets/menu_kremlin.jpg"

BG_SLATE = (11, 17, 21)       # #0b1115
PAPER = (246, 238, 217)       # #f6eed9
COPPER = (243, 173, 122)      # #f3ad7a
MINT = (152, 213, 189)        # #98d5bd
CYAN = (56, 178, 255)         # #38b2ff


def _font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont:
    candidates = (
        ["C:/Windows/Fonts/Rubik-Bold.ttf", "C:/Windows/Fonts/segoeuib.ttf", "C:/Windows/Fonts/arialbd.ttf"]
        if bold
        else ["C:/Windows/Fonts/segoeui.ttf", "C:/Windows/Fonts/bahnschrift.ttf", "C:/Windows/Fonts/arial.ttf"]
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


def _draw_accent_rule(draw: ImageDraw.ImageDraw, x0: int, y0: int, width: int, height: int) -> None:
    for x in range(width):
        t = x / max(1, width - 1)
        if t < 0.55:
            u = t / 0.55
            col = tuple(int(COPPER[i] * (1 - u) + MINT[i] * u) for i in range(3))
        else:
            u = (t - 0.55) / 0.45
            col = tuple(int(MINT[i] * (1 - u) + CYAN[i] * u) for i in range(3))
        draw.line([(x0 + x, y0), (x0 + x, y0 + height - 1)], fill=col)


def _text_shadow(draw: ImageDraw.ImageDraw, pos: tuple[int, int], text: str, font, fill: tuple[int, int, int]) -> None:
    x, y = pos
    for ox, oy, a in [(2, 3, 220), (-1, -1, 160), (0, 2, 180)]:
        draw.text((x + ox, y + oy), text, font=font, fill=(7, 10, 13, a))
    draw.text((x, y), text, font=font, fill=fill + (255,))


def build_cover(out_path: str) -> None:
    # 630x500 aspect = 1.26; crop key art right-biased to frame Spasskaya + St. Basil + scooter
    im = Image.open(KEY_ART).convert("RGB")
    w, h = im.size  # 1376x768
    crop_w = int(round(h * (630.0 / 500.0)))  # 968
    x0 = min(w - crop_w, 340)
    cropped = im.crop((x0, 0, x0 + crop_w, h)).resize((630, 500), Image.Resampling.LANCZOS)

    arr = np.array(cropped, dtype=np.float32)
    yy = np.linspace(0.0, 1.0, 500, dtype=np.float32)[:, None]
    # Strong dark slate vignette on top corners and bottom title strip
    bot_mask = np.clip((yy - 0.56) / 0.44, 0.0, 1.0) ** 1.35 * 0.90
    top_mask = np.clip((0.16 - yy) / 0.16, 0.0, 1.0) ** 1.5 * 0.45
    blend = np.maximum(bot_mask, top_mask)[:, :, None]
    slate = np.array(BG_SLATE, dtype=np.float32).reshape((1, 1, 3))
    comp = np.clip(arr * (1.0 - blend) + slate * blend, 0, 255).astype(np.uint8)

    canvas = Image.fromarray(comp, mode="RGB").convert("RGBA")
    draw = ImageDraw.Draw(canvas)

    # Subtle top-left badge pill: "ВЕБ-ИГРА · GODOT RTS"
    f_badge = _bahnschrift_bold(15)
    badge = "RTS  ·  WEBGL 2.0  ·  13 МИССИЙ"
    draw.rounded_rectangle([(24, 22), (272, 48)], radius=3, fill=(14, 22, 27, 210), outline=(243, 173, 122, 170), width=1)
    draw.text((35, 27), badge, font=f_badge, fill=COPPER + (245,))

    # Bottom title block
    f_title = _font(44, bold=True)
    f_sub = _bahnschrift_bold(20)
    _text_shadow(draw, (26, 392), "ПЕПЕЛЬНОЕ КОЛЬЦО", f_title, PAPER)
    _draw_accent_rule(draw, 26, 444, 290, 3)
    _text_shadow(draw, (26, 456), "БИТВА ЗА ЛИТИЙ В РУИНАХ МОСКВЫ", f_sub, MINT)

    # Crisp 2px copper/slate framing border
    draw.rectangle([(0, 0), (629, 499)], outline=(42, 60, 68, 255), width=2)
    canvas.convert("RGB").save(out_path, format="JPEG", quality=92, optimize=True)


def build_banner(out_path: str) -> None:
    im = Image.open(KEY_ART).convert("RGB")
    w, h = im.size  # 1376x768
    # Crop panoramic horizon strip showing Kremlin towers + burning scooter
    art_band = im.crop((290, 120, 1376, 650)).resize((700, 240), Image.Resampling.LANCZOS)

    canvas_np = np.zeros((240, 960, 3), dtype=np.float32)
    canvas_np[:, :] = np.array(BG_SLATE, dtype=np.float32)
    art_np = np.array(art_band, dtype=np.float32)

    # Smooth horizontal feather from solid slate on left into art on right (x=260..540)
    canvas_np[:, 260:] = art_np
    xx = np.linspace(0.0, 1.0, 960, dtype=np.float32)[None, :]
    yy = np.linspace(0.0, 1.0, 240, dtype=np.float32)[:, None]
    left_fade = np.clip(1.0 - (xx - 0.28) / 0.28, 0.0, 1.0) ** 1.35
    edge_fade = np.clip((0.12 - yy) / 0.12, 0.0, 1.0) * 0.35 + np.clip((yy - 0.78) / 0.22, 0.0, 1.0) * 0.55
    mask = np.clip(np.maximum(left_fade, edge_fade), 0.0, 1.0)[:, :, None]
    slate = np.array(BG_SLATE, dtype=np.float32).reshape((1, 1, 3))
    out_np = np.clip(canvas_np * (1.0 - mask) + slate * mask, 0, 255).astype(np.uint8)

    canvas = Image.fromarray(out_np, mode="RGB").convert("RGBA")
    draw = ImageDraw.Draw(canvas)

    f_eyebrow = _bahnschrift_bold(15)
    f_title = _font(48, bold=True)
    f_sub = _bahnschrift_bold(19)

    draw.text((34, 42), "РЕАЛЬНОЕ ВРЕМЯ  ·  СЮЖЕТНАЯ КАМПАНИЯ  ·  СХВАТКА", font=f_eyebrow, fill=COPPER + (235,))
    _text_shadow(draw, (32, 68), "ПЕПЕЛЬНОЕ КОЛЬЦО", f_title, PAPER)
    _draw_accent_rule(draw, 34, 132, 340, 3)
    _text_shadow(draw, (34, 148), "ТАКТИЧЕСКАЯ RTS В РУИНАХ МОСКВЫ  ·  13 МИССИЙ", f_sub, MINT)

    # Bottom hairline rule across entire banner
    _draw_accent_rule(draw, 0, 237, 960, 3)
    canvas.convert("RGB").save(out_path, format="JPEG", quality=92, optimize=True)


def build_background(out_path: str) -> None:
    im = Image.open(KEY_ART).convert("RGB").resize((1600, 900), Image.Resampling.LANCZOS)
    blurred = im.filter(ImageFilter.GaussianBlur(radius=6.5))
    arr = np.array(blurred, dtype=np.float32)

    yy, xx = np.mgrid[0:900, 0:1600].astype(np.float32)
    nx = (xx / 1599.0 - 0.5) * 2.0
    ny = (yy / 899.0 - 0.5) * 2.0
    # Fade edges cleanly to solid #0b1115 so wide monitors see no tiling seam
    radial = np.clip(1.0 - np.hypot(nx * 0.85, ny * 0.95), 0.0, 1.0)
    vis = (0.24 * (radial ** 0.85))[:, :, None]
    slate = np.array(BG_SLATE, dtype=np.float32).reshape((1, 1, 3))
    out = np.clip(arr * vis + slate * (1.0 - vis), 0, 255).astype(np.uint8)
    Image.fromarray(out, mode="RGB").save(out_path, format="JPEG", quality=86, optimize=True)


def save_shot_16_9(src_path: str, out_path: str, top_bias: float = 0.25) -> None:
    im = Image.open(src_path).convert("RGB")
    sw, sh = im.size
    target_ratio = 16.0 / 9.0
    cur_ratio = sw / float(sh)
    if abs(cur_ratio - target_ratio) > 0.02:
        if cur_ratio < target_ratio:
            crop_h = int(round(sw / target_ratio))
            y0 = int(round((sh - crop_h) * top_bias))
            im = im.crop((0, y0, sw, y0 + crop_h))
        else:
            crop_w = int(round(sh * target_ratio))
            x0 = int(round((sw - crop_w) * 0.5))
            im = im.crop((x0, 0, x0 + crop_w, sh))
    if im.size != (1280, 720):
        im = im.resize((1280, 720), Image.Resampling.LANCZOS)
    im.save(out_path, format="JPEG", quality=92, optimize=True)


def build_og_cover(out_path: str) -> None:
    # 1200x630 OpenGraph / Twitter Card social preview
    im = Image.open(KEY_ART).convert("RGB")
    w, h = im.size  # 1376x768
    target_ratio = 1200.0 / 630.0
    crop_h = int(round(w / target_ratio))
    y0 = max(0, int(round((h - crop_h) * 0.45)))
    cropped = im.crop((0, y0, w, min(h, y0 + crop_h))).resize((1200, 630), Image.Resampling.LANCZOS)

    arr = np.array(cropped, dtype=np.float32)
    xx = np.linspace(0.0, 1.0, 1200, dtype=np.float32)[None, :]
    yy = np.linspace(0.0, 1.0, 630, dtype=np.float32)[:, None]
    left_mask = np.clip((0.55 - xx) / 0.55, 0.0, 1.0) ** 1.25 * 0.86
    bot_mask = np.clip((yy - 0.58) / 0.42, 0.0, 1.0) ** 1.4 * 0.82
    blend = np.maximum(left_mask, bot_mask)[:, :, None]
    slate = np.array(BG_SLATE, dtype=np.float32).reshape((1, 1, 3))
    comp = np.clip(arr * (1.0 - blend) + slate * blend, 0, 255).astype(np.uint8)

    canvas = Image.fromarray(comp, mode="RGB").convert("RGBA")
    draw = ImageDraw.Draw(canvas)

    f_badge = _bahnschrift_bold(22)
    badge = "AMVFEED  ·  3D RTS  ·  WEBGL 2.0  ·  13 МИССИЙ"
    draw.rounded_rectangle([(48, 44), (566, 84)], radius=4, fill=(14, 22, 27, 215), outline=(243, 173, 122, 185), width=2)
    draw.text((66, 52), badge, font=f_badge, fill=COPPER + (250,))

    f_title = _font(86, bold=True)
    f_sub = _bahnschrift_bold(32)
    f_foot = _bahnschrift_bold(22)
    _text_shadow(draw, (48, 340), "ПЕПЕЛЬНОЕ", f_title, PAPER)
    _text_shadow(draw, (48, 424), "КОЛЬЦО", f_title, PAPER)
    _draw_accent_rule(draw, 50, 526, 480, 4)
    _text_shadow(draw, (50, 544), "БИТВА ЗА ЛИТИЙ В РУИНАХ МОСКВЫ", f_sub, MINT)
    _text_shadow(draw, (50, 586), "ИГРАТЬ БЕСПЛАТНО В БРАУЗЕРЕ  ·  AMVFEED.COM", f_foot, COPPER)

    draw.rectangle([(0, 0), (1199, 629)], outline=(42, 60, 68, 255), width=3)
    canvas.convert("RGB").save(out_path, format="JPEG", quality=92, optimize=True)


def build_app_icons() -> None:
    # Crisp high-contrast 256x256 icon + multi-size Windows .ico + 180x180 web favicon + 1280x720 AMVfeed card
    im = Image.open(KEY_ART).convert("RGB")
    w, h = im.size  # 1376x768
    # Frame Spasskaya tower + burning glow in a square crop for the icon backdrop
    sq = int(round(h * 0.88))
    x0 = min(w - sq, 520)
    y0 = max(0, int(round((h - sq) * 0.32)))
    # Render at 2x (512x512) and downsample with LANCZOS for crisp antialiased arcs & corners
    crop = im.crop((x0, y0, x0 + sq, y0 + sq)).resize((512, 512), Image.Resampling.LANCZOS)

    arr = np.array(crop, dtype=np.float32)
    yy, xx = np.mgrid[0:512, 0:512].astype(np.float32)
    nx = (xx - 255.5) / 255.5
    ny = (yy - 255.5) / 255.5
    rad = np.hypot(nx, ny)
    vig = np.clip((rad - 0.35) / 0.75, 0.0, 1.0) ** 1.25 * 0.72
    slate = np.array(BG_SLATE, dtype=np.float32).reshape((1, 1, 3))
    comp = np.clip(arr * (1.0 - vig[:, :, None]) + slate * vig[:, :, None], 0, 255).astype(np.uint8)

    icon_hi = Image.fromarray(comp, mode="RGB").convert("RGBA")
    mask = Image.new("L", (512, 512), 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle([(16, 16), (495, 495)], radius=92, fill=255)
    icon_hi.putalpha(mask)

    draw = ImageDraw.Draw(icon_hi)
    draw.rounded_rectangle([(16, 16), (495, 495)], radius=92, outline=(243, 173, 122, 245), width=16)
    draw.rounded_rectangle([(36, 36), (475, 475)], radius=76, outline=(152, 213, 189, 130), width=4)

    # Signature glowing broken "Ashen Ring" arc (cyan left + copper right)
    draw.arc([(76, 76), (436, 436)], start=125, end=255, fill=(56, 178, 255, 245), width=28)
    draw.arc([(76, 76), (436, 436)], start=285, end=55, fill=(243, 173, 122, 250), width=28)
    star_pts = []
    cx, cy = 256.0, 92.0
    for i in range(10):
        ang = -np.pi * 0.5 + i * (np.pi / 5.0)
        r = 32.0 if i % 2 == 0 else 14.0
        star_pts.append((cx + np.cos(ang) * r, cy + np.sin(ang) * r))
    draw.polygon(star_pts, fill=(255, 112, 82, 255), outline=(255, 232, 185, 255))

    # Centered monogram "ПК" inside dark pill
    draw.rounded_rectangle([(112, 356), (400, 464)], radius=20, fill=(11, 17, 21, 232), outline=(243, 173, 122, 220), width=4)
    f_mono = _font(80, bold=True)
    bb = draw.textbbox((0, 0), "ПК", font=f_mono)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    tx = int(round(256 - tw / 2 - bb[0]))
    ty = int(round(410 - th / 2 - bb[1]))
    _text_shadow(draw, (tx, ty), "ПК", f_mono, PAPER)

    icon = icon_hi.resize((256, 256), Image.Resampling.LANCZOS)

    png_path = f"{REPO}/assets/icon.png"
    ico_path = f"{REPO}/assets/icon.ico"
    web_png = f"{REPO}/export/index.png"
    icon.save(png_path, format="PNG", optimize=True)
    icon.save(ico_path, format="ICO", sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    icon.resize((180, 180), Image.Resampling.LANCZOS).save(web_png, format="PNG", optimize=True)
    print(f"READY icon.png / icon.ico / export/index.png")

    # 1280x720 clean cover card for amvfeed.com/games/
    g_ratio = 1280.0 / 720.0
    gh = int(round(w / g_ratio))
    gy0 = max(0, int(round((h - gh) * 0.42)))
    g_im = im.crop((0, gy0, w, min(h, gy0 + gh))).resize((1280, 720), Image.Resampling.LANCZOS)
    g_arr = np.array(g_im, dtype=np.float32)
    gyy = np.linspace(0.0, 1.0, 720, dtype=np.float32)[:, None]
    gxx = np.linspace(0.0, 1.0, 1280, dtype=np.float32)[None, :]
    g_blend = np.maximum(np.clip((0.50 - gxx) / 0.50, 0.0, 1.0) ** 1.3 * 0.78, np.clip((gyy - 0.62) / 0.38, 0.0, 1.0) ** 1.35 * 0.85)[:, :, None]
    g_comp = np.clip(g_arr * (1.0 - g_blend) + slate * g_blend, 0, 255).astype(np.uint8)
    g_canv = Image.fromarray(g_comp, mode="RGB").convert("RGBA")
    gd = ImageDraw.Draw(g_canv)
    _text_shadow(gd, (46, 468), "ПЕПЕЛЬНОЕ КОЛЬЦО", _font(74, bold=True), PAPER)
    _draw_accent_rule(gd, 48, 558, 460, 4)
    _text_shadow(gd, (48, 578), "13 МИССИЙ · 3 ФРАКЦИИ · RU / EN · PVP 1×1", _bahnschrift_bold(28), MINT)
    _text_shadow(gd, (48, 622), "WEBGL  ·  WINDOWS  ·  LINUX  ·  MACOS", _bahnschrift_bold(22), COPPER)
    g_canv.convert("RGB").save(f"{OUT_DIR}/amv_games_cover_1280x720.jpg", format="JPEG", quality=92, optimize=True)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--menu", default=MENU_SRC)
    ap.add_argument("--campaign", default=CAMPAIGN_SRC)
    ap.add_argument("--city", default=CITY_SRC)
    ap.add_argument("--patriki", default=PATRIKI_DEFAULT)
    ap.add_argument("--icons-only", action="store_true")
    args = ap.parse_args()

    os.makedirs(OUT_DIR, exist_ok=True)
    build_app_icons()
    if args.icons_only:
        return
    build_cover(f"{OUT_DIR}/itch_cover_630x500.jpg")
    build_banner(f"{OUT_DIR}/itch_banner_960x240.jpg")
    build_background(f"{OUT_DIR}/itch_bg_1600x900.jpg")
    build_og_cover(f"{OUT_DIR}/og_cover_1200x630.jpg")

    save_shot_16_9(args.menu, f"{OUT_DIR}/shot_1_menu.jpg")
    save_shot_16_9(args.campaign, f"{OUT_DIR}/shot_2_campaign.jpg")
    save_shot_16_9(args.city, f"{OUT_DIR}/shot_3_city.jpg", top_bias=0.15)
    save_shot_16_9(args.patriki, f"{OUT_DIR}/shot_4_patriki.jpg")
    save_shot_16_9(FINALE_SRC, f"{OUT_DIR}/shot_5_finale.jpg")

    for fn in sorted(os.listdir(OUT_DIR)):
        p = f"{OUT_DIR}/{fn}"
        im = Image.open(p)
        print(f"READY {fn:26s} {im.size} {os.path.getsize(p)/1024:6.1f}KB")


if __name__ == "__main__":
    main()
