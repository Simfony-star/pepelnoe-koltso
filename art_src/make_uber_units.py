"""Build articulated high-detail Blender 5.3 GLB models for both Uber-Units:
- eva_mech.glb    (Syndicate EVA-015 cyber-courier mech, biped hierarchy)
- mammoth_zhek.glb (Order Mammoth-ZHEK twin-barrel siege tank + spinning spiral drill)
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba, metallic: float = 0.38, roughness: float = 0.38, emission=None, em_strength: float = 2.4):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = em_strength
    return mat


def _new_obj_from_bm(name: str, bm, mat):
    me = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel: float = 0.018):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    obj.rotation_euler = rot
    if bevel > 0.0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel
        mod.segments = 2
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = True
    parts.append(obj)
    return obj


def add_cyl(parts: list, name: str, loc, r1: float, r2: float, depth: float, mat, rot=(0.0, 0.0, 0.0), segs: int = 16):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = True
    parts.append(obj)
    return obj


def add_sphere(parts: list, name: str, loc, scale, mat, rot=(0.0, 0.0, 0.0), segs: int = 16, rings: int = 10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = True
    parts.append(obj)
    return obj


def join_at_pivot(name: str, parts: list, pivot_world: Vector):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    me = joined.data
    for v in me.vertices:
        v.co -= pivot_world
    me.update()
    joined.location = (pivot_world.x, pivot_world.y, pivot_world.z)
    joined.rotation_euler = (0.0, 0.0, 0.0)
    joined.scale = (1.0, 1.0, 1.0)
    return joined


def parent_keep_world(child, parent):
    bpy.context.view_layer.update()
    world_pos = child.matrix_world.translation.copy()
    parent_pos = parent.matrix_world.translation.copy()
    child.parent = parent
    child.matrix_parent_inverse = Matrix.Identity(4)
    child.location = world_pos - parent_pos


def build_eva_mech():
    clear_scene()
    sea = make_mat("Sea", (0.08, 0.34, 0.30, 1.0), metallic=0.48, roughness=0.36)
    mint = make_mat("Mint", (0.14, 0.72, 0.56, 1.0), metallic=0.44, roughness=0.30)
    foam = make_mat("Foam", (0.62, 0.90, 0.80, 1.0), metallic=0.35, roughness=0.32)
    steel = make_mat("Steel", (0.20, 0.25, 0.29, 1.0), metallic=0.76, roughness=0.32)
    tire = make_mat("Tire", (0.12, 0.14, 0.16, 1.0), metallic=0.22, roughness=0.66)
    alloy = make_mat("Alloy", (0.58, 0.65, 0.68, 1.0), metallic=0.82, roughness=0.26)
    glow = make_mat("PK_GlowCyan", (0.12, 0.95, 0.78, 1.0), metallic=0.10, roughness=0.18, emission=(0.12, 0.95, 0.78), em_strength=2.6)
    courier = make_mat("CourierPack", (0.94, 0.74, 0.14, 1.0), metallic=0.15, roughness=0.45, emission=(0.94, 0.68, 0.10), em_strength=0.35)

    hip_z = 1.46
    knee_z = 0.88
    neck_z = 2.26
    sh_z = 1.92
    hip_x = 0.42

    # 1. Pelvis (at z=1.46)
    p_parts = []
    add_box(p_parts, "PelvisCore", (0.0, 0.0, hip_z + 0.02), (0.86, 0.48, 0.24), steel, bevel=0.03)
    add_box(p_parts, "PelvisFront", (0.0, -0.22, hip_z + 0.03), (0.54, 0.14, 0.22), sea, bevel=0.025)
    add_box(p_parts, "PelvisTrim", (0.0, -0.27, hip_z + 0.09), (0.34, 0.06, 0.08), mint, bevel=0.012)
    for sx in (-1, 1):
        add_box(p_parts, f"HipSkirt_{sx}", (sx * 0.44, 0.0, hip_z - 0.02), (0.16, 0.44, 0.22), mint, rot=(0.0, sx * -0.18, 0.0), bevel=0.02)
    pelvis = join_at_pivot("Pelvis", p_parts, Vector((0.0, 0.0, hip_z)))

    # 2. Legs & Shins (Blender -Y is forward)
    legs = {}
    for side, suffix in [(1, "L"), (-1, "R")]:
        sx = side * hip_x
        t_parts = []
        add_sphere(t_parts, f"HipJoint_{suffix}", (sx, 0.0, hip_z), (0.15, 0.15, 0.14), steel)
        add_cyl(t_parts, f"ThighCore_{suffix}", (sx, 0.0, (hip_z + knee_z) * 0.5), 0.14, 0.17, hip_z - knee_z + 0.04, sea, segs=14)
        add_box(t_parts, f"ThighPlate_{suffix}", (sx, -0.12, (hip_z + knee_z) * 0.5 + 0.02), (0.26, 0.14, 0.44), mint, rot=(0.08, 0.0, 0.0), bevel=0.025)
        add_box(t_parts, f"ThighFin_{suffix}", (sx + side * 0.15, 0.02, hip_z - 0.22), (0.06, 0.22, 0.30), foam, bevel=0.012)
        add_box(t_parts, f"KneeGuard_{suffix}", (sx, -0.18, knee_z + 0.04), (0.28, 0.16, 0.22), alloy, rot=(0.24, 0.0, 0.0), bevel=0.022)
        add_box(t_parts, f"KneeSlit_{suffix}", (sx, -0.25, knee_z + 0.05), (0.14, 0.04, 0.05), glow, bevel=0.008)
        leg_obj = join_at_pivot(f"Leg{suffix}", t_parts, Vector((sx, 0.0, hip_z)))

        s_parts = []
        add_sphere(s_parts, f"KneeBall_{suffix}", (sx, 0.02, knee_z), (0.13, 0.14, 0.13), steel)
        add_cyl(s_parts, f"ShinCyl_{suffix}", (sx, 0.02, (knee_z + 0.22) * 0.5), 0.12, 0.15, knee_z - 0.18, steel, segs=14)
        add_box(s_parts, f"ShinArmor_{suffix}", (sx, -0.10, 0.54), (0.27, 0.18, 0.52), sea, rot=(-0.05, 0.0, 0.0), bevel=0.025)
        add_box(s_parts, f"ShinStripe_{suffix}", (sx, -0.19, 0.56), (0.10, 0.04, 0.38), mint, bevel=0.01)
        add_box(s_parts, f"CalfThruster_{suffix}", (sx, 0.16, 0.62), (0.20, 0.16, 0.24), alloy, rot=(-0.25, 0.0, 0.0), bevel=0.018)
        # Grounded armored mech boots (z=0.00 bottom flush)
        add_box(s_parts, f"FootSole_{suffix}", (sx, -0.10, 0.055), (0.34, 0.62, 0.11), tire, bevel=0.02)
        add_box(s_parts, f"FootBridge_{suffix}", (sx, -0.12, 0.13), (0.30, 0.44, 0.12), sea, rot=(0.14, 0.0, 0.0), bevel=0.02)
        add_box(s_parts, f"HeelSpur_{suffix}", (sx, 0.19, 0.08), (0.26, 0.16, 0.14), steel, bevel=0.016)
        shin_obj = join_at_pivot(f"Shin{suffix}", s_parts, Vector((sx, 0.0, knee_z)))
        legs[suffix] = (leg_obj, shin_obj, sx)

    # 3. Torso + EVA Pylons + Thermal Courier Reactor Pack (pivot at hip_z)
    t_parts = []
    add_cyl(t_parts, "WaistCyl", (0.0, 0.0, hip_z + 0.22), 0.28, 0.34, 0.32, steel, segs=16)
    for sx in (-1, 1):
        add_cyl(t_parts, f"WaistPiston_{sx}", (sx * 0.26, -0.06, hip_z + 0.22), 0.05, 0.05, 0.26, alloy, segs=10)
    add_box(t_parts, "ChestCore", (0.0, 0.0, 1.94), (0.88, 0.56, 0.58), sea, bevel=0.045)
    add_box(t_parts, "ChestArmorL", (0.22, -0.24, 1.96), (0.36, 0.16, 0.38), mint, rot=(0.08, 0.16, 0.0), bevel=0.025)
    add_box(t_parts, "ChestArmorR", (-0.22, -0.24, 1.96), (0.36, 0.16, 0.38), mint, rot=(0.08, -0.16, 0.0), bevel=0.025)
    add_box(t_parts, "CollarPlate", (0.0, -0.12, 2.22), (0.60, 0.40, 0.12), foam, bevel=0.02)
    add_cyl(t_parts, "S2CoreBezel", (0.0, -0.31, 1.95), 0.16, 0.16, 0.08, alloy, rot=(math.pi * 0.5, 0.0, 0.0), segs=18)
    add_sphere(t_parts, "S2Core", (0.0, -0.34, 1.95), (0.12, 0.06, 0.12), glow)
    # Iconic courier thermal reactor backpack
    add_box(t_parts, "CourierPackBody", (0.0, 0.42, 1.98), (0.70, 0.38, 0.66), mint, bevel=0.035)
    add_box(t_parts, "CourierLid", (0.0, 0.42, 2.33), (0.74, 0.42, 0.10), sea, bevel=0.02)
    add_box(t_parts, "CourierReflector", (0.0, 0.62, 2.02), (0.48, 0.05, 0.30), courier, bevel=0.01)
    add_box(t_parts, "PackGlowBar", (0.0, 0.63, 1.76), (0.44, 0.05, 0.08), glow, bevel=0.01)
    # Signature EVA shoulder restraint pylons + fin tips
    for sx in (-1, 1):
        add_box(t_parts, f"PylonBase_{sx}", (sx * 0.62, 0.04, 2.40), (0.22, 0.40, 0.92), mint, rot=(0.0, sx * 0.14, 0.0), bevel=0.024)
        add_box(t_parts, f"PylonTrim_{sx}", (sx * 0.69, 0.04, 2.86), (0.18, 0.36, 0.16), foam, rot=(0.0, sx * 0.14, 0.0), bevel=0.018)
        add_box(t_parts, f"PylonVent_{sx}", (sx * 0.66, -0.15, 2.46), (0.10, 0.05, 0.36), glow, rot=(0.0, sx * 0.14, 0.0), bevel=0.008)
    torso = join_at_pivot("Torso", t_parts, Vector((0.0, 0.0, hip_z)))

    # 4. Head (pivoted at neck_z = 2.26)
    h_parts = []
    add_cyl(h_parts, "NeckCol", (0.0, 0.0, neck_z + 0.05), 0.11, 0.13, 0.14, steel, segs=12)
    add_box(h_parts, "HelmetMain", (0.0, -0.02, neck_z + 0.22), (0.36, 0.46, 0.34), mint, rot=(0.08, 0.0, 0.0), bevel=0.045)
    add_box(h_parts, "HelmetCheekL", (0.15, -0.10, neck_z + 0.16), (0.12, 0.28, 0.20), sea, rot=(0.0, 0.20, 0.0), bevel=0.02)
    add_box(h_parts, "HelmetCheekR", (-0.15, -0.10, neck_z + 0.16), (0.12, 0.28, 0.20), sea, rot=(0.0, -0.20, 0.0), bevel=0.02)
    add_box(h_parts, "HeadVisor", (0.0, -0.24, neck_z + 0.22), (0.30, 0.07, 0.09), glow, bevel=0.012)
    add_box(h_parts, "EvaHorn", (0.0, -0.22, neck_z + 0.47), (0.07, 0.14, 0.34), foam, rot=(0.38, 0.0, 0.0), bevel=0.012)
    add_box(h_parts, "HeadCrest", (0.0, 0.06, neck_z + 0.40), (0.10, 0.34, 0.10), sea, bevel=0.015)
    head = join_at_pivot("Head", h_parts, Vector((0.0, 0.0, neck_z)))

    # 5. Arms + Forearm Plasma Rail-Cannons (pivoted at shoulders)
    arms = []
    for side, suffix in [(1, "L"), (-1, "R")]:
        sx = side * 0.62
        a_parts = []
        add_sphere(a_parts, f"ShoulderBall_{suffix}", (sx * 0.90, 0.0, sh_z), (0.15, 0.15, 0.15), steel)
        add_box(a_parts, f"ShoulderPad_{suffix}", (sx * 1.02, 0.0, sh_z + 0.04), (0.22, 0.32, 0.26), mint, bevel=0.025)
        add_cyl(a_parts, f"UpperArm_{suffix}", (sx * 1.06, -0.04, sh_z - 0.24), 0.10, 0.11, 0.42, sea, rot=(-0.22, 0.0, 0.0), segs=12)
        add_box(a_parts, f"ElbowGuard_{suffix}", (sx * 1.08, -0.08, sh_z - 0.46), (0.20, 0.22, 0.18), alloy, bevel=0.02)
        # Forearm plasma railgun pointing forward (-Y)
        add_box(a_parts, f"RailBody_{suffix}", (sx * 1.10, -0.44, sh_z - 0.48), (0.24, 0.84, 0.24), steel, bevel=0.025)
        add_box(a_parts, f"RailShield_{suffix}", (sx * 1.18, -0.42, sh_z - 0.47), (0.08, 0.72, 0.26), mint, bevel=0.016)
        add_box(a_parts, f"RailGlow_{suffix}", (sx * 1.10, -0.78, sh_z - 0.46), (0.12, 0.46, 0.11), glow, bevel=0.012)
        add_cyl(a_parts, f"RailMuzzle_{suffix}", (sx * 1.10, -0.94, sh_z - 0.47), 0.06, 0.07, 0.24, alloy, rot=(math.pi * 0.5, 0.0, 0.0), segs=10)
        arm_obj = join_at_pivot(f"Arm{suffix}", a_parts, Vector((sx, 0.0, sh_z)))
        arms.append(arm_obj)

    # Wire hierarchy
    parent_keep_world(torso, pelvis)
    parent_keep_world(head, torso)
    for a in arms:
        parent_keep_world(a, torso)
    for leg_obj, shin_obj, _ in legs.values():
        parent_keep_world(leg_obj, pelvis)
        parent_keep_world(shin_obj, leg_obj)

    bpy.context.view_layer.update()
    z_min = min((o.matrix_world @ v.co).z for o in bpy.context.scene.objects if o.type == "MESH" for v in o.data.vertices)
    z_max = max((o.matrix_world @ v.co).z for o in bpy.context.scene.objects if o.type == "MESH" for v in o.data.vertices)
    print(f"EVA_MECH_OK z=[{z_min:.3f}, {z_max:.3f}] nodes={[o.name for o in bpy.context.scene.objects]}")
    assert -0.02 <= z_min <= 0.02, f"EVA boots not grounded: {z_min}"

    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "eva_mech.glb"),
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=False,
    )


def build_mammoth_zhek():
    clear_scene()
    oxide = make_mat("Oxide", (0.36, 0.20, 0.16, 1.0), metallic=0.45, roughness=0.42)
    saffron = make_mat("Saffron", (0.90, 0.49, 0.12, 1.0), metallic=0.42, roughness=0.34)
    ration = make_mat("Ration", (0.94, 0.72, 0.34, 1.0), metallic=0.38, roughness=0.36)
    steel = make_mat("Steel", (0.22, 0.27, 0.30, 1.0), metallic=0.78, roughness=0.32)
    tire = make_mat("Tire", (0.12, 0.14, 0.15, 1.0), metallic=0.22, roughness=0.72)
    brass = make_mat("Brass", (0.78, 0.56, 0.24, 1.0), metallic=0.86, roughness=0.26)
    alloy = make_mat("Alloy", (0.62, 0.68, 0.70, 1.0), metallic=0.84, roughness=0.26)
    glow = make_mat("PK_GlowAmber", (0.98, 0.46, 0.12, 1.0), metallic=0.10, roughness=0.20, emission=(0.98, 0.46, 0.12), em_strength=2.6)

    # 1. Hull with 4 massive armored quad-tread pods, sloped front armor & brass ZHEK exhaust pipes
    h_parts = []
    add_box(h_parts, "HullCore", (0.0, 0.04, 0.62), (1.68, 2.38, 0.54), oxide, bevel=0.04)
    add_box(h_parts, "HullDeck", (0.0, 0.10, 0.90), (1.44, 2.02, 0.12), steel, bevel=0.025)
    add_box(h_parts, "FrontGlacis", (0.0, -0.96, 0.78), (1.52, 0.66, 0.28), saffron, rot=(0.28, 0.0, 0.0), bevel=0.03)
    add_box(h_parts, "BumperRam", (0.0, -1.24, 0.42), (1.66, 0.24, 0.32), steel, bevel=0.025)
    for sx in (-1, 1):
        # Headlamps facing -Y
        add_box(h_parts, f"Lamp_{sx}", (sx * 0.78, -1.25, 0.74), (0.22, 0.10, 0.14), glow, bevel=0.014)
        # Rear exhaust stacks + brass ZHEK pressure tanks
        add_cyl(h_parts, f"Exhaust_{sx}", (sx * 0.54, 1.16, 0.88), 0.11, 0.13, 0.58, steel, rot=(-0.22, 0.0, 0.0), segs=12)
        add_cyl(h_parts, f"BrassTank_{sx}", (sx * 0.64, 0.78, 0.86), 0.13, 0.13, 0.62, brass, rot=(math.pi * 0.5, 0.0, 0.0), segs=12)
        # Quad tread sponsons (front & rear per side)
        for ty in (-0.72, 0.68):
            tx = sx * 0.92
            add_box(h_parts, f"TreadLoop_{sx}_{ty}", (tx, ty, 0.31), (0.48, 1.10, 0.58), tire, bevel=0.08)
            add_box(h_parts, f"Skirt_{sx}_{ty}", (tx, ty, 0.66), (0.54, 1.14, 0.14), saffron, bevel=0.024)
            add_box(h_parts, f"FenderTrim_{sx}_{ty}", (tx, ty, 0.75), (0.44, 0.96, 0.06), ration, bevel=0.012)
            for wi in (-0.34, 0.0, 0.34):
                add_cyl(h_parts, f"RoadWheel_{sx}_{ty}_{wi}", (tx + sx * 0.22, ty + wi, 0.24), 0.16, 0.16, 0.10, alloy, rot=(0.0, math.pi * 0.5, 0.0), segs=12)
    add_cyl(h_parts, "TurretRing", (0.0, 0.18, 0.98), 0.78, 0.84, 0.16, steel, segs=24)
    hull = join_at_pivot("Hull", h_parts, Vector((0.0, 0.0, 0.0)))

    # 2. Front SpiralDrill perforator (pivoted at (0, -1.26, 0.58), tip pointing -Y)
    d_parts = []
    drill_pivot = Vector((0.0, -1.26, 0.58))
    add_cyl(d_parts, "DrillMount", (0.0, -1.26, 0.58), 0.40, 0.38, 0.14, steel, rot=(math.pi * 0.5, 0.0, 0.0), segs=16)
    add_cyl(d_parts, "DrillCone1", (0.0, -1.46, 0.58), 0.24, 0.38, 0.30, brass, rot=(math.pi * 0.5, 0.0, 0.0), segs=16)
    add_cyl(d_parts, "DrillCone2", (0.0, -1.72, 0.58), 0.10, 0.24, 0.28, ration, rot=(math.pi * 0.5, 0.0, 0.0), segs=16)
    add_cyl(d_parts, "DrillTip", (0.0, -1.94, 0.58), 0.01, 0.10, 0.20, brass, rot=(math.pi * 0.5, 0.0, 0.0), segs=12)
    # 4 offset helical drill blades so spinning around Y (Godot Z) is clearly readable
    for bi in range(4):
        ang = bi * math.pi * 0.5
        for st in range(3):
            y_pos = -1.36 - st * 0.19
            rad = 0.33 - st * 0.085
            a_st = ang + st * 0.55
            bx = math.cos(a_st) * rad
            bz = 0.58 + math.sin(a_st) * rad
            add_box(d_parts, f"Flute_{bi}_{st}", (bx, y_pos, bz), (0.08, 0.18, 0.08), glow if st == 2 else alloy, rot=(0.25, a_st, 0.35), bevel=0.01)
    drill = join_at_pivot("SpiralDrill", d_parts, drill_pivot)

    # 3. Fortress Turret + Rocket Pods + Beacon (pivoted at (0, 0.18, 1.05))
    t_parts = []
    turret_pivot = Vector((0.0, 0.18, 1.05))
    add_box(t_parts, "TurretBase", (0.0, 0.18, 1.24), (1.38, 1.34, 0.42), saffron, bevel=0.055)
    add_box(t_parts, "TurretCheek", (0.0, -0.34, 1.26), (1.16, 0.42, 0.36), oxide, rot=(0.22, 0.0, 0.0), bevel=0.03)
    add_box(t_parts, "TurretBustle", (0.0, 0.86, 1.28), (1.08, 0.38, 0.34), oxide, bevel=0.03)
    add_cyl(t_parts, "Cupola", (-0.34, 0.28, 1.54), 0.26, 0.22, 0.20, ration, segs=14)
    add_box(t_parts, "HatchLid", (0.28, 0.26, 1.50), (0.34, 0.34, 0.10), steel, bevel=0.02)
    add_sphere(t_parts, "TurretBeacon", (0.36, 0.72, 1.50), (0.09, 0.09, 0.11), glow)
    for sx in (-1, 1):
        # Mantlet armor block
        add_box(t_parts, f"Mantlet_{sx}", (sx * 0.30, -0.48, 1.36), (0.34, 0.26, 0.28), steel, bevel=0.025)
        # 4-tube side rocket pod
        add_box(t_parts, f"Pod_{sx}", (sx * 0.88, 0.24, 1.34), (0.38, 0.76, 0.42), oxide, bevel=0.025)
        for rx_off in (-0.09, 0.09):
            for rz_off in (-0.09, 0.09):
                add_cyl(t_parts, f"Tube_{sx}_{rx_off}_{rz_off}", (sx * 0.88 + rx_off, -0.14, 1.34 + rz_off), 0.06, 0.06, 0.12, glow, rot=(math.pi * 0.5, 0.0, 0.0), segs=10)
    turret = join_at_pivot("Turret", t_parts, turret_pivot)

    # 4. Twin 152mm Siege Cannons (BarrelL & BarrelR children of Turret)
    barrels = []
    for side, suffix in [(1, "L"), (-1, "R")]:
        bx = side * 0.30
        bpiv = Vector((bx, -0.45, 1.38))
        b_parts = []
        add_cyl(b_parts, f"Sleeve_{suffix}", (bx, -0.68, 1.38), 0.13, 0.14, 0.52, steel, rot=(math.pi * 0.5, 0.0, 0.0), segs=14)
        add_cyl(b_parts, f"Tube_{suffix}", (bx, -1.24, 1.38), 0.095, 0.105, 0.78, alloy, rot=(math.pi * 0.5, 0.0, 0.0), segs=14)
        add_cyl(b_parts, f"Fume_{suffix}", (bx, -1.16, 1.38), 0.13, 0.13, 0.22, brass, rot=(math.pi * 0.5, 0.0, 0.0), segs=14)
        add_box(b_parts, f"MuzzleBrake_{suffix}", (bx, -1.68, 1.38), (0.24, 0.24, 0.22), steel, bevel=0.022)
        b_obj = join_at_pivot(f"Barrel{suffix}", b_parts, bpiv)
        barrels.append(b_obj)

    parent_keep_world(drill, hull)
    parent_keep_world(turret, hull)
    for b_obj in barrels:
        parent_keep_world(b_obj, turret)

    bpy.context.view_layer.update()
    z_min = min((o.matrix_world @ v.co).z for o in bpy.context.scene.objects if o.type == "MESH" for v in o.data.vertices)
    z_max = max((o.matrix_world @ v.co).z for o in bpy.context.scene.objects if o.type == "MESH" for v in o.data.vertices)
    print(f"MAMMOTH_ZHEK_OK z=[{z_min:.3f}, {z_max:.3f}] nodes={[o.name for o in bpy.context.scene.objects]}")
    assert -0.02 <= z_min <= 0.05, f"Mammoth treads not grounded: {z_min}"

    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "mammoth_zhek.glb"),
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=False,
    )


def main():
    build_eva_mech()
    build_mammoth_zhek()


if __name__ == "__main__":
    main()
