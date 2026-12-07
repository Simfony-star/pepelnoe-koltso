"""Build high-detail twin-barrel heavy dreadnought assets/models/mammoth_zhek.glb.

Preserves animated child hierarchy & orientation:
  - Root Hull (origin (0,0,0), treads grounded z_min in [0.00, 0.03], front -Y)
    - SpiralDrill (pivot (0.0, -1.32, 0.58), pointing -Y)
    - Turret (pivot (0.0, 0.14, 1.08))
      - BarrelL (pivot (+0.34, -0.46, 1.44))
      - BarrelR (pivot (-0.34, -0.46, 1.44))

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python-exit-code 1 --python "C:/Users/Simfony/Desktop/ms/art_src/make_mammoth_zhek_hq.py"
"""
import math
import os
import struct
import tempfile
import zlib
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

OUT_GLB = r"C:\Users\Simfony\Desktop\ms\assets\models\mammoth_zhek.glb"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\mammoth_after.png"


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


def _height_to_normal(height: np.ndarray, strength: float = 2.0) -> np.ndarray:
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
        alb = np.where(groove[:, :, None], alb * 0.68, alb * 1.12)
        h = np.where(groove, 0.22, 0.80)
    elif kind == "hazard":
        diag = ((u + v) * 4.0) % 1.0
        dark = diag < 0.48
        y_col = np.array(hex_srgb("#f0b424"), dtype=np.float32).reshape((1, 1, 3))
        d_col = np.array(hex_srgb("#20242a"), dtype=np.float32).reshape((1, 1, 3))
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
    im_a.name = f"mz_{name}_a"
    im_a.pack()
    im_n = bpy.data.images.load(nrm_p, check_existing=False)
    im_n.name = f"mz_{name}_n"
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

    mat["mz_uv_scale"] = uv_scale
    return mat


def make_emissive_mat(name: str, hex_col: str, em_hex: str, strength: float, roughness: float = 0.2):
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


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel: float = 0.02, segs: int = 1):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segs, affect="EDGES", clamp_overlap=True)
    obj = add_bm(parts, name, bm, mat, smooth=False)
    obj.location = loc
    obj.rotation_euler = rot
    return obj


def add_cyl(parts: list, name: str, loc, r_top: float, r_bot: float, depth: float, mat, rot=(0.0, 0.0, 0.0), segs: int = 16, smooth: bool = True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r_bot, radius2=r_top, depth=depth)
    obj = add_bm(parts, name, bm, mat, smooth=smooth)
    obj.location = loc
    obj.rotation_euler = rot
    return obj


def add_hull_prism(parts: list, name: str, profile_yz: list[tuple[float, float]], width: float, mat, bevel: float = 0.025):
    """Extrude a 2D (y, z) polygon symmetrically across +-X with beveled edges."""
    bm = bmesh.new()
    hx = width * 0.5
    v_pos = [bm.verts.new((hx, py, pz)) for (py, pz) in profile_yz]
    v_neg = [bm.verts.new((-hx, py, pz)) for (py, pz) in profile_yz]
    bm.faces.new(v_pos)
    bm.faces.new(list(reversed(v_neg)))
    n = len(profile_yz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([v_neg[i], v_neg[j], v_pos[j], v_pos[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    return add_bm(parts, name, bm, mat, smooth=False)


def add_octa_turret(parts: list, name: str, loc, sx_bot: float, sy_bot: float, sx_top: float, sy_top: float, h: float, mat, bevel: float = 0.035):
    """Create chamfered octagonal turret block with sloped sides and chamfered corners."""
    bm = bmesh.new()
    def ring(sx, sy, z):
        chx, chy = sx * 0.24, sy * 0.22
        pts = [
            (sx - chx, -sy), (sx, -sy + chy),
            (sx, sy - chy), (sx - chx, sy),
            (-sx + chx, sy), (-sx, sy - chy),
            (-sx, -sy + chy), (-sx + chx, -sy),
        ]
        return [bm.verts.new((px, py, z)) for (px, py) in pts]

    bot = ring(sx_bot * 0.5, sy_bot * 0.5, -h * 0.5)
    top = ring(sx_top * 0.5, sy_top * 0.5, h * 0.5)
    bm.faces.new(list(reversed(bot)))
    bm.faces.new(top)
    for i in range(8):
        j = (i + 1) % 8
        bm.faces.new([bot[i], bot[j], top[j], top[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    obj = add_bm(parts, name, bm, mat, smooth=False)
    obj.location = loc
    return obj


def project_box_uvs(obj) -> None:
    mesh = obj.data
    mw = obj.matrix_world
    rot_m = mw.to_3x3()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    scales = {i: float(ms.material.get("mz_uv_scale", 1.0)) if ms.material else 1.0 for i, ms in enumerate(obj.material_slots)}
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
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = name
    for v in joined.data.vertices:
        v.co -= pivot_world
    joined.location = pivot_world
    joined.data.update()
    project_box_uvs(joined)
    bpy.ops.object.select_all(action="DESELECT")
    return joined


def parent_keep_world(child, parent) -> None:
    bpy.context.view_layer.update()
    inv = parent.matrix_world.inverted()
    child.parent = parent
    child.matrix_parent_inverse = inv


def build_mammoth():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with tempfile.TemporaryDirectory() as tmp_dir:
        oxide = make_pbr_mat("Oxide", "armor", "#8f2c20", 0.36, 0.38, tmp_dir, 0.85, multiply_recolor=True)
        saffron = make_pbr_mat("Saffron", "armor", "#e68a1e", 0.34, 0.34, tmp_dir, 0.85, multiply_recolor=True)
        steel = make_pbr_mat("Steel", "brushed", "#3a424e", 0.78, 0.30, tmp_dir, 1.15)
        iron = make_pbr_mat("Iron", "tread", "#252a32", 0.40, 0.65, tmp_dir, 1.60)
        brass = make_pbr_mat("Brass", "brushed", "#d49a3a", 0.86, 0.24, tmp_dir, 1.25)
        alloy = make_pbr_mat("Alloy", "brushed", "#9aa6b4", 0.84, 0.24, tmp_dir, 1.15)
        hazard = make_pbr_mat("Hazard", "hazard", "#f0b424", 0.20, 0.42, tmp_dir, 1.30)
        glow = make_emissive_mat("PK_GlowAmber", "#ff962a", "#ff8a24", 2.6, 0.18)

        # ---------------- 1. HULL (root at (0,0,0), front -Y) ----------------
        h = []
        # Sculpted main lower/mid hull prism (sloped front prow & angled rear deck)
        hull_prof = [
            (-1.26, 0.32),
            (-1.32, 0.56),
            (-0.98, 0.86),
            (1.16, 0.88),
            (1.30, 0.52),
            (1.18, 0.26),
        ]
        add_hull_prism(h, "HullBody", hull_prof, 1.70, oxide, bevel=0.03)
        # Upper sloped glacis prow in Saffron with reinforced steel spine
        add_box(h, "UpperGlacis", (0.0, -0.94, 0.82), (1.46, 0.68, 0.16), saffron, rot=(0.30, 0.0, 0.0), bevel=0.025)
        for rx in (-0.42, 0.0, 0.42):
            add_box(h, f"GlacisRib_{rx}", (rx, -0.98, 0.88), (0.09, 0.62, 0.08), steel, rot=(0.30, 0.0, 0.0), bevel=0.012)
        # Lower steel dozer ram cheeks flanking the drill mount
        add_box(h, "RamCenter", (0.0, -1.28, 0.30), (1.72, 0.22, 0.24), steel, rot=(0.18, 0.0, 0.0), bevel=0.022)
        for sx in (-1, 1):
            add_box(h, f"RamCheek_{sx}", (sx * 0.64, -1.32, 0.46), (0.38, 0.24, 0.34), saffron, rot=(0.14, sx * -0.18, 0.0), bevel=0.02)
            # Recessed armored headlight cages + glowing amber lenses
            add_box(h, f"LightHood_{sx}", (sx * 0.68, -1.16, 0.78), (0.26, 0.18, 0.16), steel, bevel=0.015)
            add_box(h, f"LightLens_{sx}", (sx * 0.68, -1.25, 0.77), (0.18, 0.05, 0.09), glow, bevel=0.006)

        # Raised top deck, cooling turbine deck, furnace grilles, brass pipes, exhaust stacks
        add_box(h, "HullDeck", (0.0, 0.08, 0.90), (1.52, 1.98, 0.12), steel, bevel=0.022)
        add_box(h, "EngineBay", (0.0, 0.94, 0.96), (1.36, 0.72, 0.22), oxide, bevel=0.025)
        for lx in (-0.36, -0.12, 0.12, 0.36):
            add_box(h, f"FurnaceSlot_{lx}", (lx, 0.96, 1.07), (0.16, 0.44, 0.04), glow, bevel=0.005)
            add_box(h, f"LouvreBar_{lx}", (lx, 0.96, 1.09), (0.19, 0.06, 0.04), iron, bevel=0.005)
        add_cyl(h, "TurretRing", (0.0, 0.14, 1.00), 0.78, 0.86, 0.16, steel, segs=28)

        for sx in (-1, 1):
            # Pressurized brass ZHEK steam pipes + elbow collars
            add_cyl(h, f"BrassPipe_{sx}", (sx * 0.66, 0.56, 0.98), 0.09, 0.09, 0.88, brass, rot=(math.pi * 0.5, 0.0, 0.0), segs=12)
            add_cyl(h, f"PipeCollarF_{sx}", (sx * 0.66, 0.18, 0.98), 0.12, 0.12, 0.09, saffron, rot=(math.pi * 0.5, 0.0, 0.0), segs=12)
            add_cyl(h, f"PipeCollarR_{sx}", (sx * 0.66, 0.94, 0.98), 0.12, 0.12, 0.09, saffron, rot=(math.pi * 0.5, 0.0, 0.0), segs=12)
            # Angled twin heavy smoke stacks with heat shields & caps
            add_cyl(h, f"Stack_{sx}", (sx * 0.56, 1.24, 1.14), 0.11, 0.13, 0.72, steel, rot=(-0.24, sx * 0.08, 0.0), segs=14)
            add_cyl(h, f"StackCap_{sx}", (sx * 0.59, 1.32, 1.49), 0.15, 0.12, 0.09, brass, rot=(-0.24, sx * 0.08, 0.0), segs=14)
            add_cyl(h, f"StackGlow_{sx}", (sx * 0.59, 1.33, 1.52), 0.09, 0.09, 0.04, glow, rot=(-0.24, sx * 0.08, 0.0), segs=12)

            # Quad trapezoidal armored tread sponsons (front -0.72, rear +0.72)
            for ty, is_front in [(-0.70, True), (0.70, False)]:
                tx = sx * 1.02
                t_prof = [
                    (ty - 0.52, 0.16),
                    (ty - 0.62, 0.42),
                    (ty - 0.46, 0.62),
                    (ty + 0.46, 0.62),
                    (ty + 0.62, 0.42),
                    (ty + 0.52, 0.16),
                    (ty + 0.38, 0.01),
                    (ty - 0.38, 0.01),
                ]
                tcore = add_hull_prism(h, f"TreadCore_{sx}_{ty}", t_prof, 0.50, iron, bevel=0.025)
                tcore.location.x = tx
                # Moving track cleat ribs across top & front slope
                for ci in range(-3, 4):
                    add_box(h, f"Cleat_{sx}_{ty}_{ci}", (tx, ty + ci * 0.14, 0.63), (0.52, 0.06, 0.03), steel, bevel=0.004)
                for wi in (-0.34, 0.0, 0.34):
                    add_cyl(h, f"Wheel_{sx}_{ty}_{wi}", (tx + sx * 0.22, ty + wi, 0.24), 0.16, 0.16, 0.10, steel, rot=(0.0, math.pi * 0.5, 0.0), segs=14)
                    add_cyl(h, f"WheelHub_{sx}_{ty}_{wi}", (tx + sx * 0.26, ty + wi, 0.24), 0.08, 0.08, 0.06, alloy, rot=(0.0, math.pi * 0.5, 0.0), segs=10)
                # Front & rear heavy drive sprockets
                for sp_y in (ty - 0.48, ty + 0.48):
                    add_cyl(h, f"Sprocket_{sx}_{sp_y}", (tx + sx * 0.22, sp_y, 0.40), 0.14, 0.14, 0.11, brass, rot=(0.0, math.pi * 0.5, 0.0), segs=12)
                # Sloped heavy armored mudguard skirt + Hazard chevron apron
                add_box(h, f"Skirt_{sx}_{ty}", (tx, ty, 0.68), (0.58, 1.12, 0.12), saffron, bevel=0.02)
                add_box(h, f"SkirtTop_{sx}_{ty}", (tx - sx * 0.04, ty, 0.76), (0.46, 0.94, 0.06), oxide, bevel=0.01)
                if is_front:
                    add_box(h, f"HazardGuard_{sx}", (tx, ty - 0.58, 0.54), (0.56, 0.14, 0.22), hazard, rot=(0.45, 0.0, 0.0), bevel=0.012)
                # Angled ERA reactive armor tiles on outer sponson skirt
                for ea in (-0.32, 0.0, 0.32):
                    add_box(h, f"ERA_{sx}_{ty}_{ea}", (tx + sx * 0.29, ty + ea, 0.58), (0.10, 0.24, 0.18), oxide, rot=(0.0, sx * 0.18, 0.0), bevel=0.012)

        hull = join_at_pivot("Hull", h, Vector((0.0, 0.0, 0.0)))

        # ---------------- 2. SPIRAL DRILL (front -Y bumper bore) ----------------
        dpiv = Vector((0.0, -1.32, 0.58))
        d = []
        add_cyl(d, "DrillCollar", (0.0, -1.32, 0.58), 0.42, 0.44, 0.18, steel, rot=(math.pi * 0.5, 0.0, 0.0), segs=20)
        add_cyl(d, "DrillBase", (0.0, -1.52, 0.58), 0.28, 0.40, 0.32, iron, rot=(math.pi * 0.5, 0.0, 0.0), segs=18)
        add_cyl(d, "DrillCone", (0.0, -1.84, 0.58), 0.12, 0.28, 0.36, brass, rot=(math.pi * 0.5, 0.0, 0.0), segs=18)
        add_cyl(d, "DrillTip", (0.0, -2.14, 0.58), 0.01, 0.12, 0.26, alloy, rot=(math.pi * 0.5, 0.0, 0.0), segs=14)
        for bi in range(3):
            base_a = bi * (math.tau / 3.0)
            for st in range(5):
                y_pos = -1.42 - st * 0.15
                rad = 0.38 - st * 0.068
                a_st = base_a + st * 0.48
                bx = math.cos(a_st) * rad
                bz = 0.58 + math.sin(a_st) * rad
                blade_mat = glow if st >= 3 else (brass if st == 0 else alloy)
                add_box(d, f"AugerBlade_{bi}_{st}", (bx, y_pos, bz), (0.07, 0.18, 0.12), blade_mat, rot=(0.24, a_st, 0.45), bevel=0.01)
        drill = join_at_pivot("SpiralDrill", d, dpiv)

        # ---------------- 3. FORTRESS TURRET ----------------
        tpiv = Vector((0.0, 0.14, 1.08))
        t = []
        add_octa_turret(t, "TurretHull", (0.0, 0.16, 1.32), 1.62, 1.56, 1.28, 1.26, 0.48, saffron, bevel=0.04)
        add_octa_turret(t, "TurretCap", (0.0, 0.16, 1.58), 1.22, 1.18, 1.06, 1.04, 0.10, oxide, bevel=0.02)
        add_box(t, "TurretFrontPlate", (0.0, -0.50, 1.34), (1.16, 0.34, 0.38), steel, rot=(0.24, 0.0, 0.0), bevel=0.025)
        add_box(t, "TurretBustle", (0.0, 0.96, 1.36), (1.18, 0.46, 0.36), oxide, bevel=0.03)
        # Rear spare 152mm shell drums + stowage bar
        for sx in (-0.34, 0.34):
            add_cyl(t, f"SpareDrum_{sx}", (sx, 1.22, 1.38), 0.12, 0.12, 0.32, brass, rot=(0.0, math.pi * 0.5, 0.0), segs=12)
        # Cupola + hatch + optical rangefinder + municipal rotating strobe + radar mast
        add_cyl(t, "CupolaBase", (-0.34, 0.24, 1.70), 0.24, 0.28, 0.18, steel, segs=16)
        add_cyl(t, "CupolaLid", (-0.34, 0.24, 1.81), 0.20, 0.24, 0.06, saffron, segs=16)
        add_box(t, "CommanderHatch", (0.28, 0.22, 1.66), (0.34, 0.36, 0.08), steel, bevel=0.015)
        add_box(t, "OpticBox", (0.42, -0.26, 1.68), (0.22, 0.26, 0.16), steel, bevel=0.015)
        add_box(t, "OpticLens", (0.42, -0.39, 1.68), (0.16, 0.04, 0.10), glow, bevel=0.004)
        add_cyl(t, "BeaconStem", (0.38, 0.72, 1.66), 0.07, 0.09, 0.10, steel, segs=12)
        add_cyl(t, "BeaconLight", (0.38, 0.72, 1.76), 0.08, 0.08, 0.12, glow, segs=12)
        add_cyl(t, "RadarMast", (-0.42, 0.78, 1.80), 0.045, 0.06, 0.34, alloy, segs=10)
        add_box(t, "RadarBar", (-0.42, 0.78, 1.98), (0.46, 0.08, 0.08), brass, bevel=0.01)
        add_cyl(t, "WhipAnt", (-0.54, 0.94, 2.04), 0.012, 0.022, 0.72, alloy, segs=8)

        # Twin angled 6-tube rocket cheek pods + armored gun mantlet blocks
        for sx in (-1, 1):
            add_box(t, f"Mantlet_{sx}", (sx * 0.34, -0.58, 1.42), (0.32, 0.28, 0.30), steel, bevel=0.025)
            add_box(t, f"PodArmor_{sx}", (sx * 0.94, 0.20, 1.42), (0.42, 0.84, 0.44), oxide, rot=(0.0, sx * -0.10, 0.0), bevel=0.025)
            add_box(t, f"PodTrim_{sx}", (sx * 0.96, 0.20, 1.65), (0.36, 0.76, 0.06), saffron, rot=(0.0, sx * -0.10, 0.0), bevel=0.01)
            for row_z in (-0.09, 0.09):
                for col_x in (-0.11, 0.0, 0.11):
                    add_cyl(t, f"RktRim_{sx}_{col_x}_{row_z}", (sx * 0.94 + col_x, -0.22, 1.42 + row_z), 0.048, 0.048, 0.12, iron, rot=(math.pi * 0.5, 0.0, 0.0), segs=10)
                    add_cyl(t, f"RktTip_{sx}_{col_x}_{row_z}", (sx * 0.94 + col_x, -0.26, 1.42 + row_z), 0.028, 0.040, 0.06, glow, rot=(math.pi * 0.5, 0.0, 0.0), segs=10)
        turret = join_at_pivot("Turret", t, tpiv)

        # ---------------- 4. TWIN 152MM SIEGE CANNONS (BarrelL & BarrelR) ----------------
        barrels = []
        for side, suffix in [(1, "L"), (-1, "R")]:
            bx = side * 0.34
            bpiv = Vector((bx, -0.46, 1.44))
            b = []
            add_cyl(b, f"BreechJacket_{suffix}", (bx, -0.74, 1.44), 0.14, 0.16, 0.56, steel, rot=(math.pi * 0.5, 0.0, 0.0), segs=16)
            add_cyl(b, f"BarrelCollar_{suffix}", (bx, -1.04, 1.44), 0.135, 0.145, 0.10, saffron, rot=(math.pi * 0.5, 0.0, 0.0), segs=16)
            add_cyl(b, f"BarrelTube_{suffix}", (bx, -1.52, 1.44), 0.092, 0.108, 0.94, alloy, rot=(math.pi * 0.5, 0.0, 0.0), segs=16)
            add_cyl(b, f"FumeExtractor_{suffix}", (bx, -1.36, 1.44), 0.132, 0.132, 0.24, brass, rot=(math.pi * 0.5, 0.0, 0.0), segs=16)
            # Dual-baffle slotted wedge muzzle brake (not a plain cube!)
            add_box(b, f"MuzzleBody_{suffix}", (bx, -2.06, 1.44), (0.28, 0.32, 0.21), steel, bevel=0.025)
            add_box(b, f"MuzzleTip_{suffix}", (bx, -2.21, 1.44), (0.24, 0.06, 0.18), saffron, bevel=0.012)
            for slot_y in (-2.00, -2.12):
                add_box(b, f"MuzzleSlot_{suffix}_{slot_y}", (bx, slot_y, 1.44), (0.30, 0.055, 0.13), iron, bevel=0.005)
            barrels.append(join_at_pivot(f"Barrel{suffix}", b, bpiv))

        parent_keep_world(drill, hull)
        parent_keep_world(turret, hull)
        for bo in barrels:
            parent_keep_world(bo, turret)

        bpy.context.view_layer.update()
        mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        xs = [(o.matrix_world @ v.co).x for o in mesh_objs for v in o.data.vertices]
        ys = [(o.matrix_world @ v.co).y for o in mesh_objs for v in o.data.vertices]
        zs = [(o.matrix_world @ v.co).z for o in mesh_objs for v in o.data.vertices]
        z_min, z_max = min(zs), max(zs)
        print(f"MAMMOTH_ZHEK_HQ x=[{min(xs):.2f},{max(xs):.2f}] y=[{min(ys):.2f},{max(ys):.2f}] z=[{z_min:.3f},{z_max:.3f}] nodes={[o.name for o in mesh_objs]}")
        assert -0.02 <= z_min <= 0.04, f"Not grounded: z_min={z_min}"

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

        # Render Front-3/4 + Rear-3/4 side-by-side contact sheet
        render_preview(mesh_objs, Vector(((min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5, (z_min + z_max) * 0.5)), tmp_dir)


def render_preview(mesh_objs, target: Vector, tmp_dir: str) -> None:
    scene = bpy.context.scene
    cam_d = bpy.data.cameras.new("PrevCam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = 4.6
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
    add_sun("RimSun", (12, 12, 10), 1.1, (0.70, 0.84, 1.0))

    if scene.world is None:
        scene.world = bpy.data.worlds.new("W")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.14, 0.19, 0.25, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"

    views = [
        ("front34", Vector((-0.72, -0.78, 0.56)).normalized() * 14.0),
        ("rear34", Vector((0.76, 0.74, 0.54)).normalized() * 14.0),
    ]
    sheet = np.zeros((512, 1024, 3), dtype=np.float32)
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
    build_mammoth()
