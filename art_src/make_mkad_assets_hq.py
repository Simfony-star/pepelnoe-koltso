"""Build high-detail Blender 5.3 GLB environment assets for Mission Z4 (MKAD & Secret Lab BD-14):
1. mkad_secret_lab.glb      - Armored RKN bio/decryption bunker w/ cryo dome tanks, catwalk, parabolic dish, emerald beacon & BD-14 hazard signage
2. mkad_ikea_hangar.glb     - Corrugated IKEA Belaya Dacha hangar w/ mullioned glass lobbies, canopy columns, dock shutters, rooftop HVAC & IKEA sign
3. mkad_highway_gantry.glb  - Full 3D Warren box-truss motorway gantry w/ maintenance catwalk, gooseneck lamps & crisp Russian MKAD signs + LED matrix
4. mkad_semi_truck.glb      - Sculpted European cab-over tractor (mirrors, visor, stacks, tanks, mudguards) + ribbed 3-axle reefer semi-trailer
5. mkad_checkpoint_post.glb - Armored DPS/KPP-14 checkpoint island w/ panoramic mullioned booth, police lightbar, barrier arm & telemetry mast

Each GLB merges all sub-meshes into ONE single multi-material Mesh object resting at Z=0 (required by DistrictArt.place_glb).
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
ATLAS_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\mkad_hq_atlas.png"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\mkad_hq_preview.png"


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


def make_atlas_mat(name: str, em_strength: float = 0.85, roughness: float = 0.32):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 0.05
    bsdf.inputs["Roughness"].default_value = roughness
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(ATLAS_PNG, check_existing=True)
    img.pack()
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if em_strength > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = em_strength
    return mat


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel: float = 0.0, smooth: bool = False):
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
    if bevel > 0.0:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect="EDGES", clamp_overlap=True)
        bm.to_mesh(obj.data)
        bm.free()
    for p in obj.data.polygons:
        p.use_smooth = smooth or (bevel > 0.0)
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


def add_sphere(parts: list, name: str, loc, radius: float, mat, scale=(1.0, 1.0, 1.0), segs: int = 16, rings: int = 10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = True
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


def add_uv_panel(parts: list, name: str, center, width: float, height: float, normal_axis: str, uv_rect, mat):
    """Create a crisp UV-mapped vertical sign/livery quad facing normal_axis ('+Y','-Y','+X','-X').
    uv_rect = (u0, v0, u1, v1) in Blender UV space (v=0 bottom, v=1 top).
    """
    u0, v0, u1, v1 = uv_rect
    hw, hh = width * 0.5, height * 0.5
    cx, cy, cz = center
    if normal_axis == "-Y":
        verts = [(cx - hw, cy, cz - hh), (cx + hw, cy, cz - hh), (cx + hw, cy, cz + hh), (cx - hw, cy, cz + hh)]
    elif normal_axis == "+Y":
        verts = [(cx + hw, cy, cz - hh), (cx - hw, cy, cz - hh), (cx - hw, cy, cz + hh), (cx + hw, cy, cz + hh)]
    elif normal_axis == "+X":
        verts = [(cx, cy - hw, cz - hh), (cx, cy + hw, cz - hh), (cx, cy + hw, cz + hh), (cx, cy - hw, cz + hh)]
    else:  # "-X"
        verts = [(cx, cy + hw, cz - hh), (cx, cy - hw, cz - hh), (cx, cy - hw, cz + hh), (cx, cy + hw, cz + hh)]

    mesh = bpy.data.meshes.new(name + "_Mesh")
    mesh.from_pydata(verts, [], [(0, 1, 2, 3)])
    uv_layer = mesh.uv_layers.new(name="UVMap")
    uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
    for li, uv in enumerate(uvs):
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
        export_image_format="AUTO",
    )
    print(
        f"MKAD_HQ_GLB_OK {filename} verts={len(obj.data.vertices)} "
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
    dark_conc = make_mat("LabDarkConc", (0.22, 0.25, 0.29, 1.0), metallic=0.18, roughness=0.76)
    armor_steel = make_mat("LabArmor", (0.16, 0.20, 0.26, 1.0), metallic=0.75, roughness=0.34)
    clad_corrug = make_mat("LabCladding", (0.28, 0.34, 0.40, 1.0), metallic=0.60, roughness=0.42)
    cryo_white = make_mat("LabCryoTank", (0.84, 0.90, 0.94, 1.0), metallic=0.38, roughness=0.24)
    hazard_yel = make_mat("LabHazardYellow", (0.94, 0.72, 0.14, 1.0), metallic=0.14, roughness=0.42)
    dish_mat = make_mat("LabDish", (0.76, 0.80, 0.86, 1.0), metallic=0.80, roughness=0.22)
    glow_emerald = make_mat("LabEmerald", (0.22, 0.98, 0.56, 1.0), metallic=0.05, roughness=0.18, emission=(0.22, 0.98, 0.56), em_strength=2.8)
    glow_cyan = make_mat("LabCyan", (0.24, 0.88, 1.00, 1.0), metallic=0.05, roughness=0.18, emission=(0.24, 0.88, 1.00), em_strength=2.2)
    glow_amber = make_mat("LabAmber", (1.00, 0.66, 0.16, 1.0), metallic=0.05, roughness=0.20, emission=(1.00, 0.66, 0.16), em_strength=2.1)
    sign_mat = make_atlas_mat("LabSignAtlas", em_strength=0.65, roughness=0.32)

    # Reinforced stepped bunker plinth + corner perimeter hazard bollards
    add_box(parts, "LabPlinth", (0.0, 0.0, 0.18), (11.10, 6.50, 0.36), concrete, bevel=0.05)
    add_box(parts, "LabPlinthTrim", (0.0, 0.0, 0.39), (10.70, 6.15, 0.10), dark_conc, bevel=0.02)
    for bx in (-5.2, -3.2, 3.2, 5.2):
        for by in (-3.0, 3.0):
            add_cyl(parts, f"LabBollard_{bx}_{by}", (bx, by, 0.58), 0.10, 0.09, 0.52, hazard_yel, segs=10)
            add_cyl(parts, f"LabBollCap_{bx}_{by}", (bx, by, 0.86), 0.10, 0.08, 0.08, armor_steel, segs=10)

    # Main armored bunker hall with beveled roof slab & recessed perimeter parapet
    add_box(parts, "LabMainHall", (-0.85, 0.0, 2.02), (8.40, 5.45, 3.20), clad_corrug, bevel=0.06)
    add_box(parts, "LabRoofSlab", (-0.85, 0.0, 3.78), (8.80, 5.85, 0.38), armor_steel, bevel=0.06)
    add_box(parts, "LabCrownBay", (-1.10, 0.0, 4.30), (6.30, 4.10, 0.72), concrete, bevel=0.05)
    add_box(parts, "LabCrownParapet", (-1.10, 0.0, 4.68), (6.46, 4.26, 0.14), armor_steel, bevel=0.02)

    # Sloped heavy armored buttress ribs & recessed louvered exhaust vents along North/South walls
    for bx in (-4.45, -2.65, -0.85, 0.95, 2.75):
        add_box(parts, f"LabButtress_{bx}", (bx, 0.0, 2.02), (0.36, 5.88, 3.36), armor_steel, bevel=0.04)
        for sy in (-1.0, 1.0):
            add_box(parts, f"LabButtFoot_{bx}_{sy}", (bx, sy * 2.98, 0.75), (0.42, 0.28, 0.78), dark_conc, rot=(sy * 0.28, 0.0, 0.0))
    for vx in (-3.55, 1.85):
        for sy in (-1.0, 1.0):
            add_box(parts, f"LabVentFrame_{vx}_{sy}", (vx, sy * 2.76, 2.45), (1.15, 0.18, 0.95), armor_steel, bevel=0.02)
            for vi in range(4):
                add_box(parts, f"LabLouver_{vx}_{sy}_{vi}", (vx, sy * 2.83, 2.15 + vi * 0.20), (0.98, 0.08, 0.08), dark_conc, rot=(sy * 0.35, 0.0, 0.0))

    # Twin reinforced blast airlocks on BOTH -Y and +Y sides w/ UV-mapped BD-14 hazard signage
    for sy in (-1.0, 1.0):
        ay = sy * 2.85
        add_box(parts, f"LabAirlockOuter_{sy}", (-0.85, ay, 1.65), (3.45, 0.52, 2.58), armor_steel, bevel=0.05)
        add_box(parts, f"LabAirlockCanopy_{sy}", (-0.85, ay + sy * 0.36, 2.92), (3.65, 0.85, 0.20), armor_steel, bevel=0.03)
        # Split heavy hydraulic blast doors
        for dx in (-0.64, 0.64):
            add_box(parts, f"LabDoorLeaf_{sy}_{dx}", (-0.85 + dx, ay + sy * 0.20, 1.48), (1.20, 0.18, 2.15), hazard_yel, bevel=0.03)
            add_box(parts, f"LabDoorBar_{sy}_{dx}", (-0.85 + dx, ay + sy * 0.28, 1.48), (1.06, 0.08, 0.32), armor_steel)
        add_box(parts, f"LabDoorKeypad_{sy}", (0.96, ay + sy * 0.28, 1.45), (0.26, 0.12, 0.42), dark_conc)
        add_box(parts, f"LabDoorKeyLed_{sy}", (0.96, ay + sy * 0.35, 1.54), (0.14, 0.04, 0.12), glow_emerald)
        add_box(parts, f"LabDoorLed_{sy}", (-0.85, ay + sy * 0.78, 2.92), (2.75, 0.08, 0.12), glow_emerald)
        # Crisp UV-mapped "ОБЪЕКТ БД-14" sign above airlock canopy
        add_box(parts, f"LabSignBacking_{sy}", (-0.85, ay + sy * 0.08, 3.45), (2.90, 0.14, 0.82), armor_steel, bevel=0.02)
        add_uv_panel(parts, f"LabSignPanel_{sy}", (-0.85, ay + sy * 0.16, 3.45), 2.74, 0.72, "+Y" if sy > 0 else "-Y", (0.505, 0.255, 0.995, 0.495), sign_mat)

    # 3 Domed cryogenic liquid-nitrogen coolant tanks on East wing (x = +4.15) w/ manifold pipes & catwalk
    for ti, ty in enumerate((-1.90, 0.0, 1.90)):
        add_box(parts, f"LabTankSaddle_{ti}", (4.15, ty, 0.56), (1.45, 1.32, 0.42), armor_steel, bevel=0.04)
        add_cyl(parts, f"LabCryoTank_{ti}", (4.15, ty, 1.95), 0.60, 0.60, 2.35, cryo_white, segs=20)
        add_sphere(parts, f"LabCryoDomeTop_{ti}", (4.15, ty, 3.12), 0.60, cryo_white, scale=(1.0, 1.0, 0.65), segs=20, rings=10)
        # Tank reinforcement rings & cryo sight gauge
        for rz in (1.15, 2.05, 2.92):
            add_cyl(parts, f"LabTankRing_{ti}_{rz}", (4.15, ty, rz), 0.635, 0.635, 0.08, armor_steel, segs=20)
        add_box(parts, f"LabTankGauge_{ti}", (4.15, ty - 0.63, 2.05), (0.14, 0.08, 1.75), glow_cyan)
        # Insulated feed pipe into main bunker
        add_cyl(parts, f"LabCryoPipe_{ti}", (3.42, ty, 2.68), 0.11, 0.11, 0.95, dish_mat, rot=(0.0, math.pi * 0.5, 0.0), segs=12)
        add_cyl(parts, f"LabValve_{ti}", (3.55, ty, 2.95), 0.18, 0.18, 0.05, hazard_yel, segs=12)
    add_cyl(parts, "LabPipeManifold", (3.28, 0.0, 2.68), 0.16, 0.16, 4.30, armor_steel, rot=(math.pi * 0.5, 0.0, 0.0), segs=14)
    # Maintenance catwalk deck & railing beside cryo tanks
    add_box(parts, "LabCatwalk", (3.28, 0.0, 1.65), (0.65, 4.60, 0.08), dark_conc)
    add_beam(parts, "LabCatRail", (2.98, -2.25, 2.35), (2.98, 2.25, 2.35), 0.05, 0.05, hazard_yel)

    # Rooftop armored chillers, exhaust stacks & parabolic RKN telemetry dish
    for vi, vy in enumerate((-0.95, 0.95)):
        add_box(parts, f"LabVentHousing_{vi}", (-3.00, vy, 4.95), (1.35, 1.10, 0.55), armor_steel, bevel=0.04)
        add_cyl(parts, f"LabVentFan_{vi}", (-3.00, vy, 5.26), 0.38, 0.36, 0.14, dark_conc, segs=14)
    add_cyl(parts, "LabDishPedestal", (1.15, 0.55, 4.48), 0.42, 0.26, 0.92, armor_steel, segs=14)
    add_cyl(parts, "LabDishBowl", (1.32, 0.35, 5.22), 1.38, 0.20, 0.46, dish_mat, rot=(math.radians(52), 0.0, math.radians(-28)), segs=22)
    add_cyl(parts, "LabDishRim", (1.32, 0.35, 5.22), 1.40, 1.38, 0.08, armor_steel, rot=(math.radians(52), 0.0, math.radians(-28)), segs=22)
    add_cyl(parts, "LabDishFeed", (1.72, -0.10, 5.58), 0.07, 0.04, 0.78, glow_emerald, rot=(math.radians(52), 0.0, math.radians(-28)), segs=10)

    # Central lattice decryption beacon spire (height ~7.0m)
    add_box(parts, "LabMastBase", (-0.85, 0.0, 4.92), (1.18, 1.18, 0.44), armor_steel, bevel=0.04)
    for sx in (-0.36, 0.36):
        for sy in (-0.36, 0.36):
            add_beam(parts, f"LabMastLeg_{sx}_{sy}", (-0.85 + sx, sy, 5.10), (-0.85 + sx * 0.25, sy * 0.25, 6.65), 0.06, 0.06, armor_steel)
    add_cyl(parts, "LabBeaconRing1", (-0.85, 0.0, 5.85), 0.68, 0.68, 0.09, glow_emerald, segs=20)
    add_cyl(parts, "LabBeaconRing2", (-0.85, 0.0, 6.32), 0.48, 0.48, 0.08, glow_cyan, segs=20)
    add_sphere(parts, "LabBeaconOrb", (-0.85, 0.0, 6.86), 0.24, glow_emerald, segs=14, rings=10)
    add_box(parts, "LabAlertBar", (-0.85, 0.0, 3.98), (6.45, 4.25, 0.09), glow_amber)

    return export_single_mesh(parts, "mkad_secret_lab.glb", anchor_min_z=True)


# ==============================================================================
# 2. IKEA BELAYA DACHA HANGAR (Fits 6x4 plot 14.4 x 9.6 m -> max 13.6 x 8.8 m)
# ==============================================================================
def build_ikea_hangar():
    clear_scene()
    parts = []
    ikea_blue = make_mat("IkeaBlue", (0.08, 0.32, 0.66, 1.0), metallic=0.42, roughness=0.42)
    ikea_blue_rib = make_mat("IkeaBlueRib", (0.06, 0.26, 0.56, 1.0), metallic=0.48, roughness=0.38)
    ikea_yellow = make_mat("IkeaYellow", (0.96, 0.78, 0.14, 1.0), metallic=0.14, roughness=0.36)
    concrete = make_mat("IkeaConcrete", (0.42, 0.45, 0.49, 1.0), metallic=0.10, roughness=0.76)
    dark_steel = make_mat("IkeaDark", (0.15, 0.18, 0.23, 1.0), metallic=0.72, roughness=0.34)
    alu_frame = make_mat("IkeaAlu", (0.72, 0.76, 0.80, 1.0), metallic=0.82, roughness=0.24)
    glass_lobby = make_mat("IkeaGlass", (0.24, 0.58, 0.82, 1.0), metallic=0.74, roughness=0.10)
    glow_warm = make_mat("IkeaDownlight", (1.00, 0.94, 0.78, 1.0), metallic=0.0, roughness=0.20, emission=(1.00, 0.92, 0.72), em_strength=2.2)
    sign_mat = make_atlas_mat("IkeaSignAtlas", em_strength=0.95, roughness=0.26)

    # Sidewalk plinth + main monolithic corrugated blue warehouse box
    add_box(parts, "IkeaPlinth", (0.0, 0.0, 0.14), (13.60, 8.80, 0.28), concrete, bevel=0.04)
    add_box(parts, "IkeaBody", (0.0, 0.0, 2.45), (12.80, 7.80, 4.34), ikea_blue, bevel=0.05)

    # Vertical corrugated metal cladding ribs along North & South walls
    for rx in [x * 0.80 for x in range(-7, 8)]:
        add_box(parts, f"IkeaRibNS_{rx:.1f}", (rx, 0.0, 2.45), (0.14, 7.90, 4.20), ikea_blue_rib)
    # Corrugated ribs on East/West walls
    for ry in (-3.2, -2.4, -0.8, 0.0, 0.8, 2.4, 3.2):
        add_box(parts, f"IkeaRibEW_{ry:.1f}", (0.0, ry, 2.45), (12.90, 0.14, 4.20), ikea_blue_rib)

    # Bold yellow architectural frieze band & dark steel roof parapet
    add_box(parts, "IkeaYellowBand", (0.0, 0.0, 4.10), (13.02, 8.02, 0.94), ikea_yellow, bevel=0.03)
    add_box(parts, "IkeaRoofCoping", (0.0, 0.0, 4.74), (13.16, 8.16, 0.30), dark_steel, bevel=0.04)

    # Sculpted glazed entrance vestibules, steel canopy columns, under-canopy lights & IKEA UV sign on BOTH sides
    for sy in (-1.0, 1.0):
        fy = sy * 3.92
        add_box(parts, f"IkeaLobbyGlass_{sy}", (0.0, fy + sy * 0.28, 1.28), (6.40, 0.62, 2.26), glass_lobby)
        # Vertical aluminium glazing mullions + double entrance doors
        for mx in (-3.18, -2.12, -1.06, 0.0, 1.06, 2.12, 3.18):
            add_box(parts, f"IkeaMullion_{sy}_{mx:.1f}", (mx, fy + sy * 0.60, 1.28), (0.08, 0.08, 2.28), alu_frame)
        add_box(parts, f"IkeaTransom_{sy}", (0.0, fy + sy * 0.60, 1.98), (6.44, 0.09, 0.09), alu_frame)
        # Protruding entrance canopy with steel support columns, yellow fascia & warm downlights
        add_box(parts, f"IkeaCanopy_{sy}", (0.0, fy + sy * 0.60, 2.50), (7.30, 1.38, 0.22), dark_steel, bevel=0.03)
        add_box(parts, f"IkeaCanopyEdge_{sy}", (0.0, fy + sy * 1.26, 2.50), (7.36, 0.12, 0.26), ikea_yellow, bevel=0.02)
        for cx in (-3.25, -1.10, 1.10, 3.25):
            add_cyl(parts, f"IkeaCanCol_{sy}_{cx:.1f}", (cx, fy + sy * 1.10, 1.32), 0.09, 0.09, 2.24, alu_frame, segs=12)
        for lx in (-2.2, 0.0, 2.2):
            add_box(parts, f"IkeaDownLight_{sy}_{lx:.1f}", (lx, fy + sy * 0.85, 2.38), (0.85, 0.22, 0.04), glow_warm)
        # Concrete safety bollards along vestibule apron
        for bx in (-3.8, -2.5, 2.5, 3.8):
            add_cyl(parts, f"IkeaBollard_{sy}_{bx:.1f}", (bx, fy + sy * 1.48, 0.56), 0.08, 0.07, 0.56, ikea_yellow, segs=10)
        # Crisp UV-mapped "ИКЕА · БЕЛАЯ ДАЧА" illuminated sign box
        add_box(parts, f"IkeaSignBox_{sy}", (0.0, fy + sy * 0.14, 4.10), (7.20, 0.26, 1.10), dark_steel, bevel=0.03)
        add_uv_panel(parts, f"IkeaSignFace_{sy}", (0.0, fy + sy * 0.28, 4.10), 6.96, 0.96, "+Y" if sy > 0 else "-Y", (0.005, 0.755, 0.995, 0.995), sign_mat)

    # Detailed East & West loading docks with corrugated roll-up shutters, canopies & dock bumpers
    for sx in (-1.0, 1.0):
        for dy in (-1.75, 1.75):
            add_box(parts, f"IkeaDockFrame_{sx}_{dy}", (sx * 6.45, dy, 1.50), (0.22, 2.05, 2.45), dark_steel, bevel=0.02)
            for si in range(7):
                add_box(parts, f"IkeaShutter_{sx}_{dy}_{si}", (sx * 6.50, dy, 0.55 + si * 0.30), (0.10, 1.82, 0.24), alu_frame)
            add_box(parts, f"IkeaDockAwning_{sx}_{dy}", (sx * 6.72, dy, 2.75), (0.65, 2.15, 0.12), ikea_yellow, rot=(0.0, sx * 0.18, 0.0))
            add_box(parts, f"IkeaBumper_{sx}_{dy}", (sx * 6.62, dy, 0.35), (0.36, 2.12, 0.34), concrete, bevel=0.03)

    # Rooftop HVAC chiller units with dual fan shrouds, ductwork & framed skylights
    for hx in (-3.6, 0.0, 3.6):
        add_box(parts, f"IkeaHVAC_{hx}", (hx, 1.05, 5.18), (2.20, 1.55, 0.68), dark_steel, bevel=0.04)
        for fx in (-0.52, 0.52):
            add_cyl(parts, f"IkeaFanShroud_{hx}_{fx}", (hx + fx, 1.05, 5.58), 0.42, 0.38, 0.16, alu_frame, segs=16)
        # Framed glass skylights
        add_box(parts, f"IkeaSkyFrame_{hx}", (hx, -1.65, 4.96), (2.52, 1.52, 0.24), dark_steel, bevel=0.02)
        add_box(parts, f"IkeaSkylight_{hx}", (hx, -1.65, 5.04), (2.34, 1.34, 0.16), glass_lobby)
        add_box(parts, f"IkeaSkyRidge_{hx}", (hx, -1.65, 5.14), (2.40, 0.08, 0.08), alu_frame)
    # Rooftop connecting steel HVAC duct
    add_box(parts, "IkeaRoofDuct", (0.0, 2.35, 5.05), (9.20, 0.42, 0.38), alu_frame, bevel=0.02)

    return export_single_mesh(parts, "mkad_ikea_hangar.glb", anchor_min_z=True)


# ==============================================================================
# 3. MKAD HIGHWAY GANTRY (Spans 4-cell 9.6m road, clear clearance >= 4.4 m)
# ==============================================================================
def build_highway_gantry():
    clear_scene()
    parts = []
    concrete = make_mat("GantryConc", (0.48, 0.50, 0.54, 1.0), metallic=0.10, roughness=0.74)
    galv_steel = make_mat("GantrySteel", (0.64, 0.68, 0.74, 1.0), metallic=0.82, roughness=0.28)
    dark_steel = make_mat("GantryDark", (0.16, 0.19, 0.24, 1.0), metallic=0.70, roughness=0.36)
    hazard_yel = make_mat("GantryYel", (0.94, 0.72, 0.14, 1.0), metallic=0.14, roughness=0.40)
    sign_mat = make_atlas_mat("GantrySignAtlas", em_strength=0.72, roughness=0.30)
    led_mat = make_atlas_mat("GantryLedAtlas", em_strength=1.55, roughness=0.22)
    lamp_glow = make_mat("GantryLamp", (1.00, 0.94, 0.80, 1.0), metallic=0.0, roughness=0.16, emission=(1.00, 0.94, 0.80), em_strength=2.6)

    # Outer lattice A-frame support towers standing outside 9.6m carriageway (X = +-5.25 m)
    for sx in (-1.0, 1.0):
        px = sx * 5.25
        add_box(parts, f"GanCrashBase_{sx}", (px, 0.0, 0.45), (1.02, 1.75, 0.90), concrete, bevel=0.06)
        add_box(parts, f"GanBaseStripe_{sx}", (px, 0.0, 0.68), (1.06, 1.79, 0.14), hazard_yel)
        add_box(parts, f"GanSteelPlate_{sx}", (px, 0.0, 0.94), (0.86, 1.48, 0.08), dark_steel)
        for sy in (-0.52, 0.52):
            add_cyl(parts, f"GanCol_{sx}_{sy}", (px, sy, 3.16), 0.17, 0.15, 4.44, galv_steel, segs=12)
        for bz0, bz1, s0, s1 in [(1.0, 2.2, -0.52, 0.52), (2.2, 3.4, 0.52, -0.52), (3.4, 4.5, -0.52, 0.52)]:
            add_beam(parts, f"GanBr_{sx}_{bz0}", (px, s0, bz0), (px, s1, bz1), 0.09, 0.09, galv_steel)
            add_beam(parts, f"GanH_{sx}_{bz1}", (px, -0.52, bz1), (px, 0.52, bz1), 0.09, 0.09, galv_steel)

    # Full 3D Warren box-truss girder spanning X = -5.50..+5.50 at Z = 4.48..5.38 m
    for ty in (-0.52, 0.52):
        for tz in (4.50, 5.36):
            add_box(parts, f"GanChord_{ty}_{tz}", (0.0, ty, tz), (11.20, 0.15, 0.15), galv_steel)
    xs_truss = [-5.0, -3.75, -2.5, -1.25, 0.0, 1.25, 2.5, 3.75, 5.0]
    for xi in range(len(xs_truss) - 1):
        x0, x1 = xs_truss[xi], xs_truss[xi + 1]
        for ty in (-0.52, 0.52):
            add_beam(parts, f"GanDiag_{xi}_{ty}", (x0, ty, 4.50), (x1, ty, 5.36), 0.08, 0.08, galv_steel)
            add_beam(parts, f"GanVert_{xi}_{ty}", (x0, ty, 4.50), (x0, ty, 5.36), 0.08, 0.08, galv_steel)
        # Top & bottom horizontal cross-bracing
        add_beam(parts, f"GanTopBr_{xi}", (x0, -0.52, 5.36), (x1, 0.52, 5.36), 0.07, 0.07, galv_steel)
        add_beam(parts, f"GanBotBr_{xi}", (x0, -0.52, 4.50), (x1, 0.52, 4.50), 0.07, 0.07, galv_steel)
    # Maintenance catwalk deck & safety handrail along top of girder
    add_box(parts, "GanCatwalk", (0.0, 0.0, 5.42), (10.40, 0.88, 0.06), dark_steel)
    add_box(parts, "GanHandrail", (0.0, 0.52, 6.02), (10.40, 0.06, 0.06), galv_steel)
    for px in (-4.8, -2.4, 0.0, 2.4, 4.8):
        add_box(parts, f"GanRailPost_{px}", (px, 0.52, 5.72), (0.06, 0.06, 0.62), galv_steel)

    # Crisp UV-mapped green Russian motorway directional signs (both +Y & -Y faces) + overhead floodlights
    sign_uvs = [(-3.15, (0.005, 0.505, 0.495, 0.745)), (3.15, (0.505, 0.505, 0.995, 0.745))]
    for sx, suv in sign_uvs:
        add_box(parts, f"GanSignHousing_{sx}", (sx, 0.0, 4.94), (3.24, 1.18, 1.56), dark_steel, bevel=0.03)
        for sy in (-1.0, 1.0):
            add_uv_panel(parts, f"GanSignFace_{sx}_{sy}", (sx, sy * 0.60, 4.94), 3.12, 1.44, "+Y" if sy > 0 else "-Y", suv, sign_mat)
            # Twin gooseneck sign floodlights above each sign
            for lx in (-0.85, 0.85):
                add_box(parts, f"GanLampArm_{sx}_{sy}_{lx}", (sx + lx, sy * 0.82, 5.76), (0.08, 0.48, 0.08), dark_steel)
                add_box(parts, f"GanLampHead_{sx}_{sy}_{lx}", (sx + lx, sy * 1.04, 5.70), (0.36, 0.16, 0.10), lamp_glow)

    # Central black VMS Amber LED matrix display ("100 · МКАД СВОБОДЕН")
    add_box(parts, "GanLedHousing", (0.0, 0.0, 4.94), (2.36, 1.22, 1.32), dark_steel, bevel=0.04)
    for sy in (-1.0, 1.0):
        add_uv_panel(parts, f"GanLedFace_{sy}", (0.0, sy * 0.62, 4.94), 2.14, 1.10, "+Y" if sy > 0 else "-Y", (0.005, 0.255, 0.495, 0.495), led_mat)

    return export_single_mesh(parts, "mkad_highway_gantry.glb", anchor_min_z=True)


# ==============================================================================
# 4. SEMI-TRUCK WITH TRAILER (Front cab faces -Y -> +Z in Godot!)
# ==============================================================================
def build_semi_truck():
    clear_scene()
    parts = []
    cab_blue = make_mat("TruckCabBlue", (0.12, 0.34, 0.62, 1.0), metallic=0.68, roughness=0.24)
    cab_trim = make_mat("TruckCabTrim", (0.10, 0.13, 0.17, 1.0), metallic=0.45, roughness=0.48)
    trailer_white = make_mat("TruckTrailer", (0.86, 0.88, 0.91, 1.0), metallic=0.22, roughness=0.42)
    chassis = make_mat("TruckChassis", (0.14, 0.16, 0.19, 1.0), metallic=0.68, roughness=0.44)
    tire_black = make_mat("TruckTire", (0.06, 0.07, 0.08, 1.0), metallic=0.05, roughness=0.84)
    chrome = make_mat("TruckChrome", (0.82, 0.86, 0.90, 1.0), metallic=0.92, roughness=0.14)
    glass = make_mat("TruckWindshield", (0.10, 0.18, 0.26, 1.0), metallic=0.78, roughness=0.08)
    headlight = make_mat("TruckHeadlight", (1.00, 0.94, 0.78, 1.0), metallic=0.0, roughness=0.14, emission=(1.00, 0.92, 0.72), em_strength=2.8)
    taillight = make_mat("TruckTaillight", (1.00, 0.18, 0.14, 1.0), metallic=0.0, roughness=0.18, emission=(1.00, 0.18, 0.14), em_strength=2.4)
    marker_amber = make_mat("TruckMarker", (1.00, 0.68, 0.14, 1.0), metallic=0.0, roughness=0.20, emission=(1.00, 0.68, 0.14), em_strength=2.0)
    livery_mat = make_atlas_mat("TruckLiveryAtlas", em_strength=0.12, roughness=0.38)

    # Steel ladder chassis rails + crossmembers + 5th-wheel saddle
    for sx in (-0.42, 0.42):
        add_box(parts, f"TrRail_{sx}", (sx, 0.15, 0.46), (0.16, 5.15, 0.22), chassis)
    add_box(parts, "TrFifthWheel", (0.0, -0.75, 0.62), (0.95, 0.78, 0.14), cab_trim)
    # Cylindrical aluminium side fuel tanks & battery box on tractor chassis
    for sx in (-0.66, 0.66):
        add_cyl(parts, f"TrFuelTank_{sx}", (sx, -1.25, 0.48), 0.22, 0.22, 0.72, chrome, rot=(math.pi * 0.5, 0.0, 0.0), segs=14)
        add_box(parts, f"TrMudguard_{sx}", (sx * 1.12, -0.75, 0.64), (0.34, 0.78, 0.12), cab_trim, bevel=0.02)

    # 5 pairs of detailed sculpted truck wheels (deep tires + stepped chrome rims + hub caps)
    for ay in (-1.85, -0.75, 1.25, 1.85, 2.45):
        for sx in (-0.76, 0.76):
            add_cyl(parts, f"TrTire_{ay}_{sx}", (sx, ay, 0.35), 0.35, 0.35, 0.26, tire_black, rot=(0.0, math.pi * 0.5, 0.0), segs=18)
            add_cyl(parts, f"TrRim_{ay}_{sx}", (sx * 1.02, ay, 0.35), 0.20, 0.20, 0.24, chrome, rot=(0.0, math.pi * 0.5, 0.0), segs=14)
            add_cyl(parts, f"TrHub_{ay}_{sx}", (sx * 1.08, ay, 0.35), 0.09, 0.08, 0.16, cab_trim, rot=(0.0, math.pi * 0.5, 0.0), segs=10)

    # Sculpted European cab-over-engine freight tractor (front at Y = -2.55)
    add_box(parts, "TrCabBody", (0.0, -1.78, 1.28), (1.66, 1.48, 1.46), cab_blue, bevel=0.09)
    # Aerodynamic roof wind-deflector fairing + roof amber clearance markers
    add_box(parts, "TrCabRoofFairing", (0.0, -1.58, 2.15), (1.56, 1.10, 0.38), cab_blue, rot=(0.14, 0.0, 0.0), bevel=0.08)
    for mx in (-0.52, 0.0, 0.52):
        add_box(parts, f"TrRoofMarker_{mx}", (mx, -2.28, 2.02), (0.14, 0.08, 0.06), marker_amber)
    # Recessed panoramic windshield + external sun visor + side cab windows
    add_box(parts, "TrWindshield", (0.0, -2.51, 1.56), (1.44, 0.08, 0.56), glass)
    add_box(parts, "TrSunVisor", (0.0, -2.58, 1.88), (1.54, 0.18, 0.12), cab_trim, rot=(0.24, 0.0, 0.0))
    for sx in (-0.83, 0.83):
        add_box(parts, f"TrSideWin_{sx}", (sx, -1.96, 1.56), (0.05, 0.72, 0.48), glass)
        # Twin side-view mirrors on steel stalks
        add_box(parts, f"TrMirStalk_{sx}", (sx * 1.12, -2.28, 1.54), (0.24, 0.05, 0.05), cab_trim)
        add_box(parts, f"TrMirror_{sx}", (sx * 1.24, -2.26, 1.48), (0.08, 0.12, 0.36), cab_trim, bevel=0.02)
        # Twin vertical chrome exhaust stacks behind cab
        add_cyl(parts, f"TrExhaust_{sx}", (sx * 0.88, -1.00, 1.72), 0.065, 0.065, 1.65, chrome, segs=12)
        add_cyl(parts, f"TrExhaustTip_{sx}", (sx * 0.88, -0.96, 2.58), 0.065, 0.055, 0.18, chrome, rot=(0.45, 0.0, 0.0), segs=12)

    # Multi-slat chrome radiator grille + sculpted front bumper + headlights & fog lamps
    add_box(parts, "TrGrilleBg", (0.0, -2.52, 0.94), (1.16, 0.06, 0.50), cab_trim)
    for gz in (0.78, 0.90, 1.02, 1.14):
        add_box(parts, f"TrGrilleSlat_{gz:.2f}", (0.0, -2.56, gz), (1.08, 0.05, 0.05), chrome)
    add_box(parts, "TrBumper", (0.0, -2.56, 0.52), (1.72, 0.22, 0.26), cab_trim, bevel=0.04)
    for sx in (-0.64, 0.64):
        add_box(parts, f"TrHeadlight_{sx}", (sx, -2.62, 0.62), (0.26, 0.06, 0.14), headlight)
        add_box(parts, f"TrFogLamp_{sx}", (sx * 0.72, -2.66, 0.44), (0.14, 0.04, 0.08), marker_amber)

    # Coupled 3-axle reefer semi-trailer (Y = -0.82 .. +2.80) w/ ThermoKing front unit, UV livery, underride rails & rear doors
    add_box(parts, "TrTrailerBox", (0.0, 0.98, 1.50), (1.74, 3.62, 1.80), trailer_white, bevel=0.04)
    add_box(parts, "TrTrailerRoof", (0.0, 0.98, 2.42), (1.78, 3.66, 0.09), chrome, bevel=0.02)
    # Front bulkhead refrigeration unit
    add_box(parts, "TrReeferUnit", (0.0, -0.94, 1.98), (1.16, 0.28, 0.68), trailer_white, bevel=0.04)
    add_box(parts, "TrReeferGrille", (0.0, -1.09, 1.98), (0.88, 0.04, 0.42), cab_trim)
    # Crisp UV-mapped "МКАД-ЭКСПРЕСС" livery panels on both trailer sides + side underride guards
    for sx in (-1.0, 1.0):
        add_uv_panel(parts, f"TrLivery_{sx}", (sx * 0.88, 0.98, 1.50), 3.44, 1.62, "+X" if sx > 0 else "-X", (0.005, 0.005, 0.678, 0.245), livery_mat)
        add_box(parts, f"TrSideGuard_{sx}", (sx * 0.84, 0.18, 0.46), (0.08, 1.72, 0.18), chrome)
    # Rear double barn doors w/ vertical chrome locking rods, dock bumpers & taillights
    add_box(parts, "TrRearSeam", (0.0, 2.80, 1.50), (0.04, 0.04, 1.72), cab_trim)
    for rx in (-0.32, 0.32):
        add_cyl(parts, f"TrLockRod_{rx}", (rx, 2.82, 1.50), 0.025, 0.025, 1.68, chrome, segs=8)
    add_box(parts, "TrRearBumper", (0.0, 2.82, 0.46), (1.68, 0.14, 0.18), chrome)
    for sx in (-0.68, 0.68):
        add_box(parts, f"TrTail_{sx}", (sx, 2.84, 0.64), (0.28, 0.06, 0.14), taillight)
        add_box(parts, f"TrMudflap_{sx}", (sx, 2.80, 0.22), (0.36, 0.04, 0.30), cab_trim)

    return export_single_mesh(parts, "mkad_semi_truck.glb", anchor_min_z=True)


# ==============================================================================
# 5. MKAD CHECKPOINT POST (Fits 1x1 cell 2.4 x 2.4 m -> replaces street metro!)
# ==============================================================================
def build_checkpoint_post():
    clear_scene()
    parts = []
    concrete = make_mat("ChkConcrete", (0.45, 0.48, 0.52, 1.0), metallic=0.10, roughness=0.72)
    steel = make_mat("ChkSteel", (0.22, 0.26, 0.32, 1.0), metallic=0.74, roughness=0.34)
    livery_blue = make_mat("ChkBlue", (0.12, 0.36, 0.72, 1.0), metallic=0.48, roughness=0.32)
    hazard_yel = make_mat("ChkYellow", (0.95, 0.74, 0.14, 1.0), metallic=0.15, roughness=0.38)
    bar_red = make_mat("ChkRed", (0.90, 0.20, 0.16, 1.0), metallic=0.15, roughness=0.38)
    bar_white = make_mat("ChkWhite", (0.92, 0.94, 0.96, 1.0), metallic=0.10, roughness=0.40)
    glass = make_mat("ChkGlass", (0.22, 0.62, 0.84, 1.0), metallic=0.76, roughness=0.10)
    glow_amber = make_mat("ChkAmber", (1.00, 0.72, 0.18, 1.0), metallic=0.05, roughness=0.18, emission=(1.00, 0.72, 0.18), em_strength=2.5)
    glow_cyan = make_mat("ChkCyan", (0.24, 0.90, 1.00, 1.0), metallic=0.05, roughness=0.18, emission=(0.24, 0.90, 1.00), em_strength=2.4)
    glow_red = make_mat("ChkPoliceRed", (1.00, 0.18, 0.16, 1.0), metallic=0.0, roughness=0.16, emission=(1.00, 0.18, 0.16), em_strength=2.8)
    glow_blue = make_mat("ChkPoliceBlue", (0.18, 0.52, 1.00, 1.0), metallic=0.0, roughness=0.16, emission=(0.18, 0.52, 1.00), em_strength=2.8)
    sign_mat = make_atlas_mat("ChkSignAtlas", em_strength=0.80, roughness=0.28)

    # Beveled safety curb island w/ yellow-black crash bumpers on North & South noses
    add_box(parts, "ChkIsland", (0.0, 0.0, 0.11), (2.06, 2.06, 0.22), concrete, bevel=0.04)
    for sy in (-0.98, 0.98):
        add_box(parts, f"ChkBumper_{sy}", (0.0, sy, 0.16), (1.96, 0.16, 0.28), hazard_yel, bevel=0.03)
        for bx in (-0.65, 0.0, 0.65):
            add_box(parts, f"ChkStripe_{sy}_{bx}", (bx, sy + (0.085 if sy > 0 else -0.085), 0.16), (0.24, 0.02, 0.22), steel)

    # Armored DPS/Order booth w/ recessed panoramic glass, corner mullions & side AC unit
    add_box(parts, "ChkCabinLo", (-0.12, 0.0, 0.72), (1.36, 1.36, 1.00), livery_blue, bevel=0.04)
    add_box(parts, "ChkCabinBand", (-0.12, 0.0, 1.12), (1.40, 1.40, 0.14), bar_white)
    add_box(parts, "ChkCabinGlass", (-0.12, 0.0, 1.62), (1.26, 1.26, 0.82), glass)
    for sx in (-0.75, 0.51):
        for sy in (-0.63, 0.63):
            add_box(parts, f"ChkFrame_{sx}_{sy}", (sx, sy, 1.62), (0.11, 0.11, 0.84), steel)
    # Exterior AC box on West wall
    add_box(parts, "ChkAC", (-0.86, 0.0, 0.84), (0.20, 0.52, 0.36), bar_white, bevel=0.02)
    add_cyl(parts, "ChkACFan", (-0.97, 0.0, 0.84), 0.13, 0.13, 0.03, steel, rot=(0.0, math.pi * 0.5, 0.0), segs=12)

    # Overhanging beveled canopy roof w/ amber perimeter LED, red/blue police lightbar & UV "КПП-14 · ДПС" fascia
    add_box(parts, "ChkCanopyRoof", (-0.12, 0.0, 2.12), (1.82, 1.82, 0.24), steel, bevel=0.04)
    add_box(parts, "ChkCanopyTrim", (-0.12, 0.0, 2.04), (1.86, 1.86, 0.06), glow_amber)
    for sy in (-1.0, 1.0):
        add_uv_panel(parts, f"ChkFascia_{sy}", (-0.12, sy * 0.92, 2.15), 1.42, 0.32, "+Y" if sy > 0 else "-Y", (0.688, 0.005, 0.995, 0.245), sign_mat)
    # Police red/blue rooftop lightbar on front edge
    add_box(parts, "ChkLightbarBase", (-0.12, -0.68, 2.28), (0.86, 0.18, 0.08), steel)
    add_box(parts, "ChkLightbarR", (-0.36, -0.68, 2.34), (0.34, 0.16, 0.10), glow_red)
    add_box(parts, "ChkLightbarB", (0.12, -0.68, 2.34), (0.34, 0.16, 0.10), glow_blue)

    # Motorized traffic barrier gate pedestal + alternating red/white striped boom arm on East side
    add_box(parts, "ChkGateBox", (0.78, -0.58, 0.66), (0.36, 0.36, 0.88), hazard_yel, bevel=0.03)
    add_box(parts, "ChkGateCap", (0.78, -0.58, 1.12), (0.38, 0.38, 0.08), steel)
    add_cyl(parts, "ChkGatePivot", (0.78, -0.58, 0.96), 0.10, 0.10, 0.42, steel, rot=(0.0, math.pi * 0.5, 0.0), segs=12)
    for bi in range(5):
        by = -0.35 + bi * 0.28
        add_box(parts, f"ChkBoomSeg_{bi}", (0.78, by, 0.96), (0.09, 0.27, 0.11), bar_red if bi % 2 == 0 else bar_white)

    # Rooftop lattice telemetry mast + microwave dish + glowing cyan status ring & amber strobe
    add_cyl(parts, "ChkMast", (-0.12, 0.0, 2.90), 0.11, 0.05, 1.36, steel, segs=12)
    add_cyl(parts, "ChkDish", (0.04, 0.08, 2.86), 0.24, 0.06, 0.12, bar_white, rot=(0.0, math.radians(65), math.radians(30)), segs=14)
    add_cyl(parts, "ChkRing", (-0.12, 0.0, 3.16), 0.46, 0.46, 0.07, glow_cyan, segs=18)
    add_sphere(parts, "ChkStrobe", (-0.12, 0.0, 3.64), 0.13, glow_amber, segs=12, rings=8)

    return export_single_mesh(parts, "mkad_checkpoint_post.glb", anchor_min_z=True)


# ==============================================================================
# 6. EEVEE RENDER PREVIEW
# ==============================================================================
def render_preview():
    clear_scene()
    glbs = [
        ("mkad_ikea_hangar.glb", (-9.8, 3.8, 0.0), 0.22),
        ("mkad_secret_lab.glb", (7.8, 3.8, 0.0), -0.22),
        ("mkad_highway_gantry.glb", (-1.0, -4.8, 0.0), 0.12),
        ("mkad_semi_truck.glb", (-1.0, -6.2, 0.0), 0.12),
        ("mkad_checkpoint_post.glb", (-10.2, -6.4, 0.0), 0.42),
    ]
    for fn, loc, rot_z in glbs:
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, fn))
        root = bpy.context.selected_objects[0]
        root.location = loc
        root.rotation_euler = (0.0, 0.0, rot_z)

    ground_mat = make_mat("PrevAsphalt", (0.14, 0.16, 0.19, 1.0), metallic=0.08, roughness=0.82)
    bpy.ops.mesh.primitive_plane_add(size=80.0, location=(0.0, 0.0, -0.02))
    g = bpy.context.active_object
    g.data.materials.append(ground_mat)

    world = bpy.data.worlds.new("MorningMKAD")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.36, 0.44, 0.56, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    bpy.ops.object.light_add(type="SUN", location=(14.0, -18.0, 24.0))
    sun = bpy.context.active_object
    sun.data.energy = 3.2
    sun.data.color = (1.0, 0.94, 0.86)
    sun.rotation_euler = (math.radians(46.0), math.radians(-18.0), math.radians(24.0))

    bpy.ops.object.camera_add(location=(0.0, -27.5, 14.8))
    cam = bpy.context.active_object
    direction = Vector((-1.0, -0.6, 2.2)) - cam.location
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
