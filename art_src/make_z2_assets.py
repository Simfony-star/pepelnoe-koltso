"""Build bespoke Blender 5.3 GLB assets for Mission Z2 solo spec-op:
- alisa_hero.glb      (Hero Commando: Alisa "Cyber-Tsundere" with router backpack, copper twin-tails, cyber visor & EMP carbine)
- scientist_vault.glb (Fallen scientist beside cracked server rack clutching glowing encrypted EVA-015 flash drive)
"""

import math
import os
import bpy
from mathutils import Matrix, Vector

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba, metallic: float = 0.35, roughness: float = 0.42, emission=None, em_strength: float = 2.4):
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


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel: float = 0.012):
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


def add_cyl(parts: list, name: str, loc, r1: float, r2: float, depth: float, mat, rot=(0.0, 0.0, 0.0), segs: int = 14):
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


def build_alisa_hero():
    clear_scene()
    # Note: Blender -Y is forward (+Z in Godot), +Y is back, +Z is up.
    navy = make_mat("Sea", (0.08, 0.14, 0.24, 1.0), metallic=0.28, roughness=0.52)
    jacket = make_mat("Mint", (0.12, 0.22, 0.30, 1.0), metallic=0.32, roughness=0.45)
    trim = make_mat("Foam", (0.28, 0.88, 0.82, 1.0), metallic=0.25, roughness=0.34)
    skin = make_mat("Skin", (0.94, 0.78, 0.68, 1.0), metallic=0.04, roughness=0.62)
    hair = make_mat("HairCopper", (0.86, 0.33, 0.14, 1.0), metallic=0.14, roughness=0.46)
    tire = make_mat("Tire", (0.10, 0.11, 0.13, 1.0), metallic=0.20, roughness=0.68)
    steel = make_mat("Steel", (0.22, 0.27, 0.32, 1.0), metallic=0.76, roughness=0.30)
    glow_cyan = make_mat("PK_GlowCyan", (0.24, 0.96, 0.90, 1.0), metallic=0.10, roughness=0.18, emission=(0.24, 0.96, 0.90), em_strength=2.8)
    glow_gold = make_mat("PK_GlowGold", (1.00, 0.82, 0.28, 1.0), metallic=0.10, roughness=0.22, emission=(1.00, 0.82, 0.28), em_strength=2.2)

    hip_z = 0.60
    knee_z = 0.32
    torso_z = 0.68
    neck_z = 1.04

    # 1. Pelvis
    p_parts = []
    add_box(p_parts, "PelvisCore", (0.0, 0.0, hip_z), (0.32, 0.22, 0.13), navy, bevel=0.015)
    add_box(p_parts, "BeltStrap", (0.0, 0.0, hip_z + 0.05), (0.34, 0.24, 0.06), tire, bevel=0.01)
    add_box(p_parts, "BeltBuckle", (0.0, -0.125, hip_z + 0.05), (0.10, 0.03, 0.055), glow_cyan, bevel=0.006)
    pelvis = join_at_pivot("Pelvis", p_parts, Vector((0.0, 0.0, hip_z)))

    # 2. Articulated Legs & Shins
    legs = {}
    shins = {}
    for side, suffix in [(1, "L"), (-1, "R")]:
        sx = side * 0.105
        t_parts = []
        add_cyl(t_parts, f"Thigh_{suffix}", (sx, 0.0, (hip_z + knee_z) * 0.5), 0.075, 0.088, hip_z - knee_z + 0.02, navy, segs=12)
        add_box(t_parts, f"ThighPouch_{suffix}", (sx + side * 0.085, 0.0, hip_z - 0.12), (0.045, 0.10, 0.11), trim, bevel=0.008)
        add_box(t_parts, f"KneePad_{suffix}", (sx, -0.075, knee_z), (0.11, 0.05, 0.10), steel, bevel=0.012)
        legs[suffix] = join_at_pivot(f"Leg{suffix}", t_parts, Vector((sx, 0.0, hip_z)))

        s_parts = []
        add_cyl(s_parts, f"Shin_{suffix}", (sx, 0.0, knee_z * 0.54), 0.068, 0.074, knee_z - 0.04, navy, segs=12)
        add_box(s_parts, f"Boot_{suffix}", (sx, -0.04, 0.065), (0.125, 0.24, 0.13), tire, bevel=0.016)
        add_box(s_parts, f"BootTrim_{suffix}", (sx, -0.04, 0.125), (0.13, 0.19, 0.025), glow_cyan, bevel=0.005)
        shins[suffix] = join_at_pivot(f"Shin{suffix}", s_parts, Vector((sx, 0.0, knee_z)))

    # 3. Torso + Tactical Cropped Jacket + Cyber-Router Backpack (at +Y)
    tr_parts = []
    add_box(tr_parts, "TorsoCore", (0.0, 0.0, torso_z + 0.17), (0.34, 0.23, 0.34), jacket, bevel=0.022)
    add_box(tr_parts, "JacketCollar", (0.0, 0.0, torso_z + 0.33), (0.30, 0.22, 0.07), trim, bevel=0.012)
    add_box(tr_parts, "ChestStripe", (0.0, -0.118, torso_z + 0.21), (0.24, 0.025, 0.12), trim, bevel=0.008)
    add_box(tr_parts, "RouterCoreBadge", (0.0, -0.132, torso_z + 0.22), (0.08, 0.02, 0.08), glow_cyan, bevel=0.005)
    # Cyber-router backpack with dual glowing Wi-Fi / EMP antennae
    add_box(tr_parts, "RouterPack", (0.0, 0.17, torso_z + 0.19), (0.28, 0.14, 0.28), steel, bevel=0.015)
    add_box(tr_parts, "RouterLED", (0.0, 0.242, torso_z + 0.20), (0.20, 0.02, 0.06), glow_cyan, bevel=0.004)
    for ax in (-0.095, 0.095):
        add_cyl(tr_parts, f"Antenna_{ax}", (ax, 0.19, torso_z + 0.42), 0.014, 0.020, 0.24, steel, rot=(-0.15, 0.0, 0.0), segs=8)
        add_sphere(tr_parts, f"AntTip_{ax}", (ax, 0.21, torso_z + 0.54), (0.028, 0.028, 0.028), glow_cyan, segs=10, rings=6)
    torso = join_at_pivot("Torso", tr_parts, Vector((0.0, 0.0, torso_z)))

    # 4. Head + Copper Bob & Twin Ponytails + Glowing Cyber-Visor
    hd_parts = []
    add_sphere(hd_parts, "Skull", (0.0, 0.0, neck_z + 0.15), (0.145, 0.15, 0.155), skin, segs=16, rings=10)
    add_sphere(hd_parts, "HairCap", (0.0, 0.025, neck_z + 0.19), (0.165, 0.165, 0.15), hair, segs=16, rings=10)
    add_box(hd_parts, "HairBangs", (0.0, -0.125, neck_z + 0.22), (0.24, 0.08, 0.10), hair, rot=(0.25, 0.0, 0.0), bevel=0.014)
    for sx in (-1, 1):
        add_cyl(hd_parts, f"TwinTail_{sx}", (sx * 0.19, 0.08, neck_z + 0.09), 0.042, 0.065, 0.26, hair, rot=(0.32, 0.0, sx * 0.25), segs=10)
        add_box(hd_parts, f"HeadsetEar_{sx}", (sx * 0.155, 0.0, neck_z + 0.16), (0.04, 0.09, 0.09), glow_cyan, bevel=0.008)
    add_box(hd_parts, "CyberVisor", (0.0, -0.142, neck_z + 0.155), (0.23, 0.05, 0.075), glow_cyan, bevel=0.01)
    head = join_at_pivot("Head", hd_parts, Vector((0.0, 0.0, neck_z)))

    # 5. Arms & Glowing EMP Carbine (ArmR points -Y = Godot +Z)
    al_parts = []
    add_cyl(al_parts, "ArmLUpper", (0.23, -0.02, torso_z + 0.19), 0.055, 0.062, 0.24, jacket, rot=(0.45, 0.0, 0.0), segs=10)
    add_sphere(al_parts, "HandL", (0.22, -0.10, torso_z + 0.08), (0.055, 0.055, 0.055), skin, segs=10, rings=6)
    arm_l = join_at_pivot("ArmL", al_parts, Vector((0.23, 0.0, torso_z + 0.29)))

    ar_parts = []
    add_cyl(ar_parts, "ArmRUpper", (-0.23, -0.06, torso_z + 0.20), 0.055, 0.062, 0.24, jacket, rot=(1.05, 0.0, 0.0), segs=10)
    add_sphere(ar_parts, "HandR", (-0.21, -0.22, torso_z + 0.14), (0.055, 0.055, 0.055), skin, segs=10, rings=6)
    # Compact glowing cyan EMP rail-carbine
    add_box(ar_parts, "CarbineBody", (-0.20, -0.34, torso_z + 0.16), (0.08, 0.42, 0.12), steel, bevel=0.01)
    add_box(ar_parts, "CarbineCoil", (-0.20, -0.45, torso_z + 0.18), (0.09, 0.24, 0.055), glow_cyan, bevel=0.008)
    add_cyl(ar_parts, "CarbineMuzzle", (-0.20, -0.59, torso_z + 0.17), 0.032, 0.038, 0.12, glow_gold, rot=(math.pi * 0.5, 0.0, 0.0), segs=10)
    arm_r = join_at_pivot("ArmR", ar_parts, Vector((-0.23, 0.0, torso_z + 0.29)))

    for suff in ("L", "R"):
        parent_keep_world(shins[suff], legs[suff])
        parent_keep_world(legs[suff], pelvis)
    parent_keep_world(torso, pelvis)
    parent_keep_world(head, torso)
    parent_keep_world(arm_l, torso)
    parent_keep_world(arm_r, torso)

    bpy.context.view_layer.update()
    z_min = min((o.matrix_world @ v.co).z for o in bpy.context.scene.objects if o.type == "MESH" for v in o.data.vertices)
    z_max = max((o.matrix_world @ v.co).z for o in bpy.context.scene.objects if o.type == "MESH" for v in o.data.vertices)
    print(f"ALISA_HERO_OK z=[{z_min:.3f}, {z_max:.3f}] nodes={[o.name for o in bpy.context.scene.objects]}")
    assert -0.02 <= z_min <= 0.04, f"Alisa feet not grounded: {z_min}"

    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "alisa_hero.glb"),
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=False,
    )


def build_scientist_vault():
    clear_scene()
    steel = make_mat("VaultSteel", (0.18, 0.22, 0.27, 1.0), metallic=0.72, roughness=0.35)
    rack = make_mat("ServerRack", (0.11, 0.14, 0.18, 1.0), metallic=0.62, roughness=0.40)
    coat = make_mat("LabCoat", (0.88, 0.90, 0.92, 1.0), metallic=0.05, roughness=0.68)
    pants = make_mat("DarkPants", (0.15, 0.17, 0.21, 1.0), metallic=0.08, roughness=0.72)
    skin = make_mat("Skin", (0.86, 0.72, 0.62, 1.0), metallic=0.04, roughness=0.66)
    paper = make_mat("BlueprintPaper", (0.92, 0.95, 0.98, 1.0), metallic=0.02, roughness=0.78)
    glow_cyan = make_mat("PK_GlowCyan", (0.22, 0.94, 0.92, 1.0), metallic=0.10, roughness=0.20, emission=(0.22, 0.94, 0.92), em_strength=2.8)
    glow_gold = make_mat("PK_GlowGold", (1.00, 0.80, 0.24, 1.0), metallic=0.15, roughness=0.22, emission=(1.00, 0.80, 0.24), em_strength=3.0)
    glow_red = make_mat("PK_GlowRed", (1.00, 0.24, 0.18, 1.0), metallic=0.10, roughness=0.22, emission=(1.00, 0.24, 0.18), em_strength=2.2)

    parts = []
    # 1. Server Console & Cracked Terminal Platform (+Y side)
    add_box(parts, "VaultDeck", (0.0, 0.0, 0.06), (2.20, 1.90, 0.12), steel, bevel=0.02)
    add_box(parts, "ServerCabinet", (0.0, 0.56, 0.88), (1.56, 0.62, 1.56), rack, bevel=0.03)
    add_box(parts, "ServerTopCap", (0.0, 0.56, 1.70), (1.62, 0.68, 0.10), steel, bevel=0.02)
    for sx in (-0.42, 0.0, 0.42):
        add_box(parts, f"Screen_{sx}", (sx, 0.23, 1.18), (0.34, 0.04, 0.28), glow_cyan if sx <= 0.0 else glow_red, bevel=0.008)
    add_box(parts, "KeyboardLedge", (0.0, 0.16, 0.72), (1.10, 0.28, 0.08), steel, bevel=0.015)

    # 2. Scattered Blueprint Sheets on floor
    for bi, (bx, by, bang) in enumerate([(-0.62, -0.25, 0.35), (0.68, -0.32, -0.45), (0.42, -0.58, 0.18)]):
        add_box(parts, f"Paper_{bi}", (bx, by, 0.128), (0.36, 0.26, 0.015), paper, rot=(0.0, 0.0, bang), bevel=0.002)

    # 3. Fallen Scientist in White Lab Coat lying on floor (-Y side), arm outstretched toward viewer
    add_box(parts, "SciTorso", (-0.18, -0.30, 0.24), (0.44, 0.64, 0.24), coat, rot=(0.0, 0.0, 0.35), bevel=0.025)
    add_box(parts, "SciLegs", (-0.36, -0.68, 0.20), (0.34, 0.52, 0.18), pants, rot=(0.0, 0.0, 0.28), bevel=0.02)
    add_sphere(parts, "SciHead", (-0.02, -0.02, 0.25), (0.14, 0.15, 0.14), skin, segs=12, rings=8)
    add_box(parts, "SciArmOut", (0.14, -0.24, 0.19), (0.46, 0.12, 0.11), coat, rot=(0.0, 0.0, -0.25), bevel=0.015)
    add_sphere(parts, "SciHand", (0.38, -0.29, 0.18), (0.065, 0.065, 0.055), skin, segs=10, rings=6)

    # 4. Prominent Glowing Encrypted Flash Drive ("EVA-015") in hand + Floating Hologram Chip above it
    add_box(parts, "FlashBody", (0.44, -0.31, 0.22), (0.22, 0.10, 0.06), glow_gold, rot=(0.0, 0.0, -0.25), bevel=0.01)
    add_box(parts, "FlashUSB", (0.56, -0.34, 0.22), (0.08, 0.06, 0.035), glow_cyan, rot=(0.0, 0.0, -0.25), bevel=0.005)
    add_box(parts, "HoloChip", (0.44, -0.31, 0.72), (0.28, 0.04, 0.34), glow_cyan, rot=(0.0, 0.0, 0.45), bevel=0.008)

    vault = join_at_pivot("ScientistVault", parts, Vector((0.0, 0.0, 0.0)))
    bpy.context.view_layer.update()
    z_min = min((o.matrix_world @ v.co).z for o in bpy.context.scene.objects if o.type == "MESH" for v in o.data.vertices)
    z_max = max((o.matrix_world @ v.co).z for o in bpy.context.scene.objects if o.type == "MESH" for v in o.data.vertices)
    print(f"SCIENTIST_VAULT_OK z=[{z_min:.3f}, {z_max:.3f}] verts={len(vault.data.vertices)}")
    assert -0.02 <= z_min <= 0.04, f"ScientistVault not grounded: {z_min}"

    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "scientist_vault.glb"),
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=False,
    )


def main():
    build_alisa_hero()
    build_scientist_vault()


if __name__ == "__main__":
    main()
