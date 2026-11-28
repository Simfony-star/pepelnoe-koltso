"""Build bespoke Blender 5.3 GLB assets for Mission Z5 (Ostankino Storm Defense & RKN Debut):
1. ostankino_tv_tower.glb   - Iconic Ostankino TV Tower (10 arched concrete legs, Seventh Heaven restaurant, glowing rings, spire & red beacons)
2. ostankino_studio.glb     - Soviet-modernist ASK-1 TV Center w/ concrete fins, glass facade, dishes & glowing sign bar
3. ostankino_relay_dish.glb - Armored broadcast satellite relay capture node (replaces street metro pavilions)
4. ostankino_rkn_monolith.glb - Hovering obsidian-emerald SEELE-style RKN cyber-monolith pylon

Each GLB merges all sub-meshes into ONE single multi-material Mesh object resting cleanly at Z=0.
"""

import math
import os
import bpy
from mathutils import Vector

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\ostankino_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba, metallic: float = 0.30, roughness: float = 0.45, emission=None, em_strength: float = 2.2):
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
        f"OST_GLB_OK {filename} verts={len(obj.data.vertices)} "
        f"x=[{min(xs2):.2f},{max(xs2):.2f}] y=[{min(ys2):.2f},{max(ys2):.2f}] z=[{min(zs2):.2f},{max(zs2):.2f}] "
        f"size={os.path.getsize(path)}"
    )
    return obj


# ==============================================================================
# 1. OSTANKINO TV TOWER (Height ~22.5 m, base radius ~3.3 m)
# ==============================================================================
def build_tv_tower():
    clear_scene()
    parts = []
    concrete = make_mat("OstConcrete", (0.76, 0.79, 0.82, 1.0), metallic=0.10, roughness=0.58)
    dark_steel = make_mat("OstDarkSteel", (0.16, 0.20, 0.25, 1.0), metallic=0.72, roughness=0.36)
    spire_white = make_mat("OstSpireWhite", (0.90, 0.92, 0.94, 1.0), metallic=0.55, roughness=0.30)
    spire_red = make_mat("OstSpireRed", (0.86, 0.20, 0.16, 1.0), metallic=0.35, roughness=0.38)
    glass_cyan = make_mat("OstGlass", (0.16, 0.44, 0.56, 1.0), metallic=0.78, roughness=0.14)
    glow_emerald = make_mat("OstEmerald", (0.28, 0.96, 0.58, 1.0), metallic=0.05, roughness=0.18, emission=(0.28, 0.96, 0.58), em_strength=2.5)
    glow_red = make_mat("OstAviationRed", (1.00, 0.18, 0.14, 1.0), metallic=0.0, roughness=0.18, emission=(1.00, 0.18, 0.14), em_strength=3.0)

    # 1. Stepped circular plaza plinth & excursion lobby ring
    add_cyl(parts, "OstPlazaLo", (0.0, 0.0, 0.20), 3.30, 3.15, 0.40, dark_steel, segs=20)
    add_cyl(parts, "OstPlazaAtrium", (0.0, 0.0, 0.72), 2.55, 2.40, 0.68, glass_cyan, segs=20)
    add_cyl(parts, "OstPlazaRimGlow", (0.0, 0.0, 1.08), 2.52, 2.52, 0.09, glow_emerald, segs=20)

    # 2. Iconic 10 flared arched concrete buttress legs merging into conical skirt (Z = 0.35..4.4 m)
    for li in range(10):
        ang = li * (math.tau / 10.0)
        ca, sa = math.cos(ang), math.sin(ang)
        p_foot = (ca * 3.00, sa * 3.00, 0.35)
        p_mid = (ca * 1.92, sa * 1.92, 2.35)
        p_top = (ca * 1.15, sa * 1.15, 4.40)
        add_beam(parts, f"OstLegLo_{li}", p_foot, p_mid, 0.46, 0.62, concrete)
        add_beam(parts, f"OstLegHi_{li}", p_mid, p_top, 0.40, 0.52, concrete)
    # Inner conical concrete core
    add_cyl(parts, "OstSkirtCore", (0.0, 0.0, 2.40), 1.95, 1.22, 4.10, concrete, segs=20)

    # 3. Slender tapering reinforced-concrete main shaft (Z = 4.4..14.8 m)
    add_cyl(parts, "OstMainShaft", (0.0, 0.0, 9.60), 1.24, 0.66, 10.40, concrete, segs=20)

    # Lower observation balcony deck at Z = 8.4 m
    add_cyl(parts, "OstBalconyLo", (0.0, 0.0, 8.40), 1.38, 1.46, 0.34, dark_steel, segs=18)
    add_cyl(parts, "OstBalconyGlow", (0.0, 0.0, 8.42), 1.49, 1.49, 0.10, glow_emerald, segs=18)

    # 4. Iconic "Seventh Heaven" multi-tier observation & restaurant drum (Z = 10.8..13.2 m)
    add_cyl(parts, "OstDrumUnder", (0.0, 0.0, 10.75), 1.05, 1.95, 0.55, dark_steel, segs=20)
    add_cyl(parts, "OstDrumGlass", (0.0, 0.0, 11.75), 2.02, 2.02, 1.45, glass_cyan, segs=20)
    for rz in (11.15, 11.75, 12.35):
        add_cyl(parts, f"OstDrumGlow_{rz}", (0.0, 0.0, rz), 2.06, 2.06, 0.12, glow_emerald, segs=20)
    add_cyl(parts, "OstDrumRoof", (0.0, 0.0, 12.68), 2.08, 1.35, 0.45, dark_steel, segs=20)
    # Upper telemetry ring at Z = 13.8 m
    add_cyl(parts, "OstTopDeck", (0.0, 0.0, 13.85), 1.36, 1.16, 0.52, dark_steel, segs=18)
    add_cyl(parts, "OstTopGlow", (0.0, 0.0, 13.86), 1.40, 1.40, 0.12, glow_emerald, segs=18)

    # 5. Tall red-and-white banded steel TV broadcast antenna needle (Z = 14.8..22.5 m)
    bands = [
        (14.80, 16.40, 0.62, 0.48, spire_red),
        (16.40, 18.00, 0.48, 0.35, spire_white),
        (18.00, 19.60, 0.35, 0.24, spire_red),
        (19.60, 21.20, 0.24, 0.14, spire_white),
        (21.20, 22.40, 0.14, 0.05, spire_red),
    ]
    for bi, (bz0, bz1, r0, r1, bmat) in enumerate(bands):
        add_cyl(parts, f"OstSpireBand_{bi}", (0.0, 0.0, (bz0 + bz1) * 0.5), r0, r1, bz1 - bz0, bmat, segs=12)
        if bi in (1, 3):
            # Broadcast dipole cross-arms
            for ang in (0.0, math.pi * 0.5):
                add_box(parts, f"OstDipole_{bi}_{ang:.1f}", (0.0, 0.0, bz0 + 0.6), (1.35 if bi == 1 else 0.95, 0.09, 0.09), dark_steel, rot=(0.0, 0.0, ang))

    # Crimson aircraft warning beacons along & atop needle
    add_cyl(parts, "OstBeaconMid", (0.0, 0.0, 18.0), 0.39, 0.39, 0.14, glow_red, segs=12)
    add_cyl(parts, "OstBeaconApex", (0.0, 0.0, 22.55), 0.14, 0.04, 0.34, glow_red, segs=10)

    return export_single_mesh(parts, "ostankino_tv_tower.glb", anchor_min_z=True)


# ==============================================================================
# 2. ASK-1 TV CENTER STUDIO (Fits 4x3 plot 9.6 x 7.2 m -> max 8.8 x 6.4 m)
# ==============================================================================
def build_studio():
    clear_scene()
    parts = []
    granite = make_mat("StuGranite", (0.18, 0.21, 0.26, 1.0), metallic=0.22, roughness=0.58)
    panel_white = make_mat("StuFinsWhite", (0.86, 0.89, 0.92, 1.0), metallic=0.25, roughness=0.42)
    dark_steel = make_mat("StuDark", (0.14, 0.17, 0.22, 1.0), metallic=0.68, roughness=0.38)
    glass_curt = make_mat("StuGlass", (0.16, 0.42, 0.60, 1.0), metallic=0.80, roughness=0.12)
    glow_emerald = make_mat("StuEmerald", (0.28, 0.96, 0.58, 1.0), metallic=0.05, roughness=0.18, emission=(0.28, 0.96, 0.58), em_strength=2.4)
    glow_warm = make_mat("StuWarm", (1.00, 0.88, 0.62, 1.0), metallic=0.05, roughness=0.22, emission=(1.00, 0.86, 0.58), em_strength=1.5)

    # Podium terrace + recessed lobby
    add_box(parts, "StuPlinth", (0.0, 0.0, 0.24), (8.80, 6.40, 0.48), granite)
    add_box(parts, "StuLobby", (0.0, 0.0, 0.92), (7.60, 5.20, 0.92), glass_curt)
    # Upper modernist rectangular glass block (Z = 1.38 .. 4.35 m)
    add_box(parts, "StuUpperCore", (0.0, 0.0, 2.86), (8.20, 5.60, 2.95), glass_curt)
    add_box(parts, "StuFloorBelt", (0.0, 0.0, 2.86), (8.32, 5.72, 0.22), glow_warm)
    add_box(parts, "StuRoofSlab", (0.0, 0.0, 4.46), (8.55, 5.95, 0.28), granite)

    # Signature white vertical concrete brise-soleil facade fins along both long facades
    for fx in (-3.6, -2.7, -1.8, -0.9, 0.0, 0.9, 1.8, 2.7, 3.6):
        add_box(parts, f"StuFin_{fx}", (fx, 0.0, 2.86), (0.18, 5.96, 3.10), panel_white)
    # Solid end shear walls
    for sx in (-4.12, 4.12):
        add_box(parts, f"StuEndWall_{sx}", (sx, 0.0, 2.40), (0.36, 5.70, 4.10), panel_white)

    # Cantilevered broadcast studio entrance marquee on front (-Y) & back (+Y)
    for sy in (-1.0, 1.0):
        add_box(parts, f"StuMarquee_{sy}", (0.0, sy * 3.05, 1.52), (4.60, 1.10, 0.20), dark_steel)
        add_box(parts, f"StuMarqGlow_{sy}", (0.0, sy * 3.62, 1.52), (4.50, 0.08, 0.14), glow_emerald)

    # Rooftop uplink dish array + emerald "ОСТАНКИНО / ЭФИР" broadcast sign bar
    add_box(parts, "StuRoofSignFrame", (0.0, 0.0, 5.05), (5.80, 0.65, 0.85), dark_steel)
    add_box(parts, "StuRoofSignGlow", (0.0, 0.0, 5.05), (5.50, 0.72, 0.62), glow_emerald)
    for dx in (-2.4, 2.4):
        add_cyl(parts, f"StuDishPost_{dx}", (dx, 1.4, 4.85), 0.16, 0.12, 0.60, dark_steel, segs=10)
        add_cyl(parts, f"StuDish_{dx}", (dx, 1.4, 5.30), 0.75, 0.12, 0.28, panel_white, rot=(math.radians(48), 0.0, 0.0), segs=16)

    return export_single_mesh(parts, "ostankino_studio.glb", anchor_min_z=True)


# ==============================================================================
# 3. BROADCAST SATELLITE RELAY NODE (Fits 1x1 cell 2.4 x 2.4 m)
# ==============================================================================
def build_relay_dish():
    clear_scene()
    parts = []
    titanium = make_mat("RelTitanium", (0.14, 0.18, 0.23, 1.0), metallic=0.68, roughness=0.36)
    steel = make_mat("RelSteel", (0.56, 0.63, 0.72, 1.0), metallic=0.80, roughness=0.28)
    dish_white = make_mat("RelDish", (0.86, 0.90, 0.94, 1.0), metallic=0.35, roughness=0.26)
    glow_emerald = make_mat("RelEmerald", (0.26, 0.98, 0.60, 1.0), metallic=0.05, roughness=0.18, emission=(0.26, 0.98, 0.60), em_strength=2.8)
    glow_cyan = make_mat("RelCyan", (0.24, 0.88, 1.00, 1.0), metallic=0.05, roughness=0.18, emission=(0.24, 0.88, 1.00), em_strength=2.2)

    # Octagonal armored pad (2.06 x 2.06 m) w/ emerald fiber collar
    add_cyl(parts, "RelPad", (0.0, 0.0, 0.14), 1.03, 0.96, 0.28, titanium, segs=8, smooth=False)
    add_cyl(parts, "RelPadGlow", (0.0, 0.0, 0.29), 0.94, 0.94, 0.06, glow_emerald, segs=8, smooth=False)

    # Equipment cabinet + armored lattice turret pedestal
    add_box(parts, "RelCabinet", (-0.42, 0.35, 0.78), (0.68, 0.62, 0.96), titanium)
    add_box(parts, "RelCabLED", (-0.42, 0.02, 0.90), (0.42, 0.06, 0.44), glow_cyan)
    add_cyl(parts, "RelMastPed", (0.15, -0.10, 0.95), 0.36, 0.24, 1.32, steel, segs=12)
    add_box(parts, "RelYoke", (0.15, -0.10, 1.78), (0.72, 0.38, 0.34), titanium)

    # Large angled parabolic uplink dish pointing skyward (-Y tilt toward camera/sky)
    add_cyl(parts, "RelDishBowl", (0.15, -0.22, 2.22), 0.88, 0.14, 0.36, dish_white, rot=(math.radians(52), 0.0, math.radians(-18)), segs=20)
    add_cyl(parts, "RelDishRim", (0.15, -0.22, 2.22), 0.90, 0.86, 0.06, glow_emerald, rot=(math.radians(52), 0.0, math.radians(-18)), segs=20)
    add_beam(parts, "RelFeedArm", (0.15, -0.22, 2.22), (0.40, -0.82, 2.86), 0.07, 0.07, steel)
    add_cyl(parts, "RelFeedHorn", (0.40, -0.82, 2.86), 0.13, 0.05, 0.22, glow_emerald, rot=(math.radians(52), 0.0, math.radians(-18)), segs=10)

    # Tall holographic signal beacon mast rising to ~4.1 m
    add_cyl(parts, "RelAntMast", (-0.42, 0.35, 2.55), 0.09, 0.04, 2.65, steel, segs=10)
    add_cyl(parts, "RelHoloRingLo", (-0.42, 0.35, 3.25), 0.34, 0.34, 0.06, glow_emerald, segs=16)
    add_cyl(parts, "RelHoloRingHi", (-0.42, 0.35, 3.60), 0.24, 0.24, 0.05, glow_cyan, segs=16)
    add_cyl(parts, "RelApex", (-0.42, 0.35, 4.02), 0.12, 0.03, 0.24, glow_emerald, segs=8)

    return export_single_mesh(parts, "ostankino_relay_dish.glb", anchor_min_z=True)


# ==============================================================================
# 4. HOVERING RKN CYBER MONOLITH (Obsidian-Emerald SEELE Pylon)
# ==============================================================================
def build_rkn_monolith():
    clear_scene()
    parts = []
    obsidian = make_mat("MonObsidian", (0.05, 0.07, 0.09, 1.0), metallic=0.82, roughness=0.22)
    steel_dark = make_mat("MonFrame", (0.16, 0.21, 0.24, 1.0), metallic=0.78, roughness=0.32)
    glow_emerald = make_mat("MonEmerald", (0.30, 1.00, 0.56, 1.0), metallic=0.05, roughness=0.16, emission=(0.30, 1.00, 0.56), em_strength=3.0)

    # Core hovering slab (width 1.45 m, depth 0.56 m, height 4.6 m)
    add_box(parts, "MonCore", (0.0, 0.0, 2.30), (1.42, 0.54, 4.40), obsidian)
    add_box(parts, "MonTrimTop", (0.0, 0.0, 4.55), (1.20, 0.44, 0.28), steel_dark)
    add_box(parts, "MonTrimBot", (0.0, 0.0, 0.18), (1.16, 0.42, 0.32), steel_dark)

    # Floating detached cyber side fins
    for sx in (-1.0, 1.0):
        add_box(parts, f"MonWing_{sx}", (sx * 0.92, 0.0, 2.45), (0.16, 0.34, 3.20), steel_dark)
        add_box(parts, f"MonWingGlow_{sx}", (sx * 0.92, 0.0, 3.10), (0.18, 0.38, 0.28), glow_emerald)

    # Glowing emerald "SEELE / SOUND ONLY" glyph slit bars on front & back faces
    for gz in (1.25, 2.35, 3.45):
        add_box(parts, f"MonGlyph_{gz}", (0.0, 0.0, gz), (1.08, 0.60, 0.20), glow_emerald)
    # Central vertical RKN sensor eye
    add_box(parts, "MonEye", (0.0, 0.0, 3.92), (0.28, 0.62, 0.52), glow_emerald)

    return export_single_mesh(parts, "ostankino_rkn_monolith.glb", anchor_min_z=True)


# ==============================================================================
# 5. EEVEE RENDER PREVIEW
# ==============================================================================
def render_preview():
    clear_scene()
    glbs = [
        ("ostankino_tv_tower.glb", (0.0, 3.0, 0.0), 0.2),
        ("ostankino_studio.glb", (-10.5, 2.0, 0.0), 0.15),
        ("ostankino_relay_dish.glb", (-6.0, -7.0, 0.0), 0.35),
        ("ostankino_rkn_monolith.glb", (8.5, 0.0, 4.5), -0.30),
    ]
    for fn, loc, rot_z in glbs:
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, fn))
        root = bpy.context.selected_objects[0]
        root.location = loc
        root.rotation_euler = (0.0, 0.0, rot_z)

    ground_mat = make_mat("PrevNight", (0.08, 0.11, 0.14, 1.0), metallic=0.15, roughness=0.78)
    bpy.ops.mesh.primitive_plane_add(size=90.0, location=(0.0, 0.0, -0.02))
    g = bpy.context.active_object
    g.data.materials.append(ground_mat)

    world = bpy.data.worlds.new("StormOstankino")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.07, 0.12, 0.20, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    bpy.ops.object.light_add(type="SUN", location=(14.0, -18.0, 28.0))
    sun = bpy.context.active_object
    sun.data.energy = 2.6
    sun.data.color = (0.78, 0.90, 1.0)
    sun.rotation_euler = (math.radians(46.0), math.radians(-18.0), math.radians(24.0))

    bpy.ops.object.camera_add(location=(-1.0, -34.0, 16.5))
    cam = bpy.context.active_object
    direction = Vector((-1.0, 0.0, 7.2)) - cam.location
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
    build_tv_tower()
    build_studio()
    build_relay_dish()
    build_rkn_monolith()
    render_preview()


if __name__ == "__main__":
    main()
