"""Build 19 high-detail Blender 5.3 GLB landmarks & metro props for Moscow campaign maps.
Every GLB merges all parts into 1 single multi-material Mesh with UVMap, grounded at Z=0
(Y=0 in Godot) and strictly within its grid.landmark_plots footprint.
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Euler

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
ATLAS_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\landmarks_hq_atlas.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hex_rgba(h: str):
    h = h.lstrip("#")
    return (
        (int(h[0:2], 16) / 255.0) ** 2.2,
        (int(h[2:4], 16) / 255.0) ** 2.2,
        (int(h[4:6], 16) / 255.0) ** 2.2,
        1.0,
    )


def make_mat(name: str, col, metallic: float = 0.12, roughness: float = 0.62, emit=None, em_str: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgba = hex_rgba(col) if isinstance(col, str) else (col[0], col[1], col[2], 1.0)
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emit is not None and em_str > 0.0:
        er = hex_rgba(emit) if isinstance(emit, str) else (emit[0], emit[1], emit[2], 1.0)
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = er
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = em_str
    return mat


def make_atlas_mat(name: str, em_str: float = 0.75, roughness: float = 0.34):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 0.06
    bsdf.inputs["Roughness"].default_value = roughness
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(ATLAS_PNG, check_existing=True)
    img.pack()
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if em_str > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = em_str
    return mat


def add_bm_obj(parts: list, name: str, bm: bmesh.types.BMesh, mat, smooth: bool = False):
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


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel: float = 0.0, segs: int = 1):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segs, affect="EDGES", clamp_overlap=True)
    if rot != (0.0, 0.0, 0.0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, "XYZ").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_bm_obj(parts, name, bm, mat, smooth=(bevel > 0.0 and segs > 1))


def add_cyl(parts: list, name: str, loc, r1: float, r2: float, h: float, mat, segs: int = 12, rot=(0.0, 0.0, 0.0), smooth: bool = True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=h)
    if rot != (0.0, 0.0, 0.0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, "XYZ").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_bm_obj(parts, name, bm, mat, smooth=smooth and segs >= 10)


def add_beam(parts: list, name: str, p0, p1, w: float, d: float, mat):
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
    return add_bm_obj(parts, name, bm, mat, smooth=False)


def add_sphere(parts: list, name: str, loc, radius: float, mat, scale=(1.0, 1.0, 1.0), segs: int = 12, rings: int = 8):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    bmesh.ops.scale(bm, vec=scale, verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_bm_obj(parts, name, bm, mat, smooth=True)


def add_uv_panel(parts: list, name: str, center, width: float, height: float, normal_axis: str, uv_px, mat):
    """uv_px = (x0, y0, x1, y1) in 1024x1024 top-left image pixels."""
    u0, u1 = uv_px[0] / 1024.0, uv_px[2] / 1024.0
    v1, v0 = 1.0 - uv_px[1] / 1024.0, 1.0 - uv_px[3] / 1024.0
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
    for li, uv in enumerate([(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
        uv_layer.data[li].uv = uv
    mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    parts.append(obj)
    return obj


def export_single_mesh(parts: list, filename: str, anchor_min_z: bool = True):
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = "Landmark"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if anchor_min_z:
        min_z = min(v.co.z for v in obj.data.vertices)
        if abs(min_z) > 1e-4:
            for v in obj.data.vertices:
                v.co.z -= min_z
            obj.data.update()
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    zs = [v.co.z for v in obj.data.vertices]
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_image_format="AUTO",
    )
    print(f"HQ_GLB_OK {filename:30s} v={len(obj.data.vertices):5d} size=({max(xs)-min(xs):.2f}x{max(ys)-min(ys):.2f}x{max(zs)-min(zs):.2f})")


# ==============================================================================
# 1. ARBAT MID TOWER (<= 5.6 x 5.6 x 14.8m)
# ==============================================================================
def build_arbat_mid():
    clear_scene()
    p = []
    m_stone = make_mat("MidStone", "#d4c8b2", 0.05, 0.72)
    m_sand = make_mat("MidSand", "#c2b398", 0.06, 0.76)
    m_gran = make_mat("MidGranite", "#5a524c", 0.08, 0.68)
    m_roof = make_mat("MidRoof", "#3e4c4a", 0.45, 0.42)
    m_glass = make_mat("MidGlass", "#1e3244", 0.55, 0.14)
    m_lit = make_mat("MidLit", "#ffd88a", 0.10, 0.25, "#ffcf72", 1.5)
    m_gold = make_mat("MidGold", "#dfb046", 0.85, 0.24)

    # Granite plinth & entrance steps
    add_box(p, "Plinth", (0, 0, 0.35), (5.5, 5.2, 0.70), m_gran, bevel=0.05)
    add_box(p, "Portal", (0, -2.55, 1.45), (2.2, 0.50, 2.2), m_sand, bevel=0.04)
    add_box(p, "PortalDoor", (0, -2.80, 1.15), (1.35, 0.10, 1.65), m_glass)
    for sx in (-0.85, -0.35, 0.35, 0.85):
        add_cyl(p, f"PCol_{sx}", (sx, -2.78, 1.45), 0.09, 0.08, 2.1, m_stone, segs=8)

    # Lower broad wings + central mass
    add_box(p, "WingBase", (0, 0, 2.7), (5.3, 4.4, 4.1), m_stone, bevel=0.05)
    add_box(p, "WingCornice", (0, 0, 4.82), (5.5, 4.6, 0.22), m_sand, bevel=0.03)
    # Stepped mid shoulder wings
    add_box(p, "MidWing", (0, 0, 6.2), (4.3, 3.6, 2.7), m_stone, bevel=0.05)
    add_box(p, "MidCornice", (0, 0, 7.62), (4.5, 3.8, 0.22), m_sand, bevel=0.03)
    # Central tall Gothic shaft
    add_box(p, "CenterShaft", (0, 0, 9.6), (2.7, 2.7, 4.2), m_stone, bevel=0.05)
    add_box(p, "UpperShaft", (0, 0, 11.9), (1.9, 1.9, 1.2), m_sand, bevel=0.04)

    # Vertical pilasters & recessed window strips on all 4 faces
    for side in range(4):
        ang = side * math.pi * 0.5
        nx, ny = math.sin(ang), -math.cos(ang)
        tx, ty = math.cos(ang), math.sin(ang)
        # Lower wing bays
        for ox in (-1.9, -1.15, -0.4, 0.4, 1.15, 1.9):
            dist = 2.22 if side % 2 == 0 else 2.66
            if abs(ox) > (2.1 if side % 2 == 0 else 1.8):
                continue
            px, py = nx * dist + tx * ox, ny * dist + ty * ox
            add_box(p, f"PilL_{side}_{ox}", (px, py, 2.75), (0.16, 0.14, 3.8), m_sand, rot=(0, 0, ang))
            if abs(ox) < 1.7:
                wx, wy = nx * (dist - 0.02) + tx * (ox + 0.36), ny * (dist - 0.02) + ty * (ox + 0.36)
                for fz in (1.7, 2.7, 3.7):
                    mat_w = m_lit if int(abs(ox * 10 + fz * 3 + side)) % 4 == 0 else m_glass
                    add_box(p, f"WinL_{side}_{ox}_{fz}", (wx, wy, fz), (0.34, 0.08, 0.62), mat_w, rot=(0, 0, ang))
        # Mid shaft windows & pilasters
        for ox in (-0.9, -0.3, 0.3, 0.9):
            px, py = nx * 1.38 + tx * ox, ny * 1.38 + ty * ox
            add_box(p, f"PilC_{side}_{ox}", (px, py, 9.6), (0.14, 0.14, 4.0), m_sand, rot=(0, 0, ang))
            for fz in (8.4, 9.4, 10.4):
                mat_w = m_lit if int(abs(ox * 7 + fz + side)) % 3 == 0 else m_glass
                add_box(p, f"WinC_{side}_{ox}_{fz}", (px, py, fz), (0.28, 0.08, 0.62), mat_w, rot=(0, 0, ang))

    # Emblem medallion on front face
    add_cyl(p, "Crest", (0, -2.24, 6.2), 0.56, 0.56, 0.14, m_gold, segs=12, rot=(math.pi * 0.5, 0, 0))
    # Corner pinnacles & Gothic steel spire
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(p, f"PinB_{sx}_{sy}", (sx * 2.0, sy * 1.7, 5.25), (0.42, 0.42, 0.85), m_sand, bevel=0.02)
            add_cyl(p, f"PinT_{sx}_{sy}", (sx * 2.0, sy * 1.7, 5.95), 0.20, 0.02, 0.65, m_roof, segs=4)
            add_box(p, f"UpPin_{sx}_{sy}", (sx * 1.2, sy * 1.2, 11.75), (0.34, 0.34, 0.80), m_sand, bevel=0.02)
            add_cyl(p, f"UpSp_{sx}_{sy}", (sx * 1.2, sy * 1.2, 12.40), 0.16, 0.02, 0.60, m_roof, segs=4)
    add_cyl(p, "SpireBase", (0, 0, 12.75), 0.72, 0.38, 0.85, m_roof, segs=8)
    add_cyl(p, "SpireMid", (0, 0, 13.75), 0.32, 0.05, 1.55, m_roof, segs=8)
    add_cyl(p, "SpireTip", (0, 0, 14.65), 0.05, 0.015, 0.45, m_gold, segs=6)
    export_single_mesh(p, "arbat_mid_tower.glb")


# ==============================================================================
# 2. ARBAT CONCERT STAGE (<= 3.7 x 3.4 x 3.8m)
# ==============================================================================
def build_arbat_stage():
    clear_scene()
    p = []
    m_deck = make_mat("StgDeck", "#252930", 0.20, 0.68)
    m_truss = make_mat("StgTruss", "#b8c2cc", 0.78, 0.30)
    m_spk = make_mat("StgSpk", "#1a1e24", 0.15, 0.72)
    m_roof = make_mat("StgRoof", "#182230", 0.25, 0.55)
    m_cyan = make_mat("StgCyan", "#34e8ff", 0.10, 0.20, "#34e8ff", 2.4)
    m_amber = make_mat("StgAmber", "#ffbe44", 0.10, 0.20, "#ffbe44", 2.4)
    m_atlas = make_atlas_mat("StgAtlas", em_str=1.2)

    # Raised stage deck + steps
    add_box(p, "Deck", (0, 0, 0.32), (3.55, 2.85, 0.64), m_deck, bevel=0.04)
    add_box(p, "DeckTrim", (0, -1.44, 0.60), (3.58, 0.08, 0.08), m_cyan)
    for si in range(3):
        add_box(p, f"Step_{si}", (0, -1.58 - si * 0.22, 0.44 - si * 0.16), (1.3, 0.22, 0.16), m_deck)

    # 4 aluminum box-truss pillars with cross-bracing
    for sx in (-1.55, 1.55):
        for sy in (-1.20, 1.20):
            add_box(p, f"Post_{sx}_{sy}", (sx, sy, 1.95), (0.14, 0.14, 2.70), m_truss)
            for bz in (0.95, 1.65, 2.35):
                add_beam(p, f"Br_{sx}_{sy}_{bz}", (sx, sy, bz), (sx, sy * 0.85, bz + 0.5), 0.04, 0.04, m_truss)
    # Overhead truss grid & curved canopy
    for sy in (-1.20, 1.20):
        add_box(p, f"TopX_{sy}", (0, sy, 3.25), (3.28, 0.14, 0.14), m_truss)
    for sx in (-1.55, 0.0, 1.55):
        add_box(p, f"TopY_{sx}", (sx, 0, 3.25), (0.14, 2.55, 0.14), m_truss)
    add_box(p, "Canopy", (0, 0, 3.44), (3.65, 2.95, 0.20), m_roof, bevel=0.04)

    # 6 angled spotlight cans on front truss
    for lx in (-1.15, -0.68, -0.22, 0.22, 0.68, 1.15):
        add_cyl(p, f"Spot_{lx}", (lx, -1.16, 3.04), 0.10, 0.07, 0.24, m_spk, segs=8, rot=(0.55, 0, 0))
        add_cyl(p, f"Lens_{lx}", (lx, -1.24, 2.96), 0.085, 0.085, 0.04, m_amber if lx > 0 else m_cyan, segs=8, rot=(0.55, 0, 0))

    # Speaker stacks (left & right) + front subs
    for sx in (-1.28, 1.28):
        for sz in (0.96, 1.54, 2.12):
            add_box(p, f"Spk_{sx}_{sz}", (sx, -0.78, sz), (0.58, 0.48, 0.52), m_spk, bevel=0.02)
            add_cyl(p, f"Woofer_{sx}_{sz}", (sx, -1.03, sz), 0.17, 0.17, 0.04, m_truss, segs=10, rot=(math.pi * 0.5, 0, 0))
    for sx in (-0.95, 0.95):
        add_box(p, f"Mon_{sx}", (sx, -1.18, 0.78), (0.48, 0.30, 0.24), m_spk, rot=(0.4, 0, 0))

    # DJ Booth + Glowing Decks
    add_box(p, "DJDesk", (0, -0.25, 1.05), (1.35, 0.62, 0.82), m_spk, bevel=0.03)
    add_box(p, "DJGlow", (0, -0.57, 1.08), (1.15, 0.05, 0.56), m_cyan)
    for dx in (-0.32, 0.32):
        add_cyl(p, f"Turntable_{dx}", (dx, -0.25, 1.48), 0.18, 0.18, 0.04, m_truss, segs=12)

    # Rear LED Equalizer Backdrop
    add_box(p, "LedFrame", (0, 1.12, 1.92), (2.72, 0.16, 1.72), m_spk, bevel=0.03)
    add_uv_panel(p, "LedScreen", (0, 1.02, 1.92), 2.52, 1.52, "-Y", (8, 328, 504, 552), m_atlas)
    export_single_mesh(p, "arbat_stage.glb")


# ==============================================================================
# 3. ZIL LATTICE TOWER CRANE (<= 5.6 x 3.8 x 12.6m)
# ==============================================================================
def build_zil_crane():
    clear_scene()
    p = []
    m_yel = make_mat("CrYel", "#e8a828", 0.45, 0.42)
    m_red = make_mat("CrRed", "#c83c2b", 0.42, 0.44)
    m_conc = make_mat("CrConc", "#8e8a82", 0.05, 0.84)
    m_steel = make_mat("CrSteel", "#363d44", 0.72, 0.38)
    m_glass = make_mat("CrGlass", "#284c66", 0.55, 0.12)
    m_lit = make_mat("CrLit", "#ff4838", 0.10, 0.20, "#ff4838", 2.4)

    # Cruciform concrete ballast base
    add_box(p, "BaseX", (0, 0, 0.26), (3.1, 0.85, 0.52), m_conc, bevel=0.04)
    add_box(p, "BaseY", (0, 0, 0.26), (0.85, 3.1, 0.52), m_conc, bevel=0.04)
    for sx in (-0.85, 0.85):
        for sy in (-0.85, 0.85):
            add_box(p, f"Ballast_{sx}_{sy}", (sx, sy, 0.68), (0.68, 0.68, 0.42), m_conc, bevel=0.03)

    # 4-chord lattice mast (z = 0.5 .. 9.6)
    hw = 0.46
    for sx in (-hw, hw):
        for sy in (-hw, hw):
            add_box(p, f"Chord_{sx}_{sy}", (sx, sy, 5.05), (0.10, 0.10, 9.1), m_yel)
    for zi in range(8):
        z0 = 0.6 + zi * 1.12
        z1 = z0 + 1.12
        for side_y in (-hw, hw):
            add_beam(p, f"BX_{zi}_{side_y}", (-hw, side_y, z0), (hw, side_y, z1), 0.06, 0.06, m_yel)
            add_beam(p, f"BHX_{zi}_{side_y}", (-hw, side_y, z1), (hw, side_y, z1), 0.06, 0.06, m_yel)
        for side_x in (-hw, hw):
            add_beam(p, f"BY_{zi}_{side_x}", (side_x, -hw, z0), (side_x, hw, z1), 0.06, 0.06, m_yel)
            add_beam(p, f"BHY_{zi}_{side_x}", (side_x, -hw, z1), (side_x, hw, z1), 0.06, 0.06, m_yel)

    # Slewing ring + Operator Cab
    add_cyl(p, "SlewRing", (0, 0, 9.75), 0.68, 0.68, 0.34, m_steel, segs=12)
    add_box(p, "Cab", (0.85, -0.45, 9.45), (0.95, 1.10, 1.15), m_red, bevel=0.04)
    add_box(p, "CabGlass", (0.85, -0.82, 9.55), (0.78, 0.42, 0.68), m_glass)

    # A-frame apex (z = 9.9 .. 12.1)
    for sx in (-hw, hw):
        for sy in (-hw, hw):
            add_beam(p, f"Apex_{sx}_{sy}", (sx, sy, 9.9), (0, 0, 12.0), 0.09, 0.09, m_red)
    add_cyl(p, "ApexBeacon", (0, 0, 12.25), 0.14, 0.14, 0.24, m_lit, segs=8)

    # Lattice Main Jib (+X to 2.75m) & Counter-Jib (-X to -2.65m)
    jib_z = 10.15
    for sy in (-0.34, 0.34):
        add_box(p, f"JibLow_{sy}", (0.05, sy, jib_z - 0.32), (5.45, 0.08, 0.08), m_yel)
    add_box(p, "JibTop", (0.05, 0, jib_z + 0.38), (5.35, 0.09, 0.09), m_red)
    for xi in range(9):
        x0 = -2.55 + xi * 0.58
        x1 = x0 + 0.58
        for sy in (-0.34, 0.34):
            add_beam(p, f"JD_{xi}_{sy}", (x0, sy, jib_z - 0.32), (x1, 0, jib_z + 0.38), 0.055, 0.055, m_yel)
            add_beam(p, f"JV_{xi}_{sy}", (x0, sy, jib_z - 0.32), (x0, 0, jib_z + 0.38), 0.055, 0.055, m_yel)

    # Counterweight concrete slabs on -X end
    for ci in range(3):
        add_box(p, f"CW_{ci}", (-2.15 - ci * 0.22, 0, jib_z - 0.05), (0.18, 0.92, 0.85), m_conc, bevel=0.02)
    # Pendant tie rods
    add_beam(p, "TieF", (0, 0, 11.95), (2.50, 0, jib_z + 0.38), 0.045, 0.045, m_steel)
    add_beam(p, "TieR", (0, 0, 11.95), (-2.35, 0, jib_z + 0.38), 0.045, 0.045, m_steel)
    # Trolley + cables + hook block
    add_box(p, "Trolley", (1.95, 0, jib_z - 0.44), (0.56, 0.72, 0.18), m_steel)
    for cy in (-0.14, 0.14):
        add_beam(p, f"Cable_{cy}", (1.95, cy, jib_z - 0.50), (1.95, cy, 5.2), 0.028, 0.028, m_steel)
    add_box(p, "HookBlock", (1.95, 0, 4.95), (0.34, 0.42, 0.48), m_yel, bevel=0.03)
    add_box(p, "HookStripe", (1.95, 0, 4.95), (0.36, 0.44, 0.12), m_steel)
    add_cyl(p, "Hook", (1.95, 0, 4.55), 0.06, 0.03, 0.36, m_steel, segs=8)
    export_single_mesh(p, "zil_crane.glb")


# ==============================================================================
# 4. ZIL FACTORY HALL (<= 7.5 x 5.6 x 7.2m)
# ==============================================================================
def build_zil_factory():
    clear_scene()
    p = []
    m_brick = make_mat("ZilBrick", "#8f3b2c", 0.06, 0.80)
    m_conc = make_mat("ZilConc", "#a69e92", 0.06, 0.82)
    m_steel = make_mat("ZilSteel", "#3d4650", 0.65, 0.42)
    m_roof = make_mat("ZilRoof", "#353c42", 0.42, 0.52)
    m_glass = make_mat("ZilGlass", "#2c4c5c", 0.50, 0.16)
    m_lit = make_mat("ZilLit", "#ffd078", 0.10, 0.25, "#ffc258", 1.6)
    m_atlas = make_atlas_mat("ZilAtlas", em_str=0.45)

    # Concrete foundation & brick main hall
    add_box(p, "Plinth", (0, 0, 0.22), (7.3, 5.3, 0.44), m_conc, bevel=0.04)
    add_box(p, "Hall", (0, 0, 2.35), (7.0, 5.0, 3.85), m_brick, bevel=0.05)
    add_box(p, "Cornice", (0, 0, 4.35), (7.25, 5.25, 0.24), m_conc, bevel=0.03)

    # Vertical brick pilasters & tall industrial windows on front & back
    for sx in (-3.2, -1.9, -0.6, 0.6, 1.9, 3.2):
        for sy in (-2.52, 2.52):
            add_box(p, f"Pil_{sx}_{sy}", (sx, sy, 2.35), (0.28, 0.18, 3.85), m_brick, bevel=0.02)
    for wx in (-2.55, -1.25, 1.25, 2.55):
        for sy in (-2.53, 2.53):
            mat_w = m_lit if (wx > 0 and sy < 0) else m_glass
            add_box(p, f"Win_{wx}_{sy}", (wx, sy, 2.85), (0.92, 0.08, 1.65), mat_w)
            add_box(p, f"Sill_{wx}_{sy}", (wx, sy, 1.98), (1.02, 0.16, 0.12), m_conc)
            add_box(p, f"MullV_{wx}_{sy}", (wx, sy + (0.04 if sy > 0 else -0.04), 2.85), (0.06, 0.06, 1.65), m_steel)
            add_box(p, f"MullH_{wx}_{sy}", (wx, sy + (0.04 if sy > 0 else -0.04), 2.85), (0.92, 0.06, 0.06), m_steel)

    # Front roll-up cargo bay gates
    add_box(p, "GateFrame", (0, -2.54, 1.55), (1.85, 0.16, 2.35), m_conc, bevel=0.02)
    add_box(p, "GateDoor", (0, -2.56, 1.48), (1.58, 0.08, 2.15), m_steel)
    for gz in (0.75, 1.15, 1.55, 1.95, 2.35):
        add_box(p, f"GateRib_{gz}", (0, -2.61, gz), (1.54, 0.04, 0.05), m_roof)
    add_box(p, "GateCanopy", (0, -2.85, 2.72), (2.15, 0.65, 0.14), m_steel, bevel=0.02)

    # 3-bay sawtooth north-light skylights
    for si in range(3):
        sx = -2.1 + si * 2.1
        add_box(p, f"SawSlope_{si}", (sx - 0.2, 0, 5.15), (1.85, 4.75, 0.18), m_roof, rot=(0, -0.52, 0))
        add_box(p, f"SawGlass_{si}", (sx + 0.56, 0, 5.10), (0.14, 4.55, 1.05), m_glass)
        for sy in (-2.38, 2.38):
            add_box(p, f"SawEnd_{si}_{sy}", (sx, sy, 4.95), (1.7, 0.16, 0.95), m_brick)

    # Rooftop ventilation stack & cyclone
    add_cyl(p, "Stack", (2.6, 1.6, 5.95), 0.34, 0.24, 2.4, m_steel, segs=12)
    add_cyl(p, "StackBand", (2.6, 1.6, 6.85), 0.28, 0.28, 0.22, m_brick, segs=12)
    add_cyl(p, "Cyclone", (-2.6, 1.4, 5.35), 0.42, 0.42, 0.85, m_steel, segs=12)
    add_cyl(p, "CycCone", (-2.6, 1.4, 4.72), 0.16, 0.42, 0.45, m_steel, segs=12)

    # "ЗИЛ · ЦЕХ №1" UV sign on front fascia
    add_box(p, "SignBack", (0, -2.58, 3.85), (3.15, 0.12, 0.78), m_steel, bevel=0.02)
    add_uv_panel(p, "ZilSign", (0, -2.66, 3.85), 2.95, 0.64, "-Y", (8, 168, 504, 312), m_atlas)
    export_single_mesh(p, "zil_factory_hall.glb")


# ==============================================================================
# 5. ZIL 40-STORY UNFINISHED TOWER (<= 7.4 x 7.4 x 13.2m)
# ==============================================================================
def build_zil_tower40():
    clear_scene()
    p = []
    m_conc = make_mat("T40Conc", "#96928b", 0.05, 0.86)
    m_clad = make_mat("T40Clad", "#e2ddd4", 0.08, 0.62)
    m_org = make_mat("T40Org", "#d96b2b", 0.12, 0.56)
    m_glass = make_mat("T40Glass", "#243c4e", 0.55, 0.14)
    m_net = make_mat("T40Net", "#2e7a4c", 0.05, 0.80)
    m_yel = make_mat("T40Yel", "#e8b42c", 0.45, 0.40)
    m_rebar = make_mat("T40Rebar", "#4c3e36", 0.65, 0.55)
    m_atlas = make_atlas_mat("T40Atlas", em_str=0.35)

    # Concrete podium & site fence
    add_box(p, "Podium", (0, 0, 0.45), (7.1, 7.1, 0.90), m_conc, bevel=0.05)
    # Main tower core (z = 0.9 .. 12.2)
    add_box(p, "LowerCore", (0, 0, 4.45), (5.6, 5.4, 7.1), m_clad, bevel=0.05)
    # Vertical terracotta accent bands & glazed window bays on lower clad floors
    for sx in (-2.2, 0.0, 2.2):
        for sy in (-2.74, 2.74):
            add_box(p, f"Band_{sx}_{sy}", (sx, sy, 4.45), (0.68, 0.10, 7.0), m_org)
    for fl in range(6):
        fz = 1.65 + fl * 1.05
        for wx in (-1.1, 1.1):
            for sy in (-2.73, 2.73):
                add_box(p, f"WinF_{fl}_{wx}_{sy}", (wx, sy, fz), (1.15, 0.08, 0.62), m_glass)
                add_box(p, f"Balc_{fl}_{wx}_{sy}", (wx, sy + (0.14 if sy > 0 else -0.14), fz - 0.24), (1.22, 0.22, 0.28), m_clad)
        for wy in (-1.2, 1.2):
            for sx in (-2.83, 2.83):
                add_box(p, f"WinS_{fl}_{wy}_{sx}", (sx, wy, fz), (0.08, 1.15, 0.62), m_glass)

    # Upper unfinished raw concrete skeleton floors (4 exposed slabs + columns)
    for uf in range(4):
        uz = 8.15 + uf * 1.10
        add_box(p, f"Slab_{uf}", (0, 0, uz), (5.75, 5.55, 0.18), m_conc, bevel=0.02)
        for cx in (-2.55, -0.85, 0.85, 2.55):
            for cy in (-2.45, 2.45):
                add_box(p, f"Col_{uf}_{cx}_{cy}", (cx, cy, uz + 0.55), (0.28, 0.28, 0.96), m_conc)
    # Elevator shaft core + protruding top rebar starter bars
    add_box(p, "CoreTop", (0, 0, 10.65), (2.2, 2.0, 4.2), m_conc, bevel=0.03)
    for rx in (-2.4, -0.8, 0.8, 2.4):
        for ry in (-2.3, 2.3):
            add_cyl(p, f"Rebar_{rx}_{ry}", (rx, ry, 12.65), 0.04, 0.04, 0.95, m_rebar, segs=6)

    # Green safety netting wrapping one upper corner
    add_box(p, "Net1", (-2.90, -1.2, 9.8), (0.06, 2.9, 3.2), m_net)
    add_box(p, "Net2", (-1.3, -2.80, 9.8), (3.0, 0.06, 3.2), m_net)

    # Yellow exterior mast-climber construction hoist on +X side
    add_box(p, "HoistMast", (3.22, 0, 6.2), (0.24, 0.36, 11.4), m_yel)
    add_box(p, "HoistCab", (3.32, 0, 5.4), (0.72, 1.25, 1.10), m_yel, bevel=0.03)
    add_box(p, "HoistDoor", (3.69, 0, 5.4), (0.06, 0.85, 0.82), m_glass)

    # "ЖК СЧАСТЬЕ · 40 ЭТ." banner on front facade
    add_box(p, "BanBack", (0, -2.84, 6.6), (4.35, 0.10, 1.25), m_conc)
    add_uv_panel(p, "TowerBanner", (0, -2.91, 6.6), 4.15, 1.10, "-Y", (520, 168, 1016, 312), m_atlas)
    export_single_mesh(p, "zil_tower40.glb")


# ==============================================================================
# 6. VDNH TRIUMPHAL ARCH (<= 3.8 x 5.6 x 8.0m)
# ==============================================================================
def build_vdnh_arch():
    clear_scene()
    p = []
    m_cream = make_mat("VdCream", "#e8ddc6", 0.05, 0.68)
    m_stone = make_mat("VdStone", "#c9bca4", 0.06, 0.74)
    m_gran = make_mat("VdGran", "#6b5c52", 0.08, 0.68)
    m_gold = make_mat("VdGold", "#e5b43c", 0.88, 0.20, "#d49c24", 0.25)
    m_atlas = make_atlas_mat("VdAtlas", em_str=0.35)

    # Stepped granite bases for 4 twin-column pylons (leaving grand central passage along X or Y)
    for sy in (-2.35, -1.15, 1.15, 2.35):
        add_box(p, f"Base_{sy}", (0, sy, 0.32), (3.4, 0.82, 0.64), m_gran, bevel=0.04)
        add_box(p, f"Pylon_{sy}", (0, sy, 2.55), (2.9, 0.68, 3.85), m_cream, bevel=0.04)
        # Fluted classical columns flanking each pylon face
        for sx in (-1.35, -0.55, 0.55, 1.35):
            add_cyl(p, f"Col_{sy}_{sx}", (sx, sy, 2.55), 0.17, 0.15, 3.85, m_cream, segs=10)
            add_box(p, f"Cap_{sy}_{sx}", (sx, sy, 4.52), (0.42, 0.42, 0.18), m_stone, bevel=0.02)

    # Arch lintels & stepped neoclassical entablature
    add_box(p, "EntabLow", (0, 0, 4.82), (3.55, 5.45, 0.52), m_stone, bevel=0.04)
    add_box(p, "EntabMid", (0, 0, 5.42), (3.70, 5.60, 0.68), m_cream, bevel=0.04)
    add_box(p, "Cornice", (0, 0, 5.88), (3.85, 5.75, 0.24), m_stone, bevel=0.03)
    # Central attic pedestal for rooftop sculpture
    add_box(p, "Attic", (0, 0, 6.38), (2.45, 2.85, 0.82), m_cream, bevel=0.04)
    add_box(p, "AtticCap", (0, 0, 6.86), (2.60, 3.00, 0.16), m_gold, bevel=0.02)

    # Golden rooftop sculpture (tractor driver & kolkhoznitsa raising golden wheat sheaf)
    for sy in (-0.36, 0.36):
        add_cyl(p, f"FigLeg_{sy}", (0, sy, 7.22), 0.14, 0.12, 0.58, m_gold, segs=8)
        add_cyl(p, f"FigTorso_{sy}", (0, sy, 7.62), 0.16, 0.14, 0.44, m_gold, segs=8)
        add_sphere(p, f"FigHead_{sy}", (0, sy, 7.95), 0.11, m_gold, segs=8, rings=6)
        add_beam(p, f"FigArm_{sy}", (0, sy, 7.75), (0, 0, 8.22), 0.08, 0.08, m_gold)
    add_cyl(p, "Sheaf", (0, 0, 8.32), 0.16, 0.28, 0.62, m_gold, segs=10)

    # "ВДНХ" relief friezes on +X and -X faces
    add_uv_panel(p, "SignE", (1.88, 0, 5.42), 2.4, 0.62, "+X", (520, 8, 1016, 152), m_atlas)
    add_uv_panel(p, "SignW", (-1.88, 0, 5.42), 2.4, 0.62, "-X", (520, 8, 1016, 152), m_atlas)
    export_single_mesh(p, "vdnh_arch.glb")


# ==============================================================================
# 7. VDNH FOUNTAIN "DRUZHBA" (<= 3.8 x 3.8 x 3.6m)
# ==============================================================================
def build_vdnh_fountain():
    clear_scene()
    p = []
    m_gran = make_mat("FnGran", "#7a3b34", 0.08, 0.58)
    m_stone = make_mat("FnStone", "#dcd2c0", 0.05, 0.66)
    m_gold = make_mat("FnGold", "#ebb834", 0.90, 0.18, "#d49b1e", 0.28)
    m_water = make_mat("FnWater", "#2db6d4", 0.25, 0.12, "#38d8f0", 0.85)
    m_jet = make_mat("FnJet", "#a8f4ff", 0.10, 0.12, "#8cecff", 1.55)

    # Octagonal stepped granite pool basin
    add_cyl(p, "PoolBase", (0, 0, 0.22), 1.88, 1.88, 0.44, m_gran, segs=8, smooth=False)
    add_cyl(p, "PoolRim", (0, 0, 0.50), 1.92, 1.82, 0.16, m_stone, segs=8, smooth=False)
    add_cyl(p, "Water", (0, 0, 0.44), 1.72, 1.72, 0.08, m_water, segs=16)

    # Inner tiered limestone & gold pedestal
    add_cyl(p, "Ped1", (0, 0, 0.82), 1.18, 1.08, 0.68, m_gran, segs=12)
    add_cyl(p, "Ped2", (0, 0, 1.24), 1.02, 0.95, 0.20, m_stone, segs=12)
    # Central golden wheat-and-sunflower sheaf monument
    add_cyl(p, "SheafBase", (0, 0, 1.88), 0.46, 0.28, 1.15, m_gold, segs=12)
    add_cyl(p, "SheafTop", (0, 0, 2.76), 0.28, 0.62, 0.82, m_gold, segs=12)
    add_cyl(p, "SheafCrown", (0, 0, 3.25), 0.54, 0.18, 0.36, m_gold, segs=12)

    # Ring of 12 sculpted golden republic figures + arching water jets
    for i in range(12):
        ang = i * (math.tau / 12.0)
        fx, fy = math.cos(ang) * 0.92, math.sin(ang) * 0.92
        add_cyl(p, f"FBody_{i}", (fx, fy, 1.72), 0.10, 0.08, 0.72, m_gold, segs=7)
        add_sphere(p, f"FHead_{i}", (fx, fy, 2.16), 0.075, m_gold, segs=7, rings=5)
        if i % 2 == 0:
            jx0, jy0 = math.cos(ang) * 1.45, math.sin(ang) * 1.45
            jx1, jy1 = math.cos(ang) * 0.65, math.sin(ang) * 0.65
            add_beam(p, f"Jet_{i}", (jx0, jy0, 0.50), (jx1, jy1, 2.25), 0.055, 0.055, m_jet)
    export_single_mesh(p, "vdnh_fountain.glb")


# ==============================================================================
# 8. VDNH VOSTOK ROCKET (<= 4.8 x 4.8 x 13.2m)
# ==============================================================================
def build_vdnh_rocket():
    clear_scene()
    p = []
    m_white = make_mat("RkWhite", "#e8e6de", 0.15, 0.42)
    m_grey = make_mat("RkGrey", "#6c767e", 0.55, 0.40)
    m_org = make_mat("RkOrg", "#d95b2b", 0.32, 0.44)
    m_steel = make_mat("RkSteel", "#384048", 0.75, 0.34)
    m_copper = make_mat("RkCop", "#a86238", 0.85, 0.28)
    m_gran = make_mat("RkGran", "#5c5652", 0.08, 0.72)
    m_lit = make_mat("RkLit", "#ffd884", 0.10, 0.20, "#ffd066", 1.8)
    m_atlas = make_atlas_mat("RkAtlas", em_str=0.25)

    # Stepped granite launch plaza + concrete cradle
    add_cyl(p, "Plinth", (0, 0, 0.28), 2.35, 2.20, 0.56, m_gran, segs=8, smooth=False)
    # Angled open-truss steel launch support boom
    for sx in (-0.42, 0.42):
        add_beam(p, f"BoomA_{sx}", (sx, 1.35, 0.50), (sx * 0.65, 0.05, 5.8), 0.14, 0.14, m_steel)
        add_beam(p, f"BoomB_{sx}", (sx, -1.15, 0.50), (sx * 0.65, 0.05, 3.6), 0.12, 0.12, m_steel)
    for bz in (1.4, 2.6, 3.8, 5.0):
        add_beam(p, f"BoomX_{bz}", (-0.36, 0.9 - bz * 0.14, bz), (0.36, 0.9 - bz * 0.14, bz), 0.09, 0.09, m_steel)
    # 4 corner plaza uplights
    for ang_d in (45, 135, 225, 315):
        a = math.radians(ang_d)
        add_box(p, f"Lamp_{ang_d}", (math.cos(a) * 1.85, math.sin(a) * 1.85, 0.64), (0.24, 0.24, 0.18), m_lit)

    # R-7 Vostok central core stage (z = 2.6 .. 12.9)
    add_cyl(p, "CoreLow", (0, 0, 5.4), 0.46, 0.56, 5.6, m_grey, segs=16)
    add_cyl(p, "CoreBand", (0, 0, 7.6), 0.57, 0.57, 0.45, m_org, segs=16)
    # Open interstage lattice truss (z = 8.2 .. 9.1)
    for ti in range(8):
        a0 = ti * (math.tau / 8.0)
        a1 = (ti + 1) * (math.tau / 8.0)
        add_beam(p, f"IT_{ti}", (math.cos(a0) * 0.54, math.sin(a0) * 0.54, 8.2), (math.cos(a1) * 0.52, math.sin(a1) * 0.52, 9.05), 0.05, 0.05, m_steel)
    # White Vostok upper stage & payload fairing
    add_cyl(p, "UpperCyl", (0, 0, 10.35), 0.54, 0.54, 2.6, m_white, segs=16)
    add_cyl(p, "NoseCone", (0, 0, 12.25), 0.54, 0.05, 1.35, m_white, segs=16)
    add_cyl(p, "NoseTip", (0, 0, 13.02), 0.05, 0.015, 0.28, m_org, segs=8)
    # 4 core engine nozzles
    for ni in range(4):
        na = ni * math.pi * 0.5 + math.pi * 0.25
        add_cyl(p, f"CoreNoz_{ni}", (math.cos(na) * 0.22, math.sin(na) * 0.22, 2.42), 0.14, 0.07, 0.36, m_copper, segs=10)

    # 4 iconic tapered R-7 strap-on boosters with stabilizing fins & clustered nozzles
    for bi in range(4):
        ba = bi * math.pi * 0.5
        bx, by = math.cos(ba) * 0.86, math.sin(ba) * 0.86
        add_cyl(p, f"Boost_{bi}", (bx, by, 4.95), 0.46, 0.08, 4.9, m_grey, segs=12, rot=(math.sin(ba) * 0.08, -math.cos(ba) * 0.08, 0))
        add_cyl(p, f"BoostBand_{bi}", (bx, by, 3.1), 0.44, 0.40, 0.38, m_org, segs=12)
        # Stabilizing fin
        fx, fy = math.cos(ba) * 1.30, math.sin(ba) * 1.30
        add_box(p, f"Fin_{bi}", (fx, fy, 2.85), (0.48, 0.08, 0.62), m_org, rot=(0, 0, ba))
        # Twin nozzles per booster
        for off in (-0.16, 0.16):
            nx = bx - math.sin(ba) * off
            ny = by + math.cos(ba) * off
            add_cyl(p, f"BNoz_{bi}_{off}", (nx, ny, 2.38), 0.13, 0.06, 0.34, m_copper, segs=8)

    # "ВОСТОК" UV panel on front fairing
    add_uv_panel(p, "VostokLbl", (0, -0.57, 10.35), 0.72, 0.72, "-Y", (776, 328, 1016, 552), m_atlas)
    export_single_mesh(p, "vdnh_rocket.glb")


# ==============================================================================
# 9. MSU MAIN BUILDING (<= 9.5 x 7.5 x 17.2m)
# ==============================================================================
def build_msu_main():
    clear_scene()
    p = []
    m_stone = make_mat("MsuStone", "#e0d5bf", 0.05, 0.70)
    m_sand = make_mat("MsuSand", "#c8bba2", 0.06, 0.75)
    m_gran = make_mat("MsuGran", "#685c54", 0.08, 0.68)
    m_roof = make_mat("MsuRoof", "#4c5458", 0.45, 0.46)
    m_glass = make_mat("MsuGlass", "#1f3448", 0.55, 0.14)
    m_lit = make_mat("MsuLit", "#ffda88", 0.10, 0.25, "#ffd06a", 1.5)
    m_gold = make_mat("MsuGold", "#edb834", 0.90, 0.18, "#dc9e1c", 0.35)
    m_atlas = make_atlas_mat("MsuAtlas", em_str=0.45)

    # Grand granite terrace & front stairs
    add_box(p, "Terrace", (0, 0, 0.35), (9.3, 7.1, 0.70), m_gran, bevel=0.05)
    for si in range(3):
        add_box(p, f"Stair_{si}", (0, -3.45 - si * 0.16, 0.48 - si * 0.16), (3.4 + si * 0.2, 0.22, 0.18), m_gran)

    # Symmetrical lower wings (X: -4.4..4.4)
    add_box(p, "BaseWings", (0, 0, 2.35), (8.8, 5.2, 3.4), m_stone, bevel=0.05)
    add_box(p, "WingCorn", (0, 0, 4.12), (9.0, 5.4, 0.22), m_sand, bevel=0.03)

    # Grand 8-column classical portico & pediment on front (-Y)
    for cx in (-1.40, -1.00, -0.60, -0.20, 0.20, 0.60, 1.00, 1.40):
        add_cyl(p, f"PortCol_{cx}", (cx, -2.92, 2.15), 0.11, 0.095, 2.95, m_stone, segs=8)
    add_box(p, "PortEntab", (0, -2.80, 3.74), (3.35, 0.72, 0.32), m_sand, bevel=0.03)
    add_cyl(p, "Pediment", (0, -2.85, 4.28), 1.82, 0.04, 0.78, m_stone, segs=3, rot=(math.pi * 0.5, 0, math.pi), smooth=False)

    # 4 Iconic corner clock/barometer towers flanking the wings
    for sx in (-3.75, 3.75):
        for sy in (-1.85, 1.85):
            add_box(p, f"CTow_{sx}_{sy}", (sx, sy, 5.8), (1.45, 1.45, 3.4), m_stone, bevel=0.04)
            add_box(p, f"CCorn_{sx}_{sy}", (sx, sy, 7.58), (1.62, 1.62, 0.20), m_sand, bevel=0.02)
            add_cyl(p, f"CSp_{sx}_{sy}", (sx, sy, 8.38), 0.46, 0.04, 1.45, m_roof, segs=8)
            add_sphere(p, f"COrb_{sx}_{sy}", (sx, sy, 9.15), 0.11, m_gold, segs=8, rings=6)
            if sy < 0:
                add_uv_panel(p, f"Clock_{sx}", (sx, sy - 0.75, 6.25), 0.96, 0.96, "-Y", (516, 324, 764, 556), m_atlas)

    # Stepped central skyscraper mass
    add_box(p, "MidMass", (0, 0, 5.85), (5.2, 4.4, 3.5), m_stone, bevel=0.05)
    add_box(p, "MidCorn", (0, 0, 7.68), (5.4, 4.6, 0.22), m_sand, bevel=0.03)
    add_box(p, "HighMass", (0, 0, 9.65), (3.2, 3.2, 3.8), m_stone, bevel=0.05)
    add_box(p, "HighCorn", (0, 0, 11.62), (3.4, 3.4, 0.22), m_sand, bevel=0.03)

    # Recessed window strips & pilasters on central tiers
    for side in range(4):
        ang = side * math.pi * 0.5
        nx, ny = math.sin(ang), -math.cos(ang)
        tx, ty = math.cos(ang), math.sin(ang)
        for ox in (-1.05, -0.35, 0.35, 1.05):
            px, py = nx * 1.62 + tx * ox, ny * 1.62 + ty * ox
            for fz in (8.5, 9.5, 10.5):
                mat_w = m_lit if int(abs(ox * 10 + fz + side)) % 4 == 0 else m_glass
                add_box(p, f"HW_{side}_{ox}_{fz}", (px, py, fz), (0.36, 0.08, 0.66), mat_w, rot=(0, 0, ang))

    # Upper circular rotunda colonnade + golden spire + 3D Star
    add_cyl(p, "RotBase", (0, 0, 12.45), 1.38, 1.32, 1.45, m_stone, segs=12)
    for ci in range(12):
        ca = ci * (math.tau / 12.0)
        add_cyl(p, f"RotCol_{ci}", (math.cos(ca) * 1.36, math.sin(ca) * 1.36, 12.45), 0.09, 0.08, 1.35, m_sand, segs=6)
    add_cyl(p, "RotCap", (0, 0, 13.28), 1.48, 1.30, 0.26, m_sand, segs=12)
    add_cyl(p, "Spire", (0, 0, 14.95), 0.82, 0.08, 3.15, m_gold, segs=8)
    add_cyl(p, "StarWreath", (0, 0, 16.72), 0.36, 0.36, 0.14, m_gold, segs=10, rot=(math.pi * 0.5, 0, 0))
    add_sphere(p, "StarCore", (0, 0, 16.72), 0.24, m_lit, segs=8, rings=6)
    export_single_mesh(p, "msu_main.glb")


# ==============================================================================
# 10. MSU SPARROW HILLS OVERLOOK (<= 5.6 x 3.6 x 3.4m)
# ==============================================================================
def build_msu_overlook():
    clear_scene()
    p = []
    m_gran = make_mat("OvGran", "#7d4a44", 0.08, 0.60)
    m_stone = make_mat("OvStone", "#c9c2b8", 0.05, 0.72)
    m_iron = make_mat("OvIron", "#242c30", 0.72, 0.36)
    m_chrome = make_mat("OvChrome", "#cdd6de", 0.90, 0.16)
    m_glow = make_mat("OvGlow", "#fff0c4", 0.10, 0.18, "#ffe296", 2.2)

    # Raised granite viewing terrace
    add_box(p, "Deck", (0, 0, 0.28), (5.5, 3.4, 0.56), m_stone, bevel=0.05)
    add_box(p, "Step", (0, 1.62, 0.14), (4.2, 0.36, 0.28), m_gran)
    # Front balustrade parapet with turned stone balusters & classical urns
    add_box(p, "RailLow", (0, -1.52, 0.68), (5.4, 0.28, 0.24), m_gran, bevel=0.02)
    add_box(p, "RailTop", (0, -1.52, 1.24), (5.48, 0.34, 0.14), m_gran, bevel=0.02)
    for bx in (-2.1, -1.65, -1.2, -0.75, -0.3, 0.3, 0.75, 1.2, 1.65, 2.1):
        add_cyl(p, f"Bal_{bx}", (bx, -1.52, 0.98), 0.065, 0.055, 0.42, m_stone, segs=8)
    for px in (-2.55, 0.0, 2.55):
        add_box(p, f"Ped_{px}", (px, -1.52, 0.96), (0.44, 0.44, 0.80), m_gran, bevel=0.03)
        if px != 0.0:
            add_cyl(p, f"Urn_{px}", (px, -1.52, 1.56), 0.12, 0.22, 0.42, m_stone, segs=10)
    # 2 Tourist coin-operated chrome binoculars
    for bx in (-1.25, 1.25):
        add_cyl(p, f"BinPost_{bx}", (bx, -0.92, 0.98), 0.06, 0.05, 0.88, m_iron, segs=8)
        add_cyl(p, f"BinTubeL_{bx}", (bx - 0.06, -0.96, 1.46), 0.055, 0.075, 0.36, m_chrome, segs=8, rot=(math.pi * 0.5 - 0.12, 0, 0))
        add_cyl(p, f"BinTubeR_{bx}", (bx + 0.06, -0.96, 1.46), 0.055, 0.075, 0.36, m_chrome, segs=8, rot=(math.pi * 0.5 - 0.12, 0, 0))
    # 2 Wrought-iron Moscow twin-globe boulevard lamps
    for lx in (-2.45, 2.45):
        add_cyl(p, f"LampPost_{lx}", (lx, 1.25, 1.85), 0.08, 0.05, 2.65, m_iron, segs=8)
        add_box(p, f"LampArm_{lx}", (lx, 1.25, 3.02), (0.72, 0.06, 0.06), m_iron)
        for ox in (-0.34, 0.34):
            add_sphere(p, f"Globe_{lx}_{ox}", (lx + ox, 1.25, 3.22), 0.17, m_glow, segs=10, rings=8)
    # Illuminated Moscow panorama map stand
    add_box(p, "MapStand", (0, -0.45, 0.92), (1.15, 0.42, 0.12), m_iron, rot=(0.55, 0, 0))
    add_box(p, "MapGlow", (0, -0.45, 0.97), (1.02, 0.34, 0.04), m_glow, rot=(0.55, 0, 0))
    export_single_mesh(p, "msu_overlook.glb")


# ==============================================================================
# 11. MOSCOW-CITY FEDERATION TOWER (<= 5.8 x 5.8 x 16.6m)
# ==============================================================================
def build_city_federation():
    clear_scene()
    p = []
    m_pod = make_mat("FedPod", "#242e3a", 0.45, 0.46)
    m_glass = make_mat("FedGlass", "#2c6896", 0.65, 0.12)
    m_frame = make_mat("FedFrame", "#6e869c", 0.78, 0.28)
    m_cyan = make_mat("FedCyan", "#4fe8ff", 0.10, 0.18, "#4fe8ff", 2.4)

    # Glazed atrium podium
    add_box(p, "Podium", (0, 0, 0.95), (5.6, 5.4, 1.90), m_pod, bevel=0.06)
    add_box(p, "PodBand", (0, 0, 1.92), (5.68, 5.48, 0.10), m_cyan)

    # Twin asymmetric sail-shaped towers: East (tall, 15.8m) & West (medium, 11.8m)
    for tx, ty, sx, sy, h in ((-1.15, 0.15, 2.15, 2.95, 13.8), (1.25, -0.15, 1.95, 2.55, 10.2)):
        add_box(p, f"Core_{tx}", (tx, ty, 1.9 + h * 0.5), (sx, sy, h), m_glass, bevel=0.22, segs=2)
        # Vertical structural mullions
        for mx in (-sx * 0.36, 0.0, sx * 0.36):
            for my in (-sy * 0.50, sy * 0.50):
                add_box(p, f"Mul_{tx}_{mx}_{my}", (tx + mx, ty + my, 1.9 + h * 0.5), (0.08, 0.08, h), m_frame)
        # Horizontal refuge floor belts + cyan LED rings
        for fz in range(4, int(1.9 + h), 2):
            add_box(p, f"Belt_{tx}_{fz}", (tx, ty, float(fz)), (sx + 0.08, sy + 0.08, 0.12), m_frame)
            if fz % 4 == 0:
                add_box(p, f"Neon_{tx}_{fz}", (tx, ty, float(fz) + 0.10), (sx + 0.10, sy + 0.10, 0.06), m_cyan)
        # Slanted crown parapet
        add_box(p, f"Crown_{tx}", (tx, ty, 1.9 + h + 0.35), (sx * 0.92, sy * 0.92, 0.72), m_pod, bevel=0.06)
        add_box(p, f"CrownGlow_{tx}", (tx, ty, 1.9 + h + 0.72), (sx * 0.96, sy * 0.96, 0.08), m_cyan)

    # Twin glazed skybridges + central spire
    for bz in (6.2, 10.0):
        add_box(p, f"Bridge_{bz}", (0.05, 0, bz), (1.15, 0.85, 0.65), m_glass)
        add_box(p, f"BridgeTr_{bz}", (0.05, 0, bz + 0.36), (1.20, 0.90, 0.08), m_cyan)
    add_cyl(p, "Spire", (0.05, 0, 14.5), 0.16, 0.03, 4.2, m_frame, segs=8)
    add_sphere(p, "SpireTip", (0.05, 0, 16.6), 0.14, m_cyan, segs=8, rings=6)
    export_single_mesh(p, "city_federation_tower.glb")


# ==============================================================================
# 12. MOSCOW-CITY MERCURY TOWER (<= 5.8 x 5.8 x 15.4m)
# ==============================================================================
def build_city_mercury():
    clear_scene()
    p = []
    m_pod = make_mat("MerPod", "#26201c", 0.45, 0.45)
    m_gold = make_mat("MerGold", "#d48f36", 0.72, 0.16)
    m_frame = make_mat("MerFrame", "#6e4c28", 0.78, 0.30)
    m_glow = make_mat("MerGlow", "#ffd066", 0.10, 0.18, "#ffc448", 2.4)

    add_box(p, "Podium", (0, 0, 0.90), (5.5, 5.5, 1.80), m_pod, bevel=0.06)
    # 3 progressive architectural setbacks in reflective copper-gold glass
    tiers = [(4.7, 4.7, 5.2, 4.4), (3.8, 3.8, 4.4, 9.2), (2.9, 2.9, 3.8, 13.3)]
    for ti, (sx, sy, h, cz) in enumerate(tiers):
        add_box(p, f"Tier_{ti}", (0, 0, cz), (sx, sy, h), m_gold, bevel=0.18, segs=2)
        for mx in (-sx * 0.35, 0.0, sx * 0.35):
            for my in (-sy * 0.50, sy * 0.50):
                add_box(p, f"Mul_{ti}_{mx}_{my}", (mx, my, cz), (0.09, 0.09, h), m_frame)
        add_box(p, f"Cap_{ti}", (0, 0, cz + h * 0.5), (sx + 0.10, sy + 0.10, 0.14), m_glow)
    # Angled media-facade top crown
    add_box(p, "Crown", (0, -0.2, 14.8), (2.6, 2.2, 1.15), m_pod, rot=(0.24, 0, 0), bevel=0.06)
    add_box(p, "CrownLED", (0, -1.28, 14.85), (2.2, 0.08, 0.82), m_glow, rot=(0.24, 0, 0))
    export_single_mesh(p, "city_mercury_tower.glb")


# ==============================================================================
# 13. OSTANKINO TV STUDIO ASK-1 (<= 7.6 x 5.6 x 5.2m)
# ==============================================================================
def build_ostankino_studio():
    clear_scene()
    p = []
    m_alum = make_mat("OstAlum", "#bcc6ce", 0.65, 0.34)
    m_dark = make_mat("OstDark", "#2b333c", 0.40, 0.52)
    m_glass = make_mat("OstGlass", "#1f3e4c", 0.60, 0.12)
    m_em = make_mat("OstEm", "#58ffa8", 0.10, 0.18, "#58ffa8", 2.4)
    m_atlas = make_atlas_mat("OstAtlas", em_str=0.85)

    # Long modernist horizontal broadcast center
    add_box(p, "Plinth", (0, 0, 0.25), (7.4, 5.2, 0.50), m_dark, bevel=0.04)
    add_box(p, "MainBlock", (0, 0.25, 2.15), (7.2, 4.4, 3.35), m_alum, bevel=0.05)
    # Continuous ribbon windows + aluminum sun louvers on 3 floors
    for fz in (1.25, 2.25, 3.25):
        add_box(p, f"RibF_{fz}", (0, -1.96, fz), (6.9, 0.08, 0.58), m_glass)
        add_box(p, f"RibB_{fz}", (0, 2.46, fz), (6.9, 0.08, 0.58), m_glass)
        add_box(p, f"Louv_{fz}", (0, -2.02, fz + 0.32), (7.0, 0.14, 0.07), m_dark)
    add_box(p, "RoofTrim", (0, 0.25, 3.92), (7.35, 4.55, 0.20), m_dark, bevel=0.03)
    add_box(p, "EmStrip", (0, -2.04, 3.92), (7.1, 0.08, 0.09), m_em)

    # Projecting glazed entrance canopy with V-columns
    add_box(p, "Canopy", (0, -2.42, 1.55), (3.4, 0.95, 0.16), m_dark, bevel=0.02)
    for sx in (-1.35, 1.35):
        add_beam(p, f"VCol1_{sx}", (sx, -2.65, 0.45), (sx - 0.18, -2.65, 1.52), 0.10, 0.10, m_alum)
        add_beam(p, f"VCol2_{sx}", (sx, -2.65, 0.45), (sx + 0.18, -2.65, 1.52), 0.10, 0.10, m_alum)

    # Rooftop satellite dishes + broadcast relay mast
    for dx in (-2.2, 2.2):
        add_cyl(p, f"DishPed_{dx}", (dx, 0.6, 4.30), 0.22, 0.18, 0.55, m_dark, segs=8)
        add_cyl(p, f"Dish_{dx}", (dx, 0.5, 4.72), 0.68, 0.12, 0.34, m_alum, segs=16, rot=(0.65, 0, 0))
    add_cyl(p, "Mast", (0, 0.8, 4.55), 0.08, 0.04, 1.25, m_alum, segs=8)
    add_sphere(p, "MastTip", (0, 0.8, 5.20), 0.12, m_em, segs=8, rings=6)

    # "ТЕЛЕЦЕНТР ОСТАНКИНО" rooftop sign
    add_box(p, "SignBox", (0, -1.82, 4.45), (3.85, 0.22, 0.88), m_dark, bevel=0.03)
    add_uv_panel(p, "OstSign", (0, -1.95, 4.45), 3.65, 0.74, "-Y", (8, 8, 504, 152), m_atlas)
    export_single_mesh(p, "ostankino_studio.glb")


# ==============================================================================
# 14. OSTANKINO RELAY DISH (<= 2.2 x 2.2 x 4.2m)
# ==============================================================================
def build_ostankino_relay():
    clear_scene()
    p = []
    m_base = make_mat("RelBase", "#2d353e", 0.55, 0.45)
    m_dish = make_mat("RelDish", "#d4dce2", 0.42, 0.34)
    m_em = make_mat("RelEm", "#58ffa8", 0.10, 0.18, "#58ffa8", 2.6)

    add_cyl(p, "OctBase", (0, 0, 0.45), 1.05, 0.92, 0.90, m_base, segs=8, smooth=False)
    add_cyl(p, "EmRing", (0, 0, 0.92), 0.96, 0.96, 0.10, m_em, segs=12)
    add_cyl(p, "Pedestal", (0, 0, 1.65), 0.48, 0.38, 1.45, m_base, segs=10)
    # Yoke arms
    for sx in (-0.48, 0.48):
        add_box(p, f"Yoke_{sx}", (sx, 0, 2.55), (0.16, 0.34, 0.75), m_base, bevel=0.02)
    # Deep parabolic dish (32 segs) tilted toward sky
    add_cyl(p, "DishOuter", (0, -0.15, 3.15), 1.02, 0.22, 0.42, m_dish, segs=24, rot=(0.68, 0, 0))
    add_cyl(p, "DishRim", (0, -0.28, 3.30), 1.04, 0.96, 0.08, m_base, segs=24, rot=(0.68, 0, 0))
    # Quad-strut feed horn
    tip = (0.0, -0.78, 3.92)
    for fi in range(4):
        fa = fi * math.pi * 0.5 + math.pi * 0.25
        add_beam(p, f"Strut_{fi}", (math.cos(fa) * 0.85, math.sin(fa) * 0.55 - 0.12, 3.18 + math.sin(fa) * 0.45), tip, 0.045, 0.045, m_base)
    add_sphere(p, "FeedHorn", tip, 0.16, m_em, segs=10, rings=8)
    export_single_mesh(p, "ostankino_relay_dish.glb")


# ==============================================================================
# 15. OSTANKINO RKN MONOLITH (<= 2.1 x 0.8 x 4.7m) & HQ OSTANKINO TV TOWER
# ==============================================================================
def build_ostankino_monolith():
    """Sculpted SEELE/RKN levitating cyber-obelisk (<= 2.2 x 0.9 x 5.4m):
    - Tapered beveled obsidian-titanium monolith with pyramidal apex & glowing crystal tip
    - Anti-gravity bottom thruster cone + concentric glowing cyan emitter ring & core orb
    - Continuous vertical neon crimson-magenta edge channels & side armor status ticks
    - Dual-sided sculpted RKN Diamond Cyber-Eye / Lock sigil + telemetry cipher bars
    """
    clear_scene()
    p = []
    m_obs = make_mat("MonObs", "#121824", 0.72, 0.20)
    m_frame = make_mat("MonFrm", "#2d3848", 0.82, 0.26)
    m_red = make_mat("MonRed", "#ff2468", 0.10, 0.16, "#ff2468", 2.55)
    m_em = make_mat("MonEm", "#34ffd2", 0.10, 0.16, "#34ffd2", 2.65)

    # 1. Bottom Anti-Gravity Repulsor Nozzle (z = 0.0 .. 0.60m)
    add_sphere(p, "LevOrb", (0, 0, 0.14), 0.22, m_em, segs=12, rings=8)
    add_cyl(p, "LevNozzle", (0, 0, 0.30), 0.50, 0.16, 0.36, m_frame, segs=12, smooth=False)
    add_cyl(p, "LevRing", (0, 0, 0.48), 0.56, 0.56, 0.10, m_em, segs=16)

    # 2. Main Sculpted Obsidian Obelisk + Chamfered Pyramidal Apex (z = 0.55 .. 5.36m)
    add_box(p, "Slab", (0, 0, 2.65), (1.88, 0.54, 4.20), m_obs, bevel=0.08, segs=2)
    add_box(p, "CrownCollar", (0, 0, 4.78), (1.68, 0.48, 0.14), m_frame, bevel=0.02)
    add_cyl(p, "Apex", (0, 0, 5.02), 0.32, 0.92, 0.44, m_obs, segs=4, rot=(0, 0, math.pi * 0.25), smooth=False)
    add_cyl(p, "ApexGem", (0, 0, 5.32), 0.04, 0.24, 0.24, m_red, segs=4, rot=(0, 0, math.pi * 0.25), smooth=False)

    # 3. Side Armor Clamps + Continuous Vertical Neon Edge Channels + Side Status Ticks
    for sx in (-0.98, 0.98):
        add_box(p, f"Clamp_{sx}", (sx, 0, 2.65), (0.12, 0.62, 3.96), m_frame, bevel=0.02)
        add_box(p, f"EdgeGlow_{sx}", (sx + (0.04 if sx > 0 else -0.04), 0, 2.65), (0.05, 0.66, 3.68), m_red)
        for ti in range(5):
            tz = 1.25 + ti * 0.70
            add_box(p, f"SideTick_{sx}_{ti}", (sx + (0.07 if sx > 0 else -0.07), 0, tz), (0.04, 0.32, 0.10), m_em)

    # 4. Dual-Sided Sculpted SEELE / RKN Cyber-Eye & Holographic Circuit Frame
    for sy in (-0.28, 0.28):
        sgn = 1.0 if sy > 0 else -1.0
        # Outer crimson neon perimeter frame
        add_box(p, f"FrmTop_{sy}", (0, sy, 4.28), (1.46, 0.06, 0.12), m_red)
        add_box(p, f"FrmBot_{sy}", (0, sy, 1.02), (1.46, 0.06, 0.12), m_red)
        for fx in (-0.69, 0.69):
            add_box(p, f"FrmSide_{sy}_{fx}", (fx, sy, 2.65), (0.09, 0.06, 3.36), m_red)
        # Central glowing cyan Diamond Eye / Lock Sigil at z = 2.75
        d_z = 2.75
        d_r = 0.56
        pts = [(0, sy + sgn * 0.02, d_z + d_r), (d_r, sy + sgn * 0.02, d_z),
               (0, sy + sgn * 0.02, d_z - d_r), (-d_r, sy + sgn * 0.02, d_z)]
        for ei in range(4):
            add_beam(p, f"Diam_{sy}_{ei}", pts[ei], pts[(ei + 1) % 4], 0.075, 0.065, m_em)
        add_cyl(p, f"Iris_{sy}", (0, sy + sgn * 0.02, d_z), 0.30, 0.30, 0.07, m_em, segs=16, rot=(math.pi * 0.5, 0, 0))
        add_cyl(p, f"PupilBg_{sy}", (0, sy + sgn * 0.035, d_z), 0.19, 0.19, 0.07, m_obs, segs=14, rot=(math.pi * 0.5, 0, 0))
        add_box(p, f"PupilSlit_{sy}", (0, sy + sgn * 0.055, d_z), (0.07, 0.06, 0.30), m_red)
        # Upper telemetry header bars
        for bi, (bz, bw) in enumerate(((3.94, 1.06), (3.76, 0.72), (3.60, 0.94))):
            add_box(p, f"HdrBar_{sy}_{bi}", (0, sy + sgn * 0.02, bz), (bw, 0.05, 0.07), m_em)
        # Lower cipher / equalizer ticks
        for qi, (qx, qh, qm) in enumerate(((-0.42, 0.36, m_em), (-0.14, 0.54, m_red), (0.14, 0.44, m_em), (0.42, 0.32, m_red))):
            add_box(p, f"EqBar_{sy}_{qi}", (qx, sy + sgn * 0.02, 1.56), (0.14, 0.05, qh), qm)

    export_single_mesh(p, "ostankino_rkn_monolith.glb")


def build_ostankino_tv_tower():
    """Authentic Nikolai Nikitin 1967 Ostankino TV Tower (footprint <= 5.65x5.65m, height ~24.6m):
    - Open-air 10-legged parabolic concrete arch base with recessed glazed ground lobby
    - Slender weathered prestressed concrete shaft with expansion joints, ribs & microwave dish galleries
    - Sculpted 3-story 'Seventh Heaven' observation & revolving restaurant gondola with vertical mullions
    - Tall slim stepped red-and-white VHF/UHF broadcast antenna mast with dipole panels & warning beacons
    Calibrated sRGB->linear PBR colors so sunlight never blows out concrete or turns red bands pink!
    """
    clear_scene()
    p = []
    m_conc = make_mat("OstConcrete", "#8e959c", 0.05, 0.78)
    m_concdk = make_mat("OstConcreteDk", "#646b73", 0.06, 0.82)
    m_gran = make_mat("OstGranite", "#384048", 0.12, 0.64)
    m_alum = make_mat("OstAlum", "#4a5562", 0.72, 0.36)
    m_glass = make_mat("OstGlass", "#163244", 0.65, 0.12)
    m_red = make_mat("OstSpireRed", "#bd241e", 0.22, 0.44)
    m_white = make_mat("OstSpireWhite", "#cfd5db", 0.22, 0.48)
    m_dish = make_mat("OstDishWhite", "#bfc7cf", 0.30, 0.42)
    m_cyan = make_mat("OstGlowCyan", "#2ad8a8", 0.10, 0.22, "#2ad8a8", 0.85)
    m_warm = make_mat("OstGlowWarm", "#f2b85c", 0.10, 0.24, "#f2b85c", 0.75)
    m_beacon = make_mat("OstBeaconRed", "#ff2418", 0.10, 0.18, "#ff2418", 1.45)

    # 1. Stepped dark granite excursion plaza (diameter <= 5.60m inside 8x6m plot!) + recessed glazed lobby
    add_cyl(p, "PlazaStep", (0, 0, 0.14), 2.80, 2.74, 0.28, m_gran, segs=20, smooth=False)
    add_cyl(p, "PlazaDeck", (0, 0, 0.34), 2.52, 2.48, 0.14, m_concdk, segs=20, smooth=False)
    # Recessed excursion lobby deep inside the 10-leg ring so open air shows through the arches
    add_cyl(p, "LobbyGlass", (0, 0, 0.78), 1.38, 1.34, 0.76, m_glass, segs=20)
    add_cyl(p, "LobbyRoof", (0, 0, 1.20), 1.46, 1.40, 0.12, m_alum, segs=20)
    for mi in range(10):
        ma = mi * (math.tau / 10.0) + math.pi / 10.0
        add_box(p, f"LobMul_{mi}", (math.cos(ma) * 1.38, math.sin(ma) * 1.38, 0.78), (0.06, 0.08, 0.76), m_alum, rot=(0, 0, ma))

    # 2. Open-Air 10-Legged Parabolic Arch Skirt (z = 0.28 .. 4.95m)
    for li in range(10):
        ang = li * (math.tau / 10.0)
        ca, sa = math.cos(ang), math.sin(ang)
        p0 = (ca * 2.62, sa * 2.62, 0.28)
        p1 = (ca * 2.15, sa * 2.15, 1.65)
        p2 = (ca * 1.56, sa * 1.56, 3.10)
        p3 = (ca * 1.15, sa * 1.15, 4.70)
        add_beam(p, f"Leg1_{li}", p0, p1, 0.28, 0.42, m_conc)
        add_beam(p, f"Leg2_{li}", p1, p2, 0.25, 0.36, m_conc)
        add_beam(p, f"Leg3_{li}", p2, p3, 0.22, 0.30, m_conc)
        # Footing shoe
        add_box(p, f"Shoe_{li}", (ca * 2.64, sa * 2.64, 0.38), (0.38, 0.48, 0.24), m_concdk, rot=(0, 0, ang))
        # Arched spandrel beam bridging adjacent legs at z=2.55m (leaving genuine open air below!)
        ang_n = (li + 1) * (math.tau / 10.0)
        a_mid = (ang + ang_n) * 0.5
        add_beam(p, f"ArchSp_{li}", (ca * 1.82, sa * 1.82, 2.52), (math.cos(ang_n) * 1.82, math.sin(ang_n) * 1.82, 2.52), 0.16, 0.26, m_concdk)
        add_box(p, f"ArchKey_{li}", (math.cos(a_mid) * 1.72, math.sin(a_mid) * 1.72, 2.70), (0.36, 0.18, 0.22), m_conc, rot=(0, 0, a_mid + math.pi * 0.5))

    # Upper conical prestressed concrete shell above the open arches (z = 2.65 .. 4.95m)
    add_cyl(p, "ConicalShell", (0, 0, 3.80), 1.68, 1.14, 2.30, m_conc, segs=20)
    for cz, cr in ((2.72, 1.72), (3.75, 1.44), (4.85, 1.18)):
        add_cyl(p, f"TensionRing_{cz}", (0, 0, cz), cr, cr, 0.11, m_concdk, segs=20)

    # 3. Slender Tapered Prestressed Concrete Shaft (z = 4.90 .. 15.80m)
    add_cyl(p, "MainShaft", (0, 0, 10.35), 1.14, 0.50, 10.90, m_conc, segs=24)
    # Recessed horizontal expansion-joint bands
    for ji in range(8):
        jz = 5.6 + ji * 1.30
        if 11.7 <= jz <= 14.3:
            continue
        t = (jz - 4.90) / 10.90
        jr = 1.14 + (0.50 - 1.14) * t + 0.025
        add_cyl(p, f"Joint_{ji}", (0, 0, jz), jr, jr, 0.06, m_concdk, segs=24)
    # 4 vertical structural waveguide risers along cardinal sides
    for ri in range(4):
        ra = ri * math.pi * 0.5
        add_beam(p, f"Riser_{ri}", (math.cos(ra) * 1.13, math.sin(ra) * 1.13, 4.95), (math.cos(ra) * 0.72, math.sin(ra) * 0.72, 11.85), 0.07, 0.07, m_concdk)

    # Two technical steel service galleries (z = 8.0m & 10.1m) + 6 miniature microwave relay dishes
    for gi, (gz, gr) in enumerate(((8.0, 1.18), (10.1, 1.04))):
        add_cyl(p, f"GalDeck_{gi}", (0, 0, gz), gr, gr + 0.06, 0.16, m_alum, segs=20)
        add_cyl(p, f"GalRail_{gi}", (0, 0, gz + 0.24), gr + 0.04, gr + 0.04, 0.05, m_alum, segs=20)
        for di in range(3):
            da = di * (math.tau / 3.0) + gi * 1.05
            dx, dy = math.cos(da) * (gr + 0.14), math.sin(da) * (gr + 0.14)
            add_cyl(p, f"MWDish_{gi}_{di}", (dx, dy, gz + 0.26), 0.24, 0.06, 0.14, m_dish, segs=12, rot=(math.pi * 0.5, 0, da + math.pi * 0.5))

    # 4. Authentic 3-Story "Seventh Heaven" Observation & Revolving Restaurant Gondola (z = 11.8 .. 15.1m)
    add_cyl(p, "GonUnder", (0, 0, 12.05), 0.74, 1.42, 0.52, m_alum, segs=24)
    # 3 distinct stepped glass dining/observation decks (Bronze, Silver, Gold)
    decks = [(12.46, 1.46, 0.36), (12.96, 1.52, 0.38), (13.46, 1.42, 0.36)]
    for di, (dz, dr, dh) in enumerate(decks):
        add_cyl(p, f"DeckGlass_{di}", (0, 0, dz), dr, dr, dh, m_glass, segs=20)
        add_cyl(p, f"DeckLedge_{di}", (0, 0, dz + dh * 0.5 + 0.06), dr + 0.06, dr + 0.04, 0.12, m_alum, segs=20)
        # 20 crisp vertical mullions + alternating subtle warm restaurant window panes
        for mi in range(20):
            ma = mi * (math.tau / 20.0)
            mx, my = math.cos(ma) * (dr + 0.015), math.sin(ma) * (dr + 0.015)
            add_box(p, f"Mul_{di}_{mi}", (mx, my, dz), (0.045, 0.055, dh + 0.04), m_alum, rot=(0, 0, ma))
            if (mi + di * 2) % 3 == 0:
                wa = ma + math.pi / 20.0
                add_box(p, f"WarmW_{di}_{mi}", (math.cos(wa) * (dr + 0.008), math.sin(wa) * (dr + 0.008), dz), (0.16, 0.03, dh * 0.68), m_warm, rot=(0, 0, wa + math.pi * 0.5))
    # One thin restrained emerald-cyan night accent trim
    add_cyl(p, "GonAccent", (0, 0, 12.71), 1.56, 1.56, 0.045, m_cyan, segs=24)
    # Stepped gondola roof + open-air observation safety-cage gallery (z = 13.85 .. 15.25m)
    add_cyl(p, "GonRoof", (0, 0, 13.86), 1.44, 1.06, 0.34, m_alum, segs=20)
    add_cyl(p, "ObsFloor", (0, 0, 14.10), 1.10, 1.10, 0.12, m_concdk, segs=20)
    add_cyl(p, "ObsTopRing", (0, 0, 14.66), 1.08, 1.08, 0.08, m_alum, segs=20)
    for ci in range(12):
        ca = ci * (math.tau / 12.0)
        add_box(p, f"CageBar_{ci}", (math.cos(ca) * 1.06, math.sin(ca) * 1.06, 14.38), (0.045, 0.045, 0.50), m_alum)
    add_cyl(p, "UpperTech", (0, 0, 15.18), 0.96, 0.86, 0.38, m_alum, segs=18)
    add_cyl(p, "UpperAccent", (0, 0, 15.18), 0.98, 0.98, 0.04, m_cyan, segs=18)

    # 5. Tall Slender Red-and-White Stepped Broadcast Antenna Mast (z = 15.8 .. 24.6m)
    mast_tiers = [
        (15.70, 17.25, 0.42, 0.34, m_red),
        (17.25, 18.80, 0.34, 0.26, m_white),
        (18.80, 20.30, 0.26, 0.19, m_red),
        (20.30, 21.80, 0.19, 0.13, m_white),
        (21.80, 23.25, 0.13, 0.075, m_red),
        (23.25, 24.45, 0.075, 0.030, m_white),
    ]
    for ti, (z0, z1, r0, r1, tmat) in enumerate(mast_tiers):
        zm = (z0 + z1) * 0.5
        add_cyl(p, f"Mast_{ti}", (0, 0, zm), r0, r1, z1 - z0, tmat, segs=14)
        # 4-sided UHF/VHF vertical dipole panel arrays on lower 3 mast tiers
        if ti in (0, 1, 2):
            rm = (r0 + r1) * 0.5 + 0.09
            for di in range(4):
                da = di * math.pi * 0.5
                add_box(p, f"Dipole_{ti}_{di}", (math.cos(da) * rm, math.sin(da) * rm, zm), (0.07, 0.16, (z1 - z0) * 0.72), m_alum, rot=(0, 0, da))
        # Cross-arm telemetry booms on tiers 2 & 3
        if ti in (2, 3):
            arm_l = 1.15 if ti == 2 else 0.82
            for aa in (0.0, math.pi * 0.5):
                add_box(p, f"Boom_{ti}_{aa:.1f}", (0, 0, z0 + 0.55), (arm_l, 0.06, 0.06), m_alum, rot=(0, 0, aa))

    # Crisp small aviation red warning beacons
    for bz, br in ((15.36, 0.07), (19.60, 0.07), (24.56, 0.09)):
        add_sphere(p, f"Beacon_{bz}", (0, 0, bz), br, m_beacon, segs=8, rings=6)
    export_single_mesh(p, "ostankino_tv_tower.glb")


def build_ostankino_pond_bridge():
    """Sculpted Moscow park granite twin-arch bridge for Ostankino Pond (5.6 x 13.8 x 2.3m):
    - X = bridge width (-2.80..+2.80), Y = north-south pond span (-6.90..+6.90), Z = height (deck at +0.06, piers to -1.08)
    - Twin parabolic granite stone arches over central cutwater pier & shore abutments
    - Light slate-granite flagstone roadway with decorative stone inlay bands & raised granite sidewalks
    - Open-work cast-iron & granite balustrades + 6 ornate granite lantern pylons with warm park globes
    """
    clear_scene()
    p = []
    m_deck = make_mat("BrDeck", "#5c6672", 0.08, 0.68)
    m_gran = make_mat("BrGranite", "#8c959e", 0.08, 0.72)
    m_grandk = make_mat("BrGraniteDk", "#4e5660", 0.10, 0.76)
    m_iron = make_mat("BrIron", "#242c34", 0.72, 0.36)
    m_inlay = make_mat("BrInlay", "#b8c0c8", 0.10, 0.62)
    m_warm = make_mat("BrWarm", "#ffe09e", 0.08, 0.20, "#ffd88a", 1.15)
    m_em = make_mat("BrEmerald", "#46f0a8", 0.08, 0.22, "#46f0a8", 0.95)

    # 1. Granite Shore Abutments (Y = +-6.15) & Central Cutwater Pier (Y = 0.0), dipping to Z = -1.08m
    for sy in (-6.15, 6.15):
        add_box(p, f"Abut_{sy}", (0.0, sy, -0.52), (5.52, 1.40, 1.12), m_grandk, bevel=0.03)
        add_box(p, f"AbutCap_{sy}", (0.0, sy, -0.02), (5.66, 1.50, 0.14), m_gran, bevel=0.02)
    add_box(p, "MidPier", (0.0, 0.0, -0.52), (5.42, 1.28, 1.12), m_grandk, bevel=0.03)
    add_box(p, "MidPierCap", (0.0, 0.0, -0.02), (5.64, 1.42, 0.14), m_gran, bevel=0.02)
    for sx in (-2.82, 2.82):
        add_cyl(p, f"Cutwater_{sx}", (sx, 0.0, -0.54), 0.56, 0.68, 1.08, m_grandk, segs=4, rot=(0, 0, math.pi * 0.25), smooth=False)
        add_cyl(p, f"CutCap_{sx}", (sx, 0.0, 0.02), 0.18, 0.62, 0.18, m_gran, segs=4, rot=(0, 0, math.pi * 0.25), smooth=False)

    # 2. Twin Parabolic Granite Arch Spans (South span Y=-5.55..-0.55, North span Y=+0.55..+5.55)
    for span_i, (y_a, y_b) in enumerate(((-5.55, -0.55), (0.55, 5.55))):
        y_mid = (y_a + y_b) * 0.5
        half_s = (y_b - y_a) * 0.5
        segs = 8
        for sx in (-2.48, 2.48):
            for si in range(segs):
                t0 = -1.0 + 2.0 * (si / segs)
                t1 = -1.0 + 2.0 * ((si + 1) / segs)
                yy0 = y_mid + t0 * half_s
                yy1 = y_mid + t1 * half_s
                zz0 = -0.10 - 0.58 * (t0 * t0)
                zz1 = -0.10 - 0.58 * (t1 * t1)
                add_beam(p, f"Arch_{span_i}_{sx}_{si}", (sx, yy0, zz0), (sx, yy1, zz1), 0.26, 0.22, m_gran)
                # Recessed spandrel panel between arch and deck underside
                ym = (yy0 + yy1) * 0.5
                zm = (zz0 + zz1) * 0.5
                sp_h = max(0.08, -0.02 - zm)
                add_box(p, f"Span_{span_i}_{sx}_{si}", (sx * 0.94, ym, -0.02 - sp_h * 0.5), (0.18, (y_b - y_a) / segs + 0.04, sp_h), m_grandk)
                # Subtle emerald under-arch architectural cove light
                if 2 <= si <= 5:
                    add_beam(p, f"Cove_{span_i}_{sx}_{si}", (sx * 0.99, yy0, zz0 - 0.10), (sx * 0.99, yy1, zz1 - 0.10), 0.06, 0.06, m_em)
        # Structural bridge underside soffit slab
        add_box(p, f"Soffit_{span_i}", (0.0, y_mid, -0.14), (4.72, y_b - y_a + 0.20, 0.22), m_grandk)

    # 3. Light Slate-Granite Flagstone Roadway Deck & Raised Granite Sidewalks (Z = +0.02..+0.14m)
    add_box(p, "Deck", (0.0, 0.0, 0.01), (4.24, 13.60, 0.10), m_deck)
    for iy in (-5.4, -3.6, -1.8, 0.0, 1.8, 3.6, 5.4):
        add_box(p, f"Inlay_{iy}", (0.0, iy, 0.064), (3.80, 0.22, 0.015), m_inlay)
    for sx in (-2.38, 2.38):
        add_box(p, f"Walk_{sx}", (sx, 0.0, 0.07), (0.72, 13.64, 0.18), m_gran, bevel=0.02)
        # Outer granite cornice overhang
        add_box(p, f"Cornice_{sx}", (sx * 1.11, 0.0, -0.02), (0.24, 13.68, 0.16), m_gran, bevel=0.02)

    # 4. Open-Work Cast-Iron & Granite Park Balustrades (X = +-2.58, Z = 0.16..0.88m)
    for sx in (-2.58, 2.58):
        add_box(p, f"RailBot_{sx}", (sx, 0.0, 0.22), (0.18, 12.60, 0.12), m_gran, bevel=0.015)
        add_box(p, f"RailTop_{sx}", (sx, 0.0, 0.84), (0.22, 12.60, 0.10), m_gran, bevel=0.02)
        # Intermediate stone posts
        for py in (-4.30, -2.15, 2.15, 4.30):
            add_box(p, f"Post_{sx}_{py}", (sx, py, 0.54), (0.24, 0.24, 0.72), m_gran, bevel=0.02)
        # Wrought-iron vertical balusters (open-work, see-through!)
        for bi in range(-15, 16):
            by = bi * 0.40
            if any(abs(by - py) < 0.24 for py in (-6.45, -4.30, -2.15, 0.0, 2.15, 4.30, 6.45)):
                continue
            add_box(p, f"Bal_{sx}_{bi}", (sx, by, 0.53), (0.045, 0.045, 0.52), m_iron)
        # Horizontal iron bar mid-railing
        add_box(p, f"IronMid_{sx}", (sx, 0.0, 0.53), (0.04, 12.40, 0.04), m_iron)

    # 5. 4 Corner Granite Obelisk Pylons + 2 Mid-Span Belvedere Lamp Standards with Warm Park Globes
    for sx in (-2.58, 2.58):
        for py in (-6.45, 0.0, 6.45):
            is_end = abs(py) > 1.0
            ph = 0.94 if is_end else 0.86
            pw = 0.46 if is_end else 0.38
            add_box(p, f"PylBase_{sx}_{py}", (sx, py, 0.16 + ph * 0.5), (pw, pw, ph), m_gran, bevel=0.03)
            add_box(p, f"PylCap_{sx}_{py}", (sx, py, 0.16 + ph + 0.05), (pw + 0.08, pw + 0.08, 0.10), m_gran, bevel=0.02)
            # Classic Moscow cast-iron park lamp standard & warm glowing globe
            lz0 = 0.16 + ph + 0.10
            add_cyl(p, f"LampPost_{sx}_{py}", (sx, py, lz0 + 0.46), 0.045, 0.075, 0.92, m_iron, segs=8)
            add_cyl(p, f"LampCup_{sx}_{py}", (sx, py, lz0 + 0.96), 0.14, 0.06, 0.10, m_iron, segs=10)
            add_sphere(p, f"Globe_{sx}_{py}", (sx, py, lz0 + 1.12), 0.17, m_warm, segs=12, rings=8)

    export_single_mesh(p, "ostankino_pond_bridge.glb", anchor_min_z=False)


# ==============================================================================
# 16. SOVIET GOST-74 MAINFRAME BANK (<= 1.8 x 1.2 x 2.6m)
# ==============================================================================
def build_gost_mainframe():
    clear_scene()
    p = []
    m_sage = make_mat("GostSage", "#5a7562", 0.30, 0.50)
    m_dark = make_mat("GostDark", "#242c28", 0.45, 0.52)
    m_alum = make_mat("GostAlum", "#c8d0ca", 0.78, 0.26)
    m_tape = make_mat("GostTape", "#2c1e18", 0.20, 0.42)
    m_em = make_mat("GostEm", "#68ff84", 0.10, 0.20, "#68ff84", 2.2)
    m_atlas = make_atlas_mat("GostAtlas", em_str=0.95)

    # Main Soviet ES-EVM steel cabinet + angled console desk
    add_box(p, "Plinth", (0, 0, 0.12), (1.72, 1.12, 0.24), m_dark, bevel=0.02)
    add_box(p, "Body", (0, 0.08, 1.38), (1.68, 0.94, 2.34), m_sage, bevel=0.04)
    add_box(p, "TopCap", (0, 0.08, 2.58), (1.74, 1.00, 0.10), m_dark, bevel=0.02)
    add_box(p, "Desk", (0, -0.46, 0.88), (1.62, 0.36, 0.16), m_dark, rot=(0.28, 0, 0), bevel=0.02)

    # Recessed upper tape drive bay with TWO 3D magnetic tape reels!
    add_box(p, "TapeBay", (0, -0.37, 2.02), (1.42, 0.14, 0.76), m_dark)
    for rx in (-0.36, 0.36):
        add_cyl(p, f"ReelOut_{rx}", (rx, -0.42, 2.04), 0.28, 0.28, 0.08, m_alum, segs=16, rot=(math.pi * 0.5, 0, 0))
        add_cyl(p, f"ReelTape_{rx}", (rx, -0.44, 2.04), 0.22, 0.22, 0.09, m_tape, segs=14, rot=(math.pi * 0.5, 0, 0))
        add_cyl(p, f"ReelHub_{rx}", (rx, -0.46, 2.04), 0.09, 0.09, 0.10, m_em, segs=10, rot=(math.pi * 0.5, 0, 0))
    # UV oscilloscope + indicator matrix + nameplate
    add_uv_panel(p, "GostPanel", (0, -0.41, 1.28), 1.44, 0.74, "-Y", (8, 568, 504, 1016), m_atlas)
    export_single_mesh(p, "gost_mainframe_bank.glb")


# ==============================================================================
# 17. METRO-2 D-6 SERVER BANK (<= 1.9 x 1.2 x 2.7m)
# ==============================================================================
def build_d6_server():
    clear_scene()
    p = []
    m_dark = make_mat("D6Dark", "#1c242e", 0.55, 0.42)
    m_steel = make_mat("D6Steel", "#465462", 0.72, 0.36)
    m_brass = make_mat("D6Brass", "#c4943a", 0.85, 0.26)
    m_cyan = make_mat("D6Cyan", "#48e8ff", 0.10, 0.18, "#48e8ff", 2.4)
    m_atlas = make_atlas_mat("D6Atlas", em_str=1.05)

    add_box(p, "Plinth", (0, 0, 0.14), (1.82, 1.16, 0.28), m_dark, bevel=0.03)
    add_box(p, "Rack", (0, 0, 1.42), (1.72, 1.04, 2.34), m_dark, bevel=0.04)
    add_box(p, "TopTray", (0, 0, 2.64), (1.84, 1.10, 0.12), m_steel, bevel=0.02)
    # Side coolant pipes & valves
    for sx in (-0.90, 0.90):
        add_cyl(p, f"Pipe_{sx}", (sx, 0, 1.42), 0.055, 0.055, 2.25, m_steel, segs=8)
        add_cyl(p, f"Valve_{sx}", (sx, -0.06, 1.45), 0.10, 0.10, 0.05, m_brass, segs=8, rot=(math.pi * 0.5, 0, 0))
    add_box(p, "TopGlow", (0, -0.53, 2.54), (1.55, 0.06, 0.08), m_cyan)
    add_uv_panel(p, "BladeFront", (0, -0.54, 1.38), 1.48, 2.02, "-Y", (520, 568, 1016, 1016), m_atlas)
    export_single_mesh(p, "d6_server_bank.glb")


# ==============================================================================
# 18. D-6 LASER TURRET GATE (<= 9.8 x 1.4 x 3.7m)
# ==============================================================================
def build_d6_gate():
    clear_scene()
    p = []
    m_arm = make_mat("GtArm", "#262e38", 0.62, 0.40)
    m_steel = make_mat("GtSteel", "#4d5866", 0.72, 0.34)
    m_haz = make_mat("GtHaz", "#e8a828", 0.25, 0.45)
    m_red = make_mat("GtRed", "#ff264a", 0.10, 0.18, "#ff264a", 2.8)

    # Twin heavy side pylons
    for sx in (-4.45, 4.45):
        add_box(p, f"PylBase_{sx}", (sx, 0, 0.30), (0.95, 1.32, 0.60), m_steel, bevel=0.04)
        add_box(p, f"Pyl_{sx}", (sx, 0, 1.85), (0.82, 1.15, 2.70), m_arm, bevel=0.04)
        add_box(p, f"Haz_{sx}", (sx, -0.59, 0.95), (0.68, 0.06, 0.34), m_haz)
        add_box(p, f"Emit_{sx}", (sx + (-0.42 if sx > 0 else 0.42), 0, 1.65), (0.10, 0.26, 2.15), m_red)
        add_cyl(p, f"Beacon_{sx}", (sx, 0, 3.55), 0.16, 0.16, 0.24, m_red, segs=8)
    # Overhead reinforced box-girder lintel + 2 underslung laser turret pods
    add_box(p, "Lintel", (0, 0, 3.28), (9.65, 1.24, 0.56), m_arm, bevel=0.05)
    add_box(p, "LintelStripe", (0, -0.63, 3.28), (8.2, 0.06, 0.14), m_haz)
    for tx in (-2.1, 2.1):
        add_cyl(p, f"Pod_{tx}", (tx, 0, 2.78), 0.32, 0.26, 0.42, m_steel, segs=10)
        for bx in (-0.12, 0.12):
            add_cyl(p, f"Gun_{tx}_{bx}", (tx + bx, -0.35, 2.70), 0.055, 0.045, 0.52, m_red, segs=8, rot=(math.pi * 0.5, 0, 0))
    export_single_mesh(p, "d6_laser_turret_gate.glb")


# ==============================================================================
# 19. D-6 PILLAR, MAYAKOVSKAYA STEEL ARCH & METRO TURNSTILE GATE
# ==============================================================================
def build_d6_pillar():
    clear_scene()
    p = []
    m_conc = make_mat("DpConc", "#4a545a", 0.10, 0.78)
    m_steel = make_mat("DpSteel", "#2a333c", 0.72, 0.38)
    m_haz = make_mat("DpHaz", "#e5a62c", 0.25, 0.48)
    m_cyan = make_mat("DpCyan", "#48e8ff", 0.10, 0.20, "#48e8ff", 2.2)

    add_box(p, "Base", (0, 0, 0.22), (1.56, 1.56, 0.44), m_steel, bevel=0.04)
    add_box(p, "Shaft", (0, 0, 1.68), (1.28, 1.28, 2.55), m_conc, bevel=0.06)
    add_box(p, "Cap", (0, 0, 3.12), (1.58, 1.58, 0.42), m_steel, bevel=0.04)
    for sx in (-0.64, 0.64):
        for sy in (-0.64, 0.64):
            add_box(p, f"Ang_{sx}_{sy}", (sx, sy, 1.68), (0.14, 0.14, 2.52), m_steel)
    add_box(p, "HazBelt", (0, 0, 0.72), (1.34, 1.34, 0.20), m_haz)
    add_box(p, "JBox", (0, -0.68, 1.75), (0.42, 0.16, 0.48), m_steel, bevel=0.02)
    add_box(p, "JLed", (0, -0.77, 1.86), (0.24, 0.04, 0.08), m_cyan)
    export_single_mesh(p, "d6_bunker_pillar.glb")


def build_mayak_arch():
    clear_scene()
    p = []
    m_rhod = make_mat("MkRhod", "#7c3c3e", 0.14, 0.44)
    m_steel = make_mat("MkSteel", "#cfd8e0", 0.88, 0.20)
    m_dark = make_mat("MkDark", "#36404a", 0.65, 0.36)
    m_glow = make_mat("MkGlow", "#fff0c8", 0.10, 0.18, "#ffe4a0", 2.2)

    add_box(p, "Plinth", (0, 0, 0.32), (1.38, 1.38, 0.64), m_rhod, bevel=0.05)
    add_box(p, "Core", (0, 0, 1.75), (1.06, 1.06, 2.35), m_rhod, bevel=0.05)
    # Art Deco ribbed stainless-steel arch channels on all 4 sides
    for side in range(4):
        ang = side * math.pi * 0.5
        nx, ny = math.sin(ang), -math.cos(ang)
        tx, ty = math.cos(ang), math.sin(ang)
        for ox in (-0.28, 0.0, 0.28):
            px, py = nx * 0.55 + tx * ox, ny * 0.55 + ty * ox
            add_cyl(p, f"Rib_{side}_{ox}", (px, py, 1.80), 0.065, 0.065, 2.45, m_steel, segs=8)
        add_box(p, f"Sconce_{side}", (nx * 0.60, ny * 0.60, 2.72), (0.46, 0.12, 0.22), m_glow, rot=(0, 0, ang))
    add_box(p, "Cap", (0, 0, 3.10), (1.38, 1.38, 0.38), m_dark, bevel=0.04)
    export_single_mesh(p, "mayak_steel_arch.glb")


def build_metro_turnstile():
    clear_scene()
    p = []
    m_steel = make_mat("TsSteel", "#b8c2cc", 0.82, 0.24)
    m_dark = make_mat("TsDark", "#1d242c", 0.35, 0.48)
    m_glass = make_mat("TsGlass", "#48b8d8", 0.25, 0.10, "#48b8d8", 0.65)
    m_green = make_mat("TsGreen", "#38f078", 0.10, 0.18, "#38f078", 2.4)
    m_red = make_mat("TsRed", "#ff3848", 0.10, 0.18, "#ff3848", 2.4)

    for sx in (-0.32, 0.32):
        add_box(p, f"Body_{sx}", (sx, 0, 0.44), (0.18, 1.06, 0.88), m_steel, bevel=0.03)
        add_box(p, f"Top_{sx}", (sx, 0, 0.90), (0.20, 1.08, 0.06), m_dark, bevel=0.015)
        add_cyl(p, f"Val_{sx}", (sx, -0.34, 0.935), 0.065, 0.065, 0.02, m_green if sx > 0 else m_red, segs=10)
        add_box(p, f"GlassWing_{sx}", (sx + (-0.13 if sx > 0 else 0.13), 0.05, 0.56), (0.20, 0.04, 0.52), m_glass)
    export_single_mesh(p, "metro_turnstile_gate.glb")


def main():
    build_arbat_mid()
    build_arbat_stage()
    build_zil_crane()
    build_zil_factory()
    build_zil_tower40()
    build_vdnh_arch()
    build_vdnh_fountain()
    build_vdnh_rocket()
    build_msu_main()
    build_msu_overlook()
    build_city_federation()
    build_city_mercury()
    build_ostankino_studio()
    build_ostankino_relay()
    build_ostankino_monolith()
    build_ostankino_tv_tower()
    build_ostankino_pond_bridge()
    build_gost_mainframe()
    build_d6_server()
    build_d6_gate()
    build_d6_pillar()
    build_mayak_arch()
    build_metro_turnstile()
    print("ALL_LANDMARKS_HQ_DONE")


if __name__ == "__main__":
    main()
