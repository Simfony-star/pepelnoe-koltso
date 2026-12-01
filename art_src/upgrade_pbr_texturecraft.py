"""Upgrade Moscow PBR textures (cobble, asphalt, facade) using headless TextureCraft CLI
and generate a Before/After visual preview sheet for review.
"""
import json
import os
import shutil
import subprocess
import tempfile
from PIL import Image, ImageDraw, ImageFont

TC_CLI = r"C:\Program Files\TextureCraft\texturecraft-cli.exe"
TEX_DIR = r"C:\Users\Simfony\Desktop\ms\assets\textures"
ART_DIR = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17"
OUT_SHEET = os.path.join(ART_DIR, "pbr_texturecraft_before_after.jpg")

JOBS = [
    ("cobble", "cobblestone", "Moscow Cobblestone", 3.2),
    ("asphalt", "asphalt", "Moscow Asphalt", 3.0),
    ("facade", "brick_mossy", "Moscow Masonry Facade", 2.4),
]


def run_tc(args):
    cmd = [TC_CLI] + args
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"texturecraft-cli failed ({res.returncode}): {' '.join(cmd)}\nSTDOUT: {res.stdout}\nSTDERR: {res.stderr}")
    return res.stdout


def find_exported(exp_dir, suffix):
    for fn in sorted(os.listdir(exp_dir)):
        low = fn.lower()
        if low.endswith(suffix):
            return os.path.join(exp_dir, fn)
    raise FileNotFoundError(f"No exported PNG ending with '{suffix}' in {exp_dir}: {os.listdir(exp_dir)}")


def boost_normal(im: Image.Image, gain: float) -> Image.Image:
    import math
    px = im.load()
    w, h = im.size
    out = Image.new("RGB", (w, h))
    opx = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            nx = ((r / 255.0) * 2.0 - 1.0) * gain
            ny = ((g / 255.0) * 2.0 - 1.0) * gain
            nz = max(0.05, (b / 255.0) * 2.0 - 1.0)
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            opx[x, y] = (
                max(0, min(255, int(round((nx * inv * 0.5 + 0.5) * 255.0)))),
                max(0, min(255, int(round((ny * inv * 0.5 + 0.5) * 255.0)))),
                max(0, min(255, int(round((nz * inv * 0.5 + 0.5) * 255.0)))),
            )
    return out


def main():
    old_imgs = {}
    new_imgs = {}
    ball_imgs = {}

    with tempfile.TemporaryDirectory(prefix="tc_moscow_") as tmp:
        for key, mat_id, label, nrm_gain in JOBS:
            old_nrm = os.path.join(TEX_DIR, f"pbr_{key}_normal.png")
            old_orm = os.path.join(TEX_DIR, f"pbr_{key}_orm.png")
            old_imgs[key] = (
                Image.open(old_nrm).convert("RGB").copy(),
                Image.open(old_orm).convert("RGB").copy(),
            )

            proj = os.path.join(tmp, f"{key}.tcraft")
            exp_dir = os.path.join(tmp, f"exp_{key}")
            os.makedirs(exp_dir, exist_ok=True)

            # Create plane project, bake mesh maps (needed by smart materials),
            # apply material, and export using built-in "Godot 4 (ORM)" preset at 512px!
            run_tc(["new", "builtin:plane", proj, "--resolution", "512"])
            run_tc(["bake", proj, "--resolution", "512"])
            batch_path = os.path.join(tmp, f"batch_{key}.json")
            with open(batch_path, "w", encoding="utf-8") as f:
                json.dump({
                    "open": proj,
                    "steps": [
                        {"id": "material.apply", "params": {"material": mat_id}},
                        {
                            "id": "file.exportTextures",
                            "params": {
                                "dir": exp_dir,
                                "preset": "Godot 4 (ORM)",
                                "format": "png",
                                "size": 512,
                                "normalFormat": "openGl",
                            },
                        },
                    ],
                    "save": proj,
                }, f)
            run_tc(["batch", batch_path])
            print(f"[{key}] exported files:", os.listdir(exp_dir))

            nrm_src = find_exported(exp_dir, "_normal.png")
            orm_src = find_exported(exp_dir, "_orm.png")

            # Save clean 512x512 RGB PNGs into project (boost tangent normal relief for RTS camera readability)
            nrm_im = boost_normal(Image.open(nrm_src).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS), nrm_gain)
            orm_im = Image.open(orm_src).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
            nrm_im.save(old_nrm, "PNG", optimize=True)
            orm_im.save(old_orm, "PNG", optimize=True)
            new_imgs[key] = (nrm_im, orm_im)

            # Render a 3D material_ball preview so user sees how the PBR material looks lit!
            ball_proj = os.path.join(tmp, f"ball_{key}.tcraft")
            ball_png = os.path.join(tmp, f"ball_{key}.png")
            run_tc(["new", "builtin:material_ball", ball_proj, "--resolution", "512"])
            run_tc(["bake", ball_proj, "--resolution", "512"])
            run_tc(["run", ball_proj, "material.apply", json.dumps({"material": mat_id}), "-o", ball_proj])
            run_tc(["render", ball_proj, ball_png, "--size", "320x320", "--view", "3d"])
            ball_imgs[key] = Image.open(ball_png).convert("RGB")

    # Build a crisp Before / After + 3D Material Preview contact sheet
    tile = 256
    pad = 16
    hdr = 34
    cols = 5  # Old Normal, New Normal, Old ORM, New ORM, 3D MaterialCraft/TextureCraft Ball
    w = pad + cols * (tile + pad)
    h = hdr + len(JOBS) * (tile + 32 + pad) + pad
    sheet = Image.new("RGB", (w, h), (16, 22, 27))
    draw = ImageDraw.Draw(sheet)

    col_titles = ["OLD Normal", "NEW Normal (TextureCraft)", "OLD ORM", "NEW ORM (TextureCraft)", "3D Lit Preview"]
    for ci, ct in enumerate(col_titles):
        x = pad + ci * (tile + pad)
        draw.text((x + 6, 10), ct, fill=(140, 210, 255))

    for ri, (key, mat_id, label, _gain) in enumerate(JOBS):
        y0 = hdr + ri * (tile + 32 + pad)
        draw.text((pad + 4, y0 + 4), f"{label}  (material: {mat_id})", fill=(246, 238, 217))
        y = y0 + 24
        row_imgs = [
            old_imgs[key][0].resize((tile, tile)),
            new_imgs[key][0].resize((tile, tile)),
            old_imgs[key][1].resize((tile, tile)),
            new_imgs[key][1].resize((tile, tile)),
            ball_imgs[key].resize((tile, tile)),
        ]
        for ci, im in enumerate(row_imgs):
            x = pad + ci * (tile + pad)
            sheet.paste(im, (x, y))
            border = (74, 224, 138) if ci in (1, 3, 4) else (70, 88, 96)
            draw.rectangle([x, y, x + tile - 1, y + tile - 1], outline=border, width=2)

    sheet.save(OUT_SHEET, "JPEG", quality=92)
    print(f"PREVIEW_SAVED: {OUT_SHEET}")


if __name__ == "__main__":
    main()
