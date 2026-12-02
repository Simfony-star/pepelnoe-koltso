"""Build high-detail textured gost_analog_breaker.glb for M6 (Lubyanka GOST-74 Breaker Switch).

Replaces the bare backwards-facing green box and blown-out white emissive spheres with
a grounded, camera-facing (Blender -Y / Godot +Z) 1974 Soviet high-voltage knife-switch console:
  - GostCastIron     (256x256 PNG albedo + normal): riveted forged cast-iron plinth & yoke arms
  - GostOliveEnamel  (256x256 PNG albedo + normal): 1974 Soviet hammertone olive steel cabinet panels
  - GostHazard       (256x256 PNG albedo): crisp black/amber high-voltage warning chevrons
  - GostPanelFront   (512x256 PNG albedo): 3 analog voltmeters, phosphor-green oscilloscope CRT & toggles
  - GostSideLouvers  (256x256 PNG albedo + normal): stamped industrial louver slats & inspection plates
  - GostCopper / GostBrass / GostCeramic / GostBakeliteRed / GostIndicatorAmber / GostIndicatorGreen

Exports strictly within the 3x3 tile footprint (<= 5.5 x 5.5m, ~5.1m tall, grounded Z=0)
to C:/Users/Simfony/Desktop/ms/assets/models/gost_analog_breaker.glb
and renders an isometric preview to scratch/gost_breaker_preview.png.
"""
import math
import os
import tempfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Euler

OUT_GLB = r"C:\Users\Simfony\Desktop\ms\assets\models\gost_analog_breaker.glb"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\gost_breaker_preview.png"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hex_rgba(h: str, alpha: float = 1.0):
    h = h.lstrip("#")
    return (
        (int(h[0:2], 16) / 255.0) ** 2.2,
        (int(h[2:4], 16) / 255.0) ** 2.2,
        (int(h[4:6], 16) / 255.0) ** 2.2,
        alpha,
    )


def _save_and_load_tex(arr_srgb: np.ndarray, name: str, tmp_dir: str, is_normal: bool = False):
    """Save a (H, W, 4) float32 array as 24-bit RGB PNG via Blender and re-load + pack for glTF export."""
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


def _height_to_normal(height: np.ndarray, strength: float = 2.6) -> np.ndarray:
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -gx
    ny = gy
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    out = np.empty((height.shape[0], height.shape[1], 4), dtype=np.float32)
    out[:, :, 0] = np.clip(nx * inv_len * 0.5 + 0.5, 0.0, 1.0)
    out[:, :, 1] = np.clip(ny * inv_len * 0.5 + 0.5, 0.0, 1.0)
    out[:, :, 2] = np.clip(nz * inv_len * 0.5 + 0.5, 0.0, 1.0)
    out[:, :, 3] = 1.0
    return out


def _make_pbr_tex_mat(name: str, albedo_srgb: np.ndarray, height_map: np.ndarray, tmp_dir: str,
                      metallic: float = 0.08, roughness: float = 0.55, normal_strength: float = 2.4,
                      em_str: float = 0.0):
    img_col = _save_and_load_tex(albedo_srgb, f"tex_{name}_alb", tmp_dir, is_normal=False)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness

    tex_c = nt.nodes.new("ShaderNodeTexImage")
    tex_c.image = img_col
    nt.links.new(tex_c.outputs["Color"], bsdf.inputs["Base Color"])

    if em_str > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tex_c.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = em_str

    if height_map is not None:
        norm_arr = _height_to_normal(height_map, strength=normal_strength)
        img_norm = _save_and_load_tex(norm_arr, f"tex_{name}_nrm", tmp_dir, is_normal=True)
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = img_norm
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 0.9
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_solid_mat(name: str, col: str, metallic: float = 0.1, roughness: float = 0.45):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_rgba(col)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def generate_materials(tmp_dir: str) -> dict:
    rng = np.random.default_rng(197405)

    # 1. Weathered Forged Cast-Iron Plinth & Diamond Plate (256x256)
    N = 256
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    cell_x = (xx % 32.0) - 16.0
    cell_y = (yy % 32.0) - 16.0
    tread_a = np.exp(-np.square((cell_x + cell_y) * 0.45)) * (np.abs(cell_x - cell_y) < 12.0)
    tread_b = np.exp(-np.square((cell_x - cell_y) * 0.45)) * (np.abs(cell_x + cell_y) < 12.0)
    checker = (((xx // 32.0) + (yy // 32.0)) % 2.0)
    tread = np.where(checker > 0.5, tread_a, tread_b)
    seam = np.maximum((yy % 64.0 < 2.0).astype(np.float32), (xx % 64.0 < 2.0).astype(np.float32))
    noise = rng.normal(0.0, 0.025, (N, N)).astype(np.float32)
    ir = np.clip(0.28 + 0.06 * tread - 0.07 * seam + noise, 0.0, 1.0)
    ig = np.clip(0.30 + 0.06 * tread - 0.07 * seam + noise, 0.0, 1.0)
    ib = np.clip(0.33 + 0.06 * tread - 0.07 * seam + noise * 0.8, 0.0, 1.0)
    alb_iron = np.stack([ir, ig, ib, np.ones_like(ir)], axis=-1).astype(np.float32)
    h_iron = 0.65 * tread - 0.55 * seam + noise * 0.5
    m_iron = _make_pbr_tex_mat("GostCastIron", alb_iron, h_iron, tmp_dir, metallic=0.52, roughness=0.46, normal_strength=2.2)

    # 2. 1974 Hammertone Olive Enamel Cabinet Steel (256x256)
    ox, oy = xx, yy
    p_seam_v = ((ox % 128.0) < 3.0).astype(np.float32)
    p_seam_h = ((oy % 128.0) < 3.0).astype(np.float32)
    rivet = (np.hypot((ox % 32.0) - 8.0, (oy % 128.0) - 10.0) < 2.3).astype(np.float32)
    rib = 0.5 + 0.5 * np.sin(ox * (2.0 * math.pi / 32.0))
    hammer = rng.normal(0.0, 0.022, (N, N)).astype(np.float32)
    edge_wear = np.maximum(p_seam_v, p_seam_h)
    ol_r = np.clip(0.38 + 0.04 * rib - 0.10 * edge_wear + 0.16 * rivet + hammer, 0.0, 1.0)
    ol_g = np.clip(0.48 + 0.04 * rib - 0.11 * edge_wear + 0.16 * rivet + hammer, 0.0, 1.0)
    ol_b = np.clip(0.36 + 0.03 * rib - 0.09 * edge_wear + 0.12 * rivet + hammer * 0.8, 0.0, 1.0)
    alb_olive = np.stack([ol_r, ol_g, ol_b, np.ones_like(ol_r)], axis=-1).astype(np.float32)
    h_olive = 0.20 * rib - 0.65 * edge_wear + 0.55 * rivet + hammer * 0.3
    m_olive = _make_pbr_tex_mat("GostOliveEnamel", alb_olive, h_olive, tmp_dir, metallic=0.22, roughness=0.44, normal_strength=2.0)

    # 3. GOST High-Voltage Chevron Hazard Strip (256x256)
    stripe = (((xx + yy) % 48.0) < 24.0).astype(np.float32)
    h_noise = rng.normal(0.0, 0.02, (N, N)).astype(np.float32)
    hr = np.clip(np.where(stripe > 0.5, 0.88, 0.11) + h_noise, 0.0, 1.0)
    hg = np.clip(np.where(stripe > 0.5, 0.64, 0.12) + h_noise, 0.0, 1.0)
    hb = np.clip(np.where(stripe > 0.5, 0.15, 0.14) + h_noise, 0.0, 1.0)
    alb_haz = np.stack([hr, hg, hb, np.ones_like(hr)], axis=-1).astype(np.float32)
    m_hazard = _make_pbr_tex_mat("GostHazard", alb_haz, None, tmp_dir, metallic=0.14, roughness=0.46)

    # 4. Side Industrial Ventilation Louvers + Inspection Door (256x256)
    lv_box = (xx > 30) & (xx < 226) & (yy > 34) & (yy < 222)
    slat_phase = ((yy - 40.0) % 18.0) / 18.0
    slat = lv_box & (slat_phase < 0.55)
    lv_r = np.full((N, N), 0.24, dtype=np.float32)
    lv_g = np.full((N, N), 0.30, dtype=np.float32)
    lv_b = np.full((N, N), 0.23, dtype=np.float32)
    lv_r[lv_box], lv_g[lv_box], lv_b[lv_box] = 0.18, 0.22, 0.19
    lv_r[slat], lv_g[slat], lv_b[slat] = 0.08, 0.10, 0.09
    # Metallic bezel around louver grill
    lv_rim = lv_box & ((xx < 38) | (xx > 218) | (yy < 42) | (yy > 214))
    lv_r[lv_rim], lv_g[lv_rim], lv_b[lv_rim] = 0.55, 0.52, 0.42
    lv_r = np.clip(lv_r + hammer, 0.0, 1.0)
    lv_g = np.clip(lv_g + hammer, 0.0, 1.0)
    lv_b = np.clip(lv_b + hammer, 0.0, 1.0)
    alb_louver = np.stack([lv_r, lv_g, lv_b, np.ones_like(lv_r)], axis=-1).astype(np.float32)
    h_louver = np.where(slat, -0.7, np.where(lv_rim, 0.5, 0.1))
    m_louver = _make_pbr_tex_mat("GostSideLouvers", alb_louver, h_louver, tmp_dir, metallic=0.38, roughness=0.46, normal_strength=2.6)

    # 5. Front Instrument Panel Fascia (512x256 PNG): 3 Soviet analog voltmeters + phosphor CRT + toggles
    PW, PH = 512, 256
    py, px = np.mgrid[0:PH, 0:PW].astype(np.float32)
    pr = np.full((PH, PW), 0.16, dtype=np.float32)
    pg = np.full((PH, PW), 0.20, dtype=np.float32)
    pb = np.full((PH, PW), 0.18, dtype=np.float32)
    # Recessed dark steel instrument plate & brass border
    border = (px < 12) | (px > PW - 12) | (py < 12) | (py > PH - 12)
    pr[border], pg[border], pb[border] = 0.72, 0.54, 0.24
    # Three upper round Soviet analog dial voltmeters
    for cx_m in (104.0, 256.0, 408.0):
        dy_m = py - 84.0
        dx_m = px - cx_m
        dist_m = np.hypot(dx_m, dy_m)
        bezel_m = (dist_m >= 38.0) & (dist_m <= 47.0)
        face_m = dist_m < 38.0
        pr[bezel_m], pg[bezel_m], pb[bezel_m] = 0.76, 0.58, 0.26
        pr[face_m], pg[face_m], pb[face_m] = 0.90, 0.87, 0.76
        ang_m = np.arctan2(-dy_m, dx_m)
        red_zone = (dist_m > 22.0) & (dist_m < 32.0) & (ang_m > 0.15) & (ang_m < 1.05)
        pr[red_zone], pg[red_zone], pb[red_zone] = 0.85, 0.18, 0.16
        # Black needle angled dynamically
        na = -0.35 + (cx_m / 512.0) * 1.15
        nd = np.abs(dx_m * math.sin(na) + dy_m * math.cos(na))
        needle = (nd < 2.2) & (dist_m < 33.0) & ((dx_m * math.cos(na) - dy_m * math.sin(na)) > -4.0)
        hub_m = dist_m < 6.0
        pr[needle | hub_m], pg[needle | hub_m], pb[needle | hub_m] = 0.10, 0.11, 0.12
    # Lower-center glowing green oscilloscope CRT screen
    crt_rim = (px >= 146) & (px <= 366) & (py >= 146) & (py <= 228)
    crt_in = (px >= 154) & (px <= 358) & (py >= 154) & (py <= 220)
    pr[crt_rim], pg[crt_rim], pb[crt_rim] = 0.22, 0.24, 0.25
    pr[crt_in], pg[crt_in], pb[crt_in] = 0.08, 0.36, 0.14
    wave_y = 187.0 + 18.0 * np.sin((px - 154.0) * 0.095) * np.cos((px - 154.0) * 0.025)
    wave_trace = crt_in & (np.abs(py - wave_y) < 3.2)
    pr[wave_trace], pg[wave_trace], pb[wave_trace] = 0.45, 0.98, 0.52
    # Left status pilot lamps (red / amber / green) + Right brass toggle bank
    for idx_l, (lx_p, col_l) in enumerate([(68.0, (0.92, 0.20, 0.16)), (106.0, (0.94, 0.72, 0.18)), (68.0, (0.24, 0.88, 0.38)), (106.0, (0.94, 0.72, 0.18))]):
        ly_p = 172.0 if idx_l < 2 else 208.0
        ld = np.hypot(px - lx_p, py - ly_p)
        rim_l = (ld >= 9.0) & (ld < 13.0)
        dot_l = ld < 9.0
        pr[rim_l], pg[rim_l], pb[rim_l] = 0.68, 0.52, 0.22
        pr[dot_l], pg[dot_l], pb[dot_l] = col_l[0], col_l[1], col_l[2]
    for tx_b in (392.0, 418.0, 444.0):
        for ty_b in (172.0, 206.0):
            tog = (np.abs(px - tx_b) < 7.0) & (np.abs(py - ty_b) < 10.0)
            pr[tog], pg[tog], pb[tog] = 0.78, 0.60, 0.28
    # Central yellow-black lightning triangle emblem
    tri_mask = (py >= 146) & (py <= 216) & (np.abs(px - 256.0) <= (py - 146.0) * 0.55)
    tri_in = (py >= 153) & (py <= 211) & (np.abs(px - 256.0) <= (py - 153.0) * 0.42)
    pr[tri_mask], pg[tri_mask], pb[tri_mask] = 0.12, 0.12, 0.12
    pr[tri_in], pg[tri_in], pb[tri_in] = 0.90, 0.68, 0.16
    alb_panel = np.stack([np.clip(pr, 0.0, 1.0), np.clip(pg, 0.0, 1.0), np.clip(pb, 0.0, 1.0), np.ones_like(pr)], axis=-1).astype(np.float32)
    m_panel = _make_pbr_tex_mat("GostPanelFront", alb_panel, None, tmp_dir, metallic=0.22, roughness=0.40, em_str=0.28)

    # 6. Indicator domes (small PNG albedo_texture prevents _polish_glb from boosting emission to white!)
    amber_arr = np.tile(np.array([0.96, 0.58, 0.14, 1.0], dtype=np.float32), (16, 16, 1))
    green_arr = np.tile(np.array([0.22, 0.88, 0.36, 1.0], dtype=np.float32), (16, 16, 1))
    m_ind_amber = _make_pbr_tex_mat("GostIndicatorAmber", amber_arr, None, tmp_dir, metallic=0.12, roughness=0.20, em_str=1.10)
    m_ind_green = _make_pbr_tex_mat("GostIndicatorGreen", green_arr, None, tmp_dir, metallic=0.12, roughness=0.20, em_str=1.15)

    return {
        "iron": m_iron,
        "olive": m_olive,
        "hazard": m_hazard,
        "louver": m_louver,
        "panel": m_panel,
        "copper": make_solid_mat("GostCopper", "#c26c34", metallic=0.86, roughness=0.28),
        "brass": make_solid_mat("GostBrass", "#c99c42", metallic=0.82, roughness=0.30),
        "ceramic": make_solid_mat("GostCeramic", "#5e2b1d", metallic=0.06, roughness=0.18),
        "red_handle": make_solid_mat("GostBakeliteRed", "#b81d18", metallic=0.08, roughness=0.22),
        "ind_amber": m_ind_amber,
        "ind_green": m_ind_green,
    }


def apply_box_uv(bm: bmesh.types.BMesh, scale: float = 0.36) -> None:
    uv_layer = bm.loops.layers.uv.get("UVMap")
    if uv_layer is None:
        uv_layer = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            v = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv_layer].uv = (v.x * scale, v.y * scale)
            elif ay >= ax:
                loop[uv_layer].uv = (v.x * scale, v.z * scale)
            else:
                loop[uv_layer].uv = (v.y * scale, v.z * scale)


def add_bm_obj(parts: list, name: str, bm: bmesh.types.BMesh, mat, uv_scale: float = 0.36, smooth: bool = False):
    bm.normal_update()
    if uv_scale > 0.0:
        apply_box_uv(bm, scale=uv_scale)
    else:
        if bm.loops.layers.uv.get("UVMap") is None:
            bm.loops.layers.uv.new("UVMap")
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    parts.append(obj)
    return obj


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel: float = 0.0, uv_scale: float = 0.36):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    if rot != (0.0, 0.0, 0.0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, "XYZ").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_bm_obj(parts, name, bm, mat, uv_scale=uv_scale, smooth=False)


def add_cyl(parts: list, name: str, loc, r1: float, r2: float, h: float, mat, segs: int = 12,
            rot=(0.0, 0.0, 0.0), smooth: bool = True, uv_scale: float = 0.36):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=h)
    if rot != (0.0, 0.0, 0.0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, "XYZ").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_bm_obj(parts, name, bm, mat, uv_scale=uv_scale, smooth=smooth and segs >= 10)


def add_uv_quad(parts: list, name: str, center, width: float, height: float, axis: str, mat):
    """Add planar UV-mapped [0..1] display/louver quad facing -Y (front) or +X/-X (sides)."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    hw, hh = width * 0.5, height * 0.5
    cx, cy, cz = center
    if axis == "-Y":
        pts = [(cx - hw, cy, cz - hh), (cx + hw, cy, cz - hh), (cx + hw, cy, cz + hh), (cx - hw, cy, cz + hh)]
    elif axis == "+X":
        pts = [(cx, cy - hw, cz - hh), (cx, cy + hw, cz - hh), (cx, cy + hw, cz + hh), (cx, cy - hw, cz + hh)]
    else:  # "-X"
        pts = [(cx, cy + hw, cz - hh), (cx, cy - hw, cz - hh), (cx, cy - hw, cz + hh), (cx, cy + hw, cz + hh)]
    vs = [bm.verts.new(p) for p in pts]
    face = bm.faces.new(vs)
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(face.loops, uvs):
        loop[uv_layer].uv = uv
    return add_bm_obj(parts, name, bm, mat, uv_scale=-1.0, smooth=False)


def build_model():
    clear_scene()
    tmp_dir = tempfile.mkdtemp(prefix="gost_brk_")
    mats = generate_materials(tmp_dir)
    p = []

    # 1. Stepped Cast-Iron Substation Plinth (5.4 x 5.4 x 0.56 m) + Front Entry Step
    add_box(p, "PlinthBase", (0.0, 0.0, 0.22), (5.40, 5.40, 0.44), mats["iron"], bevel=0.04, uv_scale=0.35)
    add_box(p, "PlinthHazard", (0.0, 0.0, 0.48), (5.05, 5.05, 0.14), mats["hazard"], bevel=0.02, uv_scale=0.55)
    add_box(p, "PlinthTop", (0.0, 0.0, 0.58), (4.80, 4.80, 0.12), mats["iron"], bevel=0.02, uv_scale=0.38)
    add_box(p, "FrontStep", (0.0, -2.55, 0.14), (2.75, 0.65, 0.28), mats["iron"], bevel=0.02)
    for sx in (-2.38, 2.38):
        for sy in (-2.38, 2.38):
            add_box(p, f"CornerPost_{sx}_{sy}", (sx, sy, 0.52), (0.42, 0.42, 0.68), mats["iron"], bevel=0.03)
            add_cyl(p, f"CornerBolt_{sx}_{sy}", (sx, sy, 0.90), 0.11, 0.11, 0.14, mats["brass"], segs=8)

    # 2. Main 1974 Olive-Enamel Switchgear Cabinet (slightly back +Y so giant switch juts forward -Y)
    cab_y = 0.22
    cab_w, cab_d, cab_h = 4.18, 2.82, 2.68
    add_box(p, "CabinetSkirt", (0.0, cab_y, 0.72), (cab_w + 0.16, cab_d + 0.16, 0.28), mats["iron"], bevel=0.02)
    add_box(p, "CabinetBody", (0.0, cab_y, 0.84 + cab_h * 0.5), (cab_w, cab_d, cab_h), mats["olive"], bevel=0.04, uv_scale=0.36)
    # Corner vertical steel corner braces & overhanging cornice cap
    for sx in (-cab_w * 0.48, cab_w * 0.48):
        for sy in (cab_y - cab_d * 0.48, cab_y + cab_d * 0.48):
            add_box(p, f"CornerTrim_{sx}_{sy}", (sx, sy, 0.84 + cab_h * 0.5), (0.20, 0.20, cab_h + 0.06), mats["iron"])
            add_cyl(p, f"LiftEye_{sx}_{sy}", (sx, sy, 3.82), 0.09, 0.09, 0.24, mats["brass"], segs=8)
    add_box(p, "CabinetRoofCap", (0.0, cab_y, 3.60), (cab_w + 0.26, cab_d + 0.26, 0.26), mats["iron"], bevel=0.03)
    add_box(p, "CabinetRoofHazard", (0.0, cab_y, 3.43), (cab_w + 0.10, cab_d + 0.10, 0.10), mats["hazard"], uv_scale=0.65)

    # 3. Camera-Facing (-Y) Soviet Instrument Panel Fascia (analog voltmeters, CRT & warning emblems)
    front_y = cab_y - cab_d * 0.5
    add_box(p, "FrontFrame", (0.0, front_y - 0.04, 1.98), (3.45, 0.10, 1.82), mats["iron"], bevel=0.02)
    add_uv_quad(p, "FrontInstruments", (0.0, front_y - 0.10, 1.98), 3.16, 1.56, "-Y", mats["panel"])
    add_box(p, "FrontBrassPlate", (0.0, front_y - 0.05, 3.06), (2.25, 0.08, 0.26), mats["brass"], bevel=0.01)

    # 4. Side Ventilation Louvers (+X & -X), Inspection Handwheel & Heavy Copper Conduit Pipes (+X)
    side_x = cab_w * 0.5
    add_uv_quad(p, "Louvers_PosX", (side_x + 0.02, cab_y + 0.18, 2.24), 1.92, 1.62, "+X", mats["louver"])
    add_uv_quad(p, "Louvers_NegX", (-side_x - 0.02, cab_y + 0.18, 2.24), 1.92, 1.62, "-X", mats["louver"])
    # Heavy circular inspection hatch + rotary handwheel on +X
    add_cyl(p, "SideHatch", (side_x + 0.05, cab_y - 0.55, 1.38), 0.42, 0.38, 0.10, mats["iron"], segs=14, rot=(0, math.pi * 0.5, 0))
    add_cyl(p, "SideWheel", (side_x + 0.16, cab_y - 0.55, 1.38), 0.28, 0.28, 0.06, mats["red_handle"], segs=14, rot=(0, math.pi * 0.5, 0))
    # 3 Heavy Vertical Copper Conduits anchored along +X flank down into plinth
    for bi, by in enumerate((-0.78, -0.34, 0.10)):
        add_box(p, f"ConduitClamp_{bi}", (side_x + 0.14, cab_y + by, 2.25), (0.28, 0.18, 0.14), mats["iron"])
        add_box(p, f"ConduitClampB_{bi}", (side_x + 0.14, cab_y + by, 1.15), (0.28, 0.18, 0.14), mats["iron"])
        add_cyl(p, f"CopperConduit_{bi}", (side_x + 0.20, cab_y + by, 1.92), 0.10, 0.10, 2.65, mats["copper"], segs=10)
        add_box(p, f"ConduitElbow_{bi}", (side_x + 0.08, cab_y + by, 3.24), (0.34, 0.16, 0.16), mats["brass"])

    # 5. Iconic Giant Analog Knife-Switch Assembly on Front (-Y, facing camera!)
    for side_x_s in (-1.12, 1.12):
        # Ceramic insulated pivot mount block + brass jaw cradle
        add_box(p, f"SwitchBlock_{side_x_s}", (side_x_s, front_y - 0.22, 1.24), (0.48, 0.42, 0.52), mats["ceramic"], bevel=0.03)
        add_box(p, f"SwitchJaw_{side_x_s}", (side_x_s, front_y - 0.36, 1.44), (0.30, 0.32, 0.40), mats["brass"], bevel=0.02)
        add_cyl(p, f"SwitchPin_{side_x_s}", (side_x_s, front_y - 0.38, 1.50), 0.11, 0.11, 0.40, mats["iron"], segs=10, rot=(0, math.pi * 0.5, 0))
        # Heavy copper knife blade reaching toward upper-front yoke
        add_box(p, f"KnifeBlade_{side_x_s}", (side_x_s, front_y - 0.52, 2.38), (0.14, 0.10, 1.10), mats["copper"], rot=(0.45, 0.0, 0.0))
        # Forged steel yoke lever extending outward (-Y) & upward toward giant red handle
        add_box(p, f"LeverArm_{side_x_s}", (side_x_s, front_y - 0.86, 2.02), (0.20, 1.72, 0.24), mats["iron"], rot=(-0.58, 0.0, 0.0), bevel=0.02)
    # Crossbar handle in glossy crimson bakelite with brass end-caps
    handle_y = front_y - 1.44
    handle_z = 2.48
    add_cyl(p, "CrimsonHandle", (0.0, handle_y, handle_z), 0.21, 0.21, 2.52, mats["red_handle"], segs=16, rot=(0, math.pi * 0.5, 0))
    for rx in (-1.30, -0.60, 0.60, 1.30):
        add_cyl(p, f"HandleRing_{rx}", (rx, handle_y, handle_z), 0.235, 0.235, 0.10, mats["brass"], segs=16, rot=(0, math.pi * 0.5, 0))

    # 6. Top High-Voltage Assembly: 3 Flared Multi-Skirt Porcelain Bushings, Copper Busbars & Domes
    for idx_b, bx in enumerate((-1.32, 0.0, 1.32)):
        by = cab_y + 0.08
        # Square cast-iron flange collar
        add_box(p, f"BushingFlange_{idx_b}", (bx, by, 3.78), (0.76, 0.76, 0.16), mats["iron"], bevel=0.02)
        # Central copper conductor rod
        add_cyl(p, f"BusShaft_{idx_b}", (bx, by, 4.35), 0.14, 0.14, 1.15, mats["copper"], segs=12)
        # 5 stacked glazed brown ceramic porcelain insulator petticoat discs
        for di in range(5):
            dz = 3.92 + di * 0.17
            r_disc = 0.34 - di * 0.022
            add_cyl(p, f"Skirt_{idx_b}_{di}", (bx, by, dz), r_disc, r_disc * 0.82, 0.10, mats["ceramic"], segs=14)
        # Brass top terminal clamp
        add_cyl(p, f"TermCap_{idx_b}", (bx, by, 4.80), 0.24, 0.20, 0.16, mats["brass"], segs=12)
        # Restrained colored indicator lamp dome (saturated amber/green glass, NOT white-out orb!)
        dome_mat = mats["ind_green"] if idx_b == 1 else mats["ind_amber"]
        add_cyl(p, f"GlassDome_{idx_b}", (bx, by, 4.98), 0.18, 0.13, 0.22, dome_mat, segs=12)
    # Horizontal copper busbars linking the 3 HV terminals
    add_cyl(p, "CrossBusA", (0.0, cab_y + 0.08, 4.78), 0.075, 0.075, 2.72, mats["copper"], segs=10, rot=(0, math.pi * 0.5, 0))
    add_cyl(p, "CrossBusB", (0.0, cab_y + 0.34, 4.78), 0.06, 0.06, 2.72, mats["brass"], segs=10, rot=(0, math.pi * 0.5, 0))
    # Vintage industrial brass alarm bell + bracket on rear top edge
    add_box(p, "BellBracket", (-1.55, cab_y - 1.05, 3.85), (0.34, 0.24, 0.36), mats["iron"])
    add_cyl(p, "AlarmBell", (-1.55, cab_y - 1.05, 4.12), 0.22, 0.12, 0.16, mats["brass"], segs=14)

    # Ground at Z=0
    bpy.context.view_layer.update()
    min_z = min((obj.matrix_world @ v.co).z for obj in p for v in obj.data.vertices)
    if abs(min_z) > 1e-4:
        for obj in p:
            obj.location.z -= min_z
        bpy.context.view_layer.update()

    # Join all parts cleanly onto unified UVMap
    bpy.ops.object.select_all(action="DESELECT")
    for obj in p:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = p[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = "GostAnalogBreaker"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    verts = len(joined.data.vertices)
    dims = tuple(round(float(x), 2) for x in joined.dimensions)

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    size_kb = os.path.getsize(OUT_GLB) / 1024.0
    print(f"GOST_BREAKER_GLB_OK {OUT_GLB} size={size_kb:.1f}KB verts={verts} dim=({dims[0]}x{dims[1]}x{dims[2]})")

    # Render isometric preview from exact game camera direction
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 960
    scene.render.resolution_y = 960
    scene.view_settings.view_transform = "Standard"

    if scene.world is None:
        scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = hex_rgba("#243028")
        bg.inputs["Strength"].default_value = 0.85

    cam_data = bpy.data.cameras.new("IsoCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 8.4
    cam_obj = bpy.data.objects.new("IsoCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector((7.8, -10.8, 12.0))
    direction = Vector((0.0, 0.0, 2.25)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    def _add_sun(name: str, loc, rot_deg, energy: float, col: str):
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = energy
        ld.color = hex_rgba(col)[:3]
        lo = bpy.data.objects.new(name, ld)
        scene.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = tuple(math.radians(a) for a in rot_deg)

    _add_sun("KeySun", (12.0, -14.0, 18.0), (42.0, 16.0, 28.0), 2.4, "#fff2db")
    _add_sun("FillSun", (-10.0, -8.0, 12.0), (55.0, -15.0, -48.0), 0.9, "#b8d2c4")

    os.makedirs(os.path.dirname(PREVIEW_PNG), exist_ok=True)
    scene.render.filepath = PREVIEW_PNG
    bpy.ops.render.render(write_still=True)
    print(f"GOST_BREAKER_PREVIEW_OK {PREVIEW_PNG}")


if __name__ == "__main__":
    build_model()
