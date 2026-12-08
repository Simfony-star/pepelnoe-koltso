"""Upgrade Roskomnadzor-chan PBR textures to vibrant, expressive 1024/512 sRGB sets for v1.6.7.

Reads untouched 4K source textures from scratch/roskomnadzor_chan_3d/textures and writes
upgraded 1024x1024 (BaseColor/Emissive) and 512x512 (Normal/Roughness/Metallic) maps
into brain/.../scratch/rkn_v2_tex without altering the original scratch files or applying
any double-gamma encoding.
"""

import math
import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

SRC_TEX_DIR = Path(r"C:\Users\Simfony\.gemini\antigravity\scratch\roskomnadzor_chan_3d\textures")
OUT_TEX_DIR = Path(r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\rkn_v2_tex")

SIZE_COLOR = 1024
SIZE_DATA = 512

ATLAS_CHAR_HEADHAIR = {
    "face_skin":   (0.00, 0.50, 0.50, 1.00),
    "eye_optic":   (0.50, 0.50, 1.00, 1.00),
    "hair_silver": (0.00, 0.00, 0.75, 0.50),
    "lash_dark":   (0.75, 0.00, 1.00, 0.50),
}

ATLAS_CHAR_ARMOR = {
    "armor_royal_blue":    (0.00, 0.25, 0.25, 0.50),
    "armor_emissive_blue": (0.25, 0.25, 0.50, 0.50),
    "armor_emissive_ring": (0.50, 0.25, 0.75, 0.50),
    "armor_chest_logo":    (0.00, 0.00, 0.50, 0.25),
    "armor_sleeve_brand":  (0.50, 0.00, 1.00, 0.25),
}


def rect_px(rect, size=SIZE_COLOR):
    u0, v0, u1, v1 = rect
    x0 = int(round(u0 * size))
    x1 = int(round(u1 * size))
    y0 = int(round((1.0 - v1) * size))
    y1 = int(round((1.0 - v0) * size))
    return x0, y0, x1, y1


def draw_rkn_logo(base_img: Image.Image, center, size: float, color=(14, 114, 240)):
    """Draw interlocking Roskomnadzor twin-diamond chain emblem cleanly."""
    ss = 2
    box_s = int(size * ss)
    cx, cy = box_s // 2, box_s // 2
    img = Image.new("RGBA", (box_s, box_s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    r_out = box_s * 0.285
    r_in = box_s * 0.125
    offset = box_s * 0.066
    gap = box_s * 0.025

    def rot_sq(ox, oy, rad):
        return [(ox, oy - rad), (ox + rad, oy), (ox, oy + rad), (ox - rad, oy)]

    ax, ay = cx - offset * 0.85, cy + offset * 0.85
    bx, by = cx + offset * 0.85, cy - offset * 0.85

    col_rgba = (*color, 255)
    erase_rgba = (0, 0, 0, 0)

    draw.polygon(rot_sq(ax, ay, r_out), fill=col_rgba)
    draw.polygon(rot_sq(ax, ay, r_in), fill=erase_rgba)

    draw.polygon(rot_sq(bx, by, r_out + gap), fill=erase_rgba)
    draw.polygon(rot_sq(bx, by, r_out), fill=col_rgba)
    draw.polygon(rot_sq(bx, by, r_in), fill=erase_rgba)

    clip_poly = [
        (cx + box_s * 0.04, cy + box_s * 0.04),
        (cx + box_s * 0.34, cy + box_s * 0.04),
        (cx + box_s * 0.34, cy + box_s * 0.36),
        (cx + box_s * 0.04, cy + box_s * 0.36),
    ]
    hole_mask = Image.new("L", (box_s, box_s), 0)
    ImageDraw.Draw(hole_mask).polygon(rot_sq(ax, ay, r_out + gap), fill=255)
    quad_mask = Image.new("L", (box_s, box_s), 0)
    ImageDraw.Draw(quad_mask).polygon(clip_poly, fill=255)
    comb_mask = Image.fromarray(np.minimum(np.asarray(hole_mask), np.asarray(quad_mask)), mode="L")
    img.paste((0, 0, 0, 0), (0, 0), comb_mask)

    leg_mask = Image.new("L", (box_s, box_s), 0)
    lm = ImageDraw.Draw(leg_mask)
    lm.polygon(rot_sq(ax, ay, r_out), fill=255)
    lm.polygon(rot_sq(ax, ay, r_in), fill=0)
    comb_leg = Image.fromarray(np.minimum(np.asarray(leg_mask), np.asarray(quad_mask)), mode="L")
    img.paste(col_rgba, (0, 0), comb_leg)

    out_s = int(size)
    resized = img.resize((out_s, out_s), Image.Resampling.LANCZOS)
    px = int(center[0] - out_s // 2)
    py = int(center[1] - out_s // 2)
    base_rgba = base_img.convert("RGBA")
    base_rgba.alpha_composite(resized, (px, py))
    base_img.paste(base_rgba.convert("RGB"), (0, 0))


def resize_base_maps():
    OUT_TEX_DIR.mkdir(parents=True, exist_ok=True)
    for src_path in sorted(SRC_TEX_DIR.glob("*.png")):
        fname = src_path.name
        is_color = ("BaseColor" in fname) or ("Emissive" in fname)
        dim = SIZE_COLOR if is_color else SIZE_DATA
        im = Image.open(src_path)
        if im.size != (dim, dim):
            im = im.resize((dim, dim), Image.Resampling.LANCZOS)
        # Ensure exact mode preservation
        if is_color and im.mode != "RGB":
            im = im.convert("RGB")
        elif (not is_color) and ("Normal" in fname) and im.mode != "RGB":
            im = im.convert("RGB")
        elif (not is_color) and ("Normal" not in fname) and im.mode != "L":
            im = im.convert("L")
        im.save(OUT_TEX_DIR / fname, optimize=True)


def upgrade_head_hair():
    base_path = OUT_TEX_DIR / "Char_HeadHair_BaseColor.png"
    emis_path = OUT_TEX_DIR / "Char_HeadHair_Emissive.png"
    rough_path = OUT_TEX_DIR / "Char_HeadHair_Roughness.png"

    base = Image.open(base_path).convert("RGB")
    emis = Image.open(emis_path).convert("RGB")
    rough = Image.open(rough_path).convert("L")

    # 1. Expressive warm anime face_skin (512x512 top-left)
    x0, y0, x1, y1 = rect_px(ATLAS_CHAR_HEADHAIR["face_skin"], SIZE_COLOR)
    w, h = x1 - x0, y1 - y0
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u_loc = xx / (w - 1)        # 0..1 (-X -> +X, viewer left -> viewer right)
    v_loc = 1.0 - yy / (h - 1)  # 0..1 (chin/neck -> crown)

    skin_base = np.array([255.0, 226.0, 210.0], dtype=np.float32)
    neck_tint = np.array([232.0, 186.0, 174.0], dtype=np.float32)
    blush_col = np.array([248.0, 146.0, 156.0], dtype=np.float32)
    nose_col = np.array([246.0, 188.0, 178.0], dtype=np.float32)
    lip_blush = np.array([224.0, 118.0, 128.0], dtype=np.float32)
    lip_line_col = np.array([104.0, 46.0, 54.0], dtype=np.float32)
    lip_hi_col = np.array([255.0, 224.0, 220.0], dtype=np.float32)

    arr = np.broadcast_to(skin_base, (h, w, 3)).copy()

    # Soft neck/sub-jaw shading near bottom
    neck_grad = np.clip((0.175 - v_loc) / 0.145, 0.0, 1.0) * 0.58
    arr = arr * (1.0 - neck_grad[..., None]) + neck_tint * neck_grad[..., None]

    # Rosy anime cheek blush (u = 0.33, 0.67, v = 0.335) + tiny glossy anime cheek highlight flecks
    b_l = np.exp(-(((u_loc - 0.33) / 0.095) ** 2 + ((v_loc - 0.335) / 0.055) ** 2))
    b_r = np.exp(-(((u_loc - 0.67) / 0.095) ** 2 + ((v_loc - 0.335) / 0.055) ** 2))
    blush = np.clip((b_l + b_r) * 0.58, 0.0, 0.62)
    arr = arr * (1.0 - blush[..., None]) + blush_col * blush[..., None]

    # Cheek highlight slashes (classic stylized anime glow)
    ch_l = np.exp(-(((u_loc - 0.315) / 0.016) ** 2 + ((v_loc - 0.352) / 0.007) ** 2))
    ch_r = np.exp(-(((u_loc - 0.685) / 0.016) ** 2 + ((v_loc - 0.352) / 0.007) ** 2))
    ch_hi = np.clip(ch_l + ch_r, 0.0, 1.0) * 0.35
    arr = arr * (1.0 - ch_hi[..., None]) + np.array([255.0, 236.0, 232.0], dtype=np.float32) * ch_hi[..., None]

    # Warm delicate nose-tip peach tint
    nose_t = np.exp(-(((u_loc - 0.50) / 0.032) ** 2 + ((v_loc - 0.305) / 0.025) ** 2)) * 0.42
    arr = arr * (1.0 - nose_t[..., None]) + nose_col * nose_t[..., None]

    # Expressive confident anime boss smirk around u=0.50, v=0.215
    # Right corner (u > 0.5, viewer right) lifts charmingly upward!
    u_rel = (u_loc - 0.492) / 0.068
    v_smirk = 0.213 + 0.0085 * (u_rel ** 2) + 0.0062 * u_rel
    # Soft outer lip flush
    lip_soft = np.exp(-(((u_loc - 0.50) / 0.068) ** 2 + ((v_loc - v_smirk) / 0.015) ** 2)) * 0.72
    arr = arr * (1.0 - lip_soft[..., None]) + lip_blush * lip_soft[..., None]
    # Crisp dark rose-brown smirk line tapering smoothly at ends
    end_taper = np.clip(1.0 - (np.abs(u_loc - 0.502) / 0.068) ** 3.2, 0.0, 1.0)
    lip_crease = np.exp(-((v_loc - v_smirk) / 0.0038) ** 2) * end_taper * 0.94
    arr = arr * (1.0 - lip_crease[..., None]) + lip_line_col * lip_crease[..., None]
    # Subtle lower-lip glossy specular dot below center
    lip_spec = np.exp(-(((u_loc - 0.505) / 0.024) ** 2 + ((v_loc - (v_smirk - 0.010)) / 0.0055) ** 2)) * 0.55
    arr = arr * (1.0 - lip_spec[..., None]) + lip_hi_col * lip_spec[..., None]
    # Soft chin dimple shadow underneath
    chin_sh = np.exp(-(((u_loc - 0.50) / 0.038) ** 2 + ((v_loc - 0.184) / 0.010) ** 2)) * 0.26
    arr = arr * (1.0 - chin_sh[..., None]) + neck_tint * chin_sh[..., None]

    base.paste(Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB"), (x0, y0))

    # 2. Jewel-like glowing anime sapphire-cyan eyes (512x512 top-right)
    ex0, ey0, ex1, ey1 = rect_px(ATLAS_CHAR_HEADHAIR["eye_optic"], SIZE_COLOR)
    ew, eh = ex1 - ex0, ey1 - ey0
    eyy, exx = np.mgrid[0:eh, 0:ew].astype(np.float32)
    nx = (exx / (ew - 1)) * 2.0 - 1.0
    ny = (eyy / (eh - 1)) * 2.0 - 1.0  # -1 top -> +1 bottom
    rr = np.sqrt(nx * nx + ny * ny)
    ang = np.arctan2(ny, nx)

    # Sclera with soft cool-lavender upper-eyelid shadow gradient
    sclera = np.zeros((eh, ew, 3), dtype=np.float32)
    lid_sh = np.clip((ny + 0.50) / 0.72, 0.0, 1.0)
    sclera[..., 0] = 190.0 + (248.0 - 190.0) * lid_sh
    sclera[..., 1] = 200.0 + (250.0 - 200.0) * lid_sh
    sclera[..., 2] = 228.0 + (255.0 - 228.0) * lid_sh

    r_iris = 0.69
    r_pupil = 0.26

    # Deep royal sapphire-indigo top -> vivid azure mid -> glowing aqua-cyan lower crescent
    v_grad = np.clip((ny + r_iris) / (2.0 * r_iris), 0.0, 1.0)
    iris_r = 16.0 + 72.0 * (v_grad ** 1.8)
    iris_g = 40.0 + 198.0 * (v_grad ** 1.05)
    iris_b = 136.0 + 119.0 * (v_grad ** 0.55)

    # Soft silky radial iris fibers
    fibers = 0.5 + 0.5 * np.sin(ang * 36.0 + np.sin(rr * 18.0) * 0.9)
    iris_r = np.clip(iris_r + fibers * 10.0, 0, 255)
    iris_g = np.clip(iris_g + fibers * 22.0, 0, 255)
    iris_b = np.clip(iris_b + fibers * 18.0, 0, 255)

    # Deep navy upper-iris lid shadow so eyes look soulful and shaded, not flat
    iris_top_sh = np.clip((-ny + 0.05) / 0.55, 0.0, 1.0) * 0.52
    iris_r *= (1.0 - iris_top_sh)
    iris_g *= (1.0 - iris_top_sh * 0.88)
    iris_b *= (1.0 - iris_top_sh * 0.55)

    # Crisp dark navy limbal outer ring
    limbal = np.exp(-((rr - r_iris * 0.93) / 0.042) ** 2)
    iris_r = iris_r * (1.0 - 0.78 * limbal) + 14.0 * 0.78 * limbal
    iris_g = iris_g * (1.0 - 0.78 * limbal) + 24.0 * 0.78 * limbal
    iris_b = iris_b * (1.0 - 0.62 * limbal) + 62.0 * 0.62 * limbal

    # Subtle glowing cyan HUD reticle ring & luminous lower crescent bounce light
    hud_ring = np.exp(-((rr - r_iris * 0.68) / 0.013) ** 2) * (np.cos(ang * 4.0) > -0.4).astype(np.float32) * 0.65
    crescent = np.exp(-(((ny - 0.34) / 0.16) ** 2 + (nx / 0.44) ** 2)) * 0.72
    glow_eye = np.clip(hud_ring + crescent, 0.0, 1.0)
    iris_r = np.clip(iris_r + glow_eye * 82.0, 0, 255)
    iris_g = np.clip(iris_g + glow_eye * 188.0, 0, 255)
    iris_b = np.clip(iris_b + glow_eye * 240.0, 0, 255)

    iris_mask = np.clip((r_iris - rr) / 0.018, 0.0, 1.0)[..., None]
    eye_col = sclera * (1.0 - iris_mask) + np.stack([iris_r, iris_g, iris_b], axis=-1) * iris_mask

    # Soft navy-black anime pupil
    pupil_mask = np.clip((r_pupil - rr) / 0.016, 0.0, 1.0)[..., None]
    eye_col = eye_col * (1.0 - pupil_mask) + np.array([12.0, 18.0, 38.0], dtype=np.float32) * pupil_mask

    # Big juicy glossy anime catchlights (large upper-left oval + sharp lower-right sparkle + micro dot)
    sp1 = np.clip(1.0 - ((((nx + 0.22) / 0.145) ** 2 + ((ny + 0.22) / 0.165) ** 2) ** 2.4), 0.0, 1.0)
    sp2 = np.clip(1.0 - ((((nx - 0.21) / 0.068) ** 2 + ((ny - 0.20) / 0.068) ** 2) ** 2.4), 0.0, 1.0)
    sp3 = np.clip(1.0 - ((((nx + 0.04) / 0.042) ** 2 + ((ny - 0.28) / 0.036) ** 2) ** 2.2), 0.0, 1.0) * 0.75
    spec = np.clip(sp1 + sp2 + sp3, 0.0, 1.0)[..., None]
    eye_col = eye_col * (1.0 - spec) + np.array([255.0, 255.0, 255.0], dtype=np.float32) * spec

    # Eye emissive: luminous lower-iris crescent + subtle HUD ring (outside pupil, crisp white catchlights pop slightly too)
    eye_em = np.zeros_like(eye_col)
    em_strength = (glow_eye * 0.85 + v_grad * 0.28) * iris_mask[..., 0] * (1.0 - pupil_mask[..., 0])
    em_spec = spec[..., 0] * 0.45
    eye_em[..., 0] = np.clip(em_strength * 42.0 + em_spec * 255.0, 0, 255)
    eye_em[..., 1] = np.clip(em_strength * 195.0 + em_spec * 255.0, 0, 255)
    eye_em[..., 2] = np.clip(em_strength * 255.0 + em_spec * 255.0, 0, 255)

    base.paste(Image.fromarray(np.clip(eye_col, 0, 255).astype(np.uint8), mode="RGB"), (ex0, ey0))
    emis.paste(Image.fromarray(np.clip(eye_em, 0, 255).astype(np.uint8), mode="RGB"), (ex0, ey0))

    # Glossy eye roughness in 512x512 Roughness map
    rx0, ry0, rx1, ry1 = rect_px(ATLAS_CHAR_HEADHAIR["eye_optic"], SIZE_DATA)
    rw, rh = rx1 - rx0, ry1 - ry0
    ryy, rxx = np.mgrid[0:rh, 0:rw].astype(np.float32)
    r_rr = np.sqrt(((rxx / (rw - 1)) * 2.0 - 1.0) ** 2 + ((ryy / (rh - 1)) * 2.0 - 1.0) ** 2)
    r_mask = np.clip((r_iris - r_rr) / 0.025, 0.0, 1.0)
    r_arr = np.clip((0.14 * (1.0 - r_mask) + 0.04 * r_mask) * 255.0, 0, 255).astype(np.uint8)
    rough.paste(Image.fromarray(r_arr, mode="L"), (rx0, ry0))

    # 3. Silky icy-lavender-pearl hair with scalloped anime angel-ring shine band (768x512 bottom-left)
    hx0, hy0, hx1, hy1 = rect_px(ATLAS_CHAR_HEADHAIR["hair_silver"], SIZE_COLOR)
    hw, hh = hx1 - hx0, hy1 - hy0
    hyy, hxx = np.mgrid[0:hh, 0:hw].astype(np.float32)
    u_h = hxx / (hw - 1)
    v_strand = 1.0 - hyy / (hh - 1)  # 1 root -> 0 tip

    strands = (
        0.52 * np.sin(u_h * 90.0) +
        0.30 * np.sin(u_h * 240.0 + 1.1) +
        0.18 * np.sin(u_h * 520.0 + 2.4)
    )
    hair_root = np.array([124.0, 136.0, 184.0], dtype=np.float32)
    hair_mid = np.array([204.0, 214.0, 238.0], dtype=np.float32)
    hair_tip = np.array([242.0, 246.0, 255.0], dtype=np.float32)

    # Scalloped anime halo highlight band around v=0.62 + secondary softer shimmer near v=0.32
    halo_v = 0.62 + 0.025 * np.sin(u_h * 45.0)
    shine = np.exp(-((v_strand - halo_v) / 0.095) ** 2) * np.clip(0.72 + 0.35 * strands, 0.25, 1.15)
    shine2 = np.exp(-((v_strand - 0.30) / 0.08) ** 2) * 0.22 * np.clip(0.6 + 0.4 * strands, 0.0, 1.0)
    root_shade = np.clip((v_strand - 0.76) / 0.24, 0.0, 1.0)
    tip_bright = np.clip((0.18 - v_strand) / 0.18, 0.0, 1.0) * 0.35

    hair_rgb = np.zeros((hh, hw, 3), dtype=np.float32)
    tot_hi = np.clip(shine * 0.72 + shine2 + tip_bright, 0.0, 0.92)
    for c in range(3):
        col_v = hair_mid[c] * (1.0 - root_shade) + hair_root[c] * root_shade
        col_v = col_v * (1.0 - tot_hi) + hair_tip[c] * tot_hi
        hair_rgb[..., c] = np.clip(col_v + strands * 12.0, 0, 255)
    base.paste(Image.fromarray(hair_rgb.astype(np.uint8), mode="RGB"), (hx0, hy0))

    # Richer deep indigo-charcoal lashes/brows (256x512 bottom-right)
    lx0, ly0, lx1, ly1 = rect_px(ATLAS_CHAR_HEADHAIR["lash_dark"], SIZE_COLOR)
    ImageDraw.Draw(base).rectangle([lx0, ly0, lx1 - 1, ly1 - 1], fill=(22, 26, 44))

    base.save(base_path, optimize=True)
    emis.save(emis_path, optimize=True)
    rough.save(rough_path, optimize=True)
    print("UPGRADED: Char_HeadHair")


def upgrade_armor_and_coat():
    # Enhance Char_Armor chest RKN emblem + cyan core jewel & richer LEDs
    armor_b_path = OUT_TEX_DIR / "Char_Armor_BaseColor.png"
    armor_e_path = OUT_TEX_DIR / "Char_Armor_Emissive.png"
    ab = Image.open(armor_b_path).convert("RGB")
    ae = Image.open(armor_e_path).convert("RGB")

    # Repaint armor_chest_logo zone (0..512, 768..1024) cleanly with bolder 1.38x RKN emblem + glowing core dot
    cx0, cy0, cx1, cy1 = rect_px(ATLAS_CHAR_ARMOR["armor_chest_logo"], SIZE_COLOR)
    abd = ImageDraw.Draw(ab)
    aed = ImageDraw.Draw(ae)
    abd.rectangle([cx0, cy0, cx1 - 1, cy1 - 1], fill=(238, 242, 248))
    mx = (cx0 + cx1) // 2
    my = (cy0 + cy1) // 2
    abd.line([(mx, cy0), (mx, cy1)], fill=(184, 194, 212), width=2)
    abd.line([(cx0, cy0 + 50), (cx1, cy0 + 50)], fill=(184, 194, 212), width=2)
    draw_rkn_logo(ab, (mx, my + 8), size=228, color=(14, 108, 236))

    # Small glowing cyan data-core diamond at chest logo center
    dc = 9
    abd.polygon([(mx, my + 8 - dc), (mx + dc, my + 8), (mx, my + 8 + dc), (mx - dc, my + 8)], fill=(48, 224, 255))
    aed.polygon([(mx, my + 8 - dc), (mx + dc, my + 8), (mx, my + 8 + dc), (mx - dc, my + 8)], fill=(48, 224, 255))

    # Brighten Char_Armor cyan LED zone & slightly boost contrast
    ex0, ey0, ex1, ey1 = rect_px(ATLAS_CHAR_ARMOR["armor_emissive_blue"], SIZE_COLOR)
    ImageDraw.Draw(ae).rectangle([ex0, ey0, ex1 - 1, ey1 - 1], fill=(28, 195, 255))
    ab = ImageEnhance.Color(ab).enhance(1.12)
    ab.save(armor_b_path, optimize=True)
    ae.save(armor_e_path, optimize=True)

    # Slight vibrancy boost on coat & hammer base/emissive
    for name in ("Char_Coat", "BanHammer"):
        bp = OUT_TEX_DIR / f"{name}_BaseColor.png"
        im = Image.open(bp).convert("RGB")
        im = ImageEnhance.Color(im).enhance(1.10)
        im.save(bp, optimize=True)

    coat_e = OUT_TEX_DIR / "Char_Coat_Emissive.png"
    ce = Image.open(coat_e).convert("RGB")
    cx0, cy0, cx1, cy1 = rect_px((0.75, 0.00, 1.00, 0.50), SIZE_COLOR)
    ImageDraw.Draw(ce).rectangle([cx0, cy0, cx1 - 1, cy1 - 1], fill=(28, 195, 255))
    ce.save(coat_e, optimize=True)
    print("UPGRADED: Char_Armor, Char_Coat, BanHammer")


if __name__ == "__main__":
    resize_base_maps()
    upgrade_head_hair()
    upgrade_armor_and_coat()
    print(f"DONE: Upgraded textures saved to {OUT_TEX_DIR}")
