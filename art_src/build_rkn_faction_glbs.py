import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_rgba, metallic=0.45, roughness=0.38, emission_rgba=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base_rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission_rgba is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission_rgba
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_palette():
    return {
        "obsidian": make_mat("RKN_Obsidian", (0.055, 0.060, 0.090, 1.0), metallic=0.52, roughness=0.34),
        "armor": make_mat("RKN_Armor", (0.125, 0.135, 0.185, 1.0), metallic=0.62, roughness=0.28),
        "steel": make_mat("RKN_Steel", (0.24, 0.25, 0.30, 1.0), metallic=0.72, roughness=0.30),
        "white": make_mat("RKN_White", (0.76, 0.78, 0.82, 1.0), metallic=0.18, roughness=0.36),
        "crimson": make_mat("RKN_Crimson", (0.72, 0.06, 0.20, 1.0), metallic=0.35, roughness=0.30),
        "tire": make_mat("RKN_Tire", (0.04, 0.04, 0.05, 1.0), metallic=0.05, roughness=0.82),
        "glow_red": make_mat("RKN_GlowRed", (0.35, 0.02, 0.08, 1.0), metallic=0.1, roughness=0.2,
                             emission_rgba=(1.0, 0.08, 0.32, 1.0), emission_strength=3.2),
        "glow_pink": make_mat("RKN_GlowPink", (0.35, 0.04, 0.22, 1.0), metallic=0.1, roughness=0.2,
                              emission_rgba=(1.0, 0.18, 0.62, 1.0), emission_strength=2.8),
        "visor": make_mat("RKN_Visor", (0.04, 0.01, 0.03, 1.0), metallic=0.9, roughness=0.1,
                          emission_rgba=(1.0, 0.10, 0.28, 1.0), emission_strength=2.4),
    }


def add_box(name, loc, scale, mat, rot=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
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


def add_torus(name, loc, maj_r, min_r, mat, segs=24, minor_segs=8, rot=(0, 0, 0), parent=None):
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


def build_yard():
    clear_scene()
    p = make_palette()
    # 3x3 plinth (5.5 x 5.5m)
    add_box("BasePlinth", (0, 0, 0.22), (5.4, 5.4, 0.44), p["obsidian"])
    add_box("BaseTrim", (0, 0, 0.46), (5.5, 5.5, 0.08), p["crimson"])
    # Main tiered citadel body
    add_box("CoreLower", (0, 0, 1.25), (3.8, 3.8, 1.65), p["armor"])
    add_box("CoreUpper", (0, 0, 2.45), (2.5, 2.5, 1.05), p["obsidian"])
    # 4 corner sloped buttresses with glowing red strips
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(f"Buttress_{sx}_{sy}", (sx * 1.95, sy * 1.95, 1.15), (0.9, 0.9, 1.6), p["obsidian"])
            add_box(f"Strip_{sx}_{sy}", (sx * 2.38, sy * 2.38, 1.15), (0.14, 0.14, 1.45), p["glow_red"])
    # Central crimson prism & glowing orbital censor ring
    add_cone("PrismSpire", (0, 0, 3.55), 0.95, 0.12, 1.35, p["obsidian"], verts=4, rot=(0, 0, math.pi * 0.25))
    add_cone("PrismCore", (0, 0, 3.50), 0.55, 0.08, 1.10, p["glow_red"], verts=4, rot=(0, 0, math.pi * 0.25))
    add_torus("DataRing", (0, 0, 3.15), 1.45, 0.09, p["glow_pink"], segs=24, minor_segs=6, rot=(0.22, 0.18, 0))
    # Front server bay door
    add_box("FrontBay", (0, -1.96, 1.05), (1.7, 0.22, 1.25), p["obsidian"])
    add_box("BayGlow", (0, -2.06, 1.05), (1.35, 0.08, 0.95), p["glow_red"])
    export_glb("yard_2.glb")


def build_generator():
    clear_scene()
    p = make_palette()
    # 2x2 (3.6 x 3.6m)
    add_box("Plinth", (0, 0, 0.18), (3.5, 3.5, 0.36), p["obsidian"])
    add_box("Trim", (0, 0, 0.38), (3.58, 3.58, 0.06), p["crimson"])
    # Twin crimson plasma server cores
    for sx in (-0.82, 0.82):
        add_cyl(f"CoreBase_{sx}", (sx, 0, 0.60), 0.68, 0.44, p["armor"], verts=10)
        add_cyl(f"CoreGlow_{sx}", (sx, 0, 1.55), 0.46, 1.65, p["glow_red"], verts=10)
        add_cyl(f"CoreCap_{sx}", (sx, 0, 2.48), 0.64, 0.28, p["obsidian"], verts=10)
        for i in range(4):
            a = i * math.pi * 0.5 + math.pi * 0.25
            add_box(f"Fin_{sx}_{i}", (sx + math.cos(a) * 0.56, math.sin(a) * 0.56, 1.55), (0.14, 0.26, 1.65), p["armor"], rot=(0, 0, a))
    # Connecting bridge + antenna
    add_box("Bridge", (0, 0, 1.55), (1.1, 0.55, 0.35), p["obsidian"])
    add_cyl("Spire", (0, 0, 2.85), 0.08, 0.95, p["steel"], verts=8)
    add_box("SpireBeacon", (0, 0, 3.32), (0.22, 0.22, 0.22), p["glow_pink"])
    export_glb("generator_2.glb")


def build_refinery():
    clear_scene()
    p = make_palette()
    # 3x2 (5.4 x 3.6m)
    add_box("Plinth", (0, 0, 0.18), (5.3, 3.5, 0.36), p["obsidian"])
    add_box("Trim", (0, 0, 0.38), (5.38, 3.58, 0.06), p["crimson"])
    # Rear server collector hall
    add_box("MainHall", (-0.85, 0.45, 1.25), (3.1, 2.1, 1.85), p["armor"])
    add_box("HallCap", (-0.85, 0.45, 2.25), (2.7, 1.8, 0.26), p["obsidian"])
    # Glowing crimson data-silos
    for sx in (-1.7, -0.85, 0.0):
        add_cyl(f"Silo_{sx}", (sx, 0.45, 2.68), 0.34, 0.72, p["glow_red"], verts=10)
        add_cyl(f"SiloCap_{sx}", (sx, 0.45, 3.08), 0.38, 0.14, p["obsidian"], verts=10)
    # Right-side docking scanner arch
    add_box("ArchPillarL", (1.25, -0.75, 1.25), (0.36, 0.36, 1.85), p["obsidian"])
    add_box("ArchPillarR", (2.25, -0.75, 1.25), (0.36, 0.36, 1.85), p["obsidian"])
    add_box("ArchTop", (1.75, -0.75, 2.22), (1.45, 0.44, 0.32), p["crimson"])
    add_box("ScanBeam", (1.75, -0.75, 2.02), (1.05, 0.10, 0.08), p["glow_pink"])
    add_box("DockPad", (1.75, -0.65, 0.40), (1.45, 1.65, 0.08), p["steel"])
    export_glb("refinery_2.glb")


def build_barracks():
    clear_scene()
    p = make_palette()
    # 2x2 (3.6 x 3.6m)
    add_box("Plinth", (0, 0, 0.18), (3.5, 3.5, 0.36), p["obsidian"])
    add_box("Body", (0, 0.15, 1.05), (3.0, 2.7, 1.45), p["armor"])
    add_box("Roof", (0, 0.15, 1.86), (2.6, 2.3, 0.26), p["obsidian"])
    add_box("CrimsonBand", (0, 0.15, 1.48), (3.08, 2.78, 0.18), p["crimson"])
    # Rover bay front door
    add_box("BayFrame", (0, -1.24, 0.92), (1.65, 0.18, 1.15), p["obsidian"])
    add_box("BayDoorGlow", (0, -1.32, 0.88), (1.35, 0.08, 0.88), p["glow_red"])
    # Dual roof antennas
    for sx in (-0.75, 0.75):
        add_cyl(f"Ant_{sx}", (sx, 0.65, 2.42), 0.06, 0.95, p["steel"], verts=6)
        add_box(f"Tip_{sx}", (sx, 0.65, 2.92), (0.16, 0.16, 0.16), p["glow_red"])
    export_glb("barracks_2.glb")


def build_factory():
    clear_scene()
    p = make_palette()
    # 3x3 (5.4 x 5.4m)
    add_box("Plinth", (0, 0, 0.20), (5.3, 5.3, 0.40), p["obsidian"])
    add_box("Trim", (0, 0, 0.42), (5.38, 5.38, 0.08), p["crimson"])
    # Heavy foundry hall
    add_box("MainHall", (0, 0.55, 1.38), (4.5, 3.5, 1.95), p["armor"])
    add_box("UpperDeck", (0, 0.85, 2.55), (3.4, 2.4, 0.55), p["obsidian"])
    # Twin crimson stripes
    add_box("StripeL", (-2.28, 0.55, 1.55), (0.08, 3.3, 0.22), p["glow_red"])
    add_box("StripeR", (2.28, 0.55, 1.55), (0.08, 3.3, 0.22), p["glow_red"])
    # Front roll-out vehicle bay
    add_box("BayArch", (0, -1.25, 1.18), (2.4, 0.45, 1.55), p["obsidian"])
    add_box("BayGlow", (0, -1.42, 1.10), (1.95, 0.10, 1.20), p["glow_red"])
    add_box("Ramp", (0, -1.95, 0.44), (2.1, 1.2, 0.10), p["steel"])
    # Roof comm tower & gantry
    add_cone("CommTower", (-1.1, 0.95, 3.25), 0.42, 0.10, 1.05, p["obsidian"], verts=6)
    add_box("Beacon", (-1.1, 0.95, 3.82), (0.28, 0.28, 0.28), p["glow_pink"])
    add_box("GantryBar", (0.9, 0.85, 3.05), (1.4, 0.25, 0.22), p["crimson"])
    export_glb("factory_2.glb")


def build_turret():
    # Base (1x1)
    clear_scene()
    p = make_palette()
    add_cyl("BasePlinth", (0, 0, 0.22), 0.78, 0.44, p["obsidian"], verts=8)
    add_cyl("BaseCollar", (0, 0, 0.56), 0.58, 0.28, p["armor"], verts=8)
    add_cyl("BaseGlowRing", (0, 0, 0.72), 0.60, 0.08, p["glow_red"], verts=8)
    export_glb("turret_base_2.glb")

    # Head
    clear_scene()
    p = make_palette()
    add_box("HeadBody", (0, 0, 0.24), (0.78, 0.92, 0.52), p["obsidian"])
    add_box("HeadArmor", (0, 0.08, 0.36), (0.86, 0.62, 0.28), p["crimson"])
    add_box("PrismEye", (0, -0.46, 0.26), (0.44, 0.14, 0.24), p["glow_red"])
    add_cone("TopFin", (0, 0.18, 0.64), 0.24, 0.05, 0.32, p["armor"], verts=4)
    export_glb("turret_head_2.glb")


def build_harvester():
    clear_scene()
    p = make_palette()
    # Sleek 6-wheel obsidian & crimson autonomous collector truck
    add_box("Chassis", (0, 0, 0.48), (1.15, 2.25, 0.42), p["obsidian"])
    add_box("Cab", (0, -0.78, 0.86), (1.02, 0.72, 0.48), p["armor"])
    add_box("Visor", (0, -1.14, 0.90), (0.86, 0.08, 0.20), p["glow_red"])
    # Glowing crimson cargo container
    add_box("Cargo", (0, 0.32, 0.94), (1.08, 1.32, 0.62), p["crimson"])
    add_box("CargoGlow", (0, 0.32, 1.28), (0.72, 0.98, 0.12), p["glow_pink"])
    # 6 wheels
    for sx in (-0.62, 0.62):
        for sy in (-0.75, 0.0, 0.75):
            add_cyl(f"W_{sx}_{sy}", (sx, sy, 0.28), 0.28, 0.18, p["tire"], verts=10, rot=(0, math.pi * 0.5, 0))
    export_glb("harvester_2.glb")


def build_rkn_rover():
    clear_scene()
    p = make_palette()
    # Iconic autonomous 6-wheel collector rover (white/obsidian/crimson)
    add_box("LowerHull", (0, 0, 0.30), (0.76, 1.12, 0.24), p["obsidian"])
    add_box("UpperShell", (0, 0.04, 0.54), (0.72, 0.96, 0.30), p["white"])
    add_box("CrimsonCap", (0, 0.04, 0.72), (0.64, 0.82, 0.10), p["crimson"])
    add_box("RedVisor", (0, -0.46, 0.56), (0.58, 0.08, 0.16), p["glow_red"])
    # Whip antenna + glowing red flag
    add_cyl("Whip", (0.24, 0.36, 1.05), 0.025, 0.68, p["steel"], verts=6)
    add_box("Flag", (0.24, 0.48, 1.30), (0.04, 0.24, 0.16), p["glow_red"])
    # 6 compact wheels
    for sx in (-0.42, 0.42):
        for sy in (-0.36, 0.0, 0.36):
            add_cyl(f"W_{sx}_{sy}", (sx, sy, 0.17), 0.17, 0.11, p["tire"], verts=10, rot=(0, math.pi * 0.5, 0))
    export_glb("rkn_rover.glb")


def build_rkn_censor():
    clear_scene()
    p = make_palette()
    # Hovering tri-rotor obsidian censor drone
    z0 = 1.15
    add_cyl("CenterPod", (0, 0, z0), 0.34, 0.26, p["obsidian"], verts=10)
    add_box("EyeLens", (0, -0.32, z0 - 0.02), (0.26, 0.10, 0.16), p["glow_red"])
    for i in range(3):
        a = i * (2.0 * math.pi / 3.0) + math.pi * 0.5
        rx, ry = math.cos(a) * 0.52, math.sin(a) * 0.52
        add_box(f"Arm_{i}", (rx * 0.5, ry * 0.5, z0 + 0.04), (0.10, 0.52, 0.07), p["armor"], rot=(0, 0, a - math.pi * 0.5))
        add_torus(f"Rotor_{i}", (rx, ry, z0 + 0.06), 0.24, 0.035, p["crimson"], segs=14, minor_segs=6)
        add_cyl(f"Hub_{i}", (rx, ry, z0 + 0.06), 0.07, 0.12, p["glow_pink"], verts=8)
    export_glb("rkn_censor.glb")


def build_rkn_enforcer():
    clear_scene()
    p = make_palette()
    # Bipedal obsidian riot-bot with crimson riot shield
    for sx in (-0.16, 0.16):
        add_box(f"Leg_{sx}", (sx, 0, 0.36), (0.18, 0.20, 0.72), p["obsidian"])
    add_box("Torso", (0, 0, 0.96), (0.52, 0.34, 0.56), p["armor"])
    add_box("ChestGlow", (0, -0.18, 1.00), (0.28, 0.06, 0.16), p["glow_red"])
    add_box("Head", (0, 0, 1.40), (0.30, 0.30, 0.28), p["obsidian"])
    add_box("Visor", (0, -0.16, 1.42), (0.26, 0.05, 0.10), p["glow_red"])
    # Left crimson riot shield
    add_box("Shield", (-0.36, -0.24, 0.92), (0.10, 0.56, 0.92), p["obsidian"], rot=(0, 0, 0.35))
    add_box("ShieldBar", (-0.41, -0.27, 0.96), (0.04, 0.44, 0.14), p["glow_red"], rot=(0, 0, 0.35))
    # Right pulse rifle
    add_box("Gun", (0.34, -0.28, 0.94), (0.11, 0.68, 0.14), p["steel"])
    add_box("GunTip", (0.34, -0.62, 0.94), (0.12, 0.10, 0.12), p["glow_pink"])
    export_glb("rkn_enforcer.glb")


def build_rkn_firewall():
    clear_scene()
    p = make_palette()
    # 6-wheel cyber-APC «Файрвол»
    add_box("Hull", (0, 0, 0.52), (1.12, 2.05, 0.48), p["obsidian"])
    add_box("Upper", (0, 0.12, 0.86), (0.96, 1.48, 0.32), p["armor"])
    add_box("StripeL", (-0.58, 0, 0.62), (0.05, 1.75, 0.12), p["glow_red"])
    add_box("StripeR", (0.58, 0, 0.62), (0.05, 1.75, 0.12), p["glow_red"])
    add_box("FrontVisor", (0, -0.82, 0.82), (0.76, 0.08, 0.16), p["glow_red"])
    # Twin laser turret
    add_box("Turret", (0, 0.05, 1.18), (0.64, 0.72, 0.32), p["crimson"])
    for sx in (-0.16, 0.16):
        add_cyl(f"Barrel_{sx}", (sx, -0.62, 1.20), 0.06, 0.78, p["steel"], verts=8, rot=(math.pi * 0.5, 0, 0))
        add_box(f"Muzzle_{sx}", (sx, -1.02, 1.20), (0.10, 0.08, 0.10), p["glow_pink"])
    for sx in (-0.60, 0.60):
        for sy in (-0.68, 0.0, 0.68):
            add_cyl(f"W_{sx}_{sy}", (sx, sy, 0.28), 0.28, 0.18, p["tire"], verts=10, rot=(0, math.pi * 0.5, 0))
    export_glb("rkn_firewall.glb")


def build_rkn_obelisk():
    clear_scene()
    p = make_palette()
    # Heavy siege tank «Банхаммер» with glowing crimson prism railgun
    for sx in (-0.72, 0.72):
        add_box(f"Tread_{sx}", (sx, 0, 0.32), (0.38, 2.25, 0.56), p["tire"])
        add_box(f"Skirt_{sx}", (sx, 0, 0.52), (0.44, 2.15, 0.24), p["obsidian"])
        add_box(f"Trim_{sx}", (sx * 1.15, 0, 0.52), (0.04, 1.85, 0.10), p["glow_red"])
    add_box("Hull", (0, 0, 0.58), (1.18, 2.10, 0.52), p["armor"])
    add_box("RearCoils", (0, 0.82, 0.96), (0.92, 0.42, 0.34), p["glow_pink"])
    # Heavy prism turret
    add_box("Turret", (0, -0.05, 1.12), (0.98, 1.18, 0.48), p["obsidian"])
    add_box("TurretCrown", (0, -0.05, 1.40), (0.72, 0.88, 0.14), p["crimson"])
    # Dual railgun rails + glowing plasma core between them
    add_box("RailL", (-0.18, -1.08, 1.14), (0.12, 1.35, 0.18), p["steel"])
    add_box("RailR", (0.18, -1.08, 1.14), (0.12, 1.35, 0.18), p["steel"])
    add_box("RailCore", (0, -1.02, 1.14), (0.14, 1.20, 0.10), p["glow_red"])
    export_glb("rkn_obelisk.glb")


build_yard()
build_generator()
build_refinery()
build_barracks()
build_factory()
build_turret()
build_harvester()
build_rkn_rover()
build_rkn_censor()
build_rkn_enforcer()
build_rkn_firewall()
build_rkn_obelisk()
print("ALL_RKN_GLBS_DONE")
