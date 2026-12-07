"""Build aggressive Evangelion x Armored Core predator-titan assets/models/eva_mech.glb.

Preserves exact animated biped hierarchy & pivots (Blender -Y forward, +Z up, +X Left):
  - Pelvis (root, pivot (0.0, 0.0, 1.48))
    - LegL (pivot (+0.40, 0.0, 1.48)) -> ShinL (pivot (+0.40, -0.02, 0.86))
    - LegR (pivot (-0.40, 0.0, 1.48)) -> ShinR (pivot (-0.40, -0.02, 0.86))
    - Torso (pivot (0.0, 0.0, 1.48))
      - Head (pivot (0.0, -0.08, 2.30))
      - ArmL (pivot (+0.68, -0.02, 2.02))
      - ArmR (pivot (-0.68, -0.02, 2.02))

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python-exit-code 1 --python "C:/Users/Simfony/Desktop/ms/art_src/make_eva_mech_hq.py"
"""
import math
import os
import struct
import tempfile
import zlib
import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector

OUT_GLB = r"C:\Users\Simfony\Desktop\ms\assets\models\eva_mech.glb"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\eva_after.png"


def hex_srgb(h: str) -> tuple[float, float, float]:
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)


def hex_lin(h: str) -> tuple[float, float, float, float]:
    r, g, b = hex_srgb(h)
    return (r ** 2.2, g ** 2.2, b ** 2.2, 1.0)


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


def _height_to_normal(height: np.ndarray, strength: float = 1.8) -> np.ndarray:
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx, ny, nz = -gx, gy, np.ones_like(height)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    out = np.empty((height.shape[0], height.shape[1], 3), dtype=np.float32)
    out[:, :, 0] = np.clip(nx * inv * 0.5 + 0.5, 0.0, 1.0)
    out[:, :, 1] = np.clip(ny * inv * 0.5 + 0.5, 0.0, 1.0)
    out[:, :, 2] = np.clip(nz * inv * 0.5 + 0.5, 0.0, 1.0)
    return out


def make_texture_maps(kind: str, hex_col: str, res: int = 256):
    t = np.linspace(0.0, 1.0, res, endpoint=False, dtype=np.float32)
    u, v = np.meshgrid(t, t)
    noise_f = _fbm(res, 16, 3, seed=101)
    noise_c = _fbm(res, 6, 3, seed=211)
    bc = np.array(hex_srgb(hex_col), dtype=np.float32).reshape((1, 1, 3))

    if kind == "armor":
        streak = _fbm(res, 20, 3, seed=71)
        alb = bc * (0.96 + (streak - 0.5) * 0.14 + (noise_c - 0.5) * 0.08)[:, :, None]
        h = 0.50 + 0.18 * streak + 0.08 * noise_f
    elif kind == "brushed":
        row = _hash2(np.zeros_like(u, dtype=np.int32), np.floor(v * res).astype(np.int32), 233)
        brush = 0.5 * row + 0.5 * _value_noise(res, 18, seed=241)
        alb = bc * (0.95 + (brush - 0.5) * 0.16 + (noise_c - 0.5) * 0.06)[:, :, None]
        h = 0.50 + 0.22 * brush
    elif kind == "tread":
        phase = (v * 16.0) % 1.0
        groove = phase < 0.42
        alb = bc * (0.96 + (noise_f - 0.5) * 0.10)[:, :, None]
        alb = np.where(groove[:, :, None], alb * 0.72, alb * 1.10)
        h = np.where(groove, 0.25, 0.78)
    elif kind == "hazard":
        diag = ((u + v) * 4.0) % 1.0
        dark = diag < 0.48
        y_col = np.array(hex_srgb("#f2b626"), dtype=np.float32).reshape((1, 1, 3))
        d_col = np.array(hex_srgb("#222730"), dtype=np.float32).reshape((1, 1, 3))
        alb = np.where(dark[:, :, None], d_col, y_col) * (0.92 + 0.16 * noise_c)[:, :, None]
        h = np.where(dark, 0.46, 0.60) + 0.08 * noise_f
    else:
        alb = np.broadcast_to(bc, (res, res, 3)).copy()
        h = 0.50 + 0.10 * noise_f

    nrm = _height_to_normal(h, strength=1.8)
    return np.clip(alb, 0.0, 1.0), nrm


def save_png_srgb(arr01: np.ndarray, path: str) -> None:
    """Write [H,W,3] float32 in [0,1] directly as 8-bit RGB PNG (strict sRGB, zero ^2.2)."""
    u8 = np.round(np.clip(arr01, 0.0, 1.0) * 255.0).astype(np.uint8)
    h, w, _ = u8.shape
    raw = b"".join(b"\x00" + u8[y].tobytes() for y in range(h))

    def chunk(tag: bytes, payload: bytes) -> bytes:
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, level=6)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def make_pbr_mat(name: str, kind: str, hex_col: str, metallic: float, roughness: float, tmp_dir: str, uv_scale: float = 1.0, multiply_recolor: bool = False):
    alb, nrm = make_texture_maps(kind, "#f0f0f0" if multiply_recolor else hex_col, res=256)
    alb_p = os.path.join(tmp_dir, f"{name}_a.png")
    nrm_p = os.path.join(tmp_dir, f"{name}_n.png")
    save_png_srgb(alb, alb_p)
    save_png_srgb(nrm, nrm_p)

    im_a = bpy.data.images.load(alb_p, check_existing=False)
    im_a.name = f"eva_{name}_a"
    im_a.pack()
    im_n = bpy.data.images.load(nrm_p, check_existing=False)
    im_n.name = f"eva_{name}_n"
    im_n.colorspace_settings.name = "Non-Color"
    im_n.pack()

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness

    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = im_a
    if multiply_recolor:
        col_lin = hex_lin(hex_col)
        bsdf.inputs["Base Color"].default_value = col_lin
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        in_a = next(s for s in mix.inputs if s.name == "A" and s.type == "RGBA")
        in_b = next(s for s in mix.inputs if s.name == "B" and s.type == "RGBA")
        out_r = next(o for o in mix.outputs if o.name == "Result" and o.type == "RGBA")
        in_b.default_value = col_lin
        nt.links.new(ta.outputs["Color"], in_a)
        nt.links.new(out_r, bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
        nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])

    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = im_n
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.85
    nt.links.new(tn.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    mat["eva_uv_scale"] = uv_scale
    return mat


def make_emissive_mat(name: str, hex_col: str, em_hex: str, strength: float, roughness: float = 0.18):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_lin(hex_col)
    bsdf.inputs["Metallic"].default_value = 0.10
    bsdf.inputs["Roughness"].default_value = roughness
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = hex_lin(em_hex)
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def rotate_bm_around(bm: bmesh.types.BMesh, pivot: tuple[float, float, float], rot_euler: tuple[float, float, float]) -> None:
    if rot_euler == (0.0, 0.0, 0.0):
        return
    piv = Vector(pivot)
    rot_m = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    xform = Matrix.Translation(piv) @ rot_m @ Matrix.Translation(-piv)
    bmesh.ops.transform(bm, matrix=xform, verts=bm.verts)


def add_bm(parts: list, name: str, bm: bmesh.types.BMesh, mat, smooth: bool = False):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    parts.append(obj)
    return obj


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel: float = 0.015, segs: int = 1):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segs, affect="EDGES", clamp_overlap=True)
    obj = add_bm(parts, name, bm, mat, smooth=False)
    obj.location = loc
    obj.rotation_euler = rot
    return obj


def add_cyl(parts: list, name: str, loc, r_top: float, r_bot: float, depth: float, mat, rot=(0.0, 0.0, 0.0), segs: int = 14, smooth: bool = True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r_bot, radius2=r_top, depth=depth)
    obj = add_bm(parts, name, bm, mat, smooth=smooth)
    obj.location = loc
    obj.rotation_euler = rot
    return obj


def add_sphere(parts: list, name: str, loc, scale, mat, rot=(0.0, 0.0, 0.0), segs: int = 16, rings: int = 10):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    bmesh.ops.scale(bm, vec=scale, verts=bm.verts)
    obj = add_bm(parts, name, bm, mat, smooth=True)
    obj.location = loc
    obj.rotation_euler = rot
    return obj


def add_hull_prism(parts: list, name: str, profile_yz: list[tuple[float, float]], width: float, mat, x_off: float = 0.0, taper_top_x: float = 1.0, rot=(0.0, 0.0, 0.0), rot_pivot: tuple[float, float, float] | None = None, bevel: float = 0.014):
    """Extrude a 2D (y, z) armor profile centered on x_off and rotate cleanly around rot_pivot."""
    bm = bmesh.new()
    zs = [p[1] for p in profile_yz]
    ys = [p[0] for p in profile_yz]
    z_min, z_max = min(zs), max(zs)
    z_span = max(1e-4, z_max - z_min)
    v_pos = []
    v_neg = []
    for (py, pz) in profile_yz:
        t = (pz - z_min) / z_span
        hx = width * 0.5 * (1.0 + (taper_top_x - 1.0) * t)
        v_pos.append(bm.verts.new((x_off + hx, py, pz)))
        v_neg.append(bm.verts.new((x_off - hx, py, pz)))
    bm.faces.new(v_pos)
    bm.faces.new(list(reversed(v_neg)))
    n = len(profile_yz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([v_neg[i], v_neg[j], v_pos[j], v_pos[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    piv = rot_pivot if rot_pivot is not None else (x_off, (min(ys) + max(ys)) * 0.5, (z_min + z_max) * 0.5)
    rotate_bm_around(bm, piv, rot)
    return add_bm(parts, name, bm, mat, smooth=False)


def add_lofted_armor(parts: list, name: str, sections: list[tuple[float, float, float, float, float]], mat, x_off: float = 0.0, rot=(0.0, 0.0, 0.0), rot_pivot: tuple[float, float, float] | None = None, bevel: float = 0.012):
    """Loft angular hex-rings [(y_center, z, half_w, half_d_fwd, half_d_back)] centered on x_off."""
    bm = bmesh.new()
    rings = []
    for (yc, z, hw, df, db) in sections:
        pts = [
            (x_off + hw * 0.60, yc - df),
            (x_off + hw, yc - df * 0.18),
            (x_off + hw * 0.82, yc + db * 0.72),
            (x_off + hw * 0.44, yc + db),
            (x_off - hw * 0.44, yc + db),
            (x_off - hw * 0.82, yc + db * 0.72),
            (x_off - hw, yc - df * 0.18),
            (x_off - hw * 0.60, yc - df),
        ]
        rings.append([bm.verts.new((px, py, z)) for (px, py) in pts])
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    for r in range(len(rings) - 1):
        a = rings[r]
        b = rings[r + 1]
        for i in range(8):
            j = (i + 1) % 8
            bm.faces.new([a[i], a[j], b[j], b[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    if rot != (0.0, 0.0, 0.0):
        piv = rot_pivot if rot_pivot is not None else (x_off, sections[len(sections) // 2][0], sections[len(sections) // 2][1])
        rotate_bm_around(bm, piv, rot)
    return add_bm(parts, name, bm, mat, smooth=False)


def add_link(parts: list, name: str, p0: Vector, p1: Vector, r: float, mat, segs: int = 10):
    d = p1 - p0
    length = d.length
    if length < 1e-4:
        return None
    mid = (p0 + p1) * 0.5
    rot = d.normalized().to_track_quat("Z", "Y").to_euler()
    return add_cyl(parts, name, mid, r, r, length, mat, rot=rot, segs=segs)


def project_box_uvs(obj) -> None:
    mesh = obj.data
    mw = obj.matrix_world
    rot_m = mw.to_3x3()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    scales = {i: float(ms.material.get("eva_uv_scale", 1.0)) if ms.material else 1.0 for i, ms in enumerate(obj.material_slots)}
    for f in bm.faces:
        sc = scales.get(f.material_index, 1.0)
        wn = (rot_m @ f.normal).normalized()
        ax, ay, az = abs(wn.x), abs(wn.y), abs(wn.z)
        for loop in f.loops:
            wco = mw @ loop.vert.co
            if ax >= ay and ax >= az:
                loop[uv_layer].uv = (wco.y * sc, wco.z * sc)
            elif ay >= ax and ay >= az:
                loop[uv_layer].uv = (wco.x * sc, wco.z * sc)
            else:
                loop[uv_layer].uv = (wco.x * sc, wco.y * sc)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def join_at_pivot(name: str, objs: list, pivot_world: Vector):
    bpy.ops.object.select_all(action="DESELECT")
    valid = [o for o in objs if o is not None]
    for o in valid:
        o.select_set(True)
    bpy.context.view_layer.objects.active = valid[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = name
    for v in joined.data.vertices:
        v.co -= pivot_world
    joined.location = pivot_world
    joined.rotation_euler = (0.0, 0.0, 0.0)
    joined.scale = (1.0, 1.0, 1.0)
    joined.data.update()
    project_box_uvs(joined)
    bpy.ops.object.select_all(action="DESELECT")
    return joined


def parent_keep_world(child, parent) -> None:
    bpy.context.view_layer.update()
    world_pos = child.matrix_world.translation.copy()
    parent_pos = parent.matrix_world.translation.copy()
    child.parent = parent
    child.matrix_parent_inverse = Matrix.Identity(4)
    child.location = world_pos - parent_pos


def build_eva_mech():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with tempfile.TemporaryDirectory() as tmp_dir:
        sea = make_pbr_mat("Sea", "armor", "#0e6b58", 0.45, 0.36, tmp_dir, 1.15, multiply_recolor=True)
        mint = make_pbr_mat("Mint", "armor", "#18c996", 0.42, 0.32, tmp_dir, 1.15, multiply_recolor=True)
        foam = make_pbr_mat("Foam", "armor", "#6ef0cc", 0.34, 0.30, tmp_dir, 1.20, multiply_recolor=True)
        steel = make_pbr_mat("Steel", "brushed", "#3a4452", 0.72, 0.34, tmp_dir, 1.40)
        alloy = make_pbr_mat("Alloy", "brushed", "#9aa8b8", 0.80, 0.26, tmp_dir, 1.40)
        carbon = make_pbr_mat("Carbon", "tread", "#29313c", 0.26, 0.56, tmp_dir, 1.65)
        hazard = make_pbr_mat("CourierHazard", "hazard", "#f2b626", 0.22, 0.44, tmp_dir, 1.35)
        glow_cyan = make_emissive_mat("PK_GlowCyan", "#1affcc", "#1affcc", 2.2, 0.16)
        glow_amber = make_emissive_mat("PK_GlowAmber", "#ff5a22", "#ff5a22", 2.0, 0.18)

        # Required exact hierarchy pivots
        pelvis_piv = Vector((0.0, 0.0, 1.48))
        leg_piv = {1: Vector((0.40, 0.0, 1.48)), -1: Vector((-0.40, 0.0, 1.48))}
        shin_piv = {1: Vector((0.40, -0.02, 0.86)), -1: Vector((-0.40, -0.02, 0.86))}
        head_piv = Vector((0.0, -0.08, 2.30))
        arm_piv = {1: Vector((0.68, -0.02, 2.02)), -1: Vector((-0.68, -0.02, 2.02))}

        # ---------------- 1. PELVIS (sleek V-taper hip core + flared blade tassets) ----------------
        p_parts = []
        add_lofted_armor(p_parts, "PelvisFrame", [
            (-0.01, 1.34, 0.20, 0.15, 0.14),
            (0.00, 1.48, 0.34, 0.19, 0.18),
            (0.00, 1.56, 0.23, 0.16, 0.15),
        ], carbon, bevel=0.012)
        # Sharp forward-angled V-codpiece
        cod_prof = [(-0.32, 1.40), (-0.17, 1.58), (0.04, 1.54), (-0.11, 1.21), (-0.23, 1.24)]
        add_hull_prism(p_parts, "PelvisCodpiece", cod_prof, 0.20, sea, taper_top_x=1.22, bevel=0.011)
        add_hull_prism(p_parts, "PelvisCrest", [(-0.35, 1.41), (-0.20, 1.55), (-0.13, 1.51), (-0.22, 1.28)], 0.075, mint, bevel=0.007)
        add_box(p_parts, "PelvisGlow", (0.0, -0.30, 1.42), (0.055, 0.045, 0.11), glow_cyan, rot=(0.24, 0.0, 0.0), bevel=0.005)
        add_hull_prism(p_parts, "RearSkirt", [(0.08, 1.54), (0.33, 1.44), (0.25, 1.28), (0.06, 1.35)], 0.24, steel, bevel=0.011)
        # Flared side hip armor blades swinging outward (+rot_y on +X, -rot_y on -X around top hip hinge)
        for sx in (-1, 1):
            tasset_prof = [(-0.20, 1.55), (0.16, 1.52), (0.22, 1.24), (-0.14, 1.26)]
            add_hull_prism(p_parts, f"HipTassetOuter_{sx}", tasset_prof, 0.075, mint, x_off=sx * 0.44, rot=(0.0, sx * 0.42, 0.0), rot_pivot=(sx * 0.36, 0.0, 1.53), bevel=0.009)
            add_hull_prism(p_parts, f"HipTassetTrim_{sx}", [(-0.18, 1.51), (0.12, 1.48), (0.16, 1.35), (-0.12, 1.37)], 0.036, foam, x_off=sx * 0.47, rot=(0.0, sx * 0.42, 0.0), rot_pivot=(sx * 0.36, 0.0, 1.53), bevel=0.005)
        pelvis = join_at_pivot("Pelvis", p_parts, pelvis_piv)

        # ---------------- 2. LEGS & SHINS (predator armored greaves + calf verniers + 3-claw talons) ----------------
        legs = {}
        for side, suffix in [(1, "L"), (-1, "R")]:
            lpiv = leg_piv[side]
            spiv = shin_piv[side]
            lx = lpiv.x

            # Thigh (LegL / LegR) — centered strictly on lx!
            lg = []
            add_sphere(lg, f"HipBall_{suffix}", (lx, 0.0, 1.48), (0.125, 0.125, 0.12), steel)
            add_cyl(lg, f"FemurCore_{suffix}", (lx, 0.0, 1.18), 0.105, 0.125, 0.62, carbon, segs=12)
            add_lofted_armor(lg, f"ThighCowl_{suffix}", [
                (-0.02, 0.92, 0.135, 0.17, 0.12),
                (-0.06, 1.18, 0.185, 0.24, 0.15),
                (-0.02, 1.44, 0.165, 0.20, 0.14),
            ], sea, x_off=lx, bevel=0.013)
            add_hull_prism(lg, f"ThighEdge_{suffix}", [(-0.26, 1.16), (-0.16, 1.46), (0.04, 1.42), (-0.10, 0.94)], 0.16, mint, x_off=lx, taper_top_x=1.20, bevel=0.01)
            # Swept outer thigh aero-fin flaring cleanly outward (+side rot_y)
            add_hull_prism(lg, f"ThighBladeFin_{suffix}", [(-0.08, 1.10), (0.22, 1.46), (0.26, 1.36), (0.06, 0.96)], 0.045, foam, x_off=lx + side * 0.20, rot=(0.0, side * 0.18, 0.0), rot_pivot=(lx + side * 0.18, 0.08, 1.16), bevel=0.006)
            add_link(lg, f"ThighPiston_{suffix}", Vector((lx + side * 0.12, 0.11, 1.42)), Vector((lx + side * 0.12, 0.14, 0.96)), 0.030, alloy)
            # Forward-jutting spiked knee-blade guard + glowing cyan optic slit
            knee_prof = [(-0.36, 0.90), (-0.15, 1.12), (-0.06, 0.96), (-0.16, 0.78), (-0.28, 0.80)]
            add_hull_prism(lg, f"KneeBlade_{suffix}", knee_prof, 0.19, alloy, x_off=lx, taper_top_x=0.62, bevel=0.009)
            add_box(lg, f"KneeOptic_{suffix}", (lx, -0.31, 0.89), (0.105, 0.04, 0.045), glow_cyan, rot=(0.35, 0.0, 0.0), bevel=0.005)
            leg_obj = join_at_pivot(f"Leg{suffix}", lg, lpiv)

            # Shin + Calf Thrusters + 3-Claw Split-Toe Talon Boots (ShinL / ShinR)
            sh = []
            add_sphere(sh, f"KneeDrum_{suffix}", (lx, -0.02, 0.86), (0.105, 0.115, 0.105), steel)
            add_cyl(sh, f"TibiaCore_{suffix}", (lx, 0.01, 0.52), 0.095, 0.115, 0.66, steel, segs=12)
            add_lofted_armor(sh, f"ShinGreave_{suffix}", [
                (0.00, 0.22, 0.125, 0.15, 0.12),
                (-0.04, 0.52, 0.165, 0.21, 0.16),
                (-0.02, 0.82, 0.145, 0.18, 0.13),
            ], sea, x_off=lx, bevel=0.013)
            add_hull_prism(sh, f"ShinProw_{suffix}", [(-0.24, 0.56), (-0.16, 0.84), (-0.06, 0.80), (-0.13, 0.24)], 0.095, mint, x_off=lx, taper_top_x=0.72, bevel=0.008)
            add_hull_prism(sh, f"ShinAnkleGuard_{suffix}", [(-0.08, 0.38), (0.09, 0.34), (0.12, 0.17), (-0.09, 0.19)], 0.052, alloy, x_off=lx + side * 0.14, rot=(0.0, side * 0.14, 0.0), rot_pivot=(lx + side * 0.14, 0.0, 0.27), bevel=0.006)
            add_link(sh, f"AnklePiston_{suffix}", Vector((lx - side * 0.10, 0.12, 0.66)), Vector((lx - side * 0.10, 0.14, 0.20)), 0.026, alloy)
            # Twin angled calf vernier thrusters with glowing amber exhaust cores
            for tv in (-1, 1):
                tx = lx + tv * 0.09
                add_hull_prism(sh, f"CalfThrusterPod_{suffix}_{tv}", [(0.10, 0.72), (0.28, 0.60), (0.22, 0.42), (0.08, 0.50)], 0.10, steel, x_off=tx, rot=(-0.22, 0.0, 0.0), rot_pivot=(tx, 0.16, 0.58), bevel=0.008)
                add_cyl(sh, f"CalfNozzle_{suffix}_{tv}", (tx, 0.28, 0.44), 0.036, 0.050, 0.12, alloy, rot=(-0.55, 0.0, 0.0), segs=10)
                add_sphere(sh, f"CalfBurn_{suffix}_{tv}", (tx, 0.31, 0.39), (0.030, 0.030, 0.035), glow_amber)

            # Predatory 3-claw split-toe armored boot (z=0.000 bottom flush!)
            add_box(sh, f"AnkleBridge_{suffix}", (lx, 0.00, 0.13), (0.22, 0.27, 0.14), steel, bevel=0.014)
            for toe_s in (-1, 1):
                toe_prof = [(-0.46, 0.00), (-0.42, 0.09), (-0.06, 0.15), (-0.04, 0.00)]
                add_hull_prism(sh, f"FrontClaw_{suffix}_{toe_s}", toe_prof, 0.125, carbon, x_off=lx + toe_s * 0.115, taper_top_x=0.66, rot=(0.0, 0.0, toe_s * -0.22), rot_pivot=(lx + toe_s * 0.08, -0.08, 0.0), bevel=0.008)
                cap_prof = [(-0.41, 0.06), (-0.34, 0.12), (-0.08, 0.16), (-0.10, 0.07)]
                add_hull_prism(sh, f"FrontClawCap_{suffix}_{toe_s}", cap_prof, 0.10, mint, x_off=lx + toe_s * 0.115, taper_top_x=0.70, rot=(0.0, 0.0, toe_s * -0.22), rot_pivot=(lx + toe_s * 0.08, -0.08, 0.0), bevel=0.006)
            add_hull_prism(sh, f"HeelClaw_{suffix}", [(0.02, 0.00), (0.04, 0.16), (0.34, 0.09), (0.38, 0.00)], 0.17, steel, x_off=lx, taper_top_x=0.66, bevel=0.008)
            add_box(sh, f"FootAnchorPlate_{suffix}", (lx, -0.04, 0.03), (0.23, 0.40, 0.06), carbon, bevel=0.008)
            shin_obj = join_at_pivot(f"Shin{suffix}", sh, spiv)
            legs[suffix] = (leg_obj, shin_obj)

        # ---------------- 3. TORSO (wasp waist, 3-rib EVA abdomen, V-chest, stealth wing pack, swept blade pylons) ----------------
        t_parts = []
        # Pinched robotic wasp spine + exposed hydraulic pistons (~0.36m narrow waist)
        add_cyl(t_parts, "SpineCore", (0.0, 0.02, 1.68), 0.15, 0.18, 0.46, carbon, segs=14)
        for sx in (-1, 1):
            add_link(t_parts, f"WaistPiston_{sx}", Vector((sx * 0.20, -0.08, 1.50)), Vector((sx * 0.14, -0.06, 1.84)), 0.032, alloy)
            add_link(t_parts, f"BackPiston_{sx}", Vector((sx * 0.16, 0.15, 1.52)), Vector((sx * 0.21, 0.17, 1.86)), 0.030, alloy)
        for ri, (rz, rw, rd) in enumerate([(1.57, 0.32, 0.29), (1.68, 0.37, 0.32), (1.79, 0.44, 0.35)]):
            add_lofted_armor(t_parts, f"AbRib_{ri}", [
                (-0.02, rz - 0.045, rw * 0.46, rd * 0.54, rd * 0.42),
                (-0.03, rz + 0.045, rw * 0.52, rd * 0.60, rd * 0.44),
            ], sea if ri % 2 == 0 else steel, bevel=0.009)
            add_box(t_parts, f"AbAccent_{ri}", (0.0, -rd * 0.58, rz), (rw * 0.46, 0.042, 0.036), mint if ri == 1 else foam, rot=(0.18, 0.0, 0.0), bevel=0.005)

        # Broad V-chest predator ribcage (sculpted thorax expanding outward up to shoulders)
        add_lofted_armor(t_parts, "ChestInnerCore", [
            (-0.01, 1.80, 0.25, 0.21, 0.19),
            (-0.04, 2.04, 0.54, 0.33, 0.25),
            (-0.02, 2.25, 0.46, 0.26, 0.23),
        ], steel, bevel=0.015)
        for sx in (-1, 1):
            # Angled forward-thrust V-chest armor cowls rotated around own center!
            pec_prof = [(-0.43, 2.02), (-0.33, 2.22), (0.04, 2.24), (0.02, 1.88), (-0.27, 1.86)]
            add_hull_prism(t_parts, f"PecPlate_{sx}", pec_prof, 0.36, sea, x_off=sx * 0.31, taper_top_x=1.18, rot=(0.0, sx * 0.14, sx * -0.22), rot_pivot=(sx * 0.31, -0.18, 2.04), bevel=0.013)
            add_hull_prism(t_parts, f"PecVane_{sx}", [(-0.45, 2.03), (-0.29, 2.18), (-0.17, 2.14), (-0.23, 1.92)], 0.13, mint, x_off=sx * 0.34, rot=(0.0, sx * 0.12, sx * -0.24), rot_pivot=(sx * 0.34, -0.28, 2.04), bevel=0.009)
            add_box(t_parts, f"ClavicleStrip_{sx}", (sx * 0.35, -0.30, 2.21), (0.30, 0.11, 0.052), foam, rot=(0.24, sx * 0.16, sx * -0.16), bevel=0.007)

        # Armored S2-Core titanium iris + glowing cyan reactor orb
        add_cyl(t_parts, "S2IrisBezel", (0.0, -0.35, 2.02), 0.16, 0.18, 0.08, alloy, rot=(math.pi * 0.5, 0.0, 0.0), segs=18)
        add_cyl(t_parts, "S2DarkRing", (0.0, -0.37, 2.02), 0.13, 0.13, 0.06, carbon, rot=(math.pi * 0.5, 0.0, 0.0), segs=18)
        add_sphere(t_parts, "S2Core", (0.0, -0.38, 2.02), (0.11, 0.06, 0.11), glow_cyan)

        # Predator high collar shroud framing the sunken head
        for sx in (-1, 1):
            collar_prof = [(-0.22, 2.22), (0.02, 2.48), (0.28, 2.40), (0.24, 2.20)]
            add_hull_prism(t_parts, f"CollarWing_{sx}", collar_prof, 0.10, mint, x_off=sx * 0.25, rot=(0.0, sx * 0.22, sx * -0.12), rot_pivot=(sx * 0.25, 0.0, 2.22), bevel=0.009)
        add_hull_prism(t_parts, "NapeShield", [(0.12, 2.22), (0.32, 2.52), (0.42, 2.38), (0.24, 2.16)], 0.32, sea, bevel=0.011)

        # Sleek swept-back stealth "Turbo-Delivery" wing thruster pod (Zero fridge box!)
        spine_prof = [(0.15, 1.88), (0.46, 2.28), (0.72, 2.14), (0.64, 1.82), (0.22, 1.72)]
        add_hull_prism(t_parts, "ThrusterCoreSpine", spine_prof, 0.30, steel, bevel=0.014)
        add_hull_prism(t_parts, "DorsalBladeFin", [(0.34, 2.22), (0.74, 2.68), (0.80, 2.44), (0.50, 2.10)], 0.055, foam, bevel=0.007)
        for sx in (-1, 1):
            wing_prof = [(0.26, 2.10), (0.66, 2.34), (0.88, 2.18), (0.48, 1.94)]
            wpiv = (sx * 0.26, 0.42, 2.12)
            add_hull_prism(t_parts, f"TurboWing_{sx}", wing_prof, 0.38, mint, x_off=sx * 0.44, taper_top_x=0.72, rot=(0.0, sx * 0.32, sx * -0.32), rot_pivot=wpiv, bevel=0.011)
            add_hull_prism(t_parts, f"CourierWingHazard_{sx}", [(0.42, 2.185), (0.70, 2.325), (0.76, 2.245), (0.48, 2.085)], 0.24, hazard, x_off=sx * 0.50, rot=(0.0, sx * 0.32, sx * -0.32), rot_pivot=wpiv, bevel=0.007)
            add_cyl(t_parts, f"JetHousing_{sx}", (sx * 0.30, 0.58, 1.96), 0.12, 0.15, 0.36, carbon, rot=(1.08, 0.0, sx * -0.18), segs=12)
            add_cyl(t_parts, f"JetNozzle_{sx}", (sx * 0.34, 0.74, 1.89), 0.095, 0.12, 0.14, alloy, rot=(1.08, 0.0, sx * -0.18), segs=12)
            add_sphere(t_parts, f"JetExhaust_{sx}", (sx * 0.36, 0.78, 1.87), (0.072, 0.072, 0.072), glow_amber)
        add_box(t_parts, "SpineCyanCell", (0.0, 0.60, 2.10), (0.12, 0.08, 0.24), glow_cyan, rot=(0.45, 0.0, 0.0), bevel=0.007)

        # Towering swept knife-edged EVA shoulder blade-pylons flaring OUTWARD (+sx * 0.26) around shoulder base!
        for sx in (-1, 1):
            py_piv = (sx * 0.62, 0.02, 2.14)
            py_rot = (-0.18, sx * 0.26, 0.0)
            pylon_prof = [(-0.18, 2.12), (-0.04, 3.16), (0.16, 3.24), (0.28, 2.60), (0.16, 2.10)]
            add_hull_prism(t_parts, f"BladePylon_{sx}", pylon_prof, 0.15, mint, x_off=sx * 0.64, taper_top_x=0.60, rot=py_rot, rot_pivot=py_piv, bevel=0.011)
            add_hull_prism(t_parts, f"BladePylonEdge_{sx}", [(-0.22, 2.18), (-0.08, 3.18), (0.04, 3.22), (-0.08, 2.16)], 0.06, sea, x_off=sx * 0.64, rot=py_rot, rot_pivot=py_piv, bevel=0.006)
            add_hull_prism(t_parts, f"BladePylonTip_{sx}", [(-0.05, 3.04), (0.02, 3.28), (0.18, 3.25), (0.16, 3.00)], 0.11, foam, x_off=sx * 0.64, taper_top_x=0.55, rot=py_rot, rot_pivot=py_piv, bevel=0.006)
            # Vertical glowing vent baked directly onto pylon face using same pivot!
            add_hull_prism(t_parts, f"PylonGlowVent_{sx}", [(-0.13, 2.40), (-0.13, 2.86), (-0.05, 2.86), (-0.05, 2.40)], 0.06, glow_cyan, x_off=sx * 0.68, rot=py_rot, rot_pivot=py_piv, bevel=0.005)
        torso = join_at_pivot("Torso", t_parts, pelvis_piv)

        # ---------------- 4. HEAD (predator snouted wedge, sunken brow, twin slanted eyes, EVA blade-horn) ----------------
        h_parts = []
        nz = head_piv.z
        ny = head_piv.y
        add_cyl(h_parts, "NeckPiston", (0.0, ny + 0.02, nz + 0.04), 0.092, 0.11, 0.14, carbon, rot=(0.18, 0.0, 0.0), segs=12)
        skull_prof = [(-0.34, 2.39), (-0.31, 2.50), (-0.08, 2.62), (0.20, 2.58), (0.24, 2.42), (0.04, 2.34)]
        add_hull_prism(h_parts, "PredatorHelm", skull_prof, 0.28, mint, taper_top_x=0.72, bevel=0.012)
        jaw_prof = [(-0.36, 2.36), (-0.28, 2.44), (-0.08, 2.42), (-0.14, 2.30)]
        add_hull_prism(h_parts, "JawWedge", jaw_prof, 0.20, alloy, taper_top_x=0.74, bevel=0.008)
        for sx in (-1, 1):
            cheek_prof = [(-0.33, 2.37), (-0.24, 2.48), (-0.02, 2.50), (-0.04, 2.35)]
            add_hull_prism(h_parts, f"CheekMandible_{sx}", cheek_prof, 0.062, sea, x_off=sx * 0.14, rot=(0.0, sx * 0.12, sx * -0.14), rot_pivot=(sx * 0.12, -0.18, 2.42), bevel=0.006)
            add_box(h_parts, f"OpticEye_{sx}", (sx * 0.075, -0.31, 2.48), (0.095, 0.045, 0.036), glow_cyan, rot=(0.15, sx * 0.28, sx * -0.22), bevel=0.004)
            add_hull_prism(h_parts, f"HeadFin_{sx}", [(0.04, 2.54), (0.36, 2.86), (0.40, 2.78), (0.14, 2.48)], 0.032, alloy, x_off=sx * 0.12, rot=(0.0, sx * 0.16, 0.0), rot_pivot=(sx * 0.12, 0.08, 2.54), bevel=0.004)
        add_box(h_parts, "BrowRidge", (0.0, -0.32, 2.52), (0.24, 0.11, 0.055), sea, rot=(0.24, 0.0, 0.0), bevel=0.008)
        add_hull_prism(h_parts, "DorsalCrest", [(-0.18, 2.58), (0.02, 2.70), (0.26, 2.66), (0.16, 2.54)], 0.072, foam, bevel=0.006)
        horn_prof = [(-0.32, 2.54), (-0.42, 2.94), (-0.31, 2.97), (-0.19, 2.54)]
        add_hull_prism(h_parts, "EvaHorn", horn_prof, 0.055, foam, taper_top_x=0.55, bevel=0.006)
        add_box(h_parts, "ForeheadBeacon", (0.0, -0.28, 2.56), (0.048, 0.05, 0.06), glow_cyan, bevel=0.004)
        head = join_at_pivot("Head", h_parts, head_piv)

        # ---------------- 5. ARMS (Swept Pauldrons + Heavy Twin-Rail Plasma Accelerator & Pulse-Carbine+Pike) ----------------
        arms = []
        for side, suffix in [(1, "L"), (-1, "R")]:
            apiv = arm_piv[side]
            ax = apiv.x
            az = apiv.z
            a = []

            add_sphere(a, f"ShoulderBall_{suffix}", (ax * 0.88, -0.02, az), (0.135, 0.135, 0.135), steel)
            pauld_piv = (ax, -0.02, az + 0.04)
            pauld_rot = (0.0, side * 0.28, 0.0)
            pauld_prof = [(-0.26, az + 0.02), (-0.12, az + 0.24), (0.26, az + 0.20), (0.22, az - 0.04), (-0.18, az - 0.06)]
            add_hull_prism(a, f"Pauldron_{suffix}", pauld_prof, 0.25, mint, x_off=ax + side * 0.10, taper_top_x=0.72, rot=pauld_rot, rot_pivot=pauld_piv, bevel=0.011)
            add_hull_prism(a, f"PauldronTrim_{suffix}", [(-0.22, az + 0.10), (-0.08, az + 0.28), (0.16, az + 0.24), (0.06, az + 0.12)], 0.16, foam, x_off=ax + side * 0.12, rot=pauld_rot, rot_pivot=pauld_piv, bevel=0.007)

            arm_x = ax + side * 0.10
            add_cyl(a, f"UpperArmBone_{suffix}", (arm_x, -0.04, az - 0.22), 0.088, 0.095, 0.36, carbon, rot=(-0.20, 0.0, 0.0), segs=12)
            add_lofted_armor(a, f"BicepArmor_{suffix}", [
                (-0.07, az - 0.34, 0.105, 0.11, 0.10),
                (-0.04, az - 0.14, 0.125, 0.13, 0.12),
            ], sea, x_off=arm_x, bevel=0.009)
            add_sphere(a, f"ElbowJoint_{suffix}", (arm_x, -0.09, az - 0.42), (0.11, 0.11, 0.11), alloy)
            add_box(a, f"ElbowFin_{suffix}", (arm_x + side * 0.06, -0.02, az - 0.42), (0.07, 0.18, 0.16), sea, rot=(0.25, 0.0, 0.0), bevel=0.008)

            wy = az - 0.44
            wx = arm_x
            if side == -1:
                # ArmR (-X): Heavy Twin-Rail Plasma Accelerator ("Рельса")
                add_lofted_armor(a, "RailBreech", [
                    (-0.46, wy - 0.10, 0.14, 0.24, 0.20),
                    (-0.42, wy + 0.12, 0.13, 0.22, 0.18),
                ], sea, x_off=wx, bevel=0.012)
                shroud_prof = [(-0.78, wy + 0.08), (-0.70, wy + 0.16), (-0.16, wy + 0.14), (-0.14, wy - 0.08), (-0.64, wy - 0.12)]
                add_hull_prism(a, "RailShroud", shroud_prof, 0.075, mint, x_off=wx - 0.14, rot=(0.0, -0.14, 0.0), rot_pivot=(wx - 0.10, -0.44, wy), bevel=0.008)
                add_box(a, "UpperRail", (wx, -0.82, wy + 0.078), (0.13, 0.96, 0.068), carbon, bevel=0.009)
                add_box(a, "LowerRail", (wx, -0.82, wy - 0.078), (0.13, 0.96, 0.068), carbon, bevel=0.009)
                add_box(a, "RailCorePlasma", (wx, -0.80, wy), (0.08, 0.84, 0.058), glow_cyan, bevel=0.005)
                for ci, cy in enumerate((-0.46, -0.68, -0.90, -1.10)):
                    add_box(a, f"InductorRing_{ci}", (wx, cy, wy), (0.17, 0.048, 0.19), alloy, bevel=0.006)
                add_hull_prism(a, "RailMuzzle", [(-1.34, wy + 0.03), (-1.24, wy + 0.115), (-1.14, wy + 0.09), (-1.14, wy - 0.09), (-1.26, wy - 0.105)], 0.16, foam, x_off=wx, bevel=0.007)
            else:
                # ArmL (+X): Pulse-Rail Carbine + Twin-Prong "Longinus" Energy Pike/Blade
                add_lofted_armor(a, "CarbineGauntlet", [
                    (-0.42, wy - 0.09, 0.13, 0.20, 0.18),
                    (-0.38, wy + 0.11, 0.12, 0.18, 0.16),
                ], sea, x_off=wx, bevel=0.011)
                shield_prof = [(-0.74, wy + 0.02), (-0.54, wy + 0.16), (-0.12, wy + 0.14), (-0.16, wy - 0.10), (-0.64, wy - 0.10)]
                add_hull_prism(a, "ArmBuckler", shield_prof, 0.065, mint, x_off=wx + 0.14, rot=(0.0, 0.18, 0.0), rot_pivot=(wx + 0.10, -0.44, wy), bevel=0.008)
                add_box(a, "PulseBarrel", (wx, -0.64, wy + 0.04), (0.105, 0.60, 0.09), carbon, bevel=0.009)
                add_box(a, "PulseGlow", (wx, -0.76, wy + 0.05), (0.058, 0.30, 0.046), glow_cyan, bevel=0.004)
                add_cyl(a, "PulseMuzzle", (wx, -0.96, wy + 0.04), 0.044, 0.052, 0.16, alloy, rot=(math.pi * 0.5, 0.0, 0.0), segs=10)
                for pr_z in (-0.075, 0.025):
                    blade_prof = [(-1.38, wy + pr_z), (-0.88, wy + pr_z + 0.036), (-0.42, wy + pr_z + 0.026), (-0.42, wy + pr_z - 0.022), (-0.96, wy + pr_z - 0.026)]
                    add_hull_prism(a, f"EnergyProng_{pr_z}", blade_prof, 0.044, glow_cyan, x_off=wx + 0.04, bevel=0.004)
                add_box(a, "PikeEmitterMount", (wx + 0.04, -0.46, wy - 0.03), (0.08, 0.24, 0.13), foam, bevel=0.007)

            arm_obj = join_at_pivot(f"Arm{suffix}", a, apiv)
            arms.append(arm_obj)

        # ---------------- 6. WIRE EXACT PARENT HIERARCHY ----------------
        parent_keep_world(torso, pelvis)
        parent_keep_world(head, torso)
        for ao in arms:
            parent_keep_world(ao, torso)
        for leg_obj, shin_obj in legs.values():
            parent_keep_world(leg_obj, pelvis)
            parent_keep_world(shin_obj, leg_obj)

        bpy.context.view_layer.update()
        mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        xs = [(o.matrix_world @ v.co).x for o in mesh_objs for v in o.data.vertices]
        ys = [(o.matrix_world @ v.co).y for o in mesh_objs for v in o.data.vertices]
        zs = [(o.matrix_world @ v.co).z for o in mesh_objs for v in o.data.vertices]
        z_min, z_max = min(zs), max(zs)
        tris = sum(len(o.data.polygons) for o in mesh_objs)
        print(f"EVA_MECH_HQ x=[{min(xs):.2f},{max(xs):.2f}] y=[{min(ys):.2f},{max(ys):.2f}] z=[{z_min:.3f},{z_max:.3f}] tris={tris} nodes={[o.name for o in mesh_objs]}")
        assert -0.01 <= z_min <= 0.02, f"EVA boots not grounded: z_min={z_min}"

        bpy.ops.export_scene.gltf(
            filepath=OUT_GLB,
            export_format="GLB",
            export_materials="EXPORT",
            export_image_format="AUTO",
            export_yup=True,
            export_texcoords=True,
            export_normals=True,
            export_apply=False,
        )

        center = Vector(((min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5, (z_min + z_max) * 0.5))
        render_preview(center, tmp_dir)


def render_preview(target: Vector, tmp_dir: str) -> None:
    scene = bpy.context.scene
    cam_d = bpy.data.cameras.new("PrevCam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = 3.9
    cam_d.clip_end = 500.0
    cam = bpy.data.objects.new("PrevCam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam

    def add_sun(nm, pos, e, col):
        ld = bpy.data.lights.new(nm, type="SUN")
        ld.energy = e
        ld.color = col
        lo = bpy.data.objects.new(nm, ld)
        scene.collection.objects.link(lo)
        lo.location = target + Vector(pos)
        lo.rotation_euler = (target - lo.location).to_track_quat("-Z", "Y").to_euler()

    add_sun("KeySun", (-12, -14, 18), 2.8, (1.0, 0.96, 0.90))
    add_sun("RimSun", (12, 12, 10), 1.2, (0.65, 0.85, 1.0))

    if scene.world is None:
        scene.world = bpy.data.worlds.new("W")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.11, 0.16, 0.22, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"

    views = [
        ("front34", Vector((-0.72, -0.78, 0.42)).normalized() * 14.0),
        ("rear34", Vector((0.76, 0.74, 0.42)).normalized() * 14.0),
        ("side", Vector((-1.0, -0.05, 0.16)).normalized() * 14.0),
    ]
    sheet = np.zeros((512, 1536, 3), dtype=np.float32)
    for idx, (tag, off) in enumerate(views):
        cam.location = target + off
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        tp = os.path.join(tmp_dir, f"{tag}.png")
        scene.render.filepath = tp
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(tp, check_existing=False)
        px = np.array(im.pixels[:], dtype=np.float32).reshape((512, 512, 4))[::-1, :, :3]
        bpy.data.images.remove(im)
        sheet[:, idx * 512:(idx + 1) * 512, :] = np.clip(px, 0.0, 1.0) ** (1.0 / 2.2)

    os.makedirs(os.path.dirname(PREVIEW_PNG), exist_ok=True)
    save_png_srgb(sheet, PREVIEW_PNG)
    print("SAVED_PREVIEW", PREVIEW_PNG)


if __name__ == "__main__":
    build_eva_mech()
