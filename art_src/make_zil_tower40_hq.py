"""Build high-detail textured zil_tower40.glb for M3 ZIL Industrial Zone (40-Story Unfinished Tower).

Replaces the flat untextured boxy tower with a stepped Moscow ZILART monolithic landmark:
  - ZilClinkerBrick  (256x256 PNG albedo + normal): warm terracotta clinker masonry piers & infill
  - ZilArchConcrete  (256x256 PNG albedo + normal): raw poured monolithic concrete with formwork seams
  - ZilGraphitePanel (256x256 PNG albedo + normal): dark anthracite ribbed architectural panels
  - ZilSandFacade    (256x256 PNG albedo + normal): warm muted stone-beige facade cassettes
  - ZilSafetyMesh    (256x256 PNG albedo + normal): woven green construction safety mesh
  - ZilBanner        (512x160 PNG albedo): crisp "ЖК СЧАСТЬЕ У МКАДА · 40 ЭТАЖЕЙ · СДАЧА В 202..."
  - ZilGlass / ZilWindowLit / ZilYellowSteel / ZilOrangeSafety / ZilPlywood / ZilRebarRust / ZilRedLamp

Exports strictly within the 4x4 tile footprint (<= 7.5 x 7.5m, <= 15.2m tall, grounded Z=0)
to C:/Users/Simfony/Desktop/ms/assets/models/zil_tower40.glb
and renders an isometric preview from the exact RTS SE camera angle to scratch/zil_tower40_preview.png.
"""
import math
import os
import tempfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Euler

OUT_GLB = r"C:\Users\Simfony\Desktop\ms\assets\models\zil_tower40.glb"
BANNER_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\7bdad1c8-8876-40ab-9fd0-bb9717487b3a\scratch\zil_tower40_banner.png"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\7bdad1c8-8876-40ab-9fd0-bb9717487b3a\scratch\zil_tower40_preview.png"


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
    """Save (H, W, 4) float32 array in [0..1] as PNG and pack for glTF export.

    Godot 4.7.2 rejects Blender-written JPEG streams in GLB, so always pack PNG.
    """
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


def _height_to_normal(height: np.ndarray, strength: float = 2.4) -> np.ndarray:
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
                      metallic: float = 0.04, roughness: float = 0.72, normal_strength: float = 2.4,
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
        nmap.inputs["Strength"].default_value = 0.85
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_solid_mat(name: str, col: str, metallic: float = 0.1, roughness: float = 0.5,
                   emit: str = None, em_str: float = 0.0):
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


def make_packed_image_mat(name: str, png_path: str, em_str: float = 0.14, roughness: float = 0.42):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 0.05
    bsdf.inputs["Roughness"].default_value = roughness
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(png_path, check_existing=False)
    img.name = name + "_img"
    img.pack()
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if em_str > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = em_str
    return mat


def generate_materials(tmp_dir: str) -> dict:
    rng = np.random.default_rng(20261202)
    N = 256
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)

    # 1. ZilClinkerBrick: ZILART terracotta-rust staggered clinker brick
    rows, cols = 16, 8
    rh, cw = N / rows, N / cols
    r_idx = np.floor(yy / rh).astype(np.int32)
    x_sh = np.where((r_idx % 2) == 1, cw * 0.5, 0.0)
    xx_st = (xx + x_sh) % N
    c_idx = np.floor(xx_st / cw).astype(np.int32)
    ly = (yy % rh) / rh
    lx = (xx_st % cw) / cw
    bhash = ((r_idx * 73856093) ^ (c_idx * 19349663)) % 97
    btone = (bhash / 96.0 - 0.5) * 0.10
    mortar = np.maximum((ly < 0.11).astype(np.float32), (lx < 0.06).astype(np.float32))
    noise = rng.normal(0.0, 0.022, (N, N)).astype(np.float32)

    br = np.where(mortar > 0.5, 0.30 + noise * 0.5, np.clip(0.74 + btone + noise, 0.0, 1.0))
    bg = np.where(mortar > 0.5, 0.23 + noise * 0.5, np.clip(0.39 + btone * 0.65 + noise * 0.7, 0.0, 1.0))
    bb = np.where(mortar > 0.5, 0.19 + noise * 0.5, np.clip(0.25 + btone * 0.45 + noise * 0.6, 0.0, 1.0))
    alb_brick = np.stack([br, bg, bb, np.ones_like(br)], axis=-1).astype(np.float32)
    h_brick = (1.0 - mortar) * (0.78 + btone * 0.5) + noise * 0.35
    m_brick = _make_pbr_tex_mat("ZilClinkerBrick", alb_brick, h_brick, tmp_dir, metallic=0.04, roughness=0.76, normal_strength=3.0)

    # 2. ZilArchConcrete: poured monolithic formwork concrete (warm weathered grey, never stark white)
    fn_c = rng.normal(0.0, 0.024, (N, N)).astype(np.float32)
    streak_c = rng.normal(0.0, 0.018, (1, N)).astype(np.float32)
    streak_c = 0.5 * streak_c + 0.5 * np.roll(streak_c, 3, axis=1)
    seam_h = ((yy % 64) < 2.2).astype(np.float32)
    seam_v = ((xx % 64) < 2.0).astype(np.float32)
    fseam = np.maximum(seam_h, seam_v)
    # Tie-rod cone indentations
    ty = (yy % 64) - 32.0
    tx = (xx % 64) - 32.0
    tie = (np.sqrt(tx * tx + ty * ty) < 2.6).astype(np.float32)
    c_shade = np.clip(0.58 - 0.12 * fseam - 0.14 * tie + fn_c + streak_c, 0.26, 0.72)
    alb_conc = np.stack([c_shade * 1.02, c_shade * 0.99, c_shade * 0.94, np.ones_like(c_shade)], axis=-1).astype(np.float32)
    h_conc = 0.75 - 0.35 * fseam - 0.40 * tie + fn_c * 0.4
    m_conc = _make_pbr_tex_mat("ZilArchConcrete", alb_conc, h_conc, tmp_dir, metallic=0.05, roughness=0.82, normal_strength=2.5)

    # 3. ZilGraphitePanel: slate-anthracite ribbed architectural cladding
    rib_phase = (xx % 16.0) / 16.0
    rib_mask = (rib_phase < 0.32).astype(np.float32)
    h_joint = ((yy % 64.0) < 2.0).astype(np.float32)
    g_noise = rng.normal(0.0, 0.012, (N, N)).astype(np.float32)
    g_val = np.clip(0.34 - 0.055 * rib_mask - 0.07 * h_joint + g_noise, 0.16, 0.44)
    alb_graph = np.stack([g_val * 0.92, g_val * 0.98, g_val * 1.08, np.ones_like(g_val)], axis=-1).astype(np.float32)
    h_graph = 0.65 + 0.25 * rib_mask - 0.35 * h_joint
    m_graph = _make_pbr_tex_mat("ZilGraphitePanel", alb_graph, h_graph, tmp_dir, metallic=0.22, roughness=0.48, normal_strength=2.4)

    # 4. ZilSandFacade: warm muted limestone-beige facade cassettes (no stark white!)
    cas_v = ((xx % 64.0) < 2.5).astype(np.float32)
    cas_h = ((yy % 48.0) < 2.2).astype(np.float32)
    cgrid = np.maximum(cas_v, cas_h)
    s_noise = rng.normal(0.0, 0.015, (N, N)).astype(np.float32)
    sr = np.clip(0.76 - 0.14 * cgrid + s_noise, 0.38, 0.84)
    sg = np.clip(0.69 - 0.13 * cgrid + s_noise * 0.9, 0.34, 0.78)
    sb = np.clip(0.58 - 0.11 * cgrid + s_noise * 0.8, 0.28, 0.68)
    alb_sand = np.stack([sr, sg, sb, np.ones_like(sr)], axis=-1).astype(np.float32)
    h_sand = 0.80 - 0.45 * cgrid + s_noise * 0.3
    m_sand = _make_pbr_tex_mat("ZilSandFacade", alb_sand, h_sand, tmp_dir, metallic=0.08, roughness=0.66, normal_strength=2.2)

    # 5. ZilSafetyMesh: woven green construction safety net with dark pores & hem stripes
    pore_x = ((xx % 8.0) > 2.2) & ((xx % 8.0) < 6.0)
    pore_y = ((yy % 8.0) > 2.2) & ((yy % 8.0) < 6.0)
    pore = (pore_x & pore_y).astype(np.float32)
    hem = ((yy % 64.0) < 4.0).astype(np.float32)
    m_noise = rng.normal(0.0, 0.015, (N, N)).astype(np.float32)
    mr = np.clip(0.11 - 0.06 * pore + 0.06 * hem + m_noise, 0.02, 0.30)
    mg = np.clip(0.38 - 0.22 * pore + 0.08 * hem + m_noise, 0.05, 0.56)
    mb = np.clip(0.20 - 0.11 * pore + 0.04 * hem + m_noise, 0.03, 0.34)
    alb_mesh = np.stack([mr, mg, mb, np.ones_like(mr)], axis=-1).astype(np.float32)
    h_mesh = 0.75 - 0.60 * pore + 0.20 * hem
    m_net = _make_pbr_tex_mat("ZilSafetyMesh", alb_mesh, h_mesh, tmp_dir, metallic=0.05, roughness=0.76, normal_strength=2.8)

    return {
        "brick": m_brick,
        "conc": m_conc,
        "graph": m_graph,
        "sand": m_sand,
        "net": m_net,
        "banner": make_packed_image_mat("ZilBanner", BANNER_PNG, em_str=0.14, roughness=0.42),
        "glass": make_solid_mat("ZilGlass", "#182c3d", metallic=0.62, roughness=0.14),
        "lit": make_solid_mat("ZilWindowLit", "#ffce70", metallic=0.05, roughness=0.22, emit="#ffc154", em_str=1.35),
        "yel": make_solid_mat("ZilYellowSteel", "#df9e1e", metallic=0.38, roughness=0.42),
        "org": make_solid_mat("ZilOrangeSafety", "#d9541e", metallic=0.12, roughness=0.50),
        "ply": make_solid_mat("ZilPlywood", "#c28a38", metallic=0.02, roughness=0.78),
        "rebar": make_solid_mat("ZilRebarRust", "#4a352a", metallic=0.68, roughness=0.58),
        "red_lamp": make_solid_mat("ZilRedLamp", "#ff3b28", metallic=0.10, roughness=0.20, emit="#ff3020", em_str=2.2),
    }


def apply_box_uv(bm: bmesh.types.BMesh, scale: float = 0.28) -> None:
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


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel: float = 0.0, uv_scale: float = 0.28):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    if rot != (0.0, 0.0, 0.0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, "XYZ").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_bm_obj(parts, name, bm, mat, uv_scale=uv_scale, smooth=False)


def add_cyl(parts: list, name: str, loc, r1: float, r2: float, h: float, mat, segs: int = 8,
            rot=(0.0, 0.0, 0.0), smooth: bool = False, uv_scale: float = 0.28):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=h)
    if rot != (0.0, 0.0, 0.0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, "XYZ").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_bm_obj(parts, name, bm, mat, uv_scale=uv_scale, smooth=smooth)


def add_beam(parts: list, name: str, p0, p1, w: float, d: float, mat, uv_scale: float = 0.28):
    v0, v1 = Vector(p0), Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-4:
        return None
    mid = (v0 + v1) * 0.5
    q = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(w, d, length), verts=bm.verts)
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=q.to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=mid, verts=bm.verts)
    return add_bm_obj(parts, name, bm, mat, uv_scale=uv_scale, smooth=False)


def add_uv_quad_front(parts: list, name: str, center, width: float, height: float, mat):
    """Outward -Y quad facing RTS front-south camera with upright left-to-right UVs."""
    hw, hh = width * 0.5, height * 0.5
    cx, cy, cz = center
    bm = bmesh.new()
    verts = [
        bm.verts.new((cx - hw, cy, cz - hh)),
        bm.verts.new((cx + hw, cy, cz - hh)),
        bm.verts.new((cx + hw, cy, cz + hh)),
        bm.verts.new((cx - hw, cy, cz + hh)),
    ]
    face = bm.faces.new(verts)
    uv_layer = bm.loops.layers.uv.new("UVMap")
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(face.loops, uvs):
        loop[uv_layer].uv = uv
    return add_bm_obj(parts, name, bm, mat, uv_scale=0.0, smooth=False)


def add_window_bay(parts: list, prefix: str, center, width: float, height: float, axis: str,
                   lit: bool, mats: dict, with_balcony: bool = False, depth_sign: float = -1.0):
    cx, cy, cz = center
    wmat = mats["lit"] if lit else mats["glass"]
    if axis == "Y":
        # Window on front/back wall (facing +-Y); Pane/Mul strictly proud of Frm to avoid coplanar Z-fighting
        add_box(parts, f"{prefix}_Frm", (cx, cy, cz), (width + 0.14, 0.10, height + 0.12), mats["graph"], uv_scale=0.35)
        add_box(parts, f"{prefix}_Pane", (cx, cy + depth_sign * 0.055, cz), (width - 0.06, 0.04, height - 0.06), wmat, uv_scale=0.0)
        add_box(parts, f"{prefix}_Mul", (cx, cy + depth_sign * 0.075, cz), (0.05, 0.04, height - 0.04), mats["graph"], uv_scale=0.0)
        if with_balcony:
            by = cy + depth_sign * 0.26
            add_box(parts, f"{prefix}_BSlab", (cx, by, cz - height * 0.5 - 0.06), (width + 0.18, 0.36, 0.10), mats["conc"], uv_scale=0.3)
            add_box(parts, f"{prefix}_BRail", (cx, by + depth_sign * 0.14, cz - height * 0.5 + 0.22), (width + 0.14, 0.05, 0.05), mats["graph"], uv_scale=0.0)
            for bx in (cx - width * 0.45, cx + width * 0.45):
                add_box(parts, f"{prefix}_BPost_{bx}", (bx, by + depth_sign * 0.14, cz - height * 0.5 + 0.09), (0.045, 0.045, 0.26), mats["graph"], uv_scale=0.0)
    else:
        # Window on side wall (facing +-X)
        add_box(parts, f"{prefix}_Frm", (cx, cy, cz), (0.10, width + 0.14, height + 0.12), mats["graph"], uv_scale=0.35)
        add_box(parts, f"{prefix}_Pane", (cx + depth_sign * 0.055, cy, cz), (0.04, width - 0.06, height - 0.06), wmat, uv_scale=0.0)
        add_box(parts, f"{prefix}_Mul", (cx + depth_sign * 0.075, cy, cz), (0.04, 0.05, height - 0.04), mats["graph"], uv_scale=0.0)
        if with_balcony:
            bx = cx + depth_sign * 0.26
            add_box(parts, f"{prefix}_BSlab", (bx, cy, cz - height * 0.5 - 0.06), (0.36, width + 0.18, 0.10), mats["conc"], uv_scale=0.3)
            add_box(parts, f"{prefix}_BRail", (bx + depth_sign * 0.14, cy, cz - height * 0.5 + 0.22), (0.05, width + 0.14, 0.05), mats["graph"], uv_scale=0.0)
            for by_p in (cy - width * 0.45, cy + width * 0.45):
                add_box(parts, f"{prefix}_BPost_{by_p}", (bx + depth_sign * 0.14, by_p, cz - height * 0.5 + 0.09), (0.045, 0.045, 0.26), mats["graph"], uv_scale=0.0)


def add_guardrail_run(parts: list, prefix: str, p0: tuple, p1: tuple, z_base: float, mat, h: float = 0.58):
    v0 = Vector((p0[0], p0[1], z_base))
    v1 = Vector((p1[0], p1[1], z_base))
    length = (v1 - v0).length
    if length < 0.2:
        return
    add_beam(parts, f"{prefix}_Top", (p0[0], p0[1], z_base + h), (p1[0], p1[1], z_base + h), 0.055, 0.055, mat, uv_scale=0.0)
    add_beam(parts, f"{prefix}_Mid", (p0[0], p0[1], z_base + h * 0.52), (p1[0], p1[1], z_base + h * 0.52), 0.04, 0.04, mat, uv_scale=0.0)
    steps = max(2, int(round(length / 1.15)) + 1)
    for i in range(steps):
        t = i / float(steps - 1)
        px = p0[0] + (p1[0] - p0[0]) * t
        py = p0[1] + (p1[1] - p0[1]) * t
        add_box(parts, f"{prefix}_P{i}", (px, py, z_base + h * 0.5), (0.06, 0.06, h), mat, uv_scale=0.0)


def build_zil_tower40_glb() -> None:
    tmp_dir = tempfile.mkdtemp(prefix="zil_t40_tex_")
    try:
        clear_scene()
        mats = generate_materials(tmp_dir)
        p = []

        # ------------------------------------------------------------------
        # 1. Stylobate / Podium & Construction Site Apron (Z = 0.0 .. 2.05m)
        # ------------------------------------------------------------------
        add_box(p, "SitePlinth", (0.0, 0.0, 0.20), (7.10, 7.10, 0.40), mats["conc"], bevel=0.04, uv_scale=0.22)
        add_box(p, "PodiumBox", (-0.10, 0.0, 1.225), (6.30, 6.20, 1.65), mats["graph"], bevel=0.03, uv_scale=0.24)
        add_box(p, "PodiumCornice", (-0.10, 0.0, 2.08), (6.52, 6.42, 0.14), mats["conc"], bevel=0.02, uv_scale=0.25)

        # Storefront glazing bays on Podium (-Y front & +X east)
        for sx in (-2.05, -0.55, 0.95, 2.15):
            add_box(p, f"ShopWinF_{sx}", (sx, -3.11, 1.18), (0.98, 0.08, 1.18), mats["glass"] if sx != -0.55 else mats["lit"], uv_scale=0.0)
        for sy in (-1.95, -0.45, 1.05, 2.25):
            add_box(p, f"ShopWinE_{sy}", (3.06, sy, 1.18), (0.08, 0.98, 1.18), mats["glass"] if sy != -0.45 else mats["lit"], uv_scale=0.0)

        # Entrance canopy on -Y facade + warm lobby recessed light
        add_box(p, "Canopy", (-0.55, -3.38, 1.88), (2.20, 0.72, 0.12), mats["graph"], bevel=0.02, uv_scale=0.3)
        add_box(p, "CanopyTrim", (-0.55, -3.74, 1.88), (2.22, 0.05, 0.13), mats["org"], uv_scale=0.0)
        add_box(p, "LobbyGlow", (-0.55, -3.32, 1.79), (1.75, 0.32, 0.04), mats["lit"], uv_scale=0.0)

        # Material pallets & brick stacks on plinth work apron
        for px, py, mat_k in [(-2.75, -3.28, "brick"), (-1.95, -3.30, "ply"), (2.35, -3.28, "brick")]:
            add_box(p, f"PalBase_{px}", (px, py, 0.44), (0.64, 0.48, 0.08), mats["ply"], uv_scale=0.0)
            add_box(p, f"PalLoad_{px}", (px, py, 0.68), (0.58, 0.42, 0.40), mats[mat_k], uv_scale=0.45)

        # ------------------------------------------------------------------
        # 2. Interlocking Stepped Clad Tower (Z = 2.05 .. 9.55m, 6 clad stories)
        # Main block: centered (-0.35, +0.25), size (4.80, 4.60) -> X[-2.75, 2.05], Y[-2.05, 2.55]
        # East-Front stepped wing: centered (+1.65, -0.55), size (2.00, 3.80) -> X[+0.65, +2.65], Y[-2.45, +1.35], Z=2.05..7.05
        # ------------------------------------------------------------------
        add_box(p, "MainClad", (-0.35, 0.25, 5.80), (4.80, 4.60, 7.50), mats["sand"], bevel=0.03, uv_scale=0.22)
        add_box(p, "WingClad", (1.65, -0.55, 4.55), (2.00, 3.80, 5.00), mats["brick"], bevel=0.03, uv_scale=0.28)

        # Terracotta clinker vertical structural piers on MainClad (-Y, +Y, -X, +X)
        for px in (-2.55, -1.25, 0.15, 1.65):
            add_box(p, f"MainPierF_{px}", (px, -2.07, 5.80), (0.62, 0.12, 7.46), mats["brick"], uv_scale=0.28)
            add_box(p, f"MainPierB_{px}", (px, 2.57, 5.80), (0.62, 0.12, 7.46), mats["brick"], uv_scale=0.28)
        for py in (-1.55, 0.25, 2.05):
            add_box(p, f"MainPierW_{py}", (-2.77, py, 5.80), (0.12, 0.68, 7.46), mats["brick"], uv_scale=0.28)
            add_box(p, f"MainPierE_{py}", (2.07, py, 5.80), (0.12, 0.68, 7.46), mats["brick"], uv_scale=0.28)

        # Graphite corner pilasters & sand facade accents on East-Front wing
        for wx_p in (0.72, 2.58):
            add_box(p, f"WingPilF_{wx_p}", (wx_p, -2.47, 4.55), (0.28, 0.10, 4.96), mats["graph"], uv_scale=0.25)
        add_box(p, "WingSpandrelE", (2.67, -0.55, 4.55), (0.10, 0.72, 4.96), mats["sand"], uv_scale=0.24)

        # Horizontal concrete floor cornice bands on MainClad & WingClad
        for fl in range(6):
            z_band = 3.30 + fl * 1.25
            add_box(p, f"MainBelt_{fl}", (-0.35, 0.25, z_band), (4.94, 4.74, 0.13), mats["conc"], uv_scale=0.24)
            if fl < 4:
                add_box(p, f"WingBelt_{fl}", (1.65, -0.55, z_band), (2.14, 3.94, 0.13), mats["conc"], uv_scale=0.24)

        # Framed recessed windows + staggered balconies on MainClad
        for fl in range(6):
            fz = 2.68 + fl * 1.25
            # Front (-Y) windows (skip bays covered by East wing below Z=7.05 or banner at Z=7.5..8.8)
            for idx_w, wx in enumerate((-1.90, -0.55, 0.90)):
                if fl < 4 and wx > 0.3:
                    continue
                if fl == 4 and wx > -1.0:
                    continue
                is_lit = (fl * 3 + idx_w) % 5 == 1
                add_window_bay(p, f"MW_F_{fl}_{idx_w}", (wx, -2.06, fz), 0.76, 0.74, "Y", is_lit, mats,
                               with_balcony=(fl in (1, 2, 3, 5) and wx < 0.0), depth_sign=-1.0)
            # Back (+Y) windows
            for idx_w, wx in enumerate((-1.90, -0.55, 0.90)):
                add_window_bay(p, f"MW_B_{fl}_{idx_w}", (wx, 2.56, fz), 0.76, 0.74, "Y", (fl + idx_w) % 6 == 0, mats,
                               with_balcony=False, depth_sign=1.0)
            # West (-X) windows
            for idx_w, wy in enumerate((-0.65, 1.15)):
                add_window_bay(p, f"MW_W_{fl}_{idx_w}", (-2.76, wy, fz), 0.82, 0.74, "X", (fl + idx_w) % 4 == 2, mats,
                               with_balcony=(fl in (1, 3) and wy > 0.0), depth_sign=-1.0)
            # East (+X) MainClad upper windows (above Wing roof or north of Wing)
            for idx_w, wy in enumerate((-0.65, 1.85)):
                if fl < 4 and wy < 1.35:
                    continue
                add_window_bay(p, f"MW_E_{fl}_{idx_w}", (2.06, wy, fz), 0.76, 0.74, "X", (fl + idx_w) % 3 == 0, mats,
                               with_balcony=(fl == 4 and wy < 0.0), depth_sign=1.0)

        # East-Front Wing windows & Z=7.05 Terrace (4 stories)
        for fl in range(4):
            fz = 2.68 + fl * 1.25
            add_window_bay(p, f"WW_F_{fl}", (1.65, -2.46, fz), 1.02, 0.74, "Y", fl == 1, mats, with_balcony=(fl in (1, 2)), depth_sign=-1.0)
            for idx_e, wy in enumerate((-1.55, 0.45)):
                add_window_bay(p, f"WW_E_{fl}_{idx_e}", (2.66, wy, fz), 0.84, 0.74, "X", (fl + idx_e) % 4 == 1, mats,
                               with_balcony=False, depth_sign=1.0)

        # Terrace deck + orange guardrails + stacked supplies on Wing roof (Z = 7.05m)
        add_box(p, "WingRoofSlab", (1.65, -0.55, 7.06), (2.10, 3.88, 0.16), mats["conc"], uv_scale=0.24)
        add_guardrail_run(p, "WTerr_F", (0.72, -2.42), (2.60, -2.42), 7.14, mats["org"])
        add_guardrail_run(p, "WTerr_E", (2.60, -2.42), (2.60, 1.30), 7.14, mats["org"])
        add_box(p, "WTerrStack1", (1.75, -1.65, 7.36), (0.72, 0.56, 0.44), mats["brick"], uv_scale=0.45)
        add_box(p, "WTerrStack2", (1.80, 0.35, 7.26), (0.85, 0.65, 0.24), mats["ply"], uv_scale=0.35)

        # ------------------------------------------------------------------
        # 3. Open, See-Through Monolithic Concrete Skeleton Top (Z = 9.55 .. 14.15m)
        # 4 slabs at Z = 9.55, 11.00, 12.45, 13.90 around recessed elevator shaft
        # ------------------------------------------------------------------
        skel_zs = [9.55, 11.00, 12.45, 13.90]
        for si, sz in enumerate(skel_zs):
            add_box(p, f"SkelSlab_{si}", (-0.35, 0.25, sz), (4.96, 4.76, 0.18), mats["conc"], bevel=0.02, uv_scale=0.24)

        # Slim recessed central elevator & stairwell core (visible through open perimeter bays!)
        add_box(p, "ElevCore", (-0.35, 0.35, 12.05), (1.62, 1.52, 4.95), mats["conc"], bevel=0.03, uv_scale=0.25)
        add_box(p, "ElevShaftDoorF", (-0.35, -0.43, 10.22), (0.74, 0.06, 1.10), mats["graph"], uv_scale=0.0)
        add_box(p, "ElevShaftDoorE", (0.48, 0.35, 11.68), (0.06, 0.74, 1.10), mats["graph"], uv_scale=0.0)
        # Red aviation obstruction warning beacon atop elevator core
        add_cyl(p, "BeaconMast", (-0.35, 0.35, 14.66), 0.05, 0.04, 0.30, mats["graph"], segs=6, uv_scale=0.0)
        add_cyl(p, "BeaconBulb", (-0.35, 0.35, 14.84), 0.11, 0.11, 0.14, mats["red_lamp"], segs=8, uv_scale=0.0)

        # Structural monolithic columns between skeleton levels (10 perimeter columns per floor)
        col_coords = [
            (-2.62, -1.92), (-1.10, -1.92), (0.42, -1.92), (1.92, -1.92),
            (-2.62, 0.25), (1.92, 0.25),
            (-2.62, 2.42), (-1.10, 2.42), (0.42, 2.42), (1.92, 2.42),
        ]
        for fi in range(3):
            z_bot = skel_zs[fi] + 0.09
            z_top = skel_zs[fi + 1] - 0.09
            col_h = z_top - z_bot
            col_cz = (z_bot + z_top) * 0.5
            for ci, (cx, cy) in enumerate(col_coords):
                add_box(p, f"SCol_{fi}_{ci}", (cx, cy, col_cz), (0.26, 0.26, col_h), mats["conc"], uv_scale=0.28)

        # Partial terracotta brick masonry infill on 1st skeleton floor (back-west bays only -> front-east stays open!)
        add_box(p, "InfillW1", (-2.60, 1.32, 10.22), (0.20, 1.95, 1.18), mats["brick"], uv_scale=0.30)
        add_box(p, "InfillB1", (-1.85, 2.40, 10.22), (1.35, 0.20, 1.18), mats["brick"], uv_scale=0.30)
        add_box(p, "InfillB2", (-0.35, 2.40, 10.02), (1.35, 0.20, 0.78), mats["brick"], uv_scale=0.30)

        # Yellow telescopic formwork shoring props on top skeleton floor (Z = 12.45 .. 13.90)
        for px, py in [(-1.85, -1.15), (1.15, -1.15), (-1.85, 1.45), (1.15, 1.45), (0.95, -0.25)]:
            add_cyl(p, f"Shore_{px}_{py}", (px, py, 13.18), 0.055, 0.045, 1.28, mats["yel"], segs=6, uv_scale=0.0)
            add_box(p, f"ShoreHead_{px}_{py}", (px, py, 13.78), (0.22, 0.22, 0.07), mats["yel"], uv_scale=0.0)

        # Ochre plywood formwork shuttering rims around fresh top concrete pour (Z = 13.90)
        add_box(p, "PlyFormF", (-0.35, -2.14, 13.94), (5.04, 0.06, 0.30), mats["ply"], uv_scale=0.3)
        add_box(p, "PlyFormE", (2.14, 0.25, 13.94), (0.06, 4.84, 0.30), mats["ply"], uv_scale=0.3)
        add_box(p, "PlyFormB", (-0.35, 2.64, 13.94), (5.04, 0.06, 0.30), mats["ply"], uv_scale=0.3)
        add_box(p, "PlyFormW", (-2.84, 0.25, 13.94), (0.06, 4.84, 0.30), mats["ply"], uv_scale=0.3)

        # Orange safety guardrails on level 1 and top pour (leaving middle open bays unobstructed!)
        for fi in (1, 3):
            zb = skel_zs[fi] + 0.09
            add_guardrail_run(p, f"SkGR_F_{fi}", (-2.72, -2.05), (2.02, -2.05), zb, mats["org"])
            add_guardrail_run(p, f"SkGR_E_{fi}", (2.02, -2.05), (2.02, 2.52), zb, mats["org"])
            if fi == 3:
                add_guardrail_run(p, f"SkGR_B_{fi}", (-2.72, 2.52), (2.02, 2.52), zb, mats["org"])
                add_guardrail_run(p, f"SkGR_W_{fi}", (-2.72, -2.05), (-2.72, 2.52), zb, mats["org"])

        # Warm construction work floodlights inside open skeleton bays
        for lx, ly, lz in [(1.15, -1.25, 10.82), (0.95, -1.35, 12.26), (-1.35, -1.20, 12.26)]:
            add_box(p, f"WorkLight_{lx}_{lz}", (lx, ly, lz), (0.34, 0.16, 0.14), mats["lit"], uv_scale=0.0)

        # Clusters of rusted protruding rebar starter bars on top columns & elevator core
        for ci, (cx, cy) in enumerate(col_coords):
            add_box(p, f"TopStub_{ci}", (cx, cy, 14.12), (0.24, 0.24, 0.26), mats["conc"], uv_scale=0.3)
            for rx_o, ry_o in [(-0.06, -0.06), (0.06, 0.06)]:
                add_cyl(p, f"Reb_{ci}_{rx_o}", (cx + rx_o, cy + ry_o, 14.56), 0.025, 0.022, 0.72, mats["rebar"], segs=5, uv_scale=0.0)
        for rx_c in (-0.85, -0.35, 0.15):
            for ry_c in (-0.25, 0.95):
                add_cyl(p, f"CoreReb_{rx_c}_{ry_c}", (rx_c, ry_c, 14.80), 0.026, 0.024, 0.56, mats["rebar"], segs=5, uv_scale=0.0)

        # ------------------------------------------------------------------
        # 4. 3D Tubular Steel Scaffolding + Textured Woven Safety Netting
        # Wraps -X / -Y left corner (Z = 7.05 .. 11.15m), clear of banner X in [-1.52..+1.92]
        # ------------------------------------------------------------------
        # -X Scaffolding run: X = -3.02..-2.82, Y = -2.28..+1.45, Z = 7.05..11.15
        sc_x0, sc_x1 = -3.02, -2.80
        for sy in (-2.25, -1.05, 0.15, 1.35):
            add_cyl(p, f"ScPoleW_{sy}", (sc_x0, sy, 9.10), 0.035, 0.035, 4.15, mats["graph"], segs=6, uv_scale=0.0)
        for sz in (7.10, 8.35, 9.60, 10.90):
            add_beam(p, f"ScLedW_{sz}", (sc_x0, -2.25, sz), (sc_x0, 1.35, sz), 0.045, 0.045, mats["graph"], uv_scale=0.0)
            if sz < 10.5:
                add_box(p, f"ScDeckW_{sz}", (-2.90, -0.45, sz + 0.03), (0.34, 3.60, 0.05), mats["ply"], uv_scale=0.35)
        # Woven safety net panel inside -X scaffolding frame
        add_box(p, "SafetyNetW", (-2.96, -0.45, 9.10), (0.04, 3.50, 3.65), mats["net"], uv_scale=0.85)

        # -Y left-corner Scaffolding bay: X = -2.96..-1.75, Y = -2.36..-2.12, Z = 7.05..11.15
        for sx in (-2.96, -1.80):
            add_cyl(p, f"ScPoleF_{sx}", (sx, -2.36, 9.10), 0.035, 0.035, 4.15, mats["graph"], segs=6, uv_scale=0.0)
        for sz in (7.10, 8.35, 9.60, 10.90):
            add_beam(p, f"ScLedF_{sz}", (-2.96, -2.36, sz), (-1.80, -2.36, sz), 0.045, 0.045, mats["graph"], uv_scale=0.0)
        add_box(p, "SafetyNetF", (-2.38, -2.31, 9.10), (1.14, 0.04, 3.65), mats["net"], uv_scale=0.85)

        # ------------------------------------------------------------------
        # 5. Open-Lattice Yellow Exterior Construction Hoist on +X Facade
        # Mast centered at (2.96, -0.45), Z = 0.40 .. 13.50m (clear within +-3.75m!)
        # ------------------------------------------------------------------
        hx, hy = 2.96, -0.45
        hw, hd = 0.22, 0.26
        mast_z0, mast_z1 = 0.40, 13.50
        for cx_o in (-hw, hw):
            for cy_o in (-hd, hd):
                add_box(p, f"HMastLeg_{cx_o}_{cy_o}", (hx + cx_o, hy + cy_o, (mast_z0 + mast_z1) * 0.5),
                        (0.055, 0.055, mast_z1 - mast_z0), mats["yel"], uv_scale=0.0)
        # Zigzag diagonal lattice bracing & horizontal mast ties
        n_bays = 12
        dz_bay = (mast_z1 - mast_z0) / n_bays
        for bi in range(n_bays):
            zb0 = mast_z0 + bi * dz_bay
            zb1 = zb0 + dz_bay
            # Front/back X bracing
            for cy_o in (-hd, hd):
                p_a = (hx - hw, hy + cy_o, zb0)
                p_b = (hx + hw, hy + cy_o, zb1)
                if bi % 2 == 1:
                    p_a, p_b = (hx + hw, hy + cy_o, zb0), (hx - hw, hy + cy_o, zb1)
                add_beam(p, f"HDiagY_{bi}_{cy_o}", p_a, p_b, 0.035, 0.035, mats["yel"], uv_scale=0.0)
            # Outer/inner Y bracing
            for cx_o in (-hw, hw):
                p_a = (hx + cx_o, hy - hd, zb0)
                p_b = (hx + cx_o, hy + hd, zb1)
                if bi % 2 == 1:
                    p_a, p_b = (hx + cx_o, hy + hd, zb0), (hx + cx_o, hy - hd, zb1)
                add_beam(p, f"HDiagX_{bi}_{cx_o}", p_a, p_b, 0.035, 0.035, mats["yel"], uv_scale=0.0)
            # Wall tie-in brackets every 2 bays (to East wing below Z=7, to Main skeleton above Z=8)
            if bi % 2 == 1:
                tz = zb1
                target_x = 2.62 if tz <= 7.1 else 2.02
                for cy_o in (-hd * 0.7, hd * 0.7):
                    add_beam(p, f"HTie_{bi}_{cy_o}", (target_x, hy + cy_o, tz), (hx - hw, hy + cy_o, tz), 0.05, 0.05, mats["graph"], uv_scale=0.0)

        # Detailed Hoist Cabin Cage at Z = 5.2 .. 6.4m
        add_box(p, "HoistCabBody", (hx + 0.16, hy, 5.78), (0.64, 1.18, 1.16), mats["yel"], bevel=0.03, uv_scale=0.0)
        add_box(p, "HoistCabRoof", (hx + 0.16, hy, 6.40), (0.72, 1.24, 0.08), mats["graph"], uv_scale=0.0)
        add_box(p, "HoistCabBase", (hx + 0.16, hy, 5.16), (0.72, 1.26, 0.10), mats["org"], uv_scale=0.0)
        add_box(p, "HoistCabWin", (hx + 0.49, hy, 5.84), (0.04, 0.84, 0.66), mats["glass"], uv_scale=0.0)
        add_box(p, "HoistMotor", (hx + 0.16, hy, 6.56), (0.34, 0.48, 0.24), mats["graph"], uv_scale=0.0)
        add_cyl(p, "HoistLamp", (hx + 0.36, hy - 0.48, 6.49), 0.06, 0.06, 0.10, mats["lit"], segs=6, uv_scale=0.0)

        # ------------------------------------------------------------------
        # 6. Mounted Satirical Banner on -Y Hero Facade (Z = 8.10m, above Wing roof!)
        # Clear of MainPierF (-2.13) & MainBelt (-2.12); X spans [-1.47, +1.87]
        # ------------------------------------------------------------------
        bx, by, bz = 0.20, -2.23, 8.10
        bw, bh = 3.35, 1.08
        add_box(p, "BanFrame", (bx, by + 0.05, bz), (bw + 0.14, 0.06, bh + 0.14), mats["graph"], bevel=0.015, uv_scale=0.0)
        for sx_b in (bx - 1.20, bx + 1.20):
            add_box(p, f"BanMount_{sx_b}", (sx_b, by + 0.11, bz), (0.10, 0.12, bh * 0.70), mats["graph"], uv_scale=0.0)
        add_uv_quad_front(p, "TowerBanner", (bx, by - 0.005, bz), bw, bh, mats["banner"])

        # ------------------------------------------------------------------
        # 7. Merge cleanly into single multi-material Mesh "Landmark", ground Z=0, export GLB
        # ------------------------------------------------------------------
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
        assert sx_d <= 7.5 and sy_d <= 7.5 and sz_d <= 15.2, f"ZIL Tower40 exceeded footprint: {sx_d:.2f}x{sy_d:.2f}x{sz_d:.2f}"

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
        print(f"ZIL_TOWER40_GLB_OK {OUT_GLB} size={glb_kb:.1f}KB verts={len(obj.data.vertices)} dim=({sx_d:.2f}x{sy_d:.2f}x{sz_d:.2f})")

        # ------------------------------------------------------------------
        # 8. Render Isometric Preview from exact RTS SE camera angle
        # ------------------------------------------------------------------
        scene = bpy.context.scene
        cam_d = bpy.data.cameras.new("IsoCam")
        cam_d.lens = 38.0
        cam = bpy.data.objects.new("IsoCam", cam_d)
        scene.collection.objects.link(cam)
        scene.camera = cam
        cam.location = Vector((15.5, -16.5, 16.5))
        target = Vector((0.0, 0.0, 6.2))
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()

        def add_sun(name, loc, target_p, energy, col):
            ld = bpy.data.lights.new(name, type="SUN")
            ld.energy = energy
            ld.color = col
            lo = bpy.data.objects.new(name, ld)
            scene.collection.objects.link(lo)
            lo.location = Vector(loc)
            lo.rotation_euler = (Vector(target_p) - lo.location).to_track_quat("-Z", "Y").to_euler()

        add_sun("DuskSunKey", (14.0, -12.0, 18.0), (0, 0, 5), 2.8, (1.0, 0.88, 0.74))
        add_sun("SkyBounce", (-12.0, 10.0, 14.0), (0, 0, 5), 1.0, (0.62, 0.74, 0.94))

        if scene.world is None:
            scene.world = bpy.data.worlds.new("IsoWorld")
        scene.world.use_nodes = True
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = (0.14, 0.18, 0.24, 1.0)
            bg.inputs["Strength"].default_value = 0.75

        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x = 800
        scene.render.resolution_y = 920
        scene.render.image_settings.file_format = "PNG"
        scene.render.image_settings.color_mode = "RGBA"
        scene.render.filepath = PREVIEW_PNG
        bpy.ops.render.render(write_still=True)
        print(f"ZIL_PREVIEW_OK {PREVIEW_PNG}")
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
    build_zil_tower40_glb()
