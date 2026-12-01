"""Generate animated 2D HUD & VFX sprite sheets via AniCraft and EffectCraft.

Outputs:
  assets/textures/ui_rkn_boss_anim.png    (512x64 RGBA, 8 frames of 64x64 — AniCraft)
  assets/textures/fx_ban_stamp_sheet.png  (1024x128 RGBA, 8 frames of 128x128 — EffectCraft)
"""
import json
import math
import os
import shutil
import subprocess
import tempfile
from PIL import Image

REPO = r"C:\Users\Simfony\Desktop\ms"
TEX_OUT = os.path.join(REPO, "assets", "textures")
VFX_DIR = os.path.join(REPO, "art_src", "vfx")
ANICRAFT_CLI = r"C:\Program Files\ArtCraft\AniCraft\anicraft-cli.exe"
EFFECTCRAFT_CLI = r"C:\Program Files\EffectCraft\effectcraft-cli.exe"


def build_anicraft_boss_badge(out_png: str) -> None:
    """Author an 8-frame 64x64 animated RKN Boss HUD emblem in AniCraft and export sprite sheet."""
    os.makedirs(VFX_DIR, exist_ok=True)
    doc_path = os.path.join(VFX_DIR, "rkn_boss_badge.anicraft")
    if os.path.exists(doc_path):
        os.remove(doc_path)

    subprocess.run([ANICRAFT_CLI, "new", "--out", doc_path], check=True, stdout=subprocess.DEVNULL)

    steps = [
        {"cmd": "doc.set_stage", "params": {"width": 64, "height": 64, "fps": 12}},
    ]

    for f in range(8):
        if f > 0:
            steps.append({"cmd": "timeline.insert_blank_keyframe", "params": {"frame": f, "advance": True}})
        phase = f / 8.0 * math.tau
        pulse = 0.5 + 0.5 * math.sin(phase)
        angle = f * (math.pi / 8.0)

        # Outer dark crimson-obsidian octagonal shield
        steps.append(
            {
                "cmd": "draw.star",
                "params": {
                    "cx": 32.0,
                    "cy": 32.0,
                    "outer": 29.0,
                    "shape": "polygon",
                    "sides": 8,
                    "fill": "#180814",
                    "stroke": "#ff2858" if f % 2 == 0 else "#ff5288",
                    "stroke_width": 2.4 + 0.7 * pulse,
                    "object": True,
                },
            }
        )
        # Inner neon-crimson ring
        r_ring = 17.5 + 2.2 * pulse
        steps.append(
            {
                "cmd": "draw.ellipse",
                "params": {
                    "x": 32.0 - r_ring,
                    "y": 32.0 - r_ring,
                    "w": r_ring * 2.0,
                    "h": r_ring * 2.0,
                    "fill": "#2d071b",
                    "stroke": "#ff3870",
                    "stroke_width": 1.6,
                    "object": True,
                },
            }
        )
        # 4 rotating censorship reticle ticks
        for k in range(4):
            a = angle + k * (math.pi * 0.5)
            x0 = 32.0 + math.cos(a) * 11.0
            y0 = 32.0 + math.sin(a) * 11.0
            x1 = 32.0 + math.cos(a) * 23.0
            y1 = 32.0 + math.sin(a) * 23.0
            steps.append(
                {
                    "cmd": "draw.line",
                    "params": {
                        "x0": round(x0, 2),
                        "y0": round(y0, 2),
                        "x1": round(x1, 2),
                        "y1": round(y1, 2),
                        "stroke": "#ff78a4",
                        "stroke_width": 2.0,
                        "object": True,
                    },
                }
            )
        # Pulsing cyber-eye core
        r_eye = 7.2 + 2.0 * pulse
        steps.append(
            {
                "cmd": "draw.ellipse",
                "params": {
                    "x": 32.0 - r_eye,
                    "y": 32.0 - r_eye,
                    "w": r_eye * 2.0,
                    "h": r_eye * 2.0,
                    "fill": "#ff1e56",
                    "stroke": "#ffd6e4",
                    "stroke_width": 1.2,
                    "object": True,
                },
            }
        )
        # Bright hot core pupil
        r_pup = 3.0 + 0.9 * pulse
        steps.append(
            {
                "cmd": "draw.ellipse",
                "params": {
                    "x": 32.0 - r_pup,
                    "y": 32.0 - r_pup,
                    "w": r_pup * 2.0,
                    "h": r_pup * 2.0,
                    "fill": "#fff4f8",
                    "object": True,
                },
            }
        )
        # Scanning horizontal glitch bar
        scan_y = 10.0 + ((f * 6.5) % 44.0)
        steps.append(
            {
                "cmd": "draw.rect",
                "params": {
                    "x": 12.0,
                    "y": round(scan_y, 2),
                    "w": 40.0,
                    "h": 2.2,
                    "fill": "#ff8cb8",
                    "object": True,
                },
            }
        )

    steps.append(
        {
            "cmd": "file.export_sprite_sheet",
            "params": {
                "path": out_png,
                "from": 0,
                "to": 7,
                "columns": 8,
                "padding": 0,
                "background": False,
                "confirm": True,
            },
        }
    )

    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as tf:
        json.dump(steps, tf)
        script_path = tf.name
    tmp_seq = tempfile.mkdtemp(prefix="anicraft_seq_")
    try:
        res = subprocess.run(
            [ANICRAFT_CLI, "run", "--save", doc_path, "--in-place", doc_path, script_path],
            capture_output=True,
            text=True,
        )
        if res.returncode != 0:
            raise RuntimeError(f"AniCraft run failed:\n{res.stdout}\n{res.stderr}")
        # Also verify exported sprite sheet dimensions; if not 512x64, assemble from render-seq
        img = Image.open(out_png).convert("RGBA")
        if img.size != (512, 64):
            subprocess.run(
                [ANICRAFT_CLI, "render-seq", doc_path, "--from", "1", "--to", "8", "--out-dir", tmp_seq],
                check=True,
                capture_output=True,
                text=True,
            )
            frames = sorted(f for f in os.listdir(tmp_seq) if f.endswith(".png"))
            sheet = Image.new("RGBA", (512, 64), (0, 0, 0, 0))
            for idx, fn in enumerate(frames[:8]):
                fi = Image.open(os.path.join(tmp_seq, fn)).convert("RGBA").resize((64, 64), Image.LANCZOS)
                sheet.paste(fi, (idx * 64, 0))
            sheet.save(out_png, optimize=True)
            img = sheet
    finally:
        os.unlink(script_path)
        shutil.rmtree(tmp_seq, ignore_errors=True)

    # Remove adjacent sprite-sheet JSON metadata from assets/textures so Godot doesn't warn
    meta_json = os.path.splitext(out_png)[0] + ".json"
    if os.path.exists(meta_json):
        os.remove(meta_json)

    alpha_max = max(p[3] for p in img.get_flattened_data())
    alpha_min = min(p[3] for p in img.get_flattened_data())
    print(f"[AniCraft] {out_png}: {img.size}, {os.path.getsize(out_png)//1024}KB, alpha={alpha_min}..{alpha_max}")


def build_effectcraft_ban_shockwave(out_png: str) -> None:
    """Author an 8-frame 128x128 transparent Ban-Hammer shockwave VFX in EffectCraft."""
    os.makedirs(VFX_DIR, exist_ok=True)
    ecproj_path = os.path.join(VFX_DIR, "ban_shockwave.ecproj")
    if os.path.exists(ecproj_path):
        os.remove(ecproj_path)

    # Build the animated composition using EffectCraft engine commands
    cmds = [
        {
            "id": "comp.new",
            "params": {
                "name": "BanShockwave",
                "width": 128,
                "height": 128,
                "frameRate": 10.0,
                "duration": 0.8,
                "background": [0.0, 0.0, 0.0],
            },
        },
        # Layer 1: Outer expanding crimson octagonal seal
        {
            "id": "layer.newShape",
            "params": {
                "kind": "polygon",
                "name": "OuterSeal",
                "size": [108, 108],
                "fill": "#ff1744",
                "fillOpacity": 18,
                "stroke": "#ff2a6d",
                "strokeWidth": 6.5,
                "strokeOpacity": 100,
                "position": [64, 64],
            },
        },
        {"id": "prop.addKey", "params": {"layer": "OuterSeal", "path": "Transform/Scale", "time": 0.0, "value": [24, 24]}},
        {"id": "prop.addKey", "params": {"layer": "OuterSeal", "path": "Transform/Scale", "time": 0.35, "value": [96, 96]}},
        {"id": "prop.addKey", "params": {"layer": "OuterSeal", "path": "Transform/Scale", "time": 0.7, "value": [116, 116]}},
        {"id": "prop.addKey", "params": {"layer": "OuterSeal", "path": "Transform/Opacity", "time": 0.0, "value": 95}},
        {"id": "prop.addKey", "params": {"layer": "OuterSeal", "path": "Transform/Opacity", "time": 0.3, "value": 100}},
        {"id": "prop.addKey", "params": {"layer": "OuterSeal", "path": "Transform/Opacity", "time": 0.7, "value": 8}},
        {"id": "prop.addKey", "params": {"layer": "OuterSeal", "path": "Transform/Rotation", "time": 0.0, "value": 0}},
        {"id": "prop.addKey", "params": {"layer": "OuterSeal", "path": "Transform/Rotation", "time": 0.7, "value": 45}},
        # Layer 2: Inner bright hot-pink shock ring
        {
            "id": "layer.newShape",
            "params": {
                "kind": "ellipse",
                "name": "InnerRing",
                "size": [92, 92],
                "fill": "#ff80ab",
                "fillOpacity": 0,
                "stroke": "#ff80b5",
                "strokeWidth": 4.5,
                "strokeOpacity": 100,
                "position": [64, 64],
            },
        },
        {"id": "prop.addKey", "params": {"layer": "InnerRing", "path": "Transform/Scale", "time": 0.0, "value": [18, 18]}},
        {"id": "prop.addKey", "params": {"layer": "InnerRing", "path": "Transform/Scale", "time": 0.4, "value": [92, 92]}},
        {"id": "prop.addKey", "params": {"layer": "InnerRing", "path": "Transform/Scale", "time": 0.7, "value": [122, 122]}},
        {"id": "prop.addKey", "params": {"layer": "InnerRing", "path": "Transform/Opacity", "time": 0.0, "value": 100}},
        {"id": "prop.addKey", "params": {"layer": "InnerRing", "path": "Transform/Opacity", "time": 0.4, "value": 88}},
        {"id": "prop.addKey", "params": {"layer": "InnerRing", "path": "Transform/Opacity", "time": 0.7, "value": 0}},
        # Layer 3: Starburst core flash on impact
        {
            "id": "layer.newShape",
            "params": {
                "kind": "star",
                "name": "CoreFlash",
                "size": [74, 74],
                "fill": "#ffe0ec",
                "fillOpacity": 92,
                "stroke": "#ff2868",
                "strokeWidth": 2.5,
                "strokeOpacity": 100,
                "position": [64, 64],
            },
        },
        {"id": "prop.addKey", "params": {"layer": "CoreFlash", "path": "Transform/Scale", "time": 0.0, "value": [90, 90]}},
        {"id": "prop.addKey", "params": {"layer": "CoreFlash", "path": "Transform/Scale", "time": 0.25, "value": [42, 42]}},
        {"id": "prop.addKey", "params": {"layer": "CoreFlash", "path": "Transform/Scale", "time": 0.5, "value": [15, 15]}},
        {"id": "prop.addKey", "params": {"layer": "CoreFlash", "path": "Transform/Opacity", "time": 0.0, "value": 100}},
        {"id": "prop.addKey", "params": {"layer": "CoreFlash", "path": "Transform/Opacity", "time": 0.3, "value": 55}},
        {"id": "prop.addKey", "params": {"layer": "CoreFlash", "path": "Transform/Opacity", "time": 0.55, "value": 0}},
        {"id": "prop.addKey", "params": {"layer": "CoreFlash", "path": "Transform/Rotation", "time": 0.0, "value": 0}},
        {"id": "prop.addKey", "params": {"layer": "CoreFlash", "path": "Transform/Rotation", "time": 0.5, "value": -60}},
        # Layer 4: Holographic "403" stamp text
        {
            "id": "layer.newText",
            "params": {
                "text": "БАН 403",
                "name": "BanText",
                "position": [64, 69],
                "size": 22,
                "fill": "#fff0f5",
                "stroke": "#ff1744",
                "applyFill": True,
                "applyStroke": True,
                "strokeWidth": 2.0,
                "fauxBold": True,
                "justify": "center",
            },
        },
        {"id": "prop.addKey", "params": {"layer": "BanText", "path": "Transform/Scale", "time": 0.0, "value": [60, 60]}},
        {"id": "prop.addKey", "params": {"layer": "BanText", "path": "Transform/Scale", "time": 0.2, "value": [112, 112]}},
        {"id": "prop.addKey", "params": {"layer": "BanText", "path": "Transform/Scale", "time": 0.7, "value": [128, 128]}},
        {"id": "prop.addKey", "params": {"layer": "BanText", "path": "Transform/Opacity", "time": 0.0, "value": 100}},
        {"id": "prop.addKey", "params": {"layer": "BanText", "path": "Transform/Opacity", "time": 0.4, "value": 92}},
        {"id": "prop.addKey", "params": {"layer": "BanText", "path": "Transform/Opacity", "time": 0.7, "value": 0}},
        # Apply real EffectCraft Glow to the seal & text
        {"id": "effect.apply", "params": {"effect": "Glow", "layers": ["OuterSeal", "InnerRing", "BanText"]}},
    ]

    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as tf:
        json.dump(cmds, tf)
        cmd_path = tf.name

    tmp_frames = tempfile.mkdtemp(prefix="effectcraft_ban_")
    try:
        res = subprocess.run(
            [EFFECTCRAFT_CLI, "--empty", "--save-as", ecproj_path, "run", "--commands", cmd_path],
            capture_output=True,
            text=True,
        )
        if res.returncode != 0:
            raise RuntimeError(f"EffectCraft build failed:\n{res.stdout}\n{res.stderr}")

        sheet = Image.new("RGBA", (128 * 8, 128), (0, 0, 0, 0))
        for f in range(8):
            fp = os.path.join(tmp_frames, f"f_{f:02d}.png")
            r2 = subprocess.run(
                [
                    EFFECTCRAFT_CLI,
                    "--project",
                    ecproj_path,
                    "render-frame",
                    "--comp",
                    "BanShockwave",
                    "--frame",
                    str(f),
                    "--transparent",
                    "--out",
                    fp,
                ],
                capture_output=True,
                text=True,
            )
            if r2.returncode != 0:
                raise RuntimeError(f"EffectCraft render-frame {f} failed:\n{r2.stdout}\n{r2.stderr}")
            frame_img = Image.open(fp).convert("RGBA")
            if frame_img.size != (128, 128):
                frame_img = frame_img.resize((128, 128), Image.LANCZOS)
            sheet.paste(frame_img, (f * 128, 0))

        sheet.save(out_png, optimize=True)
        alpha_max = max(p[3] for p in sheet.get_flattened_data())
        print(f"[EffectCraft] {out_png}: {sheet.size}, {os.path.getsize(out_png)//1024}KB, alpha_max={alpha_max}")
    finally:
        os.unlink(cmd_path)
        shutil.rmtree(tmp_frames, ignore_errors=True)


def main() -> None:
    os.makedirs(TEX_OUT, exist_ok=True)
    build_anicraft_boss_badge(os.path.join(TEX_OUT, "ui_rkn_boss_anim.png"))
    build_effectcraft_ban_shockwave(os.path.join(TEX_OUT, "fx_ban_stamp_sheet.png"))
    print("VFX_CRAFT_DONE")


if __name__ == "__main__":
    main()
