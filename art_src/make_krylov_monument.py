import math
import os
import bpy
import bmesh
from mathutils import Vector, Euler

OUT_PATH = r"C:\Users\Simfony\Desktop\ms\assets\models\krylov_monument.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hex_to_rgba(h: str):
    h = h.lstrip("#")
    return (
        (int(h[0:2], 16) / 255.0) ** 2.2,
        (int(h[2:4], 16) / 255.0) ** 2.2,
        (int(h[4:6], 16) / 255.0) ** 2.2,
        1.0,
    )


def make_mat(name: str, hex_col: str, roughness: float = 0.40, metallic: float = 0.20):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_col)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.65
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_box(group: list, name: str, loc, scale, mat, rot=(0.0, 0.0, 0.0), bevel: float = 0.015):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    if bevel > 0.0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel
        mod.segments = 2
    assign_mat(obj, mat)
    group.append(obj)
    return obj


def add_tapered_prism(group: list, name: str, z_bot: float, z_top: float, w_bot: float, w_top: float, mat, bevel: float = 0.018):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    hb = w_bot * 0.5
    ht = w_top * 0.5
    v0 = bm.verts.new((-hb, -hb, z_bot))
    v1 = bm.verts.new((hb, -hb, z_bot))
    v2 = bm.verts.new((hb, hb, z_bot))
    v3 = bm.verts.new((-hb, hb, z_bot))
    v4 = bm.verts.new((-ht, -ht, z_top))
    v5 = bm.verts.new((ht, -ht, z_top))
    v6 = bm.verts.new((ht, ht, z_top))
    v7 = bm.verts.new((-ht, ht, z_top))
    bm.faces.new((v0, v3, v2, v1))
    bm.faces.new((v4, v5, v6, v7))
    bm.faces.new((v0, v1, v5, v4))
    bm.faces.new((v1, v2, v6, v5))
    bm.faces.new((v2, v3, v7, v6))
    bm.faces.new((v3, v0, v4, v7))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if bevel > 0.0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel
        mod.segments = 2
    assign_mat(obj, mat)
    group.append(obj)
    return obj


def add_cyl(group: list, name: str, loc, rad1: float, rad2: float, depth: float, mat, rot=(0.0, 0.0, 0.0), segs: int = 16, bevel: float = 0.0):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=rad1, radius2=rad2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if bevel > 0.0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel
        mod.segments = 2
    assign_mat(obj, mat)
    group.append(obj)
    return obj


def add_ellipsoid(group: list, name: str, loc, scale, mat, rot=(0.0, 0.0, 0.0), segs: int = 18, rings: int = 12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    assign_mat(obj, mat)
    group.append(obj)
    return obj


def add_limb(group: list, name: str, a, b, rad_a: float, rad_b: float, mat, segs: int = 14, cap_ends: bool = True):
    va = Vector(a)
    vb = Vector(b)
    ab = vb - va
    if ab.length_squared < 1e-6:
        return None
    mid = (va + vb) * 0.5
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(ab.normalized()).to_euler()
    add_cyl(group, name, mid, rad_a, rad_b, ab.length, mat, rot=rot, segs=segs)
    if cap_ends:
        add_ellipsoid(group, f"{name}_CapA", a, (rad_a * 0.98, rad_a * 0.98, rad_a * 0.98), mat, segs=12, rings=8)
        add_ellipsoid(group, f"{name}_CapB", b, (rad_b * 0.98, rad_b * 0.98, rad_b * 0.98), mat, segs=12, rings=8)


def add_torus(group: list, name: str, loc, maj_r: float, min_r: float, mat, rot=(0.0, 0.0, 0.0), maj_segs: int = 24, min_segs: int = 10):
    bpy.ops.mesh.primitive_torus_add(
        location=loc,
        rotation=rot,
        major_radius=maj_r,
        minor_radius=min_r,
        major_segments=maj_segs,
        minor_segments=min_segs,
    )
    obj = bpy.context.active_object
    obj.name = name
    assign_mat(obj, mat)
    group.append(obj)
    return obj


def join_mesh_group(name: str, objs: list, smooth: bool):
    valid = [o for o in objs if o is not None]
    for obj in valid:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in valid:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = valid[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for poly in joined.data.polygons:
        poly.use_smooth = smooth
    return joined


def build_krylov():
    clear_scene()

    # WebGL2-calibrated Bronze + Russian Granite PBR palette
    m_bronze_main = make_mat("BronzeMain", "#8c6840", roughness=0.34, metallic=0.68)
    m_bronze_hi = make_mat("BronzeHighlight", "#ad824d", roughness=0.28, metallic=0.72)
    m_bronze_pat = make_mat("BronzePatina", "#546858", roughness=0.44, metallic=0.48)
    m_bronze_gold = make_mat("BronzeGold", "#dbb052", roughness=0.22, metallic=0.82)
    m_granite_red = make_mat("GraniteRed", "#84594e", roughness=0.36, metallic=0.06)
    m_granite_grey = make_mat("GraniteGrey", "#9e978e", roughness=0.56, metallic=0.04)
    m_granite_dark = make_mat("GraniteDark", "#524e4c", roughness=0.34, metallic=0.08)

    pedestal_parts = []
    bronze_parts = []

    # 1. Stepped Granite Pedestal (z = 0.00..1.60m, footprint 3.05 x 3.05m inside 4x4m Krylov square)
    add_box(pedestal_parts, "PlazaSlab", (0.0, 0.0, 0.08), (3.05, 3.05, 0.16), m_granite_grey, bevel=0.020)
    add_box(pedestal_parts, "StepTerrace", (0.0, 0.0, 0.27), (2.36, 2.36, 0.22), m_granite_grey, bevel=0.022)
    # Four low corner granite bollards/curbs framing the monument plaza
    for sx in (-1.36, 1.36):
        for sy in (-1.36, 1.36):
            add_box(pedestal_parts, f"CornerCurb_{sx}_{sy}", (sx, sy, 0.20), (0.24, 0.24, 0.12), m_granite_dark, bevel=0.015)

    # Dark polished granite plinth base + tapered Karelian red-granite shaft + overhanging cornice cap
    add_box(pedestal_parts, "PlinthBase", (0.0, 0.0, 0.45), (1.72, 1.72, 0.14), m_granite_dark, bevel=0.018)
    add_tapered_prism(pedestal_parts, "GraniteShaft", 0.52, 1.46, 1.44, 1.32, m_granite_red, bevel=0.020)
    add_box(pedestal_parts, "CorniceLower", (0.0, 0.0, 1.49), (1.50, 1.50, 0.06), m_granite_dark, bevel=0.012)
    add_box(pedestal_parts, "CorniceCap", (0.0, 0.0, 1.56), (1.64, 1.64, 0.08), m_granite_dark, bevel=0.016)

    # 2. Bronze Upper Plinth, Nameplate, Fable Bas-Reliefs, Wreath & "Crow and Fox" Fable Vignette
    add_box(bronze_parts, "BronzePlinth", (0.0, 0.0, 1.64), (1.36, 1.36, 0.08), m_bronze_pat, bevel=0.012)

    # Front (-Y) gilded bronze nameplate tablet ("И. А. КРЫЛОВУ") + raised golden nameplate relief bars
    add_box(bronze_parts, "NameplateFrame", (0.0, -0.685, 1.27), (0.90, 0.055, 0.22), m_bronze_pat, rot=(0.06, 0.0, 0.0), bevel=0.008)
    add_box(bronze_parts, "NameplateFace", (0.0, -0.708, 1.27), (0.80, 0.028, 0.14), m_bronze_gold, rot=(0.06, 0.0, 0.0), bevel=0.005)
    for rx in (-0.28, -0.14, 0.0, 0.14, 0.28):
        add_box(bronze_parts, f"NameGlyph_{rx}", (rx, -0.720, 1.275), (0.09, 0.018, 0.055), m_bronze_gold, rot=(0.06, 0.0, 0.0), bevel=0.003)

    # 4 Bronze Fable Bas-Relief Plaques on the 4 pedestal faces
    relief_specs = [
        ("FrontLow", (0.0, -0.70, 0.86), (0.06, 0.0, 0.0)),
        ("Back", (0.0, 0.70, 0.99), (-0.06, 0.0, math.pi)),
        ("Left", (-0.70, 0.0, 0.99), (0.0, -0.06, math.pi * 0.5)),
        ("Right", (0.70, 0.0, 0.99), (0.0, 0.06, -math.pi * 0.5)),
    ]
    for rname, (rx, ry, rz), rrot in relief_specs:
        # Framed plate oriented outward along normal
        yaw = rrot[2]
        nx, ny = math.sin(yaw), -math.cos(yaw)
        tx, ty = math.cos(yaw), math.sin(yaw)
        tilt = Vector((tx, ty, 0.0))
        add_box(bronze_parts, f"ReliefFrame_{rname}", (rx, ry, rz), (0.94, 0.05, 0.52), m_bronze_pat, rot=(0.06, 0.0, yaw), bevel=0.008)
        add_box(bronze_parts, f"ReliefInner_{rname}", (rx + nx * 0.022, ry + ny * 0.022, rz), (0.82, 0.024, 0.40), m_bronze_main, rot=(0.06, 0.0, yaw), bevel=0.004)
        # Organic fable bas-relief silhouettes (trees, animals, lyre) protruding from the plaque
        for bi, off_u in enumerate((-0.24, -0.04, 0.18)):
            bx = rx + nx * 0.036 + tx * off_u
            by = ry + ny * 0.036 + ty * off_u
            bh = 0.16 if bi != 1 else 0.24
            bw = 0.09 if bi != 1 else 0.13
            add_ellipsoid(bronze_parts, f"ReliefFig_{rname}_{bi}", (bx, by, rz - 0.02 + 0.03 * (bi % 2)), (bw, 0.032, bh), m_bronze_hi, rot=(0.0, 0.0, yaw), segs=12, rings=8)
        add_ellipsoid(bronze_parts, f"ReliefCrown_{rname}", (rx + nx * 0.038 + tx * 0.02, ry + ny * 0.038 + ty * 0.02, rz + 0.11), (0.28, 0.026, 0.06), m_bronze_pat, rot=(0.0, 0.0, yaw), segs=12, rings=6)
        _ = tilt

    # Sculpted Bronze Laurel Wreath & Tied Scroll resting at the front base of the pedestal
    add_torus(bronze_parts, "LaurelWreath", (-0.28, -0.96, 0.415), 0.17, 0.045, m_bronze_pat, rot=(0.25, -0.18, 0.15), maj_segs=20, min_segs=10)
    add_box(bronze_parts, "WreathRibbon", (-0.28, -1.07, 0.405), (0.14, 0.08, 0.035), m_bronze_gold, rot=(0.15, 0.0, -0.2), bevel=0.005)
    add_cyl(bronze_parts, "FableScroll", (0.10, -0.98, 0.415), 0.048, 0.048, 0.36, m_bronze_hi, rot=(math.pi * 0.5, 0.15, 0.38), segs=14)
    add_cyl(bronze_parts, "FableScrollTie", (0.10, -0.98, 0.418), 0.054, 0.054, 0.055, m_bronze_gold, rot=(math.pi * 0.5, 0.15, 0.38), segs=12)

    # Miniature Bronze "Crow and Fox" («Ворона и Лисица») Fable Vignette on front-right step terrace
    fx, fy, fz = 0.88, -0.84, 0.38
    add_ellipsoid(bronze_parts, "FoxBase", (fx, fy, fz + 0.025), (0.22, 0.24, 0.035), m_bronze_pat, segs=14, rings=6)
    add_limb(bronze_parts, "FoxTorso", (fx, fy + 0.05, fz + 0.10), (fx - 0.05, fy - 0.04, fz + 0.26), 0.078, 0.058, m_bronze_main, segs=12)
    add_ellipsoid(bronze_parts, "FoxHead", (fx - 0.06, fy - 0.07, fz + 0.31), (0.055, 0.082, 0.048), m_bronze_hi, rot=(-0.45, 0.0, 0.35), segs=12, rings=8)
    for ex_off in (-0.028, 0.028):
        add_cyl(bronze_parts, f"FoxEar_{ex_off}", (fx - 0.06 + ex_off, fy - 0.03, fz + 0.365), 0.018, 0.003, 0.05, m_bronze_hi, segs=8)
    add_limb(bronze_parts, "FoxTail", (fx + 0.02, fy + 0.09, fz + 0.08), (fx + 0.14, fy + 0.15, fz + 0.18), 0.045, 0.022, m_bronze_main, segs=10)
    # Stylized bronze branch stub & perched Crow with golden cheese morsel
    add_limb(bronze_parts, "CrowBranch", (fx + 0.12, fy - 0.05, fz + 0.03), (fx + 0.16, fy - 0.08, fz + 0.44), 0.042, 0.028, m_bronze_pat, segs=10)
    add_limb(bronze_parts, "CrowTwig", (fx + 0.16, fy - 0.08, fz + 0.38), (fx + 0.06, fy - 0.14, fz + 0.48), 0.022, 0.014, m_bronze_pat, segs=8)
    add_ellipsoid(bronze_parts, "CrowBody", (fx + 0.07, fy - 0.13, fz + 0.54), (0.055, 0.095, 0.060), m_bronze_pat, rot=(0.45, 0.0, 0.4), segs=12, rings=8)
    add_ellipsoid(bronze_parts, "CrowHead", (fx + 0.04, fy - 0.18, fz + 0.60), (0.038, 0.042, 0.036), m_bronze_pat, segs=10, rings=8)
    add_cyl(bronze_parts, "CrowBeak", (fx + 0.02, fy - 0.22, fz + 0.595), 0.012, 0.003, 0.045, m_bronze_main, rot=(math.pi * 0.5, 0.0, 0.35), segs=8)
    add_box(bronze_parts, "CrowCheese", (fx + 0.015, fy - 0.225, fz + 0.585), (0.032, 0.028, 0.024), m_bronze_gold, rot=(0.2, 0.3, 0.5), bevel=0.004)

    # 3. Classical Bronze Armchair on Upper Plinth (z = 1.68..2.98m)
    # Seat & Carved Legs with Lion-Paw Feet
    add_box(bronze_parts, "ChairApron", (0.0, 0.06, 1.98), (0.92, 0.86, 0.14), m_bronze_pat, bevel=0.018)
    add_box(bronze_parts, "ChairCushion", (0.0, 0.04, 2.09), (0.86, 0.82, 0.14), m_bronze_main, bevel=0.032)
    for lx in (-0.42, 0.42):
        for ly in (-0.32, 0.42):
            add_cyl(bronze_parts, f"ChairLeg_{lx}_{ly}", (lx, ly, 1.82), 0.058, 0.046, 0.28, m_bronze_pat, segs=12)
            add_ellipsoid(bronze_parts, f"ChairPaw_{lx}_{ly}", (lx, ly - 0.02, 1.70), (0.072, 0.090, 0.045), m_bronze_pat, segs=10, rings=6)
    # Ornate Tall Backrest Frame + Draped Upholstery + Classical Crest Finials
    add_box(bronze_parts, "ChairBackPanel", (0.0, 0.44, 2.52), (0.88, 0.13, 0.90), m_bronze_pat, rot=(-0.10, 0.0, 0.0), bevel=0.024)
    add_box(bronze_parts, "ChairBackCushion", (0.0, 0.39, 2.50), (0.74, 0.10, 0.74), m_bronze_main, rot=(-0.10, 0.0, 0.0), bevel=0.028)
    add_ellipsoid(bronze_parts, "ChairCrestArc", (0.0, 0.48, 2.97), (0.48, 0.085, 0.11), m_bronze_pat, segs=16, rings=8)
    add_ellipsoid(bronze_parts, "ChairCrestMedallion", (0.0, 0.44, 3.00), (0.14, 0.055, 0.10), m_bronze_gold, segs=14, rings=8)
    for sx in (-0.44, 0.44):
        # Back uprights
        add_limb(bronze_parts, f"BackPost_{sx}", (sx, 0.42, 2.04), (sx, 0.48, 2.95), 0.058, 0.050, m_bronze_pat, segs=12)
        add_ellipsoid(bronze_parts, f"BackFinial_{sx}", (sx, 0.48, 2.98), (0.072, 0.072, 0.072), m_bronze_gold, segs=12, rings=8)
        # Armrest pillars & gracefully curved armrests ending in gilded scroll volutes
        add_limb(bronze_parts, f"ArmSupport_{sx}", (sx, -0.26, 2.02), (sx * 1.05, -0.28, 2.38), 0.050, 0.044, m_bronze_pat, segs=12)
        add_limb(bronze_parts, f"ArmRail_{sx}", (sx * 1.05, -0.28, 2.39), (sx, 0.39, 2.46), 0.062, 0.056, m_bronze_main, segs=14)
        add_torus(bronze_parts, f"ArmVolute_{sx}", (sx * 1.06, -0.32, 2.38), 0.065, 0.032, m_bronze_gold, rot=(0.0, math.pi * 0.5, 0.0), maj_segs=16, min_segs=8)

    # 4. Seated Bronze Figure of Ivan Andreyevich Krylov (z = 1.68..3.47m)
    # Sturdy Legs, Trousers & 19th-Century Boots planted firmly on the bronze plinth
    for side, sx, knee_x, foot_y in [("L", -0.20, -0.23, -0.54), ("R", 0.20, 0.21, -0.49)]:
        add_limb(bronze_parts, f"Thigh_{side}", (sx, 0.05, 2.18), (knee_x, -0.34, 2.13), 0.148, 0.125, m_bronze_main, segs=16)
        add_limb(bronze_parts, f"Shin_{side}", (knee_x, -0.35, 2.11), (knee_x * 0.95, foot_y + 0.08, 1.76), 0.115, 0.082, m_bronze_main, segs=14)
        add_ellipsoid(bronze_parts, f"Boot_{side}", (knee_x * 0.95, foot_y - 0.02, 1.72), (0.082, 0.155, 0.062), m_bronze_pat, rot=(0.0, 0.0, 0.08 if side == "L" else -0.10), segs=14, rings=8)

    # Broad Portly Frock-Coat Torso, Buttoned Waistcoat & Draped Coat Skirts
    add_ellipsoid(bronze_parts, "Abdomen", (0.0, -0.02, 2.36), (0.35, 0.29, 0.28), m_bronze_main, segs=20, rings=12)
    add_ellipsoid(bronze_parts, "ChestCoat", (0.0, 0.04, 2.68), (0.37, 0.28, 0.30), m_bronze_main, rot=(0.05, 0.0, 0.0), segs=22, rings=14)
    # Central rubbed-bronze buttoned waistcoat + cravat fold
    add_ellipsoid(bronze_parts, "Waistcoat", (0.0, -0.16, 2.52), (0.18, 0.16, 0.32), m_bronze_hi, segs=16, rings=10)
    for bz in (2.34, 2.43, 2.52, 2.61, 2.70):
        add_ellipsoid(bronze_parts, f"Btn_{bz}", (0.0, -0.305 - (2.70 - bz) * 0.06, bz), (0.022, 0.018, 0.022), m_bronze_gold, segs=8, rings=6)
    # Coat lapels & standing 19th-century frock-coat collar
    for lx in (-1.0, 1.0):
        add_box(bronze_parts, f"Lapel_{lx}", (lx * 0.17, -0.19, 2.68), (0.12, 0.075, 0.34), m_bronze_hi, rot=(-0.18, lx * 0.28, lx * -0.16), bevel=0.018)
        # Draped coat tails spilling gracefully beside hips over the chair seat
        add_ellipsoid(bronze_parts, f"CoatSkirt_{lx}", (lx * 0.32, 0.02, 2.16), (0.14, 0.28, 0.22), m_bronze_pat, rot=(0.1, lx * -0.2, 0.0), segs=14, rings=10)
    add_torus(bronze_parts, "CoatCollar", (0.0, 0.06, 2.94), 0.165, 0.052, m_bronze_main, rot=(-0.15, 0.0, 0.0), maj_segs=20, min_segs=10)
    add_ellipsoid(bronze_parts, "Cravat", (0.0, -0.13, 2.86), (0.095, 0.075, 0.085), m_bronze_hi, segs=12, rings=8)

    # Heavy Bronze Cloak / Mantle draped over Krylov's left shoulder down across the armchair corner
    add_limb(bronze_parts, "MantleShoulder", (-0.28, 0.09, 2.87), (-0.42, 0.22, 2.38), 0.13, 0.16, m_bronze_pat, segs=14)
    add_limb(bronze_parts, "MantleFold1", (-0.40, 0.18, 2.40), (-0.46, 0.04, 1.94), 0.14, 0.11, m_bronze_pat, segs=14)
    add_limb(bronze_parts, "MantleFold2", (-0.28, 0.14, 2.78), (-0.34, -0.06, 2.28), 0.095, 0.085, m_bronze_main, segs=12)

    # Expressive Portrait Head turned gently (~10 deg) with 19th-century Wavy Swept-Back Hair
    head_yaw = 0.18
    hx, hy, hz = 0.0, -0.02, 3.16
    add_limb(bronze_parts, "Neck", (0.0, 0.02, 2.93), (hx, hy, hz - 0.04), 0.125, 0.105, m_bronze_hi, segs=14)
    add_ellipsoid(bronze_parts, "HeadCranium", (hx, hy, hz), (0.165, 0.190, 0.215), m_bronze_hi, rot=(0.06, 0.0, head_yaw), segs=22, rings=16)
    # Brow ridge, cheeks, double chin, nose bridge, and ears
    sn, cs = math.sin(head_yaw), math.cos(head_yaw)
    fx_d, fy_d = sn, -cs
    tx_d, ty_d = cs, sn
    add_box(bronze_parts, "BrowRidge", (hx + fx_d * 0.155, hy + fy_d * 0.155, hz + 0.055), (0.16, 0.055, 0.048), m_bronze_hi, rot=(0.0, 0.0, head_yaw), bevel=0.015)
    add_box(bronze_parts, "Nose", (hx + fx_d * 0.195, hy + fy_d * 0.195, hz + 0.005), (0.046, 0.072, 0.092), m_bronze_hi, rot=(-0.32, 0.0, head_yaw), bevel=0.012)
    add_ellipsoid(bronze_parts, "Cheeks", (hx + fx_d * 0.09, hy + fy_d * 0.09, hz - 0.03), (0.158, 0.130, 0.105), m_bronze_hi, rot=(0.0, 0.0, head_yaw), segs=16, rings=10)
    add_ellipsoid(bronze_parts, "ChinJaw", (hx + fx_d * 0.105, hy + fy_d * 0.105, hz - 0.135), (0.125, 0.115, 0.075), m_bronze_hi, rot=(0.0, 0.0, head_yaw), segs=14, rings=8)
    # Thick wavy 19th-century hair locks swept back around crown, temples & nape
    add_ellipsoid(bronze_parts, "HairCrown", (hx - fx_d * 0.025, hy - fy_d * 0.025, hz + 0.08), (0.180, 0.205, 0.175), m_bronze_main, rot=(-0.14, 0.0, head_yaw), segs=20, rings=12)
    for side_s in (-1.0, 1.0):
        for r_i, (off_b, off_z, rad_s) in enumerate([(0.02, 0.04, 0.072), (0.09, -0.02, 0.078), (0.13, -0.09, 0.074)]):
            lx = hx + tx_d * side_s * 0.145 - fx_d * off_b
            ly = hy + ty_d * side_s * 0.145 - fy_d * off_b
            add_ellipsoid(bronze_parts, f"HairLock_{side_s}_{r_i}", (lx, ly, hz + off_z), (rad_s, rad_s * 1.18, rad_s * 1.15), m_bronze_main, rot=(0.0, 0.0, head_yaw), segs=12, rings=8)
    add_ellipsoid(bronze_parts, "HairNape", (hx - fx_d * 0.14, hy - fy_d * 0.14, hz - 0.06), (0.175, 0.105, 0.135), m_bronze_main, rot=(0.0, 0.0, head_yaw), segs=14, rings=8)

    # Arms, Hands, Open Fable Book («Книга басен») & Gilded Quill Pen
    # Left arm holds the heavy open bronze book across his left forearm/lap
    add_limb(bronze_parts, "UpperArmL", (-0.31, 0.03, 2.79), (-0.43, -0.06, 2.48), 0.108, 0.092, m_bronze_main, segs=14)
    add_limb(bronze_parts, "ForearmL", (-0.43, -0.06, 2.48), (-0.28, -0.31, 2.34), 0.088, 0.064, m_bronze_main, segs=14)
    add_ellipsoid(bronze_parts, "HandL", (-0.25, -0.35, 2.33), (0.058, 0.075, 0.045), m_bronze_hi, segs=12, rings=8)

    # Sculpted Open Book resting tilted above his left thigh & forearm
    bx, by, bz = -0.22, -0.35, 2.38
    add_box(bronze_parts, "BookSpine", (bx, by, bz - 0.015), (0.05, 0.30, 0.04), m_bronze_pat, rot=(0.38, -0.18, 0.35), bevel=0.008)
    add_box(bronze_parts, "BookLeafL", (bx - 0.10, by - 0.02, bz + 0.025), (0.21, 0.28, 0.038), m_bronze_hi, rot=(0.38, -0.38, 0.35), bevel=0.006)
    add_box(bronze_parts, "BookLeafR", (bx + 0.10, by - 0.03, bz + 0.025), (0.21, 0.28, 0.038), m_bronze_hi, rot=(0.38, 0.06, 0.35), bevel=0.006)
    add_box(bronze_parts, "BookEdgeGold", (bx + 0.01, by - 0.15, bz + 0.065), (0.36, 0.024, 0.030), m_bronze_gold, rot=(0.38, -0.14, 0.35), bevel=0.004)

    # Right arm resting along armrest with hand poised holding golden bronze quill
    add_limb(bronze_parts, "UpperArmR", (0.31, 0.03, 2.79), (0.45, -0.02, 2.47), 0.108, 0.092, m_bronze_main, segs=14)
    add_limb(bronze_parts, "ForearmR", (0.45, -0.02, 2.47), (0.37, -0.30, 2.42), 0.088, 0.062, m_bronze_main, segs=14)
    add_ellipsoid(bronze_parts, "HandR", (0.34, -0.35, 2.43), (0.056, 0.072, 0.045), m_bronze_hi, segs=12, rings=8)
    add_limb(bronze_parts, "QuillShaft", (0.31, -0.41, 2.38), (0.42, -0.28, 2.66), 0.009, 0.016, m_bronze_gold, segs=8, cap_ends=False)
    add_box(bronze_parts, "QuillFeather", (0.39, -0.31, 2.58), (0.022, 0.055, 0.19), m_bronze_gold, rot=(0.45, 0.32, -0.35), bevel=0.004)

    pedestal_obj = join_mesh_group("GranitePedestal", pedestal_parts, smooth=False)
    statue_obj = join_mesh_group("BronzeStatue", bronze_parts, smooth=True)

    # Bounding-box validation across the full monument assembly
    all_pts = []
    for obj in (pedestal_obj, statue_obj):
        all_pts.extend(obj.bound_box)
    xs = [p[0] for p in all_pts]
    ys = [p[1] for p in all_pts]
    zs = [p[2] for p in all_pts]
    dx = max(xs) - min(xs)
    dy = max(ys) - min(ys)
    dz = max(zs) - min(zs)
    print(f"KRYLOV_DIMS: x={dx:.3f} y={dy:.3f} z={dz:.3f} min_z={min(zs):.3f} max_z={max(zs):.3f}")
    assert 2.8 < dx < 3.4 and 2.8 < dy < 3.4 and 3.1 < dz < 3.8, f"Unexpected Krylov dims: {(dx, dy, dz)}"
    assert min(zs) >= -0.02, f"Monument sinks below z=0: {min(zs)}"

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=True,
    )
    print("EXPORTED_KRYLOV:", OUT_PATH, os.path.getsize(OUT_PATH))


if __name__ == "__main__":
    build_krylov()
