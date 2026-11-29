import bpy
import bmesh
import math
import os
from mathutils import Vector

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_rgba, metallic=0.45, roughness=0.35, emission_rgba=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base_rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission_rgba is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission_rgba
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_rkn_palette():
    return {
        "obsidian": make_mat("RKN_Obsidian", (0.055, 0.060, 0.090, 1.0), 0.56, 0.30),
        "armor": make_mat("RKN_Armor", (0.135, 0.145, 0.20, 1.0), 0.66, 0.26),
        "steel": make_mat("RKN_Steel", (0.28, 0.30, 0.36, 1.0), 0.78, 0.26),
        "white": make_mat("RKN_White", (0.78, 0.80, 0.84, 1.0), 0.22, 0.34),
        "crimson": make_mat("RKN_Crimson", (0.76, 0.06, 0.22, 1.0), 0.38, 0.28),
        "tire": make_mat("RKN_Tire", (0.04, 0.04, 0.05, 1.0), 0.05, 0.82),
        "hub": make_mat("RKN_Hub", (0.45, 0.48, 0.54, 1.0), 0.82, 0.24),
        "glow_red": make_mat("RKN_GlowRed", (0.35, 0.02, 0.08, 1.0), 0.1, 0.15, (1.0, 0.08, 0.32, 1.0), 3.4),
        "glow_pink": make_mat("RKN_GlowPink", (0.35, 0.04, 0.22, 1.0), 0.1, 0.15, (1.0, 0.18, 0.62, 1.0), 3.0),
    }


def add_bevel_box(name, loc, scale, mat, rot=(0, 0, 0), bevel=0.06, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect='EDGES', clamp_overlap=True)
        bm.to_mesh(obj.data)
        bm.free()
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_cyl(name, loc, radius, depth, mat, verts=12, rot=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_cone(name, loc, r1, r2, depth, mat, verts=8, rot=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_torus(name, loc, maj_r, min_r, mat, segs=18, minor_segs=6, rot=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=segs, minor_segments=minor_segs,
        major_radius=maj_r, minor_radius=min_r,
        location=loc, rotation=rot
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_wheel(prefix, x, y, z, r, w, p, parent=None):
    add_cyl(f"{prefix}_T", (x, y, z), r, w, p["tire"], verts=14, rot=(0, math.pi * 0.5, 0), parent=parent)
    add_cyl(f"{prefix}_H", (x + (0.02 if x > 0 else -0.02), y, z), r * 0.56, w * 0.92, p["hub"], verts=10, rot=(0, math.pi * 0.5, 0), parent=parent)
    add_cyl(f"{prefix}_C", (x + (0.04 if x > 0 else -0.04), y, z), r * 0.24, w * 0.86, p["crimson"], verts=8, rot=(0, math.pi * 0.5, 0), parent=parent)


def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials='EXPORT',
    )
    print(f"EXPORTED {filename} ({os.path.getsize(path)} bytes)")


# ==================== PART A: HIGH-DETAIL RKN UNITS ====================

def build_rkn_rover():
    clear_scene()
    p = make_rkn_palette()
    add_bevel_box("LowerHull", (0, 0, 0.30), (0.78, 1.18, 0.24), p["obsidian"], bevel=0.04)
    add_bevel_box("BumperF", (0, -0.62, 0.26), (0.74, 0.12, 0.16), p["steel"], bevel=0.02)
    add_bevel_box("BumperR", (0, 0.62, 0.26), (0.72, 0.10, 0.14), p["steel"], bevel=0.02)
    add_bevel_box("UpperShell", (0, 0.04, 0.54), (0.74, 1.00, 0.32), p["white"], bevel=0.06)
    add_bevel_box("CrimsonCap", (0, 0.04, 0.72), (0.64, 0.84, 0.10), p["crimson"], bevel=0.03)
    # Lidar turret + visor + headlights + vents
    add_cyl("LidarBase", (0, -0.18, 0.81), 0.14, 0.10, p["obsidian"], verts=12)
    add_cyl("LidarLens", (0, -0.18, 0.86), 0.11, 0.06, p["glow_red"], verts=12)
    add_bevel_box("RedVisor", (0, -0.47, 0.56), (0.58, 0.08, 0.14), p["glow_red"], bevel=0.015)
    for sx in (-0.28, 0.28):
        add_bevel_box(f"Headlight_{sx}", (sx, -0.60, 0.38), (0.14, 0.05, 0.08), p["glow_pink"], bevel=0.01)
        add_bevel_box(f"Vent_{sx}", (sx * 1.38, 0.16, 0.54), (0.04, 0.42, 0.12), p["armor"], bevel=0.01)
    # Whip antenna + glowing red flag
    add_cyl("Whip", (0.26, 0.38, 1.06), 0.022, 0.70, p["steel"], verts=6)
    add_bevel_box("Flag", (0.26, 0.50, 1.32), (0.035, 0.26, 0.16), p["glow_red"], bevel=0.008)
    for sx in (-0.43, 0.43):
        for sy in (-0.38, 0.0, 0.38):
            add_wheel(f"W_{sx}_{sy}", sx, sy, 0.17, 0.17, 0.12, p)
    export_glb("rkn_rover.glb")


def build_rkn_censor():
    clear_scene()
    p = make_rkn_palette()
    z0 = 1.18
    add_cyl("CenterBody", (0, 0, z0), 0.36, 0.26, p["obsidian"], verts=6)
    add_cyl("TopDome", (0, 0, z0 + 0.16), 0.24, 0.10, p["crimson"], verts=12)
    add_cyl("Beacon", (0, 0, z0 + 0.25), 0.07, 0.09, p["glow_pink"], verts=8)
    # Gimbal surveillance camera + twin laser pods
    add_cyl("GimbalMount", (0, -0.10, z0 - 0.18), 0.18, 0.14, p["armor"], verts=10)
    add_cyl("CamLens", (0, -0.26, z0 - 0.20), 0.11, 0.10, p["glow_red"], verts=12, rot=(math.pi * 0.5, 0, 0))
    for sx in (-0.28, 0.28):
        add_cyl(f"LaserPod_{sx}", (sx, -0.24, z0 - 0.12), 0.055, 0.32, p["steel"], verts=8, rot=(math.pi * 0.5, 0, 0))
        add_cyl(f"LaserTip_{sx}", (sx, -0.41, z0 - 0.12), 0.045, 0.05, p["glow_pink"], verts=8, rot=(math.pi * 0.5, 0, 0))
    for i in range(3):
        a = i * (2.0 * math.pi / 3.0) + math.pi * 0.5
        rx, ry = math.cos(a) * 0.56, math.sin(a) * 0.56
        add_bevel_box(f"Arm_{i}", (rx * 0.52, ry * 0.52, z0 + 0.04), (0.11, 0.56, 0.08), p["armor"], rot=(0, 0, a - math.pi * 0.5), bevel=0.015)
        add_torus(f"Shroud_{i}", (rx, ry, z0 + 0.06), 0.26, 0.04, p["crimson"], segs=18, minor_segs=6)
        add_cyl(f"Hub_{i}", (rx, ry, z0 + 0.06), 0.075, 0.12, p["glow_pink"], verts=10)
        add_bevel_box(f"Blade_{i}", (rx, ry, z0 + 0.08), (0.42, 0.05, 0.015), p["steel"], rot=(0, 0, a), bevel=0.004)
    export_glb("rkn_censor.glb")


def build_rkn_enforcer():
    clear_scene()
    p = make_rkn_palette()
    # Articulated legs + knee guards + boots
    for sx in (-0.17, 0.17):
        add_bevel_box(f"Boot_{sx}", (sx, -0.04, 0.10), (0.20, 0.30, 0.18), p["obsidian"], bevel=0.03)
        add_bevel_box(f"Shin_{sx}", (sx, 0, 0.34), (0.18, 0.20, 0.36), p["armor"], bevel=0.03)
        add_bevel_box(f"Knee_{sx}", (sx, -0.11, 0.46), (0.14, 0.08, 0.14), p["crimson"], bevel=0.02)
        add_bevel_box(f"Thigh_{sx}", (sx, 0, 0.64), (0.19, 0.21, 0.30), p["obsidian"], bevel=0.03)
    # Armored torso + pauldrons + backpack + helmet
    add_bevel_box("Pelvis", (0, 0, 0.80), (0.46, 0.28, 0.16), p["obsidian"], bevel=0.03)
    add_bevel_box("Torso", (0, 0, 1.06), (0.56, 0.38, 0.44), p["armor"], bevel=0.05)
    add_bevel_box("ChestPlate", (0, -0.18, 1.08), (0.42, 0.10, 0.30), p["obsidian"], bevel=0.025)
    add_bevel_box("ChestCore", (0, -0.23, 1.10), (0.22, 0.04, 0.12), p["glow_red"], bevel=0.01)
    add_bevel_box("Backpack", (0, 0.25, 1.08), (0.40, 0.20, 0.38), p["obsidian"], bevel=0.03)
    add_bevel_box("PackGlow", (0, 0.36, 1.14), (0.24, 0.04, 0.14), p["glow_pink"], bevel=0.01)
    for sx in (-0.36, 0.36):
        add_bevel_box(f"Pauldron_{sx}", (sx, 0, 1.24), (0.22, 0.30, 0.20), p["crimson"], bevel=0.04)
    add_bevel_box("Helmet", (0, 0, 1.44), (0.32, 0.34, 0.28), p["obsidian"], bevel=0.05)
    add_bevel_box("Visor", (0, -0.17, 1.45), (0.26, 0.05, 0.10), p["glow_red"], bevel=0.01)
    add_cyl("HeadAnt", (0.16, 0.06, 1.62), 0.016, 0.26, p["steel"], verts=6)
    # Heavy tactical riot shield with glowing censor X
    add_bevel_box("Shield", (-0.42, -0.26, 0.96), (0.10, 0.62, 0.98), p["obsidian"], rot=(0, 0, 0.32), bevel=0.025)
    add_bevel_box("ShieldFrame", (-0.45, -0.28, 0.96), (0.04, 0.54, 0.88), p["armor"], rot=(0, 0, 0.32), bevel=0.015)
    add_bevel_box("ShieldBar", (-0.48, -0.30, 1.02), (0.03, 0.44, 0.12), p["glow_red"], rot=(0, 0, 0.32), bevel=0.008)
    # Pulse rifle with scope
    add_bevel_box("Rifle", (0.38, -0.30, 0.98), (0.12, 0.78, 0.16), p["steel"], bevel=0.02)
    add_bevel_box("Scope", (0.38, -0.26, 1.10), (0.07, 0.24, 0.07), p["obsidian"], bevel=0.01)
    add_bevel_box("Muzzle", (0.38, -0.71, 0.98), (0.11, 0.10, 0.11), p["glow_pink"], bevel=0.01)
    export_glb("rkn_enforcer.glb")


def build_rkn_firewall():
    clear_scene()
    p = make_rkn_palette()
    add_bevel_box("Hull", (0, 0, 0.54), (1.20, 2.12, 0.48), p["obsidian"], bevel=0.06)
    add_bevel_box("UpperDeck", (0, 0.12, 0.88), (1.02, 1.54, 0.34), p["armor"], bevel=0.05)
    add_bevel_box("Bullbar", (0, -1.10, 0.48), (1.12, 0.16, 0.26), p["steel"], bevel=0.025)
    add_bevel_box("FrontVisor", (0, -0.84, 0.84), (0.80, 0.08, 0.16), p["glow_red"], bevel=0.015)
    for sx in (-0.62, 0.62):
        add_bevel_box(f"SideSkirt_{sx}", (sx, 0, 0.58), (0.08, 1.88, 0.24), p["armor"], bevel=0.02)
        add_bevel_box(f"NeonStripe_{sx}", (sx * 1.07, 0, 0.62), (0.04, 1.66, 0.09), p["glow_red"], bevel=0.008)
        add_bevel_box(f"Headlamp_{sx}", (sx * 0.72, -1.08, 0.62), (0.18, 0.06, 0.10), p["glow_pink"], bevel=0.01)
    # Rear exhaust grille
    add_bevel_box("RearGrille", (0, 1.07, 0.66), (0.84, 0.08, 0.28), p["steel"], bevel=0.015)
    # Rotating Turret + Smoke launchers + Optics + Twin Laser Barrels
    tur = add_bevel_box("Turret", (0, 0.04, 1.22), (0.74, 0.84, 0.34), p["crimson"], bevel=0.05)
    add_bevel_box("TurretOptic", (0.24, -0.22, 0.22), (0.18, 0.22, 0.14), p["obsidian"], bevel=0.02, parent=tur)
    add_bevel_box("OpticLens", (0.24, -0.34, 0.22), (0.12, 0.04, 0.08), p["glow_pink"], bevel=0.008, parent=tur)
    add_cyl("TurretAnt", (-0.28, 0.30, 0.45), 0.018, 0.65, p["steel"], verts=6, parent=tur)
    for sx in (-0.18, 0.18):
        add_cyl(f"Barrel_{sx}", (sx, -0.68, 0.02), 0.065, 0.92, p["steel"], verts=10, rot=(math.pi * 0.5, 0, 0), parent=tur)
        add_bevel_box(f"Shroud_{sx}", (sx, -0.52, 0.02), (0.14, 0.34, 0.14), p["obsidian"], bevel=0.02, parent=tur)
        add_bevel_box(f"Muzzle_{sx}", (sx, -1.14, 0.02), (0.11, 0.10, 0.11), p["glow_pink"], bevel=0.01, parent=tur)
    for sx in (-0.63, 0.63):
        for sy in (-0.70, 0.0, 0.70):
            add_wheel(f"W_{sx}_{sy}", sx, sy, 0.28, 0.28, 0.20, p)
    export_glb("rkn_firewall.glb")


def build_rkn_obelisk():
    clear_scene()
    p = make_rkn_palette()
    # Heavy tracked chassis with road wheels + side ERA armor
    for sx in (-0.76, 0.76):
        add_bevel_box(f"Track_{sx}", (sx, 0, 0.32), (0.40, 2.34, 0.56), p["tire"], bevel=0.06)
        add_bevel_box(f"Fender_{sx}", (sx, 0, 0.60), (0.48, 2.28, 0.16), p["obsidian"], bevel=0.03)
        add_bevel_box(f"NeonTrim_{sx}", (sx * 1.18, 0, 0.54), (0.04, 1.92, 0.09), p["glow_red"], bevel=0.008)
        for ry in (-0.82, -0.41, 0.0, 0.41, 0.82):
            add_cyl(f"RW_{sx}_{ry}", (sx + (0.08 if sx > 0 else -0.08), ry, 0.24), 0.19, 0.30, p["hub"], verts=10, rot=(0, math.pi * 0.5, 0))
            add_bevel_box(f"ERA_{sx}_{ry}", (sx * 1.15, ry, 0.42), (0.08, 0.32, 0.18), p["armor"], bevel=0.015)
    add_bevel_box("Hull", (0, 0, 0.58), (1.22, 2.16, 0.54), p["armor"], bevel=0.06)
    add_bevel_box("Glacis", (0, -0.96, 0.66), (1.06, 0.42, 0.20), p["obsidian"], rot=(0.32, 0, 0), bevel=0.03)
    # Twin rear plasma capacitor coils
    for sx in (-0.34, 0.34):
        add_cyl(f"Coil_{sx}", (sx, 0.90, 0.96), 0.20, 0.46, p["glow_pink"], verts=10)
        add_cyl(f"CoilCap_{sx}", (sx, 0.90, 1.22), 0.24, 0.08, p["obsidian"], verts=10)
    # Heavy Prism Railgun Turret
    tur = add_bevel_box("Turret", (0, -0.04, 1.16), (1.08, 1.28, 0.50), p["obsidian"], bevel=0.07)
    add_bevel_box("TurretCrown", (0, 0.02, 0.30), (0.78, 0.94, 0.14), p["crimson"], bevel=0.03, parent=tur)
    add_cyl("Cupola", (0.28, 0.20, 0.40), 0.18, 0.14, p["armor"], verts=10, parent=tur)
    add_cyl("AntL", (-0.38, 0.48, 0.62), 0.018, 0.85, p["steel"], verts=6, parent=tur)
    # Dual railgun rails + glowing plasma core + muzzle brake
    add_bevel_box("RailL", (-0.20, -1.16, 0.02), (0.14, 1.48, 0.20), p["steel"], bevel=0.02, parent=tur)
    add_bevel_box("RailR", (0.20, -1.16, 0.02), (0.14, 1.48, 0.20), p["steel"], bevel=0.02, parent=tur)
    add_bevel_box("RailCore", (0, -1.10, 0.02), (0.16, 1.32, 0.11), p["glow_red"], bevel=0.01, parent=tur)
    add_bevel_box("MuzzleBlock", (0, -1.86, 0.02), (0.58, 0.20, 0.26), p["obsidian"], bevel=0.03, parent=tur)
    export_glb("rkn_obelisk.glb")


# ==================== PART B: GREEBLE DETAIL UPGRADE FOR FACTION VEHICLES ====================

def detail_existing_vehicle(filename, add_fn):
    path = os.path.join(OUT_DIR, filename)
    if not os.path.exists(path):
        print(f"SKIP missing {filename}")
        return
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=path)
    mats = {
        "steel": make_mat("Greeble_Steel", (0.26, 0.28, 0.31, 1.0), 0.78, 0.28),
        "dark": make_mat("Greeble_Dark", (0.12, 0.13, 0.15, 1.0), 0.60, 0.36),
        "era": make_mat("Greeble_ERA", (0.22, 0.24, 0.25, 1.0), 0.55, 0.42),
        "brass": make_mat("Greeble_Brass", (0.68, 0.50, 0.24, 1.0), 0.75, 0.30),
        "cyan": make_mat("Greeble_Cyan", (0.10, 0.35, 0.45, 1.0), 0.1, 0.15, (0.22, 0.85, 1.0, 1.0), 2.8),
        "amber": make_mat("Greeble_Amber", (0.45, 0.25, 0.06, 1.0), 0.1, 0.15, (1.0, 0.72, 0.22, 1.0), 2.8),
    }
    objs = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}
    add_fn(objs, mats)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        use_selection=True,
        export_apply=False,
        export_yup=True,
        export_materials='EXPORT',
    )
    print(f"DETAILED {filename} ({os.path.getsize(path)} bytes)")


def greeble_cyber_buggy(objs, m):
    hull = objs.get("Hull")
    tur = objs.get("Turret")
    if hull:
        add_bevel_box("G_Bullbar", (0, -0.96, 0.38), (1.28, 0.14, 0.22), m["steel"], bevel=0.02, parent=hull)
        for sx in (-0.48, 0.48):
            add_bevel_box(f"G_Lamp_{sx}", (sx, -0.94, 0.52), (0.18, 0.06, 0.09), m["cyan"], bevel=0.01, parent=hull)
            add_bevel_box(f"G_Rail_{sx}", (sx * 1.48, 0.05, 0.62), (0.06, 1.10, 0.08), m["dark"], bevel=0.01, parent=hull)
        add_cyl("G_Ant", (0.52, 0.84, 1.05), 0.018, 0.72, m["steel"], verts=6, parent=hull)
        add_bevel_box("G_AntTip", (0.52, 0.84, 1.42), (0.06, 0.06, 0.06), m["cyan"], bevel=0.01, parent=hull)
    if tur:
        add_bevel_box("G_Optic", (0.28, -0.10, 0.12), (0.16, 0.22, 0.12), m["dark"], bevel=0.015, parent=tur)
        add_bevel_box("G_Lens", (0.28, -0.22, 0.12), (0.10, 0.04, 0.07), m["cyan"], bevel=0.006, parent=tur)


def greeble_neuro_tank(objs, m):
    hull = objs.get("Hull")
    tur = objs.get("Turret")
    if hull:
        for sx in (-0.94, 0.94):
            for ry in (-0.52, 0.0, 0.52):
                add_bevel_box(f"G_Cell_{sx}_{ry}", (sx, ry, 0.42), (0.10, 0.36, 0.20), m["era"], bevel=0.018, parent=hull)
        for sx in (-0.42, 0.42):
            add_bevel_box(f"G_Rad_{sx}", (sx, 0.92, 0.66), (0.48, 0.18, 0.16), m["dark"], bevel=0.02, parent=hull)
            add_bevel_box(f"G_Glow_{sx}", (sx, 0.96, 0.72), (0.36, 0.06, 0.08), m["cyan"], bevel=0.01, parent=hull)
    if tur:
        add_cyl("G_Cupola", (0.28, 0.22, 0.34), 0.18, 0.14, m["steel"], verts=10, parent=tur)
        add_bevel_box("G_LaserOpt", (-0.36, -0.24, 0.26), (0.18, 0.24, 0.14), m["dark"], bevel=0.015, parent=tur)
        add_bevel_box("G_LaserLens", (-0.36, -0.37, 0.26), (0.12, 0.04, 0.08), m["cyan"], bevel=0.006, parent=tur)
        add_cyl("G_Ant", (-0.42, 0.46, 0.56), 0.018, 0.78, m["steel"], verts=6, parent=tur)


def greeble_office_apc(objs, m):
    hull = objs.get("Hull")
    tur = objs.get("Turret")
    if hull:
        add_bevel_box("G_Bumper", (0, -1.00, 0.40), (1.42, 0.16, 0.24), m["steel"], bevel=0.02, parent=hull)
        for sx in (-0.52, 0.52):
            add_bevel_box(f"G_Fog_{sx}", (sx, -1.00, 0.58), (0.20, 0.06, 0.10), m["amber"], bevel=0.01, parent=hull)
            add_bevel_box(f"G_Guard_{sx}", (sx * 1.56, 0.12, 0.66), (0.06, 1.32, 0.14), m["era"], bevel=0.012, parent=hull)
    if tur:
        add_cyl("G_Cupola", (-0.24, 0.18, 0.36), 0.17, 0.12, m["dark"], verts=10, parent=tur)
        for sx in (-0.42, 0.42):
            add_cyl(f"G_Smoke_{sx}", (sx, -0.26, 0.20), 0.055, 0.20, m["steel"], verts=8, rot=(0.55, 0, 0), parent=tur)
        add_cyl("G_Ant", (0.36, 0.40, 0.58), 0.018, 0.75, m["steel"], verts=6, parent=tur)


def greeble_craft_tank(objs, m):
    hull = objs.get("Hull")
    tur = objs.get("Turret")
    if hull:
        for sx in (-0.96, 0.96):
            for ry in (-0.58, -0.18, 0.22, 0.62):
                add_bevel_box(f"G_ERA_{sx}_{ry}", (sx, ry, 0.46), (0.11, 0.32, 0.22), m["era"], bevel=0.018, parent=hull)
        for sx in (-0.48, 0.48):
            add_cyl(f"G_Drum_{sx}", (sx, 0.96, 0.74), 0.15, 0.44, m["brass"], verts=10, rot=(0, math.pi * 0.5, 0), parent=hull)
    if tur:
        for sx in (-0.50, 0.50):
            add_cyl(f"G_Smoke_{sx}", (sx, -0.32, 0.26), 0.06, 0.22, m["steel"], verts=8, rot=(0.60, 0, 0), parent=tur)
        add_bevel_box("G_BoxR", (0.0, 0.66, 0.26), (0.76, 0.22, 0.24), m["dark"], bevel=0.02, parent=tur)
        add_cyl("G_Ant", (-0.46, 0.52, 0.66), 0.018, 0.85, m["steel"], verts=6, parent=tur)
        add_bevel_box("G_Beacon", (-0.46, 0.52, 1.08), (0.07, 0.07, 0.07), m["amber"], bevel=0.01, parent=tur)


def greeble_mammoth_zhek(objs, m):
    hull = objs.get("Hull")
    tur = objs.get("Turret")
    if hull:
        for sx in (-1.18, 1.18):
            for ry in (-0.75, -0.25, 0.25, 0.75):
                add_bevel_box(f"G_HeavyERA_{sx}_{ry}", (sx, ry, 0.58), (0.14, 0.40, 0.28), m["era"], bevel=0.02, parent=hull)
        for sx in (-0.65, 0.65):
            add_bevel_box(f"G_Exhaust_{sx}", (sx, 1.28, 0.88), (0.44, 0.24, 0.34), m["dark"], bevel=0.025, parent=hull)
            add_bevel_box(f"G_ExGlow_{sx}", (sx, 1.38, 0.94), (0.30, 0.06, 0.12), m["amber"], bevel=0.01, parent=hull)
    if tur:
        add_cyl("G_RadarMast", (-0.56, 0.54, 0.42), 0.05, 0.36, m["steel"], verts=8, parent=tur)
        add_bevel_box("G_RadarBar", (-0.56, 0.54, 0.62), (0.54, 0.10, 0.14), m["brass"], bevel=0.015, parent=tur)
        add_bevel_box("G_Optic", (0.58, -0.34, 0.36), (0.24, 0.30, 0.18), m["dark"], bevel=0.02, parent=tur)
        add_bevel_box("G_OptGlow", (0.58, -0.50, 0.36), (0.16, 0.04, 0.10), m["amber"], bevel=0.008, parent=tur)


build_rkn_rover()
build_rkn_censor()
build_rkn_enforcer()
build_rkn_firewall()
build_rkn_obelisk()

detail_existing_vehicle("cyber_buggy.glb", greeble_cyber_buggy)
detail_existing_vehicle("neuro_tank.glb", greeble_neuro_tank)
detail_existing_vehicle("office_apc.glb", greeble_office_apc)
detail_existing_vehicle("craft_tank.glb", greeble_craft_tank)
detail_existing_vehicle("mammoth_zhek.glb", greeble_mammoth_zhek)
print("ALL_UNIT_DETAIL_UPGRADES_DONE")
