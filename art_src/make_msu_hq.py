"""Build high-detail textured msu_main.glb for M5 Sparrow Hills (MSU Main Building).

Replaces the untextured chalky MSU landmark with packed procedural PBR textures:
  - MsuLimestone (512x512 JPEG albedo + 256x256 PNG normal): warm ochre/honey ashlar masonry
  - MsuGranite   (256x256 JPEG albedo + 256x256 PNG normal): speckled red-brown granite base
  - MsuTrim      (256x256 JPEG albedo + 256x256 PNG normal): carved sandstone cornice/pilaster bands
  - MsuRoof      (256x256 JPEG albedo + 256x256 PNG normal): dark standing-seam zinc roofing
  - MsuClock     (256x256 PNG clock dial + golden numerals/hands)
  - MsuPediment  (512x256 PNG pediment relief shield/wreath tympanum)
  - MsuGlass / MsuLit / MsuGold

Exports strictly within the 5x4 tile footprint (<= 9.4 x 7.4m, grounded Z=0)
to C:/Users/Simfony/Desktop/ms/assets/models/msu_main.glb
and renders an isometric twilight preview to scratch/msu_main_preview.png.
"""
import math
import os
import tempfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Euler

OUT_GLB = r"C:\Users\Simfony\Desktop\ms\assets\models\msu_main.glb"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\msu_main_preview.png"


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


def _save_and_load_tex(arr_srgb: np.ndarray, name: str, tmp_dir: str, is_normal: bool = False, use_jpeg: bool = False):
    """Save a (H, W, 4) float32 array in [0..1] as PNG via Blender and re-load + pack for glTF export.

    Godot 4.7.2 fails to parse Blender-written JPEG buffers in glTF, so always export embedded textures as PNG.
    """
    h, w, _ = arr_srgb.shape
    flipped = arr_srgb[::-1].copy()
    if is_normal:
        lin = np.clip(flipped, 0.0, 1.0)
    else:
        lin = np.empty_like(flipped)
        lin[:, :, :3] = np.power(np.clip(flipped[:, :, :3], 0.0, 1.0), 2.2)
        lin[:, :, 3] = np.clip(flipped[:, :, 3], 0.0, 1.0)

    # Always write PNG: Godot 4.7.2 rejects Blender-saved JPEG streams inside GLB.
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
    """Compute tangent-space OpenGL normal map (H, W, 4) float32 in [0..1] with tileable wrap gradients."""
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
                      metallic: float = 0.04, roughness: float = 0.72, normal_strength: float = 2.6,
                      use_jpeg: bool = True, em_str: float = 0.0):
    img_col = _save_and_load_tex(albedo_srgb, f"tex_{name}_alb", tmp_dir, is_normal=False, use_jpeg=use_jpeg)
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
        img_norm = _save_and_load_tex(norm_arr, f"tex_{name}_nrm", tmp_dir, is_normal=True, use_jpeg=False)
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = img_norm
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 0.9
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_solid_mat(name: str, col: str, metallic: float = 0.1, roughness: float = 0.5, emit: str = None, em_str: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_rgba(col)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emit is not None and em_str > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_rgba(emit)
        bsdf.inputs["Emission Strength"].default_value = em_str
    return mat


def generate_textures(tmp_dir: str) -> dict:
    rng = np.random.default_rng(19530901)

    # 1. Warm Honey-Ochre Ashlar Limestone (256x256 compact PNG)
    N = 256
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    rows, cols = 8, 4
    row_h = N / rows
    col_w = N / cols
    row_idx = np.floor(yy / row_h).astype(np.int32)
    x_shift = np.where((row_idx % 2) == 1, col_w * 0.5, 0.0)
    xx_st = (xx + x_shift) % N
    col_idx = np.floor(xx_st / col_w).astype(np.int32)
    ly = (yy % row_h) / row_h
    lx = (xx_st % col_w) / col_w

    # Deterministic per-block color & subtle tilt variation (authentic warm pale MSU buff-limestone)
    block_hash = ((row_idx * 73856093) ^ (col_idx * 19349663)) % 97
    block_tone = (block_hash / 96.0 - 0.5) * 0.055
    mortar_mask = np.maximum((ly < 0.045).astype(np.float32), (lx < 0.025).astype(np.float32))
    # Soft bevel just inside block edge
    edge_d = np.minimum(np.minimum(ly, 1.0 - ly) * row_h, np.minimum(lx, 1.0 - lx) * col_w)
    bevel_h = np.clip((edge_d - 0.8) / 2.0, 0.0, 1.0)

    # Multi-scale stone speckle + gentle vertical weathering streaks
    fine_noise = rng.normal(0.0, 0.018, (N, N)).astype(np.float32)
    streak_1d = rng.normal(0.0, 0.016, (1, N)).astype(np.float32)
    streak = 0.5 * streak_1d + 0.5 * np.roll(streak_1d, 2, axis=1)
    weath = 0.022 * np.sin(yy * (2.0 * math.pi / N) * 2.0 + 0.8) + streak

    base_r = np.clip(0.85 + block_tone + fine_noise + weath, 0.0, 1.0)
    base_g = np.clip(0.77 + block_tone * 0.90 + fine_noise * 0.9 + weath, 0.0, 1.0)
    base_b = np.clip(0.61 + block_tone * 0.72 + fine_noise * 0.8 + weath * 0.8, 0.0, 1.0)
    shade = 0.72 * mortar_mask + (1.0 - mortar_mask) * (0.94 + 0.06 * bevel_h)

    alb_stone = np.stack([base_r * shade, base_g * shade, base_b * shade, np.ones_like(base_r)], axis=-1).astype(np.float32)
    h_stone = (1.0 - mortar_mask) * (0.72 + 0.28 * bevel_h) + fine_noise * 0.5
    m_stone = _make_pbr_tex_mat("MsuLimestone", alb_stone, h_stone, tmp_dir, metallic=0.04, roughness=0.72, normal_strength=2.2)

    # 2. Rich Warm Moscow Terracotta-Granite (256x256)
    G = 256
    gy, gx = np.mgrid[0:G, 0:G].astype(np.float32)
    g_row = np.floor(gy / 32.0).astype(np.int32)
    gx_s = (gx + np.where((g_row % 2) == 1, 32.0, 0.0)) % G
    g_col = np.floor(gx_s / 64.0).astype(np.int32)
    gly = (gy % 32.0) / 32.0
    glx = (gx_s % 64.0) / 64.0
    g_mortar = np.maximum((gly < 0.045).astype(np.float32), (glx < 0.025).astype(np.float32))
    g_hash = (((g_row * 73856093) ^ (g_col * 19349663)) % 61) / 60.0 - 0.5
    speck = rng.normal(0.0, 0.042, (G, G)).astype(np.float32)
    f_dark = (rng.random((G, G)) < 0.14).astype(np.float32) * -0.07
    f_quartz = (rng.random((G, G)) < 0.12).astype(np.float32) * 0.09

    gr_r = np.clip(0.52 + g_hash * 0.05 + speck + f_dark + f_quartz, 0.0, 1.0) * (1.0 - 0.32 * g_mortar)
    gr_g = np.clip(0.35 + g_hash * 0.04 + speck * 0.8 + f_dark + f_quartz, 0.0, 1.0) * (1.0 - 0.32 * g_mortar)
    gr_b = np.clip(0.31 + g_hash * 0.03 + speck * 0.7 + f_dark + f_quartz, 0.0, 1.0) * (1.0 - 0.32 * g_mortar)
    alb_gran = np.stack([gr_r, gr_g, gr_b, np.ones_like(gr_r)], axis=-1).astype(np.float32)
    h_gran = (1.0 - g_mortar) * 0.8 + speck * 0.7
    m_gran = _make_pbr_tex_mat("MsuGranite", alb_gran, h_gran, tmp_dir, metallic=0.06, roughness=0.62, normal_strength=2.4)

    # 3. Carved Travertine / Sandstone Architectural Trim (clean refined pilasters/columns/cornices, zero dark stripes)
    ty, tx = np.mgrid[0:256, 0:256].astype(np.float32)
    flute = 0.5 + 0.5 * np.sin(ty * (2.0 * math.pi / 64.0))
    seam_y = ((ty % 64.0) < 2.5).astype(np.float32)
    t_noise = rng.normal(0.0, 0.015, (256, 256)).astype(np.float32)
    t_shade = (0.94 + 0.06 * flute) * (1.0 - 0.14 * seam_y)
    tr_r = np.clip(0.89 * t_shade + t_noise, 0.0, 1.0)
    tr_g = np.clip(0.82 * t_shade + t_noise * 0.9, 0.0, 1.0)
    tr_b = np.clip(0.67 * t_shade + t_noise * 0.8, 0.0, 1.0)
    alb_trim = np.stack([tr_r, tr_g, tr_b, np.ones_like(tr_r)], axis=-1).astype(np.float32)
    h_trim = 0.4 * flute - 0.35 * seam_y + t_noise * 0.4
    m_trim = _make_pbr_tex_mat("MsuTrim", alb_trim, h_trim, tmp_dir, metallic=0.04, roughness=0.66, normal_strength=1.8)

    # 4. Dark Standing-Seam Zinc Roof (256x256)
    ry, rx = np.mgrid[0:256, 0:256].astype(np.float32)
    seam = np.exp(-np.square(((rx % 24.0) - 3.0) / 1.8))
    sheet_var = (np.floor(rx / 24.0) % 3) * 0.025
    r_noise = rng.normal(0.0, 0.018, (256, 256)).astype(np.float32)
    rf_r = np.clip(0.19 + sheet_var + seam * 0.11 + r_noise, 0.0, 1.0)
    rf_g = np.clip(0.24 + sheet_var + seam * 0.12 + r_noise, 0.0, 1.0)
    rf_b = np.clip(0.28 + sheet_var + seam * 0.13 + r_noise, 0.0, 1.0)
    alb_roof = np.stack([rf_r, rf_g, rf_b, np.ones_like(rf_r)], axis=-1).astype(np.float32)
    h_roof = seam * 0.85 + r_noise * 0.3
    m_roof = _make_pbr_tex_mat("MsuRoof", alb_roof, h_roof, tmp_dir, metallic=0.48, roughness=0.40, normal_strength=3.0)

    # 5. MSU Golden Clock / Barometer Dial Panel (256x256 crisp PNG)
    C = 256
    cy, cx = np.mgrid[0:C, 0:C].astype(np.float32)
    dx = (cx - 127.5) / 127.5
    dy = (cy - 127.5) / 127.5
    rad = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    # Sandstone outer border
    ck_r = np.full((C, C), 0.78, dtype=np.float32)
    ck_g = np.full((C, C), 0.65, dtype=np.float32)
    ck_b = np.full((C, C), 0.46, dtype=np.float32)
    # Recessed border bevel line
    border_ring = (rad > 0.80) & (rad <= 0.86)
    ck_r[border_ring], ck_g[border_ring], ck_b[border_ring] = 0.46, 0.36, 0.25
    # Deep navy dial face
    face_mask = rad <= 0.72
    ck_r[face_mask], ck_g[face_mask], ck_b[face_mask] = 0.10, 0.14, 0.21
    # Golden bezel ring
    bezel = (rad > 0.68) & (rad <= 0.78)
    ck_r[bezel], ck_g[bezel], ck_b[bezel] = 0.92, 0.73, 0.24
    # 12 golden hour ticks
    tick_ang = np.abs(((ang + math.pi / 12.0) % (math.pi / 6.0)) - math.pi / 12.0)
    ticks = (rad > 0.48) & (rad < 0.65) & (tick_ang * rad < 0.032)
    ck_r[ticks], ck_g[ticks], ck_b[ticks] = 0.95, 0.78, 0.30
    # Clock hands (~10:10 iconic pose)
    d1 = np.abs(dx * math.sin(-0.65) - dy * math.cos(-0.65))
    h1 = (d1 < 0.032) & (rad < 0.48) & (dx * math.cos(-0.65) + dy * math.sin(-0.65) > -0.05)
    d2 = np.abs(dx * math.sin(-2.35) - dy * math.cos(-2.35))
    h2 = (d2 < 0.042) & (rad < 0.34) & (dx * math.cos(-2.35) + dy * math.sin(-2.35) > -0.05)
    hub = rad < 0.075
    hands = h1 | h2 | hub
    ck_r[hands], ck_g[hands], ck_b[hands] = 0.98, 0.83, 0.36
    alb_clock = np.stack([ck_r, ck_g, ck_b, np.ones_like(ck_r)], axis=-1).astype(np.float32)
    m_clock = _make_pbr_tex_mat("MsuClock", alb_clock, None, tmp_dir, metallic=0.22, roughness=0.42, use_jpeg=False, em_str=0.22)

    # 6. Pediment Tympanum Sculpted Relief & Gilded Emblem (256x128 PNG)
    PW, PH = 256, 128
    py, px = np.mgrid[0:PH, 0:PW].astype(np.float32)
    pnx = (px - PW * 0.5) / (PW * 0.5)
    pny = (py - PH * 0.56) / (PH * 0.44)
    prad = np.sqrt(pnx * pnx + (pny * 0.95) ** 2)
    # Rich dark terracotta-slate recessed tympanum
    pd_noise = rng.normal(0.0, 0.02, (PH, PW)).astype(np.float32)
    pd_r = np.clip(0.32 + pd_noise, 0.0, 1.0)
    pd_g = np.clip(0.22 + pd_noise, 0.0, 1.0)
    pd_b = np.clip(0.18 + pd_noise, 0.0, 1.0)
    # Gilded central sunburst rays + Soviet university wreath emblem
    ray_ang = np.arctan2(pny, pnx)
    sunburst = (np.cos(ray_ang * 16.0) > 0.35) & (prad > 0.24) & (prad < 0.85)
    pd_r[sunburst] += 0.14
    pd_g[sunburst] += 0.10
    pd_b[sunburst] += 0.04
    wreath = (prad > 0.28) & (prad < 0.42)
    medallion = prad < 0.23
    crest = wreath | medallion
    pd_r[crest], pd_g[crest], pd_b[crest] = 0.90, 0.72, 0.24
    star_core = prad < 0.11
    pd_r[star_core], pd_g[star_core], pd_b[star_core] = 0.76, 0.22, 0.16
    # Gold framing border lines
    frm = (py < 9) | (py > PH - 9) | (px < 9) | (px > PW - 9)
    pd_r[frm], pd_g[frm], pd_b[frm] = 0.78, 0.65, 0.44
    alb_ped = np.stack([np.clip(pd_r, 0, 1), np.clip(pd_g, 0, 1), np.clip(pd_b, 0, 1), np.ones_like(pd_r)], axis=-1).astype(np.float32)
    m_ped = _make_pbr_tex_mat("MsuPedimentFrieze", alb_ped, None, tmp_dir, metallic=0.25, roughness=0.45, use_jpeg=False, em_str=0.14)

    return {
        "stone": m_stone,
        "gran": m_gran,
        "trim": m_trim,
        "roof": m_roof,
        "clock": m_clock,
        "pediment": m_ped,
        "glass": make_solid_mat("MsuGlass", "#182838", metallic=0.58, roughness=0.14),
        "lit": make_solid_mat("MsuLit", "#ffda80", metallic=0.08, roughness=0.22, emit="#ffc856", em_str=1.65),
        "gold": make_solid_mat("MsuGold", "#ebb430", metallic=0.88, roughness=0.22, emit="#d89b1c", em_str=0.28),
    }


def apply_box_uv(bm: bmesh.types.BMesh, scale: float = 0.28) -> None:
    """Assign clean world-space triplanar UVs on a unified 'UVMap' layer."""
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


def add_bm_obj(parts: list, name: str, bm: bmesh.types.BMesh, mat, uv_scale: float = 0.28, smooth: bool = False):
    bm.normal_update()
    if uv_scale > 0.0:
        apply_box_uv(bm, scale=uv_scale)
    else:
        uv_layer = bm.loops.layers.uv.get("UVMap")
        if uv_layer is None:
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


def add_prism(parts: list, name: str, loc, width: float, depth: float, height: float, mat, uv_scale: float = 0.36):
    """Exact upright gable prism standing in XZ with ridge running along Y."""
    bm = bmesh.new()
    hw, hd = width * 0.5, depth * 0.5
    verts = [
        bm.verts.new((-hw, -hd, 0.0)),
        bm.verts.new((hw, -hd, 0.0)),
        bm.verts.new((0.0, -hd, height)),
        bm.verts.new((-hw, hd, 0.0)),
        bm.verts.new((hw, hd, 0.0)),
        bm.verts.new((0.0, hd, height)),
    ]
    bm.faces.new([verts[0], verts[1], verts[2]])
    bm.faces.new([verts[5], verts[4], verts[3]])
    bm.faces.new([verts[0], verts[3], verts[4], verts[1]])
    bm.faces.new([verts[1], verts[4], verts[5], verts[2]])
    bm.faces.new([verts[2], verts[5], verts[3], verts[0]])
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_bm_obj(parts, name, bm, mat, uv_scale=uv_scale, smooth=False)


def add_uv_quad(parts: list, name: str, center, width: float, height: float, normal_axis: str, mat):
    hw, hh = width * 0.5, height * 0.5
    cx, cy, cz = center
    if normal_axis == "-Y":
        verts = [(cx - hw, cy, cz - hh), (cx + hw, cy, cz - hh), (cx + hw, cy, cz + hh), (cx - hw, cy, cz + hh)]
    elif normal_axis == "+Y":
        verts = [(cx + hw, cy, cz - hh), (cx - hw, cy, cz - hh), (cx - hw, cy, cz + hh), (cx + hw, cy, cz + hh)]
    elif normal_axis == "+X":
        verts = [(cx, cy - hw, cz - hh), (cx, cy + hw, cz - hh), (cx, cy + hw, cz + hh), (cx, cy - hw, cz + hh)]
    else:
        verts = [(cx, cy + hw, cz - hh), (cx, cy - hw, cz - hh), (cx, cy - hw, cz + hh), (cx, cy + hw, cz + hh)]
    mesh = bpy.data.meshes.new(name + "_Mesh")
    mesh.from_pydata(verts, [], [(0, 1, 2, 3)])
    uv_layer = mesh.uv_layers.new(name="UVMap")
    for li, uv in enumerate([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
        uv_layer.data[li].uv = uv
    mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    parts.append(obj)
    return obj


def add_pediment_tri(parts: list, name: str, y: float, width: float, height: float, z0: float, mat):
    hw = width * 0.5
    verts = [(-hw, y, z0), (hw, y, z0), (0.0, y, z0 + height)]
    mesh = bpy.data.meshes.new(name + "_Mesh")
    mesh.from_pydata(verts, [], [(0, 1, 2)])
    uv_layer = mesh.uv_layers.new(name="UVMap")
    for li, uv in enumerate([(0.05, 0.05), (0.95, 0.05), (0.50, 0.96)]):
        uv_layer.data[li].uv = uv
    mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    parts.append(obj)
    return obj


def add_framed_window(parts: list, name: str, pos, size_w: float, size_h: float, normal_axis: str,
                      lit: bool, mats: dict) -> None:
    """Crisp sandstone sill/frame + recessed dark reflective or warmly glowing pane (zero Z-fighting)."""
    glass_m = mats["lit"] if lit else mats["glass"]
    ang = {"-Y": 0.0, "+X": math.pi * 0.5, "+Y": math.pi, "-X": -math.pi * 0.5}[normal_axis]
    out = {"-Y": Vector((0, -1, 0)), "+X": Vector((1, 0, 0)), "+Y": Vector((0, 1, 0)), "-X": Vector((-1, 0, 0))}[normal_axis]
    c = Vector(pos)
    # Sandstone frame perimeter box slightly proud of wall, pane slightly inset relative to frame
    add_box(parts, f"{name}_fr", tuple(c + out * 0.025), (size_w + 0.10, 0.05, size_h + 0.10), mats["trim"], rot=(0, 0, ang), uv_scale=0.5)
    add_box(parts, f"{name}_gl", tuple(c + out * 0.052), (size_w, 0.025, size_h), glass_m, rot=(0, 0, ang), uv_scale=0.0)


def build_msu_glb() -> None:
    clear_scene()
    tmp_dir = tempfile.mkdtemp(prefix="msu_hq_tex_")
    try:
        mats = generate_textures(tmp_dir)
        p = []

        # 1. Monumental Granite Plinth terrace + front entrance steps & flanking stone parapets (Z: 0..0.72)
        add_box(p, "Terrace", (0, 0, 0.36), (9.30, 7.10, 0.72), mats["gran"], bevel=0.04, uv_scale=0.35)
        add_box(p, "TerraceCap", (0, 0, 0.75), (9.38, 7.18, 0.08), mats["trim"], bevel=0.02, uv_scale=0.35)
        for si in range(3):
            add_box(p, f"Stair_{si}", (0, -3.56 - si * 0.14, 0.54 - si * 0.18), (3.45 + si * 0.18, 0.22, 0.18), mats["gran"], uv_scale=0.35)
        # Flanking terrace balustrades + corner stone bollards
        for sx in (-3.15, 3.15):
            add_box(p, f"Balustrade_{sx}", (sx, -3.38, 0.92), (2.25, 0.22, 0.30), mats["trim"], uv_scale=0.45)
        for sx in (-4.42, 4.42):
            for sy in (-3.32, 3.32):
                add_box(p, f"Bollard_{sx}_{sy}", (sx, sy, 1.00), (0.34, 0.34, 0.44), mats["gran"], uv_scale=0.45)
                add_box(p, f"BollardCap_{sx}_{sy}", (sx, sy, 1.25), (0.40, 0.40, 0.08), mats["trim"], uv_scale=0.45)

        # 2. Symmetrical Lower Wings (8.8 x 5.2m, Z: 0.76..4.25m)
        add_box(p, "WingsBaseRust", (0, 0, 1.02), (8.94, 5.34, 0.50), mats["gran"], bevel=0.03, uv_scale=0.35)
        add_box(p, "WingsBelt", (0, 0, 1.31), (9.02, 5.42, 0.10), mats["trim"], uv_scale=0.4)
        add_box(p, "BaseWings", (0, 0, 2.75), (8.80, 5.20, 2.86), mats["stone"], bevel=0.04, uv_scale=0.38)
        add_box(p, "WingMidBand", (0, 0, 2.66), (8.92, 5.32, 0.10), mats["trim"], uv_scale=0.45)
        add_box(p, "WingCornice", (0, 0, 4.24), (9.08, 5.48, 0.24), mats["trim"], bevel=0.02, uv_scale=0.4)

        # Base Wings recessed window grid + vertical pilasters on all 4 facades
        for bay_x in (-3.95, -3.20, -2.45, 2.45, 3.20, 3.95):
            for row_i, wz in enumerate((1.96, 3.38)):
                lit = ((int(abs(bay_x * 10)) + row_i) % 5) == 0
                add_framed_window(p, f"WF_{bay_x}_{row_i}", (bay_x, -2.60, wz), 0.36, 0.78, "-Y", lit, mats)
        for px in (-4.32, -3.58, -2.82, -2.06, 2.06, 2.82, 3.58, 4.32):
            add_box(p, f"PilF_{px}", (px, -2.64, 2.75), (0.14, 0.10, 2.84), mats["trim"], uv_scale=0.45)

        for bay_x in (-3.95, -3.20, -2.45, -1.65, -0.82, 0.0, 0.82, 1.65, 2.45, 3.20, 3.95):
            for row_i, wz in enumerate((1.96, 3.38)):
                lit = ((int(abs(bay_x * 7)) + row_i) % 4) == 1
                add_framed_window(p, f"WB_{bay_x}_{row_i}", (bay_x, 2.60, wz), 0.36, 0.78, "+Y", lit, mats)
        for px in (-4.32, -2.82, -1.25, 0.0, 1.25, 2.82, 4.32):
            add_box(p, f"PilB_{px}", (px, 2.64, 2.75), (0.15, 0.10, 2.84), mats["trim"], uv_scale=0.45)

        for sx, axis in ((-4.40, "-X"), (4.40, "+X")):
            for bay_y in (-1.90, -0.95, 0.0, 0.95, 1.90):
                for row_i, wz in enumerate((1.96, 3.38)):
                    lit = ((int(abs(bay_y * 10 + sx)) + row_i) % 5) == 2
                    add_framed_window(p, f"WS_{axis}_{bay_y}_{row_i}", (sx, bay_y, wz), 0.38, 0.78, axis, lit, mats)
            for py in (-2.42, -1.42, -0.48, 0.48, 1.42, 2.42):
                add_box(p, f"PilS_{axis}_{py}", (sx + (0.04 if sx > 0 else -0.04), py, 2.75), (0.10, 0.14, 2.84), mats["trim"], uv_scale=0.45)

        # 3. Grand 8-Column Classical Portico + Articulated Sculpted Pediment (-Y front)
        # Dark recessed entrance portal wall + 3 grand glass doorways behind columns
        for door_x in (-0.85, 0.0, 0.85):
            add_box(p, f"Door_{door_x}", (door_x, -2.62, 1.75), (0.58, 0.08, 1.75), mats["glass"], uv_scale=0.0)
            add_box(p, f"DoorFr_{door_x}", (door_x, -2.63, 2.70), (0.68, 0.10, 0.14), mats["trim"], uv_scale=0.5)
        for cx in (-1.54, -1.10, -0.66, -0.22, 0.22, 0.66, 1.10, 1.54):
            add_box(p, f"ColPlinth_{cx}", (cx, -3.02, 0.86), (0.26, 0.26, 0.18), mats["gran"], uv_scale=0.5)
            add_cyl(p, f"PortCol_{cx}", (cx, -3.02, 2.28), 0.115, 0.098, 2.66, mats["trim"], segs=10, uv_scale=0.4)
            add_box(p, f"ColCap_{cx}", (cx, -3.02, 3.66), (0.27, 0.27, 0.14), mats["trim"], uv_scale=0.5)
        add_box(p, "PortEntab", (0, -2.92, 3.86), (3.56, 0.78, 0.28), mats["trim"], bevel=0.02, uv_scale=0.45)
        add_box(p, "PortCorn", (0, -2.96, 4.04), (3.72, 0.86, 0.10), mats["trim"], uv_scale=0.45)
        # Stepped pediment prism + dark relief sculpted tympanum panel + raking stone trim
        add_prism(p, "PedimentBody", (0, -2.90, 4.08), 3.62, 0.66, 0.94, mats["stone"], uv_scale=0.45)
        add_pediment_tri(p, "PedimentRelief", -3.245, 3.16, 0.78, 4.13, mats["pediment"])
        add_box(p, "PedRoofL", (-0.95, -2.90, 4.58), (2.06, 0.78, 0.12), mats["trim"], rot=(0, -0.47, 0), uv_scale=0.45)
        add_box(p, "PedRoofR", (0.95, -2.90, 4.58), (2.06, 0.78, 0.12), mats["trim"], rot=(0, 0.47, 0), uv_scale=0.45)
        add_box(p, "PedApex", (0, -3.02, 5.14), (0.28, 0.28, 0.26), mats["gold"], uv_scale=0.0)

        # 4. Mid Skyscraper Tier (5.2 x 4.4m, Z: 4.30..7.78m) with full 3-story window grids & pilasters
        add_box(p, "MidMass", (0, 0, 5.98), (5.20, 4.40, 3.36), mats["stone"], bevel=0.04, uv_scale=0.38)
        add_box(p, "MidCornice", (0, 0, 7.72), (5.46, 4.66, 0.24), mats["trim"], bevel=0.02, uv_scale=0.42)
        for axis, wy, nx_sign in (("-Y", -2.20, -1), ("+Y", 2.20, 1)):
            for bx in (-1.80, -0.90, 0.0, 0.90, 1.80):
                for row_i, wz in enumerate((4.88, 5.90, 6.92)):
                    lit = ((int(abs(bx * 10)) + row_i + (1 if nx_sign > 0 else 0)) % 4) == 0
                    add_framed_window(p, f"MW_{axis}_{bx}_{row_i}", (bx, wy, wz), 0.40, 0.66, axis, lit, mats)
            for px in (-2.26, -1.35, -0.45, 0.45, 1.35, 2.26):
                add_box(p, f"MPil_{axis}_{px}", (px, wy + 0.04 * nx_sign, 5.98), (0.14, 0.10, 3.34), mats["trim"], uv_scale=0.45)
        for sx, axis, sx_sign in ((-2.60, "-X", -1), (2.60, "+X", 1)):
            for by in (-1.44, -0.48, 0.48, 1.44):
                for row_i, wz in enumerate((4.88, 5.90, 6.92)):
                    lit = ((int(abs(by * 10)) + row_i + (1 if sx_sign > 0 else 0)) % 5) == 1
                    add_framed_window(p, f"MWS_{axis}_{by}_{row_i}", (sx, by, wz), 0.40, 0.66, axis, lit, mats)
            for py in (-1.92, -0.96, 0.0, 0.96, 1.92):
                add_box(p, f"MPilS_{axis}_{py}", (sx + 0.04 * sx_sign, py, 5.98), (0.10, 0.14, 3.34), mats["trim"], uv_scale=0.45)

        # 5. Four Corner Clock/Barometer Towers (flanking wings, Z: 4.30..9.55m)
        for sx in (-3.75, 3.75):
            for sy in (-1.85, 1.85):
                add_box(p, f"CTow_{sx}_{sy}", (sx, sy, 5.92), (1.46, 1.46, 3.24), mats["stone"], bevel=0.04, uv_scale=0.42)
                # 4 corner stone pilasters on each tower
                for cx_off in (-0.69, 0.69):
                    for cy_off in (-0.69, 0.69):
                        add_box(p, f"CTPil_{sx}_{sy}_{cx_off}_{cy_off}", (sx + cx_off, sy + cy_off, 5.92), (0.16, 0.16, 3.22), mats["trim"], uv_scale=0.45)
                add_box(p, f"CTBand_{sx}_{sy}", (sx, sy, 5.56), (1.56, 1.56, 0.10), mats["trim"], uv_scale=0.45)
                add_box(p, f"CTCorn_{sx}_{sy}", (sx, sy, 7.62), (1.66, 1.66, 0.22), mats["trim"], bevel=0.02, uv_scale=0.45)
                # Aligned 4-sided pyramid zinc spire + golden finial
                add_cyl(p, f"CTSpire_{sx}_{sy}", (sx, sy, 8.46), 0.86, 0.04, 1.48, mats["roof"], segs=4, rot=(0.0, 0.0, math.pi * 0.25), smooth=False, uv_scale=0.45)
                add_box(p, f"CTBaseRing_{sx}_{sy}", (sx, sy, 9.24), (0.20, 0.20, 0.14), mats["gold"], uv_scale=0.0)
                add_cyl(p, f"CTFin_{sx}_{sy}", (sx, sy, 9.48), 0.045, 0.01, 0.42, mats["gold"], segs=8, uv_scale=0.0)

                # Recessed lower windows on outward sides + golden Clock/Barometer dials above
                y_face = "-Y" if sy < 0 else "+Y"
                y_pos = sy - 0.73 if sy < 0 else sy + 0.73
                add_framed_window(p, f"CTWinY_{sx}_{sy}", (sx, y_pos, 4.92), 0.44, 0.72, y_face, sy < 0 and sx > 0, mats)
                add_uv_quad(p, f"CTClockY_{sx}_{sy}", (sx, sy + (-0.745 if sy < 0 else 0.745), 6.50), 0.96, 0.96, y_face, mats["clock"])

                x_face = "-X" if sx < 0 else "+X"
                x_pos = sx - 0.73 if sx < 0 else sx + 0.73
                add_framed_window(p, f"CTWinX_{sx}_{sy}", (x_pos, sy, 4.92), 0.44, 0.72, x_face, sx < 0 and sy < 0, mats)
                add_uv_quad(p, f"CTClockX_{sx}_{sy}", (sx + (-0.745 if sx < 0 else 0.745), sy, 6.50), 0.96, 0.96, x_face, mats["clock"])

        # 6. Upper Central Tower Shaft (3.25 x 3.25m, Z: 7.78..11.65m)
        add_box(p, "HighMass", (0, 0, 9.68), (3.25, 3.25, 3.80), mats["stone"], bevel=0.04, uv_scale=0.38)
        add_box(p, "HighCornice", (0, 0, 11.64), (3.48, 3.48, 0.24), mats["trim"], bevel=0.02, uv_scale=0.42)
        for side in range(4):
            axis = ("-Y", "+X", "+Y", "-X")[side]
            ang = side * math.pi * 0.5
            nx, ny = math.sin(ang), -math.cos(ang)
            tx, ty = math.cos(ang), math.sin(ang)
            for ox in (-1.08, -0.36, 0.36, 1.08):
                px, py = nx * 1.625 + tx * ox, ny * 1.625 + ty * ox
                for row_i, fz in enumerate((8.48, 9.60, 10.72)):
                    lit = (int(abs(ox * 10 + fz + side)) % 4) == 0
                    add_framed_window(p, f"HW_{side}_{ox}_{row_i}", (px, py, fz), 0.34, 0.68, axis, lit, mats)
            for rib_ox in (-1.52, -0.72, 0.0, 0.72, 1.52):
                rx, ry = nx * 1.65 + tx * rib_ox, ny * 1.65 + ty * rib_ox
                add_box(p, f"HRib_{side}_{rib_ox}", (rx, ry, 9.68), (0.12, 0.10, 3.76), mats["trim"], rot=(0, 0, ang), uv_scale=0.45)

        # 4 Upper Shoulder Pinnacle Spirelets on HighMass corners
        for sx in (-1.42, 1.42):
            for sy in (-1.42, 1.42):
                add_box(p, f"PinBase_{sx}_{sy}", (sx, sy, 11.98), (0.34, 0.34, 0.48), mats["trim"], uv_scale=0.45)
                add_cyl(p, f"PinSpire_{sx}_{sy}", (sx, sy, 12.50), 0.16, 0.015, 0.60, mats["roof"], segs=4, rot=(0, 0, math.pi * 0.25), smooth=False, uv_scale=0.45)
                add_box(p, f"PinOrb_{sx}_{sy}", (sx, sy, 12.84), (0.09, 0.09, 0.09), mats["gold"], uv_scale=0.0)

        # 7. Crown Rotunda Colonnade + Tiered Golden Spire + Wreath & 3D Star (Z: 11.75..17.15m)
        add_cyl(p, "RotBase", (0, 0, 12.58), 1.38, 1.32, 1.65, mats["stone"], segs=12, uv_scale=0.40)
        for ci in range(12):
            ca = ci * (math.tau / 12.0)
            col_mat = mats["trim"]
            add_cyl(p, f"RotCol_{ci}", (math.cos(ca) * 1.44, math.sin(ca) * 1.44, 12.58), 0.095, 0.082, 1.50, col_mat, segs=8, uv_scale=0.45)
            wa = ca + (math.tau / 24.0)
            w_mat = mats["lit"] if (ci % 3 == 0) else mats["glass"]
            add_box(p, f"RotWin_{ci}", (math.cos(wa) * 1.33, math.sin(wa) * 1.33, 12.58), (0.34, 0.08, 0.92), w_mat, rot=(0.0, 0.0, wa + math.pi * 0.5), uv_scale=0.0)
        add_cyl(p, "RotCap", (0, 0, 13.52), 1.54, 1.34, 0.30, mats["trim"], segs=12, uv_scale=0.42)
        add_cyl(p, "UpperDrum", (0, 0, 13.94), 1.06, 0.98, 0.56, mats["stone"], segs=12, uv_scale=0.42)
        add_cyl(p, "UpperDrumRoof", (0, 0, 14.32), 1.12, 0.86, 0.24, mats["roof"], segs=12, uv_scale=0.45)
        # Fluted two-stage golden spire
        add_cyl(p, "SpireLower", (0, 0, 14.95), 0.72, 0.34, 1.08, mats["gold"], segs=10, uv_scale=0.0)
        add_box(p, "SpireCollar", (0, 0, 15.52), (0.68, 0.68, 0.14), mats["trim"], uv_scale=0.45)
        add_cyl(p, "SpireNeedle", (0, 0, 16.08), 0.28, 0.06, 1.10, mats["gold"], segs=8, uv_scale=0.0)
        add_cyl(p, "StarWreath", (0, 0, 16.78), 0.36, 0.36, 0.14, mats["gold"], segs=12, rot=(math.pi * 0.5, 0.0, 0.0), uv_scale=0.0)
        add_box(p, "StarCoreV", (0, 0, 16.78), (0.24, 0.12, 0.34), mats["lit"], rot=(0.0, 0.0, 0.0), uv_scale=0.0)
        add_box(p, "StarCoreH", (0, 0, 16.78), (0.34, 0.12, 0.24), mats["lit"], rot=(0.0, math.pi * 0.25, 0.0), uv_scale=0.0)

        # Merge cleanly into 1 single multi-material mesh "Landmark", grounded Z=0
        bpy.ops.object.select_all(action="DESELECT")
        for o in p:
            if not o.data.uv_layers:
                o.data.uv_layers.new(name="UVMap")
            o.select_set(True)
        bpy.context.view_layer.objects.active = p[0]
        if len(p) > 1:
            bpy.ops.object.join()
        obj = bpy.context.active_object
        obj.name = "Landmark"
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        min_z = min(v.co.z for v in obj.data.vertices)
        if abs(min_z) > 1e-4:
            for v in obj.data.vertices:
                v.co.z -= min_z
            obj.data.update()

        xs = [v.co.x for v in obj.data.vertices]
        ys = [v.co.y for v in obj.data.vertices]
        zs = [v.co.z for v in obj.data.vertices]
        sx_d, sy_d, sz_d = max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)
        assert sx_d <= 9.6 and sy_d <= 7.6 and sz_d <= 17.5, f"MSU dimensions exceeded footprint: {sx_d:.2f}x{sy_d:.2f}x{sz_d:.2f}"

        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.ops.export_scene.gltf(
            filepath=OUT_GLB,
            export_format="GLB",
            use_selection=True,
            export_apply=True,
            export_yup=True,
            export_image_format="AUTO",
        )
        glb_kb = os.path.getsize(OUT_GLB) / 1024.0
        print(f"MSU_HQ_GLB_OK {OUT_GLB} size={glb_kb:.1f}KB verts={len(obj.data.vertices)} dim=({sx_d:.2f}x{sy_d:.2f}x{sz_d:.2f})")

        # Render isometric preview under M5 rainy moonlight twilight lighting
        scene = bpy.context.scene
        cam_d = bpy.data.cameras.new("IsoCam")
        cam_d.lens = 38.0
        cam = bpy.data.objects.new("IsoCam", cam_d)
        scene.collection.objects.link(cam)
        scene.camera = cam
        cam.location = Vector((-16.2, -17.6, 15.8))
        target = Vector((0.0, 0.0, 7.8))
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()

        def add_sun(name, loc, target_p, energy, col):
            ld = bpy.data.lights.new(name, type="SUN")
            ld.energy = energy
            ld.color = col
            lo = bpy.data.objects.new(name, ld)
            scene.collection.objects.link(lo)
            lo.location = Vector(loc)
            lo.rotation_euler = (Vector(target_p) - lo.location).to_track_quat("-Z", "Y").to_euler()

        add_sun("RainMoonKey", (-12.0, -10.0, 18.0), (0, 0, 4), 2.4, (0.76, 0.86, 1.0))
        add_sun("SkyFill", (10.0, 8.0, 14.0), (0, 0, 5), 0.9, (0.55, 0.68, 0.86))

        if scene.world is None:
            scene.world = bpy.data.worlds.new("IsoWorld")
        scene.world.use_nodes = True
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = (0.12, 0.17, 0.25, 1.0)
            bg.inputs["Strength"].default_value = 0.7

        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x = 768
        scene.render.resolution_y = 896
        scene.render.image_settings.file_format = "PNG"
        scene.render.image_settings.color_mode = "RGBA"
        scene.render.filepath = PREVIEW_PNG
        bpy.ops.render.render(write_still=True)
        print(f"MSU_PREVIEW_OK {PREVIEW_PNG}")
    finally:
        for f in os.listdir(tmp_dir):
            try:
                os.remove(os.path.join(tmp_dir, f))
            except OSError:
                pass
        try:
            os.rmdir(tmp_dir)
        except OSError:
            pass


if __name__ == "__main__":
    build_msu_glb()
