"""Upgrade all 25 vertex-colored (vc=1) GLB models to PBR detail Albedo + Normal maps.

Processes 12 Syndicate/Order buildings & harvesters, 10 Syndicate/Order infantry &
vehicles, and 3 Moscow urban models in-place via headless Blender 5.3:
  - Generates 6 shared 256x256 8-bit RGB PNG textures in assets/textures/:
      pk_paint_detail.png, pk_paint_normal.png
      pk_metal_detail.png, pk_metal_normal.png
      pk_glass_detail.png, pk_glass_normal.png
    which pk_post_import.gd binds via PK_Paint.tres / PK_Metal.tres / PK_Glass.tres.
  - Projects upright world-space box UVs (TEXCOORD_0) onto every face of all 25 GLBs
    while preserving 100% of COLOR_0 linear vertex colors, node names, and material names.
  - Also bakes 128x128 8-bit RGB PNG Albedo + Normal maps onto non-emissive vc=0
    accent materials (Greeble_*, Inf_*) on the 10 infantry & vehicle GLBs while
    leaving all PK_*, MetroRed, and emissive surfaces untextured inside the GLB.
  - Validates exact COLOR_0 counts, mean linear vertex-color parity (with byteStride
    decoding), 100% TEXCOORD_0 coverage, node/mesh/material preservation, and PNG mimeType.
  - Renders a 5x5 studio isometric contact sheet to scratch/vc_pbr_preview.png.

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python-exit-code 1 --python "C:/Users/Simfony/Desktop/ms/art_src/upgrade_vc_pbr.py"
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

ROOT_DIR = "C:/Users/Simfony/Desktop/ms"
MODELS_DIR = f"{ROOT_DIR}/assets/models"
TEXTURES_DIR = f"{ROOT_DIR}/assets/textures"
PREVIEW_PNG = "C:/Users/Simfony/.gemini/antigravity/brain/5b0d9c6e-7598-47c6-8093-6e9486cbdd17/scratch/vc_pbr_preview.png"

# (filename, base_uv_scale)
TARGETS: list[tuple[str, float]] = [
    # Syndicate & Order buildings + Moscow Metro (11)
    ("yard_0.glb", 0.45),
    ("yard_1.glb", 0.45),
    ("generator_0.glb", 0.45),
    ("generator_1.glb", 0.45),
    ("barracks_0.glb", 0.45),
    ("barracks_1.glb", 0.45),
    ("refinery_0.glb", 0.45),
    ("refinery_1.glb", 0.45),
    ("factory_0.glb", 0.45),
    ("factory_1.glb", 0.45),
    ("moscow_metro.glb", 0.45),
    # Harvesters, vehicles & city transport (8)
    ("harvester_0.glb", 0.90),
    ("harvester_1.glb", 0.90),
    ("cyber_buggy.glb", 0.90),
    ("neuro_tank.glb", 0.90),
    ("office_apc.glb", 0.90),
    ("craft_tank.glb", 0.90),
    ("moscow_electrobus.glb", 0.90),
    ("moscow_taxi.glb", 0.90),
    # Infantry & drones (6)
    ("scout.glb", 1.60),
    ("streamer.glb", 1.60),
    ("drone.glb", 1.60),
    ("survivor.glb", 1.60),
    ("barista.glb", 1.60),
    ("engineer.glb", 1.60),
]

KEEP_UNTEXTURED = {
    "MetroRed",
    "Greeble_Amber",
    "Greeble_Cyan",
    "Inf_Amber",
    "Inf_Cyan",
    "Inf_Orange",
}

ACCENT_PATTERN_MAP = {
    "Greeble_Brass": "brushed_metal",
    "Inf_Brass": "brushed_metal",
    "Inf_Copper": "brushed_metal",
    "Greeble_Steel": "armor_panel",
    "Inf_Steel": "armor_panel",
    "Greeble_ERA": "armor_panel",
    "Greeble_Dark": "armor_panel",
    "Inf_Dark": "armor_panel",
    "Inf_Pack": "fabric_weave",
    "Inf_Khaki": "fabric_weave",
}

# (uv_scale, normal_strength)
ACCENT_META = {
    "armor_panel": (1.40, 2.0),
    "brushed_metal": (1.80, 1.8),
    "fabric_weave": (4.40, 0.9),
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
    c00 = _hash2(x0 % freq, y0 % freq, seed)
    c10 = _hash2((x0 + 1) % freq, y0 % freq, seed)
    c01 = _hash2(x0 % freq, (y0 + 1) % freq, seed)
    c11 = _hash2((x0 + 1) % freq, (y0 + 1) % freq, seed)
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


def _height_to_normal(height: np.ndarray, strength: float = 2.0) -> np.ndarray:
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


def _write_png_file(arr_srgb: np.ndarray, out_path: str, is_normal: bool) -> None:
    """Write [H,W,4] float array to an 8-bit RGB PNG file at out_path."""
    h, w, _ = arr_srgb.shape
    flipped = arr_srgb[::-1].copy()
    if is_normal:
        lin = np.clip(flipped, 0.0, 1.0)
    else:
        lin = np.empty_like(flipped)
        lin[:, :, :3] = np.power(np.clip(flipped[:, :, :3], 0.0, 1.0), 2.2)
        lin[:, :, 3] = np.clip(flipped[:, :, 3], 0.0, 1.0)

    scene = bpy.context.scene
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 95

    img = bpy.data.images.new("pk_tmp_save", width=w, height=h, alpha=False)
    if is_normal:
        img.colorspace_settings.name = "Non-Color"
    else:
        img.colorspace_settings.name = "sRGB"
    img.pixels.foreach_set(lin.ravel().tolist())
    img.filepath_raw = out_path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)

    with open(out_path, "rb") as f:
        sig = f.read(8)
    assert sig == b"\x89PNG\r\n\x1a\n", f"{out_path}: invalid PNG signature"


def _save_and_load_png(arr_srgb: np.ndarray, name: str, tmp_dir: str, is_normal: bool):
    tmp_path = os.path.join(tmp_dir, f"{name}.png")
    _write_png_file(arr_srgb, tmp_path, is_normal=is_normal)
    loaded = bpy.data.images.load(tmp_path, check_existing=False)
    loaded.name = name
    if is_normal:
        loaded.colorspace_settings.name = "Non-Color"
    loaded.pack()
    return loaded


def generate_pk_shared_textures(res: int = 256) -> dict[str, tuple[str, str]]:
    """Create the 6 shared 256x256 neutral PBR detail & normal maps in assets/textures/."""
    os.makedirs(TEXTURES_DIR, exist_ok=True)
    u, v = _coords(res)
    fine = _fbm(res, 24, 3, seed=41)
    mid = _fbm(res, 10, 3, seed=97)

    # 1. PK_Paint: staggered 4x4 tactical armor / architectural panel seams, clean high value (~0.96 mean)
    rows, cols = 4.0, 4.0
    vr = v * rows
    ri = np.floor(vr).astype(np.int32)
    ur = u * cols + (ri % 2) * 0.5
    ci = np.floor(ur).astype(np.int32)
    fx, fy = ur - ci, vr - ri
    seam = (fx < 0.036) | (fy < 0.036)
    bevel = (((fx >= 0.036) & (fx < 0.072)) | ((fy >= 0.036) & (fy < 0.072))) & (~seam)
    rivet_dist = np.minimum(
        np.minimum(np.hypot(fx - 0.11, fy - 0.11), np.hypot(fx - 0.92, fy - 0.11)),
        np.minimum(np.hypot(fx - 0.11, fy - 0.92), np.hypot(fx - 0.92, fy - 0.92)),
    )
    rivet_cap = rivet_dist < 0.024
    rivet_ring = (rivet_dist >= 0.024) & (rivet_dist < 0.042)
    plate_var = (_hash2(ci % 4, ri % 4, 131) - 0.5) * 0.045
    paint_val = 0.965 + plate_var + (mid - 0.5) * 0.045 + (fine - 0.5) * 0.040
    paint_val = np.where(bevel, np.clip(paint_val + 0.035, 0.0, 1.0), paint_val)
    paint_val = np.where(rivet_ring, paint_val * 0.80, paint_val)
    paint_val = np.where(rivet_cap, 1.0, paint_val)
    paint_val = np.where(seam, paint_val * 0.63, paint_val)
    paint_h = 0.58 + 0.08 * fine + 0.05 * mid
    paint_h = np.where(bevel, 0.68, paint_h)
    paint_h = np.where(rivet_ring, 0.42, paint_h)
    paint_h = np.where(rivet_cap, 0.86, paint_h)
    paint_h = np.where(seam, 0.18, paint_h)
    paint_rgba = np.ones((res, res, 4), dtype=np.float32)
    paint_rgba[:, :, :3] = np.clip(paint_val, 0.0, 1.0)[:, :, None]
    paint_nrm = _height_to_normal(paint_h, strength=2.0)

    paint_alb_path = f"{TEXTURES_DIR}/pk_paint_detail.png"
    paint_nrm_path = f"{TEXTURES_DIR}/pk_paint_normal.png"
    _write_png_file(paint_rgba, paint_alb_path, is_normal=False)
    _write_png_file(paint_nrm, paint_nrm_path, is_normal=True)

    # 2. PK_Metal: brushed structural steel streaks + 2x2 weld seams + rivets
    row_brush = _hash2(np.zeros_like(u, dtype=np.int32), np.floor(v * res).astype(np.int32), 211)
    streak = _value_noise(res, 20, seed=223)
    brush = 0.52 * row_brush + 0.30 * streak + 0.18 * fine
    mseam = ((u * 2.0) % 1.0 < 0.028) | ((v * 2.0) % 1.0 < 0.028)
    mbevel = ((((u * 2.0) % 1.0) >= 0.028) & (((u * 2.0) % 1.0) < 0.052)) | (
        (((v * 2.0) % 1.0) >= 0.028) & (((v * 2.0) % 1.0) < 0.052)
    )
    mbevel = mbevel & (~mseam)
    metal_val = 0.945 + (brush - 0.5) * 0.08 + (mid - 0.5) * 0.035
    metal_val = np.where(mbevel, 1.0, metal_val)
    metal_val = np.where(mseam, metal_val * 0.58, metal_val)
    metal_h = 0.56 + 0.18 * brush
    metal_h = np.where(mbevel, 0.68, metal_h)
    metal_h = np.where(mseam, 0.20, metal_h)
    metal_rgba = np.ones((res, res, 4), dtype=np.float32)
    metal_rgba[:, :, :3] = np.clip(metal_val, 0.0, 1.0)[:, :, None]
    metal_nrm = _height_to_normal(metal_h, strength=2.1)

    metal_alb_path = f"{TEXTURES_DIR}/pk_metal_detail.png"
    metal_nrm_path = f"{TEXTURES_DIR}/pk_metal_normal.png"
    _write_png_file(metal_rgba, metal_alb_path, is_normal=False)
    _write_png_file(metal_nrm, metal_nrm_path, is_normal=True)

    # 3. PK_Glass: crisp 2x2 architectural/cockpit window mullion frame + sky sheen
    gu = (u * 2.0) % 1.0
    gv = (v * 2.0) % 1.0
    mullion = (gu < 0.075) | (gv < 0.075)
    frame_lip = (((gu >= 0.075) & (gu < 0.105)) | ((gv >= 0.075) & (gv < 0.105))) & (~mullion)
    diag = np.exp(-(((gu * 0.85 + gv * 0.55) - 0.72) ** 2) / 0.020)
    sky_grad = 0.92 + 0.08 * gv
    pane_val = np.clip(sky_grad + 0.08 * diag + (fine - 0.5) * 0.015, 0.0, 1.0)
    glass_val = np.where(mullion, 0.56, np.where(frame_lip, 1.0, pane_val))
    glass_h = np.where(mullion, 0.82, np.where(frame_lip, 0.66, 0.44))
    glass_rgba = np.ones((res, res, 4), dtype=np.float32)
    glass_rgba[:, :, :3] = np.clip(glass_val, 0.0, 1.0)[:, :, None]
    glass_nrm = _height_to_normal(glass_h, strength=1.8)

    glass_alb_path = f"{TEXTURES_DIR}/pk_glass_detail.png"
    glass_nrm_path = f"{TEXTURES_DIR}/pk_glass_normal.png"
    _write_png_file(glass_rgba, glass_alb_path, is_normal=False)
    _write_png_file(glass_nrm, glass_nrm_path, is_normal=True)

    return {
        "PK_Paint": (paint_alb_path, paint_nrm_path),
        "PK_Metal": (metal_alb_path, metal_nrm_path),
        "PK_Glass": (glass_alb_path, glass_nrm_path),
    }


def generate_accent_pattern(kind: str, base_srgb: tuple[float, float, float], res: int = 128) -> tuple[np.ndarray, np.ndarray]:
    """Generate 128x128 albedo + height arrays for non-emissive vc=0 accent materials."""
    u, v = _coords(res)
    noise_fine = _fbm(res, 16, 3, seed=101)
    noise_coarse = _fbm(res, 6, 3, seed=211)
    bc = np.array(base_srgb, dtype=np.float32).reshape((1, 1, 3))

    if kind == "fabric_weave":
        warp = 0.5 + 0.5 * np.sin(u * math.tau * 12.0)
        weft = 0.5 + 0.5 * np.sin(v * math.tau * 12.0)
        weave = 0.5 * warp + 0.5 * weft
        fold = (noise_coarse - 0.5) * 0.12 + (noise_fine - 0.5) * 0.06
        alb = np.maximum(bc, 0.025) * (0.96 + 0.08 * (weave - 0.5) + fold)[:, :, None]
        h = 0.50 + 0.18 * weave + 0.12 * noise_fine
    elif kind == "brushed_metal":
        row_noise = _hash2(np.zeros_like(u, dtype=np.int32), np.floor(v * res).astype(np.int32), 233)
        brush = 0.5 * row_noise + 0.5 * _value_noise(res, 16, seed=241)
        seam = ((u * 2.0) % 1.0 < 0.03) | ((v * 2.0) % 1.0 < 0.03)
        alb = np.maximum(bc, 0.055) * (0.92 + (brush - 0.5) * 0.18 + (noise_coarse - 0.5) * 0.08)[:, :, None]
        alb = np.where(seam[:, :, None], alb * 0.62, alb)
        h = np.where(seam, 0.25, 0.55 + 0.20 * brush)
    else:  # armor_panel
        ur, vr = u * 3.0, v * 3.0
        ci, ri = np.floor(ur).astype(np.int32), np.floor(vr).astype(np.int32)
        fx, fy = ur - ci, vr - ri
        seam = (fx < 0.045) | (fy < 0.045)
        edge_hi = ((fx >= 0.045) & (fx < 0.09)) | ((fy >= 0.045) & (fy < 0.09))
        rivet = (
            ((np.abs(fx - 0.13) < 0.032) | (np.abs(fx - 0.91) < 0.032))
            & ((np.abs(fy - 0.13) < 0.032) | (np.abs(fy - 0.91) < 0.032))
        )
        streak = _fbm(res, 24, 2, seed=71)
        plate_var = (_hash2(ci % 3, ri % 3, 59) - 0.5) * 0.12
        alb = np.maximum(bc, 0.045) * (1.0 + plate_var + (streak - 0.5) * 0.16)[:, :, None]
        alb = np.where(edge_hi[:, :, None], np.clip(alb * 1.20 + 0.025, 0.0, 1.0), alb)
        alb = np.where(rivet[:, :, None], np.clip(alb * 1.30 + 0.04, 0.0, 1.0), alb)
        alb = np.where(seam[:, :, None], alb * 0.48, alb)
        h = np.where(seam, 0.18, np.where(rivet, 0.90, 0.60 + 0.12 * streak))

    out = np.empty((res, res, 4), dtype=np.float32)
    out[:, :, :3] = np.clip(alb, 0.0, 1.0)
    out[:, :, 3] = 1.0
    return out, h


def _wire_pbr_textures(mat, img_alb, img_nrm, normal_strength: float) -> None:
    nt = mat.node_tree
    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        return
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


def _wire_preview_pk_materials(shared_paths: dict[str, tuple[str, str]]) -> None:
    """POST-EXPORT ONLY: bind shared PK textures + Color attribute multiply for studio preview render."""
    pk_look = {
        "PK_Paint": (0.06, 0.66, 0.68),
        "PK_Metal": (0.56, 0.36, 0.78),
        "PK_Glass": (0.50, 0.28, 0.45),
    }
    for mat in bpy.data.materials:
        if mat.name not in pk_look or not mat.use_nodes:
            continue
        nt = mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            continue
        met, rgh, nrm_s = pk_look[mat.name]
        bsdf.inputs["Metallic"].default_value = met
        bsdf.inputs["Roughness"].default_value = rgh

        alb_path, nrm_path = shared_paths[mat.name]
        img_a = bpy.data.images.load(alb_path, check_existing=True)
        img_a.colorspace_settings.name = "sRGB"
        img_n = bpy.data.images.load(nrm_path, check_existing=True)
        img_n.colorspace_settings.name = "Non-Color"

        vcol = nt.nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "Color"
        tex_a = nt.nodes.new("ShaderNodeTexImage")
        tex_a.image = img_a

        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        nt.links.new(vcol.outputs["Color"], mix.inputs[6])
        nt.links.new(tex_a.outputs["Color"], mix.inputs[7])
        for link in list(bsdf.inputs["Base Color"].links):
            nt.links.remove(link)
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])

        if "Normal" in bsdf.inputs:
            for link in list(bsdf.inputs["Normal"].links):
                nt.links.remove(link)
            tex_n = nt.nodes.new("ShaderNodeTexImage")
            tex_n.image = img_n
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = nrm_s
            nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])


def _project_box_uvs(mesh_obj, slot_scales: dict[int, float], default_scale: float) -> None:
    mesh = mesh_obj.data
    mw = mesh_obj.matrix_world
    rot_m = mw.to_3x3()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        scale = slot_scales.get(face.material_index, default_scale)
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


def _read_color0_array(g: dict, buf: bytes, acc_idx: int) -> np.ndarray:
    acc = g["accessors"][acc_idx]
    bv = g["bufferViews"][acc["bufferView"]]
    bv_off = bv.get("byteOffset", 0)
    acc_off = acc.get("byteOffset", 0)
    cnt = int(acc["count"])
    ct = int(acc["componentType"])
    ncomp = 4 if acc["type"] == "VEC4" else 3
    dtype_map = {5126: np.float32, 5123: np.uint16, 5121: np.uint8}
    dt = dtype_map[ct]
    esize = np.dtype(dt).itemsize
    row_bytes = ncomp * esize
    stride = bv.get("byteStride", row_bytes)
    if stride == row_bytes:
        arr = np.frombuffer(buf, dtype=dt, count=cnt * ncomp, offset=bv_off + acc_off).reshape((cnt, ncomp))
    else:
        raw = np.frombuffer(buf, dtype=np.uint8, count=cnt * stride, offset=bv_off).reshape((cnt, stride))
        arr = raw[:, acc_off : acc_off + row_bytes].copy().view(dt).reshape((cnt, ncomp))
    arr_f = arr[:, :3].astype(np.float32)
    if ct == 5123:
        arr_f /= 65535.0
    elif ct == 5121:
        arr_f /= 255.0
    return arr_f


def _read_index_array(g: dict, buf: bytes, acc_idx: int) -> np.ndarray:
    acc = g["accessors"][acc_idx]
    bv = g["bufferViews"][acc["bufferView"]]
    off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    cnt = int(acc["count"])
    ct = int(acc["componentType"])
    dt = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32}[ct]
    return np.frombuffer(buf, dtype=dt, count=cnt, offset=off)


def read_glb_meta(path: str) -> dict:
    with open(path, "rb") as f:
        data = f.read()
    jlen = struct.unpack("<I", data[12:16])[0]
    g = json.loads(data[20:20 + jlen])
    blen = struct.unpack("<I", data[20 + jlen:24 + jlen])[0]
    buf = data[28 + jlen:28 + jlen + blen]
    mats = [m.get("name", "") for m in g.get("materials", [])]
    nodes = [n.get("name", "") for n in g.get("nodes", [])]
    meshes = [m.get("name", "") for m in g.get("meshes", [])]
    n_prims = 0
    n_vc = 0
    n_uv = 0
    pk_paint_uv = 0
    vc_means: dict[tuple[str, str], np.ndarray] = {}
    for mesh in g.get("meshes", []):
        mname = mesh.get("name", "")
        for pr in mesh.get("primitives", []):
            n_prims += 1
            attrs = pr.get("attributes", {})
            mat_name = mats[pr["material"]] if "material" in pr else ""
            if "TEXCOORD_0" in attrs:
                n_uv += 1
                if mat_name == "PK_Paint":
                    pk_paint_uv += 1
            if "COLOR_0" in attrs:
                n_vc += 1
                col = _read_color0_array(g, buf, attrs["COLOR_0"])
                if "indices" in pr:
                    col = col[_read_index_array(g, buf, pr["indices"])]
                vc_means[(mname, mat_name)] = col.mean(axis=0)
    return {
        "n_prims": n_prims,
        "n_vc": n_vc,
        "n_uv": n_uv,
        "pk_paint_uv": pk_paint_uv,
        "mats": mats,
        "nodes": nodes,
        "meshes": meshes,
        "images": g.get("images", []),
        "vc_means": vc_means,
        "size_kb": len(data) / 1024.0,
    }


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
    step = 11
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
    cols, rows = 5, 5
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
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 90
    out_im.filepath_raw = out_png
    out_im.file_format = "PNG"
    out_im.save()
    bpy.data.images.remove(out_im)


def upgrade_one(fn: str, base_uv_scale: float, shared_paths: dict[str, tuple[str, str]], tmp_dir: str, tile_png: str) -> tuple[float, float]:
    glb_path = f"{MODELS_DIR}/{fn}"
    before = read_glb_meta(glb_path)
    assert before["pk_paint_uv"] == 0, f"{fn}: PK_Paint already has TEXCOORD_0 (restore from git before re-running)"
    assert not before["images"], f"{fn}: already has embedded images (restore from git before re-running)"
    assert before["n_vc"] >= 1, f"{fn}: expected COLOR_0 vertex colors"

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    bpy.context.view_layer.update()

    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    assert len(mesh_objs) > 0, f"{fn}: no Mesh objects after import"

    # Texture only non-emissive vc=0 accent materials (Greeble_*, Inf_*); leave PK_* & emissives clean.
    normal_cache: dict[str, object] = {}
    tex_slug = fn.replace(".glb", "")
    accent_tex_count = 0
    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        mname = mat.name
        if mname.startswith("PK_") or mname in KEEP_UNTEXTURED:
            continue
        bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            continue
        em_str = float(bsdf.inputs["Emission Strength"].default_value) if "Emission Strength" in bsdf.inputs else 0.0
        if em_str > 0.05:
            continue
        pattern_kind = ACCENT_PATTERN_MAP.get(mname)
        assert pattern_kind is not None, f"{fn}: unmapped non-emissive accent material '{mname}'"
        _, nrm_strength = ACCENT_META[pattern_kind]
        bc_lin = bsdf.inputs["Base Color"].default_value
        base_srgb = tuple(max(0.0, min(1.0, float(bc_lin[i]))) ** (1.0 / 2.2) for i in range(3))
        alb_arr, h_arr = generate_accent_pattern(pattern_kind, base_srgb, res=128)
        img_alb = _save_and_load_png(alb_arr, f"vc_{tex_slug}_{mname}_a", tmp_dir, is_normal=False)
        if pattern_kind not in normal_cache:
            nrm_arr = _height_to_normal(h_arr, strength=nrm_strength)
            normal_cache[pattern_kind] = _save_and_load_png(
                nrm_arr, f"vc_{tex_slug}_{pattern_kind}_n", tmp_dir, is_normal=True
            )
        _wire_pbr_textures(mat, img_alb, normal_cache[pattern_kind], nrm_strength)
        accent_tex_count += 1

    # Project world-space box UVs across every face of every mesh while preserving COLOR_0.
    for mo in mesh_objs:
        slot_scales: dict[int, float] = {}
        for si, mslot in enumerate(mo.material_slots):
            if mslot.material is None:
                slot_scales[si] = base_uv_scale
                continue
            mn = mslot.material.name
            if mn == "PK_Paint":
                slot_scales[si] = base_uv_scale * 1.00
            elif mn == "PK_Metal":
                slot_scales[si] = base_uv_scale * 1.35
            elif mn == "PK_Glass":
                slot_scales[si] = base_uv_scale * 1.15
            elif mn in ACCENT_PATTERN_MAP:
                pat_scale = ACCENT_META[ACCENT_PATTERN_MAP[mn]][0]
                if mn.startswith("Inf_") and pat_scale < 3.0:
                    pat_scale *= 1.30
                slot_scales[si] = pat_scale
            else:
                slot_scales[si] = base_uv_scale
        _project_box_uvs(mo, slot_scales, base_uv_scale)

    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_vertex_color="ACTIVE",
        export_yup=True,
        export_apply=False,
    )

    after = read_glb_meta(glb_path)
    assert after["n_prims"] == before["n_prims"], f"{fn}: prim count changed {before['n_prims']}->{after['n_prims']}"
    assert after["n_vc"] == before["n_vc"], f"{fn}: COLOR_0 prim count changed {before['n_vc']}->{after['n_vc']}"
    assert after["n_uv"] == after["n_prims"], f"{fn}: missing TEXCOORD_0 on some primitives ({after['n_uv']}/{after['n_prims']})"
    assert set(after["mats"]) == set(before["mats"]), f"{fn}: material names changed"
    assert set(after["nodes"]) == set(before["nodes"]), f"{fn}: node names changed"
    assert set(after["meshes"]) == set(before["meshes"]), f"{fn}: mesh names changed"
    for im in after["images"]:
        mime = im.get("mimeType", "")
        assert mime == "image/png", f"{fn}: disallowed image mimeType '{mime}'"
    for key, bmean in before["vc_means"].items():
        assert key in after["vc_means"], f"{fn}: missing COLOR_0 primitive {key}"
        amean = after["vc_means"][key]
        diff = float(np.max(np.abs(amean - bmean)))
        assert diff <= 0.025, f"{fn} {key}: COLOR_0 mean drifted by {diff:.4f} ({bmean.round(4)} -> {amean.round(4)})"

    print(
        f"UPGRADED {fn:22s} uv={base_uv_scale:.2f} prims={after['n_prims']:2d} vc={after['n_vc']:2d} "
        f"accent_tex={accent_tex_count:2d} imgs={len(after['images']):2d} {before['size_kb']:5.1f}KB->{after['size_kb']:5.1f}KB"
    )

    # Studio preview only (after GLB has already been exported & verified):
    _wire_preview_pk_materials(shared_paths)
    _render_tile(tile_png)
    return before["size_kb"], after["size_kb"]


def main() -> None:
    os.makedirs(os.path.dirname(PREVIEW_PNG), exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shared_paths = generate_pk_shared_textures(res=256)
    print(f"GENERATED 6 shared PK detail/normal PNGs in {TEXTURES_DIR}")

    total_before = 0.0
    total_after = 0.0
    with tempfile.TemporaryDirectory(prefix="vc_pbr_") as tmp_dir:
        tile_records: list[tuple[str, str]] = []
        for idx, (fn, uv_scale) in enumerate(TARGETS):
            tile_png = os.path.join(tmp_dir, f"tile_{idx:02d}.png")
            b_kb, a_kb = upgrade_one(fn, uv_scale, shared_paths, tmp_dir, tile_png)
            total_before += b_kb
            total_after += a_kb
            tile_records.append((fn, tile_png))
        _compose_sheet(tile_records, PREVIEW_PNG)
        print(
            f"VC_PBR_SHEET_OK {PREVIEW_PNG} (25 GLBs: {total_before:.1f}KB -> {total_after:.1f}KB, delta={total_after - total_before:+.1f}KB)"
        )


if __name__ == "__main__":
    main()
