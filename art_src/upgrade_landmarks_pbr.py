"""Upgrade 15 untextured hero campaign landmarks in assets/models/*.glb to PBR PNG textures.

Processes each GLB in-place via headless Blender 5.3:
  - Preserves original scene hierarchy, transforms, bounding box, origin, and material names.
  - Aborts if any mesh uses vertex colors (COLOR_0) so vertex-colored meshes stay safe.
  - Keeps pure emissive / glow / ruby / water / gold dome materials untextured so pulse shaders work unchanged.
  - Projects upright world-space box UVs (bm.loops.layers.uv.verify()) on every textured face.
  - Generates 256x256 tileable Albedo + tangent-space OpenGL Normal PNG maps packed directly inside the GLB
    (strictly PNG -- never JPEG -- for Godot 4.7.2 compatibility) and reuses normal maps per pattern class.
  - Validates every exported GLB JSON chunk (image/png only, zero JPEG, material & mesh preservation).
  - Renders a 5x3 studio isometric preview sheet to scratch/landmarks_pbr_preview.png.

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python "C:/Users/Simfony/Desktop/ms/art_src/upgrade_landmarks_pbr.py"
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

MODELS_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\landmarks_pbr_preview.png"

TARGETS = [
    "kremlin_ai_citadel.glb",
    "kremlin_spasskaya.glb",
    "kremlin_basil.glb",
    "kremlin_banner_node.glb",
    "ostankino_tv_tower.glb",
    "ostankino_rkn_monolith.glb",
    "city_evolution_tower.glb",
    "city_federation_tower.glb",
    "city_mercury_tower.glb",
    "city_datacenter_node.glb",
    "arbat_mid_tower.glb",
    "vdnh_fountain.glb",
    "d6_proxy_core.glb",
    "moscow_vysotka.glb",
    "moscow_church.glb",
]

KEEP_EMISSIVE = {
    "CitCyan", "CitMag", "CitCore",
    "SpGold", "SpWin", "SpRuby",
    "BsGold", "BsWin",
    "NodeEmerald", "NodeGold",
    "OstGlowWarm", "OstGlowCyan", "OstBeaconRed",
    "MonEm", "MonRed",
    "EvoGlowCyan", "EvoGlowWarm",
    "FedCyan", "MerGlow",
    "DC_CyanLED", "DC_IceLED",
    "MidLit",
    "FnWater", "FnGold", "FnJet",
    "D6_CoreEmerald", "D6_CoreCyan", "D6_CoreRed",
    "WarmWindow", "GoldDome",
}

PATTERN_MAP = {
    # brick
    "SpBrick": "brick", "SpBrickDk": "brick", "BsBrick": "brick", "BsBrickDk": "brick",
    "NodeBrick": "brick", "KremlinBrick": "brick", "StalinTerra": "brick",
    # ashlar
    "SpStone": "ashlar", "SpStoneSh": "ashlar", "BsStone": "ashlar",
    "MidSand": "ashlar", "MidStone": "ashlar", "FnStone": "ashlar",
    "StalinCream": "ashlar", "WhiteStone": "ashlar",
    # granite
    "NodeGranite": "granite", "OstGranite": "granite", "EvoGranite": "granite",
    "FedPod": "granite", "MerPod": "granite", "MidGranite": "granite",
    "FnGran": "granite", "GraniteRed": "granite", "GraniteGrey": "granite",
    # concrete
    "OstConcrete": "concrete", "OstConcreteDk": "concrete", "OstDishWhite": "concrete",
    "OstSpireRed": "concrete", "OstSpireWhite": "concrete",
    # curtain_glass
    "OstGlass": "curtain_glass", "EvoGlassBlue": "curtain_glass", "FedGlass": "curtain_glass",
    "MerGold": "curtain_glass", "DC_Glass": "curtain_glass", "MidGlass": "curtain_glass",
    "WindowDark": "curtain_glass",
    # dome_ornate
    "BsGreen": "dome_ornate", "BsRed": "dome_ornate", "BsWhite": "dome_ornate",
    "BsBlue": "dome_ornate", "BsYellow": "dome_ornate", "BsTeal": "dome_ornate",
    "CobaltDome": "dome_ornate",
    # roof_seam
    "SpRoof": "roof_seam", "MidRoof": "roof_seam", "CopperRoof": "roof_seam",
    # armor_panel
    "CitDark": "armor_panel", "CitArmor": "armor_panel", "CitTrim": "armor_panel",
    "NodeObsidian": "armor_panel", "MonObs": "armor_panel", "MonFrm": "armor_panel",
    "D6_CoreTitanium": "armor_panel", "D6_CoreArmor": "armor_panel",
    "DC_Titanium": "armor_panel", "DC_Fin": "armor_panel",
    "SpGate": "armor_panel", "BsDark": "armor_panel", "OstAlum": "armor_panel",
    "EvoRibWhite": "armor_panel", "FedFrame": "armor_panel", "MerFrame": "armor_panel",
    "MidGold": "armor_panel",
    # server_rack
    "DC_Rack": "server_rack",
    # hazard_stripe
    "D6_CoreHazard": "hazard_stripe",
    # enamel_dial
    "SpClock": "enamel_dial", "ClockBlack": "enamel_dial",
}

PATTERN_META = {
    "brick": (0.55, 2.8, None, None),
    "ashlar": (0.42, 2.2, None, None),
    "granite": (0.50, 2.0, None, None),
    "concrete": (0.36, 2.1, None, None),
    "curtain_glass": (0.45, 2.2, 0.72, 0.16),
    "dome_ornate": (0.75, 2.6, 0.24, 0.28),
    "roof_seam": (0.60, 2.4, None, None),
    "armor_panel": (0.55, 2.4, 0.74, 0.30),
    "server_rack": (0.75, 2.6, 0.58, 0.38),
    "hazard_stripe": (0.90, 2.2, 0.20, 0.38),
    "enamel_dial": (0.80, 1.4, 0.35, 0.26),
}

RES = 256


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


def _coords():
    t = np.linspace(0.0, 1.0, RES, endpoint=False, dtype=np.float32)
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


def generate_pattern(kind: str, base_srgb: tuple[float, float, float]) -> tuple[np.ndarray, np.ndarray]:
    """Return (albedo_srgb RGBA float32 [H,W,4], height float32 [H,W]) tuned to base_srgb."""
    u, v = _coords()
    noise_fine = _fbm(RES, 16, 3, seed=101)
    noise_coarse = _fbm(RES, 6, 3, seed=211)
    bc = np.array(base_srgb, dtype=np.float32).reshape((1, 1, 3))
    alb = np.broadcast_to(bc, (RES, RES, 3)).copy()
    h = np.full((RES, RES), 0.55, dtype=np.float32)

    if kind == "brick":
        rows, cols = 10.0, 5.0
        vr = v * rows
        row_i = np.floor(vr).astype(np.int32)
        ur = u * cols + (row_i % 2) * 0.5
        col_i = np.floor(ur).astype(np.int32)
        fx = ur - col_i
        fy = vr - row_i
        mortar = (fx < 0.07) | (fy < 0.12)
        cell_var = (_hash2(col_i % 5, row_i % 10, 7) - 0.5) * 0.24
        shade = 1.0 + cell_var + (noise_fine - 0.5) * 0.18 - (noise_coarse - 0.5) * 0.10
        alb = alb * shade[:, :, None]
        mortar_col = np.clip(bc * 0.48 + 0.16, 0.0, 1.0)
        alb = np.where(mortar[:, :, None], mortar_col * (0.85 + 0.3 * noise_fine[:, :, None]), alb)
        h = np.where(mortar, 0.18 + 0.08 * noise_fine, 0.72 + 0.18 * noise_fine)

    elif kind == "ashlar":
        rows, cols = 6.0, 3.0
        vr = v * rows
        row_i = np.floor(vr).astype(np.int32)
        ur = u * cols + (row_i % 2) * 0.5
        col_i = np.floor(ur).astype(np.int32)
        fx = ur - col_i
        fy = vr - row_i
        joint = (fx < 0.035) | (fy < 0.055)
        cell_var = (_hash2(col_i % 3, row_i % 6, 13) - 0.5) * 0.14
        alb = alb * (1.0 + cell_var + (noise_fine - 0.5) * 0.14 + (noise_coarse - 0.5) * 0.08)[:, :, None]
        alb = np.where(joint[:, :, None], alb * 0.58, alb)
        h = np.where(joint, 0.22, 0.68 + 0.18 * noise_fine + 0.08 * noise_coarse)

    elif kind == "granite":
        rows, cols = 4.0, 3.0
        vr, ur = v * rows, u * cols
        fx = ur - np.floor(ur)
        fy = vr - np.floor(vr)
        seam = (fx < 0.04) | (fy < 0.05)
        speck = (_hash2((u * 128).astype(np.int32), (v * 128).astype(np.int32), 29) - 0.5) * 0.28
        alb = alb * (1.0 + speck + (noise_coarse - 0.5) * 0.18)[:, :, None]
        alb = np.where(seam[:, :, None], alb * 0.55, alb)
        h = np.where(seam, 0.25, 0.66 + 0.16 * noise_fine)

    elif kind == "concrete":
        rib = 0.5 + 0.5 * np.cos(u * math.tau * 8.0)
        lift = ((v * 4.0) % 1.0) < 0.055
        tie = (np.abs(((u * 4.0) % 1.0) - 0.5) < 0.05) & (np.abs(((v * 4.0) % 1.0) - 0.5) < 0.05)
        alb = alb * (0.90 + 0.14 * rib + (noise_coarse - 0.5) * 0.14 + (noise_fine - 0.5) * 0.10)[:, :, None]
        alb = np.where((lift | tie)[:, :, None], alb * 0.62, alb)
        h = 0.55 + 0.18 * rib + 0.12 * noise_fine
        h = np.where(lift | tie, 0.24, h)

    elif kind == "curtain_glass":
        cols, rows = 6.0, 5.0
        ur, vr = u * cols, v * rows
        ci, ri = np.floor(ur).astype(np.int32), np.floor(vr).astype(np.int32)
        fx, fy = ur - ci, vr - ri
        mullion = (fx < 0.10) | (fy < 0.14)
        pane_grad = 0.72 + 0.45 * (1.0 - fy) + 0.15 * np.sin(u * math.tau * 2.0 + v * math.pi)
        cell_hash = _hash2(ci % 6, ri % 5, 43)
        lit_mask = (~mullion) & (cell_hash > 0.86)
        tint_base = np.maximum(bc, 0.04) * pane_grad[:, :, None]
        mullion_col = np.clip(bc * 0.36 + 0.10, 0.03, 0.45)
        alb = np.where(mullion[:, :, None], mullion_col, tint_base)
        warm_win = np.array([0.85, 0.78, 0.55], dtype=np.float32).reshape((1, 1, 3))
        alb = np.where(lit_mask[:, :, None], np.clip(alb * 0.45 + warm_win * 0.55, 0.0, 1.0), alb)
        h = np.where(mullion, 0.82, 0.32 + 0.04 * (1.0 - fy))

    elif kind == "dome_ornate":
        # St. Basil / orthodox glazed ceramic diamond-ribbed facets
        a = (u + v) * 8.0
        b = (u - v) * 8.0
        da = np.abs((a % 1.0) - 0.5) * 2.0
        db = np.abs((b % 1.0) - 0.5) * 2.0
        facet = np.minimum(da, db)
        rib = facet < 0.16
        glaze = 0.86 + 0.26 * (facet ** 0.75) + (noise_fine - 0.5) * 0.08
        alb = alb * glaze[:, :, None]
        alb = np.where(rib[:, :, None], np.clip(alb * 0.55 + 0.10, 0.0, 1.0), alb)
        h = np.where(rib, 0.85, 0.38 + 0.38 * facet)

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
        streak = _fbm(RES, 24, 2, seed=71)
        # Keep dark obsidian/armor seams clearly articulated without crushing to black
        floor_bc = np.maximum(bc, 0.055)
        plate_var = (_hash2(ci % 3, ri % 3, 59) - 0.5) * 0.18
        alb = floor_bc * (1.0 + plate_var + (streak - 0.5) * 0.22)[:, :, None]
        alb = np.where(edge_hi[:, :, None], np.clip(alb * 1.28 + 0.04, 0.0, 1.0), alb)
        alb = np.where(rivet[:, :, None], np.clip(alb * 1.45 + 0.07, 0.0, 1.0), alb)
        alb = np.where(seam[:, :, None], alb * 0.38, alb)
        h = np.where(seam, 0.18, np.where(rivet, 0.90, 0.60 + 0.12 * streak))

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

    else:  # enamel_dial
        brush = _value_noise(RES, 32, seed=149) * 0.5 + noise_fine * 0.5
        alb = np.maximum(bc, 0.045) * (0.88 + 0.24 * brush)[:, :, None]
        h = 0.55 + 0.12 * brush

    out = np.empty((RES, RES, 4), dtype=np.float32)
    out[:, :, :3] = np.clip(alb, 0.0, 1.0)
    out[:, :, 3] = 1.0
    return out, h


def _save_and_load_png(arr_srgb: np.ndarray, name: str, tmp_dir: str, is_normal: bool):
    """Save [H,W,4] as 8-bit RGB PNG (never JPEG!) and pack for GLB export."""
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


def _wire_pbr_textures(mat, pattern_kind: str, img_alb, img_nrm, normal_strength: float, metallic_ovr, rough_ovr) -> None:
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
    data = open(path, "rb").read()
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


def _render_tile(out_png: str, label: str) -> None:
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
        cx += 12


def _compose_sheet(tile_records: list[tuple[str, str]], out_png: str) -> None:
    cols, rows = 5, 3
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

    # Encode canvas as linear pixels for Blender PNG write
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
    orig_data = open(glb_path, "rb").read()
    orig_jlen = struct.unpack("<I", orig_data[12:16])[0]
    orig_json = json.loads(orig_data[20:20 + orig_jlen])
    orig_meshes = len(orig_json.get("meshes", []))
    orig_mats = len(orig_json.get("materials", []))

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)

    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    assert len(mesh_objs) > 0, f"{fn}: no Mesh objects after import"
    for mo in mesh_objs:
        assert len(mo.data.color_attributes) == 0, f"{fn}: contains COLOR_0 vertex colors"

    # Reuse one generated normal map PNG per pattern class inside this GLB to stay compact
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
        alb_arr, h_arr = generate_pattern(pattern_kind, base_srgb)
        img_alb = _save_and_load_png(alb_arr, f"t_{tex_slug}_{mname}_a", tmp_dir, is_normal=False)
        if pattern_kind not in normal_cache:
            nrm_arr = _height_to_normal(h_arr, strength=nrm_strength)
            normal_cache[pattern_kind] = _save_and_load_png(nrm_arr, f"t_{tex_slug}_{pattern_kind}_n", tmp_dir, is_normal=True)
        _wire_pbr_textures(mat, pattern_kind, img_alb, normal_cache[pattern_kind], nrm_strength, met_ovr, rough_ovr)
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
    print(f"UPGRADED {fn:28s} mats={orig_mats:2d} textured={textured_mat_count:2d} imgs={img_cnt:2d} size={kb:6.1f}KB")
    _render_tile(tile_png, fn)


def main() -> None:
    os.makedirs(os.path.dirname(PREVIEW_PNG), exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="landmark_pbr_") as tmp_dir:
        tile_records: list[tuple[str, str]] = []
        for idx, fn in enumerate(TARGETS):
            tile_png = os.path.join(tmp_dir, f"tile_{idx:02d}.png")
            upgrade_one(fn, tmp_dir, tile_png)
            tile_records.append((fn, tile_png))
        _compose_sheet(tile_records, PREVIEW_PNG)
        print(f"LANDMARKS_PBR_SHEET_OK {PREVIEW_PNG}")


if __name__ == "__main__":
    main()
