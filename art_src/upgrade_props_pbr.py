"""Upgrade 20 untextured map bridges, monuments, metro setpieces, and world props to PBR PNG textures.

Processes each GLB in-place via headless Blender 5.3:
  - Preserves original scene hierarchy, transforms, bounding box, origin, and material names.
  - Aborts if any mesh uses vertex colors (COLOR_0) so vertex-colored meshes stay untouched.
  - Keeps pure emissive / glow / stained-glass glow / neon materials untextured.
  - Projects upright world-space box UVs (bm.loops.layers.uv.verify()) on every textured face.
  - Generates 256x256 (10 focal models) or 128x128 (10 compact props) tileable Albedo + tangent-space
    OpenGL Normal PNG maps packed inside the GLB (strictly image/png -- never JPEG).
  - Preserves original authored Metallic and Roughness values except curtain_glass & hazard_stripe.
  - Renders a 5x4 studio isometric preview sheet to scratch/props_pbr_preview.png.

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python-exit-code 1 --python "C:/Users/Simfony/Desktop/ms/art_src/upgrade_props_pbr.py"
"""
import json
import math
import os
import struct
import tempfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector

MODELS_DIR = "C:/Users/Simfony/Desktop/ms/assets/models"
PREVIEW_PNG = "C:/Users/Simfony/.gemini/antigravity/brain/5b0d9c6e-7598-47c6-8093-6e9486cbdd17/scratch/props_pbr_preview.png"

TARGETS_256 = {
    "city_bagration_bridge.glb",
    "ostankino_pond_bridge.glb",
    "zil_crane.glb",
    "msu_overlook.glb",
    "krylov_monument.glb",
    "moscow_kremlin_ruin.glb",
    "metro_escalator.glb",
    "moscow_river_tram.glb",
    "d6_laser_turret_gate.glb",
    "lithium_node.glb",
}

TARGETS = [
    "city_bagration_bridge.glb",
    "ostankino_pond_bridge.glb",
    "zil_crane.glb",
    "msu_overlook.glb",
    "krylov_monument.glb",
    "moscow_kremlin_ruin.glb",
    "metro_escalator.glb",
    "moscow_river_tram.glb",
    "d6_laser_turret_gate.glb",
    "lithium_node.glb",
    "ostankino_relay_dish.glb",
    "d6_bunker_pillar.glb",
    "mayak_steel_arch.glb",
    "metro_column_koms.glb",
    "metro_controller_booth.glb",
    "metro_sculpture_art.glb",
    "metro_stained_glass.glb",
    "metro_turnstile_gate.glb",
    "metro_vent_grille.glb",
    "scientist_vault.glb",
]

KEEP_EMISSIVE = {
    "BagCyan", "BagWarm",
    "BrEmerald", "BrWarm",
    "CrLit",
    "OvGlow",
    "GoldDome", "RubyStar",
    "RelEm",
    "DpCyan",
    "GtRed",
    "MkGlow",
    "ColSconce",
    "BoothLamp", "BoothStop", "BoothGlass",
    "EscLedGreen", "EscLedRed", "EscGlobe",
    "ArtSmalt",
    "SGCobalt", "SGRuby", "SGAmber", "SGEmerald",
    "TsRed", "TsGlass", "TsGreen",
    "VentLed",
    "ChargeLED",
    "PK_GlowCyan", "PK_GlowRed", "PK_GlowGold",
    "SinCyan", "SinCabin", "SinRed", "SinGreen",
}

PATTERN_MAP = {
    # brick
    "KremlinBrick": "brick", "BrickDark": "brick",
    # ashlar
    "OvStone": "ashlar", "WhiteStone": "ashlar", "BrInlay": "ashlar",
    # granite
    "BrGraniteDk": "granite", "BrGranite": "granite", "OvGran": "granite",
    "GraniteGrey": "granite", "GraniteDark": "granite", "GraniteRed": "granite",
    "ColGranite": "granite", "EscGranite": "granite", "ArtGranite": "granite",
    # marble / rhodonite
    "ColMarble": "marble", "BoothMarble": "marble", "EscMarble": "marble", "MkRhod": "marble",
    # asphalt / bridge deck
    "BagAsphalt": "asphalt", "BrDeck": "asphalt",
    # concrete
    "BagConcrete": "concrete", "CrConc": "concrete", "DpConc": "concrete", "EscRubbleConcrete": "concrete",
    # curtain glass
    "BagGlass": "curtain_glass", "CrGlass": "curtain_glass", "SinGlass": "curtain_glass",
    # standing-seam copper roof
    "CopperRoof": "roof_seam",
    # armor_panel (riveted structural metal & painted hulls; keeps authored metal/roughness)
    "BagDarkSteel": "armor_panel", "BagSteel": "armor_panel", "BrIron": "armor_panel",
    "CrSteel": "armor_panel", "CrYel": "armor_panel", "CrRed": "armor_panel",
    "OvIron": "armor_panel",
    "RelBase": "armor_panel", "RelDish": "armor_panel",
    "DpSteel": "armor_panel", "GtSteel": "armor_panel", "GtArm": "armor_panel",
    "MkDark": "armor_panel", "BoothSlate": "armor_panel",
    "EscSteel": "armor_panel", "EscDark": "armor_panel", "EscRebar": "armor_panel",
    "SGSteel": "armor_panel", "TsSteel": "armor_panel", "TsDark": "armor_panel",
    "VentIron": "armor_panel",
    "PalletFrame": "armor_panel", "SteelDark": "armor_panel",
    "BatteryCase": "armor_panel", "BatteryCap": "armor_panel", "SwapCabinet": "armor_panel",
    "VaultSteel": "armor_panel",
    "SinWhite": "armor_panel", "SinNavy": "armor_panel", "SinDark": "armor_panel",
    # brushed_metal (fine brushed steel/chrome/brass/gilt/copper)
    "OvChrome": "brushed_metal", "MkSteel": "brushed_metal",
    "ColGilt": "brushed_metal", "BoothBrass": "brushed_metal", "EscBrass": "brushed_metal",
    "ArtGilt": "brushed_metal", "ArtPolishedGold": "brushed_metal",
    "SGBrass": "brushed_metal", "VentBrass": "brushed_metal", "CopperBus": "brushed_metal",
    # bronze_patina (cast bronze grain + subtle verdigris crevices)
    "BronzePatina": "bronze_patina", "BronzeGold": "bronze_patina",
    "BronzeMain": "bronze_patina", "BronzeHighlight": "bronze_patina", "ArtBronze": "bronze_patina",
    # wood_grain
    "EscWood": "wood_grain",
    # tread_plate (parallel grooves for escalator steps & handrail rubber)
    "EscStepMetal": "tread_plate", "EscRubber": "tread_plate",
    # hazard_stripe
    "DpHaz": "hazard_stripe", "GtHaz": "hazard_stripe",
    "HazardYellow": "hazard_stripe", "EscSafetyYellow": "hazard_stripe",
    # server_rack
    "ServerRack": "server_rack",
    # enamel_dial / fine cloth & matte surfaces
    "ClockBlack": "enamel_dial", "CargoStrap": "enamel_dial",
    "BlueprintPaper": "enamel_dial", "LabCoat": "enamel_dial",
    "DarkPants": "enamel_dial", "Skin": "enamel_dial",
    "EscVoid": "enamel_dial", "VentVoid": "enamel_dial",
}

# (uv_scale, normal_strength, metallic_override, roughness_override)
PATTERN_META = {
    "brick": (0.55, 2.7, None, None),
    "ashlar": (0.45, 2.2, None, None),
    "granite": (0.60, 2.0, None, None),
    "marble": (0.65, 1.5, None, None),
    "asphalt": (0.75, 2.5, None, None),
    "concrete": (0.50, 2.1, None, None),
    "curtain_glass": (0.65, 2.0, None, 0.14),
    "roof_seam": (0.65, 2.4, None, None),
    "armor_panel": (0.75, 2.1, None, None),
    "brushed_metal": (1.10, 1.7, None, None),
    "bronze_patina": (0.95, 2.2, None, None),
    "wood_grain": (0.90, 1.9, None, None),
    "tread_plate": (1.20, 2.6, None, None),
    "hazard_stripe": (1.05, 2.1, 0.18, 0.40),
    "server_rack": (1.10, 2.4, None, None),
    "enamel_dial": (1.10, 1.3, None, None),
}


def _hash2(ix: np.ndarray, iy: np.ndarray, seed: int = 17) -> np.ndarray:
    n = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 1442695041) & 0x7FFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0x7FFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF).astype(np.float32) / 65535.0


def _value_noise(res: int, freq: int, seed: int = 1) -> np.ndarray:
    lin = np.linspace(0.0, float(freq), res, endpoint=False, dtype=np.float32)
    gx, gy = np.meshgrid(lin, lin)
    x0 = np.floor(gx).astype(np.int32)
    y0 = np.floor(gy).astype(np.int32)
    fx = gx - x0
    fy = gy - y0
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    x0m = x0 % freq
    y0m = y0 % freq
    x1m = (x0 + 1) % freq
    y1m = (y0 + 1) % freq
    c00 = _hash2(x0m, y0m, seed)
    c10 = _hash2(x1m, y0m, seed)
    c01 = _hash2(x0m, y1m, seed)
    c11 = _hash2(x1m, y1m, seed)
    return (c00 * (1 - ux) + c10 * ux) * (1 - uy) + (c01 * (1 - ux) + c11 * ux) * uy


def _fbm(res: int, base_freq: int = 8, octaves: int = 3, seed: int = 1) -> np.ndarray:
    acc = np.zeros((res, res), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    for o in range(octaves):
        acc += _value_noise(res, base_freq * (1 << o), seed + o * 31) * amp
        norm += amp
        amp *= 0.5
    return acc / max(1e-6, norm)


def _coords(res: int):
    t = np.linspace(0.0, 1.0, res, endpoint=False, dtype=np.float32)
    return np.meshgrid(t, t)


def _height_to_normal(height: np.ndarray, strength: float = 2.4) -> np.ndarray:
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -gx
    ny = gy
    nz = np.ones_like(height)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    out = np.empty((height.shape[0], height.shape[1], 4), dtype=np.float32)
    out[:, :, 0] = np.clip(nx * inv * 0.5 + 0.5, 0.0, 1.0)
    out[:, :, 1] = np.clip(ny * inv * 0.5 + 0.5, 0.0, 1.0)
    out[:, :, 2] = np.clip(nz * inv * 0.5 + 0.5, 0.0, 1.0)
    out[:, :, 3] = 1.0
    return out


def generate_pattern(kind: str, base_srgb: tuple[float, float, float], res: int) -> tuple[np.ndarray, np.ndarray]:
    """Return (albedo_srgb RGBA float32 [H,W,4], height float32 [H,W]) at resolution res."""
    u, v = _coords(res)
    noise_fine = _fbm(res, 16, 3, seed=101)
    noise_coarse = _fbm(res, 6, 3, seed=211)
    bc = np.array(base_srgb, dtype=np.float32).reshape((1, 1, 3))
    alb = np.broadcast_to(bc, (res, res, 3)).copy()
    h = np.full((res, res), 0.55, dtype=np.float32)

    if kind == "brick":
        rows, cols = 10.0, 5.0
        vr = v * rows
        row_i = np.floor(vr).astype(np.int32)
        ur = u * cols + (row_i % 2) * 0.5
        col_i = np.floor(ur).astype(np.int32)
        fx, fy = ur - col_i, vr - row_i
        mortar = (fx < 0.07) | (fy < 0.12)
        cell_var = (_hash2(col_i % 5, row_i % 10, 7) - 0.5) * 0.24
        alb = alb * (1.0 + cell_var + (noise_fine - 0.5) * 0.18 - (noise_coarse - 0.5) * 0.10)[:, :, None]
        mortar_col = np.clip(bc * 0.48 + 0.16, 0.0, 1.0)
        alb = np.where(mortar[:, :, None], mortar_col * (0.85 + 0.3 * noise_fine[:, :, None]), alb)
        h = np.where(mortar, 0.18 + 0.08 * noise_fine, 0.72 + 0.18 * noise_fine)

    elif kind == "ashlar":
        rows, cols = 6.0, 3.0
        vr = v * rows
        row_i = np.floor(vr).astype(np.int32)
        ur = u * cols + (row_i % 2) * 0.5
        col_i = np.floor(ur).astype(np.int32)
        fx, fy = ur - col_i, vr - row_i
        joint = (fx < 0.035) | (fy < 0.055)
        cell_var = (_hash2(col_i % 3, row_i % 6, 13) - 0.5) * 0.14
        alb = alb * (1.0 + cell_var + (noise_fine - 0.5) * 0.14 + (noise_coarse - 0.5) * 0.08)[:, :, None]
        alb = np.where(joint[:, :, None], alb * 0.58, alb)
        h = np.where(joint, 0.22, 0.68 + 0.18 * noise_fine + 0.08 * noise_coarse)

    elif kind == "granite":
        rows, cols = 4.0, 3.0
        vr, ur = v * rows, u * cols
        fx, fy = ur - np.floor(ur), vr - np.floor(vr)
        seam = (fx < 0.04) | (fy < 0.05)
        half = max(32, res // 2)
        speck = (_hash2((u * half).astype(np.int32), (v * half).astype(np.int32), 29) - 0.5) * 0.28
        alb = np.maximum(bc, 0.05) * (1.0 + speck + (noise_coarse - 0.5) * 0.18)[:, :, None]
        alb = np.where(seam[:, :, None], alb * 0.55, alb)
        h = np.where(seam, 0.25, 0.66 + 0.16 * noise_fine)

    elif kind == "marble":
        warp = (noise_coarse - 0.5) * 1.4 + (noise_fine - 0.5) * 0.35
        vein = np.abs(np.sin((u * 2.0 + v * 3.0 + warp) * math.pi))
        vein_dark = np.exp(-vein * 7.5)
        cloud = 0.90 + 0.16 * noise_coarse + (noise_fine - 0.5) * 0.06
        vein_col = np.clip(bc * 0.44 + 0.04, 0.02, 0.85)
        alb = alb * cloud[:, :, None]
        alb = alb * (1.0 - vein_dark[:, :, None] * 0.55) + vein_col * (vein_dark[:, :, None] * 0.55)
        slab_seam = ((u * 2.0) % 1.0 < 0.025) | ((v * 2.0) % 1.0 < 0.025)
        alb = np.where(slab_seam[:, :, None], alb * 0.65, alb)
        h = np.where(slab_seam, 0.32, 0.65 - 0.12 * vein_dark + 0.06 * noise_fine)

    elif kind == "asphalt":
        fine_grid = res
        speck = (_hash2((u * fine_grid).astype(np.int32), (v * fine_grid).astype(np.int32), 181) - 0.5) * 0.32
        gravel = (_value_noise(res, 24, seed=193) - 0.5) * 0.16
        base_f = np.maximum(bc, 0.065)
        alb = base_f * (0.94 + speck + gravel + (noise_coarse - 0.5) * 0.14)[:, :, None]
        h = 0.52 + 0.24 * speck + 0.16 * gravel + 0.10 * noise_fine

    elif kind == "concrete":
        rib = 0.5 + 0.5 * np.cos(u * math.tau * 8.0)
        lift = ((v * 4.0) % 1.0) < 0.055
        tie = (np.abs(((u * 4.0) % 1.0) - 0.5) < 0.05) & (np.abs(((v * 4.0) % 1.0) - 0.5) < 0.05)
        alb = np.maximum(bc, 0.06) * (0.90 + 0.14 * rib + (noise_coarse - 0.5) * 0.14 + (noise_fine - 0.5) * 0.10)[:, :, None]
        alb = np.where((lift | tie)[:, :, None], alb * 0.62, alb)
        h = np.where(lift | tie, 0.24, 0.55 + 0.18 * rib + 0.12 * noise_fine)

    elif kind == "curtain_glass":
        cols, rows = 6.0, 5.0
        ur, vr = u * cols, v * rows
        ci, ri = np.floor(ur).astype(np.int32), np.floor(vr).astype(np.int32)
        fx, fy = ur - ci, vr - ri
        mullion = (fx < 0.10) | (fy < 0.14)
        pane_grad = 0.72 + 0.45 * (1.0 - fy) + 0.15 * np.sin(u * math.tau * 2.0 + v * math.pi)
        cell_hash = _hash2(ci % 6, ri % 5, 43)
        lit_mask = (~mullion) & (cell_hash > 0.88)
        tint_base = np.maximum(bc, 0.04) * pane_grad[:, :, None]
        mullion_col = np.clip(bc * 0.36 + 0.10, 0.03, 0.45)
        alb = np.where(mullion[:, :, None], mullion_col, tint_base)
        warm_win = np.array([0.82, 0.86, 0.90], dtype=np.float32).reshape((1, 1, 3))
        alb = np.where(lit_mask[:, :, None], np.clip(alb * 0.52 + warm_win * 0.48, 0.0, 1.0), alb)
        h = np.where(mullion, 0.82, 0.32 + 0.04 * (1.0 - fy))

    elif kind == "roof_seam":
        phase = (u * 8.0) % 1.0
        seam = phase < 0.12
        alb = alb * (0.90 + (noise_coarse - 0.5) * 0.20 + (noise_fine - 0.5) * 0.08)[:, :, None]
        alb = np.where(seam[:, :, None], alb * 1.24 + 0.04, alb)
        h = np.where(seam, 0.88, 0.44 + 0.08 * noise_fine)

    elif kind == "armor_panel":
        cols, rows = 3.0, 3.0
        ur, vr = u * cols, v * rows
        ci, ri = np.floor(ur).astype(np.int32), np.floor(vr).astype(np.int32)
        fx, fy = ur - ci, vr - ri
        seam = (fx < 0.045) | (fy < 0.045)
        edge_hi = ((fx >= 0.045) & (fx < 0.09)) | ((fy >= 0.045) & (fy < 0.09))
        rivet = (
            ((np.abs(fx - 0.13) < 0.032) | (np.abs(fx - 0.91) < 0.032))
            & ((np.abs(fy - 0.13) < 0.032) | (np.abs(fy - 0.91) < 0.032))
        )
        streak = _fbm(res, 24, 2, seed=71)
        floor_bc = np.maximum(bc, 0.05)
        plate_var = (_hash2(ci % 3, ri % 3, 59) - 0.5) * 0.16
        alb = floor_bc * (1.0 + plate_var + (streak - 0.5) * 0.20)[:, :, None]
        alb = np.where(edge_hi[:, :, None], np.clip(alb * 1.24 + 0.03, 0.0, 1.0), alb)
        alb = np.where(rivet[:, :, None], np.clip(alb * 1.38 + 0.05, 0.0, 1.0), alb)
        alb = np.where(seam[:, :, None], alb * 0.42, alb)
        h = np.where(seam, 0.18, np.where(rivet, 0.90, 0.60 + 0.12 * streak))

    elif kind == "brushed_metal":
        row_noise = _hash2(np.zeros_like(u, dtype=np.int32), np.floor(v * res).astype(np.int32), 233)
        brush = 0.5 * row_noise + 0.5 * _value_noise(res, 16, seed=241)
        seam = ((u * 2.0) % 1.0 < 0.03) | ((v * 2.0) % 1.0 < 0.03)
        alb = np.maximum(bc, 0.06) * (0.90 + (brush - 0.5) * 0.20 + (noise_coarse - 0.5) * 0.08)[:, :, None]
        alb = np.where(seam[:, :, None], alb * 0.62, alb)
        h = np.where(seam, 0.25, 0.55 + 0.20 * brush)

    elif kind == "bronze_patina":
        grain = noise_fine * 0.65 + noise_coarse * 0.35
        crevice = np.clip((0.46 - grain) * 2.5, 0.0, 1.0)
        verdigris = np.array([0.22, 0.46, 0.38], dtype=np.float32).reshape((1, 1, 3))
        alb = np.maximum(bc, 0.04) * (0.86 + 0.30 * grain)[:, :, None]
        alb = alb * (1.0 - crevice[:, :, None] * 0.28) + verdigris * (crevice[:, :, None] * 0.28)
        h = 0.45 + 0.35 * grain - 0.15 * crevice

    elif kind == "wood_grain":
        rings = 0.5 + 0.5 * np.sin((v * 14.0 + (noise_coarse - 0.5) * 2.6 + (noise_fine - 0.5) * 0.4) * math.pi)
        plank = ((v * 4.0) % 1.0) < 0.045
        alb = np.maximum(bc, 0.05) * (0.80 + 0.34 * rings + (noise_fine - 0.5) * 0.08)[:, :, None]
        alb = np.where(plank[:, :, None], alb * 0.55, alb)
        h = np.where(plank, 0.20, 0.50 + 0.25 * rings + 0.08 * noise_fine)

    elif kind == "tread_plate":
        phase = (v * 16.0) % 1.0
        groove = phase < 0.38
        cross = ((u * 6.0) % 1.0) < 0.06
        alb = np.maximum(bc, 0.055) * (0.94 + (noise_fine - 0.5) * 0.10)[:, :, None]
        alb = np.where(groove[:, :, None], alb * 0.58, alb * 1.10)
        alb = np.where(cross[:, :, None], alb * 0.72, alb)
        h = np.where(groove | cross, 0.20, 0.82)

    elif kind == "hazard_stripe":
        diag = ((u + v) * 4.0) % 1.0
        stripe_dark = diag < 0.46
        wear = noise_fine > 0.72
        yellow_col = np.clip(bc, 0.15, 1.0)
        dark_col = np.array([0.09, 0.09, 0.10], dtype=np.float32).reshape((1, 1, 3))
        alb = np.where(stripe_dark[:, :, None], dark_col, yellow_col)
        alb = alb * (0.90 + 0.20 * noise_coarse)[:, :, None]
        alb = np.where(wear[:, :, None], alb * 0.82, alb)
        h = np.where(stripe_dark, 0.46, 0.62) + 0.10 * noise_fine

    elif kind == "server_rack":
        slot = ((v * 14.0) % 1.0) < 0.34
        rail = ((u * 4.0) % 1.0) < 0.10
        cell_i = (np.floor(u * 12.0).astype(np.int32), np.floor(v * 14.0).astype(np.int32))
        led = (~rail) & (~slot) & (_hash2(cell_i[0], cell_i[1], 97) > 0.90) & (((u * 12.0) % 1.0) < 0.45)
        alb = np.maximum(bc, 0.07) * (0.85 + 0.20 * noise_fine)[:, :, None]
        alb = np.where(slot[:, :, None], alb * 0.45, alb)
        alb = np.where(rail[:, :, None], alb * 1.35 + 0.04, alb)
        cyan_led = np.array([0.16, 0.88, 0.98], dtype=np.float32).reshape((1, 1, 3))
        alb = np.where(led[:, :, None], cyan_led, alb)
        h = np.where(slot, 0.20, np.where(rail, 0.82, 0.58))

    else:  # enamel_dial
        brush = _value_noise(res, 24, seed=149) * 0.55 + noise_fine * 0.45
        alb = np.maximum(bc, 0.045) * (0.88 + 0.24 * brush)[:, :, None]
        h = 0.55 + 0.12 * brush

    out = np.empty((res, res, 4), dtype=np.float32)
    out[:, :, :3] = np.clip(alb, 0.0, 1.0)
    out[:, :, 3] = 1.0
    return out, h


def _save_and_load_png(arr_srgb: np.ndarray, name: str, tmp_dir: str, is_normal: bool):
    """Save [H,W,4] as 8-bit RGB PNG (never JPEG) and pack into Blender data for GLB export."""
    h, w, _ = arr_srgb.shape
    flipped = arr_srgb[::-1].copy()
    if is_normal:
        lin = np.clip(flipped, 0.0, 1.0)
    else:
        lin = np.empty_like(flipped)
        lin[:, :, :3] = np.power(np.clip(flipped[:, :, :3], 0.0, 1.0), 2.2)
        lin[:, :, 3] = np.clip(flipped[:, :, 3], 0.0, 1.0)

    tmp_path = os.path.join(tmp_dir, f"{name}.png")
    scene = bpy.context.scene
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.compression = 95

    img = bpy.data.images.new(name + "_tmp", width=w, height=h, alpha=False)
    if is_normal:
        img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(lin.ravel().tolist())
    img.filepath_raw = tmp_path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)

    loaded = bpy.data.images.load(tmp_path, check_existing=False)
    loaded.name = name
    if is_normal:
        loaded.colorspace_settings.name = "Non-Color"
    loaded.pack()
    return loaded


def _wire_pbr_textures(mat, img_alb, img_nrm, normal_strength: float, metallic_ovr, rough_ovr) -> None:
    nt = mat.node_tree
    bsdf = None
    for n in nt.nodes:
        if n.type == "BSDF_PRINCIPLED":
            bsdf = n
            break
    if bsdf is None:
        return

    if metallic_ovr is not None:
        bsdf.inputs["Metallic"].default_value = float(metallic_ovr)
    if rough_ovr is not None:
        bsdf.inputs["Roughness"].default_value = float(rough_ovr)

    for link in list(bsdf.inputs["Base Color"].links):
        nt.links.remove(link)
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)

    tex_c = nt.nodes.new("ShaderNodeTexImage")
    tex_c.image = img_alb
    nt.links.new(tex_c.outputs["Color"], bsdf.inputs["Base Color"])

    if "Normal" in bsdf.inputs:
        for link in list(bsdf.inputs["Normal"].links):
            nt.links.remove(link)
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = img_nrm
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = float(normal_strength)
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])


def _project_box_uvs(mesh_obj, slot_scales: dict[int, float]) -> None:
    mesh = mesh_obj.data
    mw = mesh_obj.matrix_world
    rot_m = mw.to_3x3()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        scale = slot_scales.get(face.material_index)
        if scale is None:
            continue
        wn = (rot_m @ face.normal).normalized()
        ax, ay, az = abs(wn.x), abs(wn.y), abs(wn.z)
        for loop in face.loops:
            wco = mw @ loop.vert.co
            if ax >= ay and ax >= az:
                uv = (wco.y * scale, wco.z * scale)
            elif ay >= ax and ay >= az:
                uv = (wco.x * scale, wco.z * scale)
            else:
                uv = (wco.x * scale, wco.y * scale)
            loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def _validate_glb(path: str, orig_mats: int, orig_meshes: int) -> tuple[int, float]:
    with open(path, "rb") as f:
        data = f.read()
    jlen = struct.unpack("<I", data[12:16])[0]
    g = json.loads(data[20:20 + jlen])
    imgs = g.get("images", [])
    assert len(imgs) >= 1, f"{path}: expected >=1 embedded images, got 0"
    for im in imgs:
        mime = im.get("mimeType", "")
        assert mime == "image/png", f"{path}: disallowed image mimeType '{mime}' (must be image/png)"
    assert len(g.get("meshes", [])) == orig_meshes, f"{path}: mesh count changed"
    assert len(g.get("materials", [])) == orig_mats, f"{path}: material count changed"
    return len(imgs), os.path.getsize(path) / 1024.0


def _render_tile(out_png: str) -> None:
    scene = bpy.context.scene
    mesh_objs = [o for o in scene.objects if o.type == "MESH"]
    xs, ys, zs = [], [], []
    for o in mesh_objs:
        mw = o.matrix_world
        for corner in o.bound_box:
            wc = mw @ Vector(corner)
            xs.append(wc.x)
            ys.append(wc.y)
            zs.append(wc.z)
    cx = (min(xs) + max(xs)) * 0.5
    cy = (min(ys) + max(ys)) * 0.5
    cz = (min(zs) + max(zs)) * 0.5
    dx, dy, dz = max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)
    span = max(dx, dy, dz, 1.0)
    target = Vector((cx, cy, cz))

    cam_d = bpy.data.cameras.new("TileCam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = max(dx + dy * 0.55, dz * 1.15) * 1.25
    cam_d.clip_end = 500.0
    cam = bpy.data.objects.new("TileCam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam
    view_dir = Vector((-0.66, -0.78, 0.62)).normalized()
    cam.location = target + view_dir * (span * 4.5 + 10.0)
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()

    def add_sun(name: str, off: tuple[float, float, float], energy: float, col: tuple[float, float, float]) -> None:
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = energy
        ld.color = col
        lo = bpy.data.objects.new(name, ld)
        scene.collection.objects.link(lo)
        lo.location = target + Vector(off)
        lo.rotation_euler = (target - lo.location).to_track_quat("-Z", "Y").to_euler()

    add_sun("KeySun", (-14.0, -12.0, 20.0), 3.0, (1.0, 0.95, 0.88))
    add_sun("RimSun", (12.0, 14.0, 12.0), 1.25, (0.62, 0.78, 1.0))

    if scene.world is None:
        scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.11, 0.15, 0.20, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 256
    scene.render.resolution_y = 256
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def _draw_pixel_label(buf: np.ndarray, x0: int, y0: int, text: str) -> None:
    font5x7 = {
        "A": [0x0E, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11], "B": [0x1E, 0x11, 0x11, 0x1E, 0x11, 0x11, 0x1E],
        "C": [0x0E, 0x11, 0x10, 0x10, 0x10, 0x11, 0x0E], "D": [0x1C, 0x12, 0x11, 0x11, 0x11, 0x12, 0x1C],
        "E": [0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x1F], "F": [0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x10],
        "G": [0x0E, 0x11, 0x10, 0x17, 0x11, 0x11, 0x0F], "H": [0x11, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11],
        "I": [0x0E, 0x04, 0x04, 0x04, 0x04, 0x04, 0x0E], "J": [0x07, 0x02, 0x02, 0x02, 0x02, 0x12, 0x0C],
        "K": [0x11, 0x12, 0x14, 0x18, 0x14, 0x12, 0x11], "L": [0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x1F],
        "M": [0x11, 0x1B, 0x15, 0x15, 0x11, 0x11, 0x11], "N": [0x11, 0x19, 0x15, 0x13, 0x11, 0x11, 0x11],
        "O": [0x0E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E], "P": [0x1E, 0x11, 0x11, 0x1E, 0x10, 0x10, 0x10],
        "Q": [0x0E, 0x11, 0x11, 0x11, 0x15, 0x12, 0x0D], "R": [0x1E, 0x11, 0x11, 0x1E, 0x14, 0x12, 0x11],
        "S": [0x0F, 0x10, 0x10, 0x0E, 0x01, 0x01, 0x1E], "T": [0x1F, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04],
        "U": [0x11, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E], "V": [0x11, 0x11, 0x11, 0x11, 0x11, 0x0A, 0x04],
        "W": [0x11, 0x11, 0x11, 0x15, 0x15, 0x1B, 0x11], "X": [0x11, 0x11, 0x0A, 0x04, 0x0A, 0x11, 0x11],
        "Y": [0x11, 0x11, 0x0A, 0x04, 0x04, 0x04, 0x04], "Z": [0x1F, 0x01, 0x02, 0x04, 0x08, 0x10, 0x1F],
        "0": [0x0E, 0x11, 0x13, 0x15, 0x19, 0x11, 0x0E], "1": [0x04, 0x0C, 0x04, 0x04, 0x04, 0x04, 0x0E],
        "2": [0x0E, 0x11, 0x01, 0x06, 0x08, 0x10, 0x1F], "3": [0x1F, 0x02, 0x04, 0x06, 0x01, 0x11, 0x0E],
        "4": [0x02, 0x06, 0x0A, 0x12, 0x1F, 0x02, 0x02], "5": [0x1F, 0x10, 0x1E, 0x01, 0x01, 0x11, 0x0E],
        "6": [0x06, 0x08, 0x10, 0x1E, 0x11, 0x11, 0x0E], "7": [0x1F, 0x01, 0x02, 0x04, 0x08, 0x08, 0x08],
        "8": [0x0E, 0x11, 0x11, 0x0E, 0x11, 0x11, 0x0E], "9": [0x0E, 0x11, 0x11, 0x0F, 0x01, 0x02, 0x0C],
        "_": [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x1F], ".": [0x00, 0x00, 0x00, 0x00, 0x00, 0x0C, 0x0C],
        "-": [0x00, 0x00, 0x00, 0x1F, 0x00, 0x00, 0x00],
    }
    step = 10 if len(text) > 19 else 12
    cx = x0
    for ch in text.upper():
        rows = font5x7.get(ch)
        if rows is not None:
            for ry, bits in enumerate(rows):
                for rx in range(5):
                    if (bits >> (4 - rx)) & 1:
                        py = y0 + ry * 2
                        px = cx + rx * 2
                        if py + 1 < buf.shape[0] and px + 1 < buf.shape[1]:
                            buf[py:py + 2, px:px + 2, :3] = (0.96, 0.93, 0.85)
        cx += step


def _compose_sheet(tile_records: list[tuple[str, str]], out_png: str) -> None:
    cols, rows = 5, 4
    tile = 256
    pad = 12
    bar = 22
    sheet_w = pad + cols * (tile + pad)
    sheet_h = pad + rows * (tile + bar + pad)
    canvas = np.zeros((sheet_h, sheet_w, 4), dtype=np.float32)
    canvas[:, :, 0] = 0.06
    canvas[:, :, 1] = 0.09
    canvas[:, :, 2] = 0.11
    canvas[:, :, 3] = 1.0

    for idx, (label, png_path) in enumerate(tile_records):
        r, c = idx // cols, idx % cols
        x0 = pad + c * (tile + pad)
        y0 = pad + r * (tile + bar + pad)
        img = bpy.data.images.load(png_path, check_existing=False)
        px = np.array(img.pixels[:], dtype=np.float32).reshape((tile, tile, 4))[::-1]
        bpy.data.images.remove(img)
        canvas[y0:y0 + tile, x0:x0 + tile, :3] = np.clip(px[:, :, :3], 0.0, 1.0) ** (1.0 / 2.2)
        canvas[y0 + tile:y0 + tile + bar, x0:x0 + tile, :3] = (0.10, 0.15, 0.19)
        _draw_pixel_label(canvas, x0 + 6, y0 + tile + 4, label.replace(".glb", ""))

    lin = np.empty_like(canvas)
    lin[:, :, :3] = np.power(np.clip(canvas[::-1, :, :3], 0.0, 1.0), 2.2)
    lin[:, :, 3] = 1.0
    out_im = bpy.data.images.new("SheetOut", width=sheet_w, height=sheet_h, alpha=False)
    out_im.pixels.foreach_set(lin.ravel().tolist())
    scene = bpy.context.scene
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.compression = 90
    out_im.filepath_raw = out_png
    out_im.file_format = "PNG"
    out_im.save()
    bpy.data.images.remove(out_im)


def upgrade_one(fn: str, tmp_dir: str, tile_png: str) -> None:
    glb_path = os.path.join(MODELS_DIR, fn)
    with open(glb_path, "rb") as f:
        orig_data = f.read()
    orig_jlen = struct.unpack("<I", orig_data[12:16])[0]
    orig_json = json.loads(orig_data[20:20 + orig_jlen])
    assert not orig_json.get("images"), f"{fn}: already has embedded images (restore from git before re-running)"
    orig_meshes = len(orig_json.get("meshes", []))
    orig_mats = len(orig_json.get("materials", []))
    tex_res = 256 if fn in TARGETS_256 else 128

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)

    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    assert len(mesh_objs) > 0, f"{fn}: no Mesh objects after import"
    for mo in mesh_objs:
        assert len(mo.data.color_attributes) == 0, f"{fn}: contains COLOR_0 vertex colors"

    normal_cache: dict[str, object] = {}
    tex_slug = fn.replace(".glb", "")
    textured_mat_count = 0

    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        mname = mat.name
        if mname in KEEP_EMISSIVE:
            continue
        bsdf = None
        for n in mat.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                bsdf = n
                break
        if bsdf is None:
            continue
        em_str = float(bsdf.inputs["Emission Strength"].default_value) if "Emission Strength" in bsdf.inputs else 0.0
        if em_str > 0.05:
            continue

        pattern_kind = PATTERN_MAP.get(mname)
        assert pattern_kind is not None, f"{fn}: unmapped non-emissive material '{mname}'"
        uv_scale, nrm_strength, met_ovr, rough_ovr = PATTERN_META[pattern_kind]

        bc_lin = bsdf.inputs["Base Color"].default_value
        base_srgb = (
            max(0.0, min(1.0, float(bc_lin[0]))) ** (1.0 / 2.2),
            max(0.0, min(1.0, float(bc_lin[1]))) ** (1.0 / 2.2),
            max(0.0, min(1.0, float(bc_lin[2]))) ** (1.0 / 2.2),
        )
        alb_arr, h_arr = generate_pattern(pattern_kind, base_srgb, tex_res)
        img_alb = _save_and_load_png(alb_arr, f"p_{tex_slug}_{mname}_a", tmp_dir, is_normal=False)
        if pattern_kind not in normal_cache:
            nrm_arr = _height_to_normal(h_arr, strength=nrm_strength)
            normal_cache[pattern_kind] = _save_and_load_png(nrm_arr, f"p_{tex_slug}_{pattern_kind}_n", tmp_dir, is_normal=True)
        _wire_pbr_textures(mat, img_alb, normal_cache[pattern_kind], nrm_strength, met_ovr, rough_ovr)
        textured_mat_count += 1

    assert textured_mat_count >= 1, f"{fn}: zero materials textured"

    for mo in mesh_objs:
        slot_scales: dict[int, float] = {}
        for si, mslot in enumerate(mo.material_slots):
            if mslot.material is not None and mslot.material.name in PATTERN_MAP:
                mname = mslot.material.name
                if mname not in KEEP_EMISSIVE:
                    slot_scales[si] = PATTERN_META[PATTERN_MAP[mname]][0]
        _project_box_uvs(mo, slot_scales)

    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=False,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    img_cnt, kb = _validate_glb(glb_path, orig_mats, orig_meshes)
    print(f"UPGRADED {fn:28s} res={tex_res:3d} mats={orig_mats:2d} textured={textured_mat_count:2d} imgs={img_cnt:2d} size={kb:6.1f}KB")
    _render_tile(tile_png)


def main() -> None:
    os.makedirs(os.path.dirname(PREVIEW_PNG), exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="props_pbr_") as tmp_dir:
        tile_records: list[tuple[str, str]] = []
        for idx, fn in enumerate(TARGETS):
            tile_png = os.path.join(tmp_dir, f"tile_{idx:02d}.png")
            upgrade_one(fn, tmp_dir, tile_png)
            tile_records.append((fn, tile_png))
        _compose_sheet(tile_records, PREVIEW_PNG)
        print(f"PROPS_PBR_SHEET_OK {PREVIEW_PNG}")


if __name__ == "__main__":
    main()
