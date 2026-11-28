"""Build bespoke Blender 5.3 GLB assets for Mission Z4 (MKAD & Secret Lab BD-14):
1. mkad_secret_lab.glb      - Disguised armored RKN bio/decryption lab w/ cryo tanks, dish & emerald beacon
2. mkad_ikea_hangar.glb     - Blue & canary-yellow former IKEA warehouse w/ lobby canopy & loading bays
3. mkad_highway_gantry.glb  - Lattice motorway overhead gantry spanning 9.6m MKAD lanes w/ green signs
4. mkad_semi_truck.glb      - Cab-over freight truck + semi-trailer (front cab faces -Y -> +Z in Godot)
5. mkad_checkpoint_post.glb - MKAD weigh/DPS checkpoint island replacing metro pavilions on capture nodes

Each GLB merges all sub-meshes into ONE single multi-material Mesh object resting at Z=0 (required by DistrictArt.place_glb).
"""

import math
import os
import bpy
from mathutils import Vector

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\mkad_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba, metallic: float = 0.30, roughness: float = 0.48, emission=None, em_strength: float = 2.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = em_strength
    return mat


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0), smooth: bool = False):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = smooth
    parts.append(obj)
    return obj


def add_cyl(parts: list, name: str, loc, r1: float, r2: float, depth: float, mat, rot=(0.0, 0.0, 0.0), segs: int = 16, smooth: bool = True):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = smooth
    parts.append(obj)
    return obj


def add_beam(parts: list, name: str, p0, p1, w: float, d: float, mat):
    v0 = Vector(p0)
    v1 = Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-4:
        return None
    mid = (v0 + v1) * 0.5
    q = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=mid)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (w, d, length)
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = q
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    parts.append(obj)
    return obj


def export_single_mesh(parts: list, filename: str, anchor_min_z: bool = True):
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if anchor_min_z:
        zs = [v.co.z for v in obj.data.vertices]
        min_z = min(zs)
        if abs(min_z) > 1e-4:
            for v in obj.data.vertices:
                v.co.z -= min_z
            obj.data.update()
    zs2 = [v.co.z for v in obj.data.vertices]
    xs2 = [v.co.x for v in obj.data.vertices]
    ys2 = [v.co.y for v in obj.data.vertices]
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
    )
    print(
        f"MKAD_GLB_OK {filename} verts={len(obj.data.vertices)} "
        f"x=[{min(xs2):.2f},{max(xs2):.2f}] y=[{min(ys2):.2f},{max(ys2):.2f}] z=[{min(zs2):.2f},{max(zs2):.2f}] "
        f"size={os.path.getsize(path)}"
    )
    return obj


# ==============================================================================
# 1. SECRET LAB BD-14 (Fits 5x3 plot 12.0 x 7.2 m -> max 11.2 x 6.6 m)
# ==============================================================================
def build_secret_lab():
    clear_scene()
    parts = []
    concrete = make_mat("LabConcrete", (0.34, 0.38, 0.43, 1.0), metallic=0.14, roughness=0.72)
    armor_steel = make_mat("LabArmor", (0.18, 0.22, 0.27, 1.0), metallic=0.72, roughness=0.36)
    clad_corrug = make_mat("LabCladding", (0.28, 0.34, 0.40, 1.0), metallic=0.58, roughness=0.44)
    cryo_white = make_mat("LabCryoTank", (0.82, 0.88, 0.92, 1.0), metallic=0.35, roughness=0.28)
    hazard_yel = make_mat("LabHazardYellow", (0.94, 0.72, 0.14, 1.0), metallic=0.12, roughness=0.45)
    dish_mat = make_mat("LabDish", (0.74, 0.79, 0.84, 1.0), metallic=0.78, roughness=0.24)
    glow_emerald = make_mat("LabEmerald", (0.24, 0.96, 0.54, 1.0), metallic=0.05, roughness=0.18, emission=(0.24, 0.96, 0.54), em_strength=2.6)
    glow_cyan = make_mat("LabCyan", (0.24, 0.88, 1.00, 1.0), metallic=0.05, roughness=0.18, emission=(0.24, 0.88, 1.00), em_strength=2.2)
    glow_amber = make_mat("LabAmber", (1.00, 0.66, 0.16, 1.0), metallic=0.05, roughness=0.20, emission=(1.00, 0.66, 0.16), em_strength=2.0)

    # Reinforced concrete security apron & sloped armored plinth (11.2 x 6.6 m)
    add_box(parts, "LabPlinth", (0.0, 0.0, 0.22), (11.20, 6.60, 0.44), concrete)
    add_box(parts, "LabMainHall", (-0.80, 0.0, 2.05), (8.60, 5.60, 3.25), clad_corrug)
    # Armored sloped concrete roof bunker cap
    add_box(parts, "LabRoofSlab", (-0.80, 0.0, 3.82), (8.90, 5.90, 0.42), armor_steel)
    add_box(parts, "LabCrownBay", (-1.10, 0.0, 4.35), (6.40, 4.20, 0.72), concrete)

    # Structural buttress ribs along North & South walls
    for bx in (-4.40, -2.60, -0.80, 1.00, 2.80):
        add_box(parts, f"LabButtress_{bx}", (bx, 0.0, 2.05), (0.38, 6.00, 3.45), armor_steel)

    # Twin reinforced blast airlocks on BOTH -Y (South/Front) and +Y (North/Camera facing) sides
    for sy in (-1.0, 1.0):
        ay = sy * 2.95
        add_box(parts, f"LabAirlockFrame_{sy}", (-0.80, ay, 1.65), (3.40, 0.55, 2.55), armor_steel)
        add_box(parts, f"LabBlastDoor_{sy}", (-0.80, ay + sy * 0.18, 1.50), (2.50, 0.24, 2.15), hazard_yel)
        add_box(parts, f"LabDoorStripe_{sy}", (-0.80, ay + sy * 0.26, 1.50), (2.30, 0.12, 0.35), armor_steel)
        add_box(parts, f"LabDoorLed_{sy}", (-0.80, ay + sy * 0.22, 2.75), (2.60, 0.14, 0.16), glow_emerald)

    # 3 External cryogenic liquid-nitrogen coolant tanks on East wing (x = +4.1)
    for ti, ty in enumerate((-1.90, 0.0, 1.90)):
        add_box(parts, f"LabTankSaddle_{ti}", (4.15, ty, 0.55), (1.45, 1.35, 0.40), armor_steel)
        add_cyl(parts, f"LabCryoTank_{ti}", (4.15, ty, 2.05), 0.62, 0.62, 2.70, cryo_white, segs=16)
        add_cyl(parts, f"LabTankCap_{ti}", (4.15, ty, 3.48), 0.60, 0.22, 0.30, armor_steel, segs=16)
        add_box(parts, f"LabTankGauge_{ti}", (4.15, ty - 0.62, 2.10), (0.14, 0.10, 1.90), glow_cyan)
    add_box(parts, "LabPipeManifold", (3.30, 0.0, 2.65), (0.55, 4.20, 0.32), armor_steel)

    # Rooftop RKN telemetry dish + armored cooling vents + tall emerald security beacon mast
    add_box(parts, "LabVent1", (-2.90, -0.90, 4.92), (1.30, 1.10, 0.46), armor_steel)
    add_box(parts, "LabVent2", (-2.90, 0.90, 4.92), (1.30, 1.10, 0.46), armor_steel)
    add_cyl(parts, "LabDishPedestal", (1.20, 0.60, 4.50), 0.40, 0.28, 0.95, armor_steel, segs=12)
    add_cyl(parts, "LabDishBowl", (1.35, 0.40, 5.20), 1.35, 0.22, 0.48, dish_mat, rot=(math.radians(52), 0.0, math.radians(-28)), segs=18)
    add_cyl(parts, "LabDishFeed", (1.72, -0.05, 5.55), 0.06, 0.04, 0.72, glow_emerald, rot=(math.radians(52), 0.0, math.radians(-28)), segs=8)

    # Central glowing RKN decryption beacon spire (height ~6.8m)
    add_box(parts, "LabMastBase", (-0.80, 0.0, 4.92), (1.10, 1.10, 0.44), armor_steel)
    add_cyl(parts, "LabMastPole", (-0.80, 0.0, 5.85), 0.16, 0.08, 1.65, armor_steel, segs=10)
    add_cyl(parts, "LabBeaconRing", (-0.80, 0.0, 6.10), 0.62, 0.62, 0.10, glow_emerald, segs=18)
    add_cyl(parts, "LabBeaconCore", (-0.80, 0.0, 6.72), 0.22, 0.06, 0.44, glow_emerald, segs=10)
    add_box(parts, "LabAlertBar", (-0.80, 0.0, 3.96), (6.50, 4.30, 0.10), glow_amber)

    return export_single_mesh(parts, "mkad_secret_lab.glb", anchor_min_z=True)


# ==============================================================================
# 2. IKEA WAREHOUSE HANGAR (Fits 6x4 plot 14.4 x 9.6 m -> max 13.6 x 8.8 m)
# ==============================================================================
def build_ikea_hangar():
    clear_scene()
    parts = []
    ikea_blue = make_mat("IkeaBlue", (0.10, 0.34, 0.66, 1.0), metallic=0.45, roughness=0.44)
    ikea_yellow = make_mat("IkeaYellow", (0.95, 0.77, 0.14, 1.0), metallic=0.14, roughness=0.38)
    concrete = make_mat("IkeaConcrete", (0.40, 0.43, 0.47, 1.0), metallic=0.10, roughness=0.76)
    dark_steel = make_mat("IkeaDark", (0.16, 0.19, 0.24, 1.0), metallic=0.68, roughness=0.38)
    glass_lobby = make_mat("IkeaGlass", (0.28, 0.62, 0.84, 1.0), metallic=0.70, roughness=0.14)
    glow_yellow = make_mat("IkeaGlowYel", (1.00, 0.86, 0.28, 1.0), metallic=0.05, roughness=0.22, emission=(1.00, 0.84, 0.24), em_strength=2.0)

    # Sidewalk apron + main monolithic blue box
    add_box(parts, "IkeaPlinth", (0.0, 0.0, 0.14), (13.60, 8.80, 0.28), concrete)
    add_box(parts, "IkeaBody", (0.0, 0.0, 2.45), (12.80, 7.80, 4.35), ikea_blue)
    # Bold yellow architectural band around upper facade
    add_box(parts, "IkeaYellowBand", (0.0, 0.0, 4.10), (13.00, 8.00, 0.92), ikea_yellow)
    add_box(parts, "IkeaRoofCoping", (0.0, 0.0, 4.72), (13.10, 8.10, 0.28), dark_steel)

    # Illuminated entrance canopy & glazed vestibules on North (+Y) & South (-Y) sides
    for sy in (-1.0, 1.0):
        fy = sy * 3.95
        add_box(parts, f"IkeaLobby_{sy}", (0.0, fy + sy * 0.30, 1.25), (6.40, 0.65, 2.20), glass_lobby)
        add_box(parts, f"IkeaCanopy_{sy}", (0.0, fy + sy * 0.55, 2.48), (7.20, 1.35, 0.22), dark_steel)
        add_box(parts, f"IkeaCanopyEdge_{sy}", (0.0, fy + sy * 1.18, 2.48), (7.24, 0.12, 0.26), ikea_yellow)
        # Signature illuminated sign billboard on front & back fascia
        add_box(parts, f"IkeaSign_{sy}", (0.0, fy + sy * 0.12, 4.10), (6.80, 0.20, 0.72), glow_yellow)

    # Side loading bays (East/West ends)
    for sx in (-1.0, 1.0):
        for dy in (-1.7, 1.7):
            add_box(parts, f"IkeaDock_{sx}_{dy}", (sx * 6.45, dy, 1.45), (0.18, 1.90, 2.35), dark_steel)
            add_box(parts, f"IkeaBumper_{sx}_{dy}", (sx * 6.62, dy, 0.35), (0.35, 2.10, 0.35), concrete)

    # Rooftop HVAC chiller arrays & skylights
    for hx in (-3.6, 0.0, 3.6):
        add_box(parts, f"IkeaHVAC_{hx}", (hx, 0.8, 5.18), (2.10, 1.55, 0.65), dark_steel)
        add_box(parts, f"IkeaSkylight_{hx}", (hx, -1.6, 4.96), (2.40, 1.40, 0.22), glass_lobby)

    return export_single_mesh(parts, "mkad_ikea_hangar.glb", anchor_min_z=True)


# ==============================================================================
# 3. MKAD HIGHWAY GANTRY (Spans 4-cell 9.6m road, clear clearance >= 4.4 m)
# ==============================================================================
def build_highway_gantry():
    clear_scene()
    parts = []
    concrete = make_mat("GantryConc", (0.48, 0.50, 0.54, 1.0), metallic=0.10, roughness=0.75)
    galv_steel = make_mat("GantrySteel", (0.62, 0.66, 0.72, 1.0), metallic=0.80, roughness=0.30)
    sign_green = make_mat("GantrySignGreen", (0.10, 0.44, 0.24, 1.0), metallic=0.12, roughness=0.38)
    sign_white = make_mat("GantrySignWhite", (0.94, 0.96, 0.98, 1.0), metallic=0.05, roughness=0.35)
    glow_amber = make_mat("GantryAmber", (1.00, 0.74, 0.18, 1.0), metallic=0.05, roughness=0.22, emission=(1.00, 0.72, 0.16), em_strength=2.2)

    # Outer support towers standing OUTSIDE the 9.6m carriageway (X = +-5.25 m)
    for sx in (-1.0, 1.0):
        px = sx * 5.25
        add_box(parts, f"GanBase_{sx}", (px, 0.0, 0.42), (0.95, 1.55, 0.84), concrete)
        for sy in (-0.48, 0.48):
            add_cyl(parts, f"GanCol_{sx}_{sy}", (px, sy, 3.05), 0.16, 0.16, 4.50, galv_steel, segs=10)
        add_beam(parts, f"GanBr1_{sx}", (px, -0.48, 1.1), (px, 0.48, 2.7), 0.10, 0.10, galv_steel)
        add_beam(parts, f"GanBr2_{sx}", (px, 0.48, 2.7), (px, -0.48, 4.4), 0.10, 0.10, galv_steel)

    # Overhead truss girder spanning X = -5.45..+5.45 at Z = 4.45..5.35 m (plenty of tank clearance!)
    for ty in (-0.48, 0.48):
        for tz in (4.50, 5.30):
            add_box(parts, f"GanChord_{ty}_{tz}", (0.0, ty, tz), (11.10, 0.16, 0.16), galv_steel)
    # Cross truss bracing along span
    xs_truss = [-4.8, -3.2, -1.6, 0.0, 1.6, 3.2, 4.8]
    for xi in range(len(xs_truss) - 1):
        x0, x1 = xs_truss[xi], xs_truss[xi + 1]
        for ty in (-0.48, 0.48):
            add_beam(parts, f"GanDiag_{xi}_{ty}", (x0, ty, 4.50), (x1, ty, 5.30), 0.09, 0.09, galv_steel)
            add_beam(parts, f"GanVert_{xi}_{ty}", (x0, ty, 4.50), (x0, ty, 5.30), 0.09, 0.09, galv_steel)

    # Green directional motorway sign boards facing both ways (+Y and -Y) + central LED info panel
    for sx in (-3.1, 3.1):
        add_box(parts, f"GanSignBoard_{sx}", (sx, 0.0, 4.92), (3.10, 1.12, 1.48), sign_green)
        add_box(parts, f"GanSignTrim_{sx}", (sx, 0.0, 4.92), (3.18, 1.04, 1.56), sign_white)
        for sy in (-0.58, 0.58):
            add_box(parts, f"GanSignTxt1_{sx}_{sy}", (sx, sy, 5.15), (2.25, 0.04, 0.24), sign_white)
            add_box(parts, f"GanSignTxt2_{sx}_{sy}", (sx, sy, 4.72), (1.70, 0.04, 0.20), sign_white)
    # Central glowing orange LED speed/warning display matrix
    add_box(parts, "GanLedHousing", (0.0, 0.0, 4.92), (2.20, 1.14, 1.24), concrete)
    for sy in (-0.59, 0.59):
        add_box(parts, f"GanLedFace_{sy}", (0.0, sy, 4.92), (1.92, 0.06, 0.92), glow_amber)

    return export_single_mesh(parts, "mkad_highway_gantry.glb", anchor_min_z=True)


# ==============================================================================
# 4. SEMI-TRUCK WITH TRAILER (Front cab faces -Y -> +Z in Godot!)
# ==============================================================================
def build_semi_truck():
    clear_scene()
    parts = []
    cab_blue = make_mat("TruckCabBlue", (0.14, 0.34, 0.58, 1.0), metallic=0.62, roughness=0.28)
    trailer_white = make_mat("TruckTrailer", (0.86, 0.88, 0.90, 1.0), metallic=0.22, roughness=0.45)
    stripe_amber = make_mat("TruckStripe", (0.94, 0.62, 0.14, 1.0), metallic=0.25, roughness=0.38)
    chassis = make_mat("TruckChassis", (0.14, 0.16, 0.19, 1.0), metallic=0.65, roughness=0.48)
    tire_black = make_mat("TruckTire", (0.07, 0.08, 0.09, 1.0), metallic=0.05, roughness=0.82)
    chrome = make_mat("TruckChrome", (0.78, 0.82, 0.86, 1.0), metallic=0.88, roughness=0.18)
    glass = make_mat("TruckWindshield", (0.12, 0.19, 0.26, 1.0), metallic=0.72, roughness=0.10)
    headlight = make_mat("TruckHeadlight", (1.00, 0.94, 0.78, 1.0), metallic=0.0, roughness=0.16, emission=(1.00, 0.92, 0.72), em_strength=2.5)
    taillight = make_mat("TruckTaillight", (1.00, 0.18, 0.14, 1.0), metallic=0.0, roughness=0.20, emission=(1.00, 0.18, 0.14), em_strength=2.2)

    # Steel ladder chassis frame (length Y = -2.4 .. +2.7)
    add_box(parts, "TrChassis", (0.0, 0.15, 0.44), (1.30, 5.10, 0.22), chassis)

    # 5 pairs of truck wheels (1 front steer axle at -1.85, 1 drive axle at -0.75, 3 trailer axles at +1.25, +1.85, +2.45)
    for ay in (-1.85, -0.75, 1.25, 1.85, 2.45):
        for sx in (-0.76, 0.76):
            add_cyl(parts, f"TrWheel_{ay}_{sx}", (sx, ay, 0.34), 0.34, 0.34, 0.24, tire_black, rot=(0.0, math.pi * 0.5, 0.0), segs=14)
            add_cyl(parts, f"TrHub_{ay}_{sx}", (sx * 1.03, ay, 0.34), 0.17, 0.17, 0.20, chrome, rot=(0.0, math.pi * 0.5, 0.0), segs=10)

    # Cab-over-engine freight tractor (front at Y = -2.55)
    add_box(parts, "TrCabBody", (0.0, -1.78, 1.26), (1.64, 1.48, 1.44), cab_blue)
    add_box(parts, "TrCabRoofDefl", (0.0, -1.62, 2.12), (1.56, 1.12, 0.34), cab_blue)
    add_box(parts, "TrWindshield", (0.0, -2.53, 1.56), (1.46, 0.08, 0.58), glass)
    add_box(parts, "TrGrille", (0.0, -2.54, 0.94), (1.10, 0.08, 0.48), chrome)
    add_box(parts, "TrBumper", (0.0, -2.56, 0.52), (1.70, 0.18, 0.24), chrome)
    for sx in (-0.64, 0.64):
        add_box(parts, f"TrHeadlight_{sx}", (sx, -2.56, 0.66), (0.26, 0.08, 0.14), headlight)

    # Coupled semi-trailer box (Y = -0.82 .. +2.78, width 1.72m, height up to Z = 2.42m)
    add_box(parts, "TrTrailerBox", (0.0, 0.98, 1.48), (1.72, 3.60, 1.78), trailer_white)
    add_box(parts, "TrTrailerRoof", (0.0, 0.98, 2.40), (1.76, 3.64, 0.10), chassis)
    for sx in (-0.87, 0.87):
        add_box(parts, f"TrStripe_{sx}", (sx, 0.98, 1.54), (0.04, 3.45, 0.32), stripe_amber)
    for sx in (-0.68, 0.68):
        add_box(parts, f"TrTail_{sx}", (sx, 2.79, 0.72), (0.26, 0.06, 0.14), taillight)

    return export_single_mesh(parts, "mkad_semi_truck.glb", anchor_min_z=True)


# ==============================================================================
# 5. MKAD CHECKPOINT POST (Fits 1x1 cell 2.4 x 2.4 m -> replaces street metro!)
# ==============================================================================
def build_checkpoint_post():
    clear_scene()
    parts = []
    concrete = make_mat("ChkConcrete", (0.45, 0.48, 0.52, 1.0), metallic=0.10, roughness=0.72)
    steel = make_mat("ChkSteel", (0.24, 0.28, 0.34, 1.0), metallic=0.70, roughness=0.36)
    livery_blue = make_mat("ChkBlue", (0.14, 0.36, 0.70, 1.0), metallic=0.45, roughness=0.35)
    hazard_yel = make_mat("ChkYellow", (0.95, 0.74, 0.14, 1.0), metallic=0.15, roughness=0.40)
    bar_red = make_mat("ChkRed", (0.88, 0.22, 0.18, 1.0), metallic=0.15, roughness=0.40)
    glass = make_mat("ChkGlass", (0.28, 0.66, 0.84, 1.0), metallic=0.72, roughness=0.12)
    glow_amber = make_mat("ChkAmber", (1.00, 0.72, 0.18, 1.0), metallic=0.05, roughness=0.20, emission=(1.00, 0.72, 0.18), em_strength=2.4)
    glow_cyan = make_mat("ChkCyan", (0.24, 0.90, 1.00, 1.0), metallic=0.05, roughness=0.20, emission=(0.24, 0.90, 1.00), em_strength=2.2)

    # Safety curb island (2.06 x 2.06 x 0.22 m)
    add_box(parts, "ChkIsland", (0.0, 0.0, 0.11), (2.06, 2.06, 0.22), concrete)
    for sy in (-0.98, 0.98):
        add_box(parts, f"ChkBumper_{sy}", (0.0, sy, 0.16), (2.02, 0.14, 0.28), hazard_yel)

    # Armored weigh/DPS cabin + panoramic upper glass booth
    add_box(parts, "ChkCabinLo", (-0.12, 0.0, 0.72), (1.35, 1.35, 1.00), livery_blue)
    add_box(parts, "ChkCabinGlass", (-0.12, 0.0, 1.62), (1.28, 1.28, 0.82), glass)
    for sx in (-0.74, 0.50):
        for sy in (-0.62, 0.62):
            add_box(parts, f"ChkFrame_{sx}_{sy}", (sx, sy, 1.62), (0.12, 0.12, 0.84), steel)
    add_box(parts, "ChkCanopyRoof", (-0.12, 0.0, 2.12), (1.78, 1.78, 0.22), steel)
    add_box(parts, "ChkCanopyTrim", (-0.12, 0.0, 2.12), (1.82, 1.82, 0.08), glow_amber)

    # Traffic barrier gate pedestal + red/white boom arm stub on East side
    add_box(parts, "ChkGateBox", (0.78, -0.58, 0.66), (0.34, 0.34, 0.88), hazard_yel)
    add_box(parts, "ChkBoomRed", (0.78, 0.08, 0.96), (0.10, 1.24, 0.12), bar_red)
    add_box(parts, "ChkBoomWhite", (0.78, 0.08, 0.96), (0.12, 0.55, 0.13), concrete)

    # Rooftop telemetry antenna & warning strobe beacon (top ~3.68 m)
    add_cyl(parts, "ChkMast", (-0.12, 0.0, 2.86), 0.12, 0.05, 1.30, steel, segs=10)
    add_cyl(parts, "ChkRing", (-0.12, 0.0, 3.12), 0.44, 0.44, 0.07, glow_cyan, segs=16)
    add_cyl(parts, "ChkStrobe", (-0.12, 0.0, 3.58), 0.14, 0.08, 0.24, glow_amber, segs=10)

    return export_single_mesh(parts, "mkad_checkpoint_post.glb", anchor_min_z=True)


# ==============================================================================
# 6. EEVEE RENDER PREVIEW
# ==============================================================================
def render_preview():
    clear_scene()
    glbs = [
        ("mkad_ikea_hangar.glb", (-10.0, 3.5, 0.0), 0.25),
        ("mkad_secret_lab.glb", (7.5, 3.5, 0.0), -0.25),
        ("mkad_highway_gantry.glb", (-1.2, -5.0, 0.0), 0.15),
        ("mkad_semi_truck.glb", (-1.2, -6.2, 0.0), 0.15),
        ("mkad_checkpoint_post.glb", (-10.5, -6.5, 0.0), 0.45),
    ]
    for fn, loc, rot_z in glbs:
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, fn))
        root = bpy.context.selected_objects[0]
        root.location = loc
        root.rotation_euler = (0.0, 0.0, rot_z)

    ground_mat = make_mat("PrevAsphalt", (0.16, 0.18, 0.21, 1.0), metallic=0.1, roughness=0.8)
    bpy.ops.mesh.primitive_plane_add(size=80.0, location=(0.0, 0.0, -0.02))
    g = bpy.context.active_object
    g.data.materials.append(ground_mat)

    world = bpy.data.worlds.new("MorningMKAD")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.38, 0.46, 0.56, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    bpy.ops.object.light_add(type="SUN", location=(14.0, -18.0, 24.0))
    sun = bpy.context.active_object
    sun.data.energy = 3.2
    sun.data.color = (1.0, 0.94, 0.86)
    sun.rotation_euler = (math.radians(46.0), math.radians(-18.0), math.radians(24.0))

    bpy.ops.object.camera_add(location=(0.0, -28.0, 15.5))
    cam = bpy.context.active_object
    direction = Vector((-1.0, -0.5, 2.2)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 28.0
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1440
    scene.render.resolution_y = 900
    scene.render.filepath = PREVIEW_PNG
    bpy.ops.render.render(write_still=True)
    print(f"PREVIEW_RENDERED {PREVIEW_PNG}")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(os.path.dirname(PREVIEW_PNG), exist_ok=True)
    build_secret_lab()
    build_ikea_hangar()
    build_highway_gantry()
    build_semi_truck()
    build_checkpoint_post()
    render_preview()


if __name__ == "__main__":
    main()
