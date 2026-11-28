import math
import os
import bpy
import bmesh
from mathutils import Vector

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"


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


def make_mat(name: str, hex_col: str, roughness: float = 0.42, metallic: float = 0.15, emit_hex: str | None = None, emit_str: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_col)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emit_hex and emit_str > 0.0:
        ec = hex_to_rgba(emit_hex)
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = ec
            bsdf.inputs["Emission Strength"].default_value = emit_str
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_box(name: str, loc, scale, mat, rot=(0.0, 0.0, 0.0), bevel=0.015):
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
    return obj


def add_cyl(name: str, loc, radius: float, depth: float, mat, rot=(0.0, 0.0, 0.0), segs: int = 16, bevel: float = 0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if bevel > 0.0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel
        mod.segments = 2
    assign_mat(obj, mat)
    return obj


def add_ellipsoid(name: str, loc, scale, mat, rot=(0.0, 0.0, 0.0), segs: int = 16, rings: int = 12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    assign_mat(obj, mat)
    return obj


def add_capsule_limb(name: str, a, b, rad_a: float, rad_b: float, mat, segs: int = 12):
    va = Vector(a)
    vb = Vector(b)
    ab = vb - va
    mid = (va + vb) * 0.5
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(ab.normalized()).to_euler()
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=rad_a, radius2=rad_b, depth=ab.length, location=mid, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    assign_mat(obj, mat)
    return obj


def join_with_pivot(name: str, objs: list, pivot_world=(0.0, 0.0, 0.0), smooth: bool = True):
    for o in objs:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        for mod in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    pw = Vector(pivot_world)
    if pw.length_squared > 1e-8:
        bm = bmesh.new()
        bm.from_mesh(joined.data)
        bmesh.ops.translate(bm, verts=bm.verts, vec=-pw)
        bm.to_mesh(joined.data)
        bm.free()
        joined.location = pw
    for poly in joined.data.polygons:
        poly.use_smooth = smooth
    return joined


def export_glb(path: str):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_materials="EXPORT", export_apply=True)
    print("EXPORTED:", os.path.basename(path), os.path.getsize(path))


def build_delivery_rover():
    clear_scene()
    m_chassis = make_mat("ChassisDark", "#252b32", roughness=0.38, metallic=0.62)
    m_shell = make_mat("CargoWhite", "#f0f3f7", roughness=0.28, metallic=0.14)
    m_seam = make_mat("LidSeam", "#aebac6", roughness=0.35, metallic=0.45)
    m_stripe = make_mat("DeliveryBand", "#f5c418", roughness=0.30, metallic=0.18)
    m_sensor = make_mat("SensorNose", "#181e26", roughness=0.14, metallic=0.52)
    m_tire = make_mat("TireRubber", "#1a1e22", roughness=0.68, metallic=0.06)
    m_rim = make_mat("WheelRim", "#8e9ba6", roughness=0.26, metallic=0.78)
    m_eye = make_mat("Headlight", "#fff3cc", roughness=0.18, metallic=0.05, emit_hex="#ffebb0", emit_str=2.2)
    m_lidar = make_mat("LidarRing", "#ffe066", roughness=0.18, metallic=0.10, emit_hex="#ffd438", emit_str=2.2)
    m_flag = make_mat("FlagOrange", "#ff7a18", roughness=0.38, metallic=0.08, emit_hex="#ff6a10", emit_str=0.35)
    m_hazard = make_mat("HazardAmber", "#ffaa00", roughness=0.18, metallic=0.10, emit_hex="#ffaa00", emit_str=2.5)

    # Note: Blender -Y is Godot +Z (forward)!
    body_parts = []
    # 1. Rocker-bogie suspension frame & lower belly
    body_parts.append(add_box("BellyPlate", (0.0, 0.02, 0.16), (0.44, 0.84, 0.09), m_chassis, bevel=0.015))
    body_parts.append(add_box("FrontBumper", (0.0, -0.45, 0.16), (0.50, 0.09, 0.08), m_chassis, bevel=0.02))
    body_parts.append(add_box("RearBumper", (0.0, 0.49, 0.16), (0.50, 0.08, 0.08), m_chassis, bevel=0.02))
    for sx in (-0.23, 0.23):
        body_parts.append(add_box(f"BogieRail_{sx}", (sx, 0.02, 0.15), (0.055, 0.72, 0.06), m_chassis, bevel=0.01))
        for ay in (-0.34, 0.0, 0.34):
            body_parts.append(add_capsule_limb(f"Strut_{sx}_{ay}", (sx, ay, 0.12), (sx * 0.88, ay * 0.82, 0.24), 0.022, 0.024, m_chassis))

    # 2. Rear/mid beveled insulated cargo box + yellow delivery stripe + lid detail
    body_parts.append(add_box("CargoShell", (0.0, 0.15, 0.39), (0.56, 0.62, 0.36), m_shell, bevel=0.045))
    body_parts.append(add_box("CargoLid", (0.0, 0.15, 0.565), (0.50, 0.54, 0.045), m_shell, bevel=0.015))
    body_parts.append(add_box("CargoBand", (0.0, 0.15, 0.44), (0.575, 0.635, 0.085), m_stripe, bevel=0.015))
    body_parts.append(add_box("LidSeal", (0.0, 0.15, 0.54), (0.54, 0.58, 0.018), m_seam, bevel=0.005))
    body_parts.append(add_box("RearHandle", (0.0, 0.48, 0.44), (0.24, 0.035, 0.04), m_seam, bevel=0.008))

    # 3. Chamfered glossy front sensor nose + recessed LED headlights
    body_parts.append(add_box("SensorBody", (0.0, -0.26, 0.34), (0.54, 0.34, 0.28), m_sensor, rot=(0.14, 0.0, 0.0), bevel=0.04))
    body_parts.append(add_box("LidarPodBase", (0.0, -0.22, 0.50), (0.20, 0.20, 0.08), m_chassis, bevel=0.02))
    for sx in (-0.15, 0.15):
        body_parts.append(add_box(f"Eye_{sx}", (sx, -0.43, 0.34), (0.11, 0.035, 0.055), m_eye, rot=(0.14, 0.0, 0.0), bevel=0.008))

    # 4. Flexible flag mast (right rear)
    body_parts.append(add_cyl("FlagMast", (0.26, 0.12, 0.68), 0.014, 0.68, m_chassis, segs=10))

    body = join_with_pivot("RoverBody", body_parts, (0.0, 0.0, 0.0), smooth=True)

    # Articulated top-level siblings so Godot GLB exposes them as direct children of root
    lidar_parts = [
        add_cyl("LidarCap", (0.0, -0.22, 0.585), 0.072, 0.07, m_sensor, segs=16, bevel=0.008),
        add_cyl("LidarGlow", (0.0, -0.22, 0.568), 0.076, 0.028, m_lidar, segs=16),
    ]
    join_with_pivot("Lidar", lidar_parts, (0.0, -0.22, 0.568), smooth=True)

    flag_parts = [
        add_box("FlagCloth", (0.26, 0.21, 0.94), (0.02, 0.19, 0.15), m_flag, bevel=0.005),
    ]
    join_with_pivot("Flag", flag_parts, (0.26, 0.12, 0.94), smooth=True)

    hazard_parts = [
        add_box("HazL", (-0.21, 0.47, 0.49), (0.075, 0.035, 0.055), m_hazard, bevel=0.008),
        add_box("HazR", (0.21, 0.47, 0.49), (0.075, 0.035, 0.055), m_hazard, bevel=0.008),
    ]
    join_with_pivot("Hazard", hazard_parts, (0.0, 0.47, 0.49), smooth=True)

    # 6 rotating wheels (outer side flush at x = +-0.29, bottom touches z = 0.0)
    w_idx = 0
    for sx in (-0.29, 0.29):
        for ay in (-0.34, 0.0, 0.34):
            w_parts = [
                add_cyl(f"Tire_{w_idx}", (sx, ay, 0.105), 0.105, 0.075, m_tire, rot=(0.0, math.pi * 0.5, 0.0), segs=16, bevel=0.012),
                add_cyl(f"Rim_{w_idx}", (sx + (0.015 if sx > 0 else -0.015), ay, 0.105), 0.062, 0.055, m_rim, rot=(0.0, math.pi * 0.5, 0.0), segs=12),
            ]
            join_with_pivot(f"Wheel_{w_idx}", w_parts, (sx, ay, 0.105), smooth=True)
            w_idx += 1

    export_glb(os.path.join(OUT_DIR, "delivery_rover.glb"))


def build_civilian(filename: str, cfg: dict):
    clear_scene()
    m_skin = make_mat("Skin", "#d8b498", roughness=0.48, metallic=0.04)
    m_coat = make_mat("Coat", cfg["coat"], roughness=0.44, metallic=0.14)
    m_pants = make_mat("Pants", cfg["pants"], roughness=0.52, metallic=0.10)
    m_shoe = make_mat("Shoe", cfg["shoe"], roughness=0.38, metallic=0.18)
    m_hat = make_mat("Hat", cfg["hat"], roughness=0.36 if cfg.get("gloss_hat") else 0.48, metallic=0.18 if cfg.get("gloss_hat") else 0.08)
    m_trim = make_mat("Trim", cfg["trim"], roughness=0.34, metallic=0.22, emit_hex=cfg.get("trim_emit"), emit_str=0.45 if cfg.get("trim_emit") else 0.0)
    m_visor = make_mat("Shade", "#232a30", roughness=0.22, metallic=0.42)
    m_bag = make_mat("Prop", cfg["prop_col"], roughness=0.36, metallic=0.20)
    m_wood = make_mat("Handle", "#96663d", roughness=0.52, metallic=0.06)
    m_glow = make_mat("Glow", cfg.get("glow_col", "#fff5cc"), roughness=0.18, metallic=0.05, emit_hex=cfg.get("glow_col", "#fff5cc"), emit_str=2.3)

    body_parts = []
    # Rounded torso & hips matching survivor/barista heroic proportions (~1.26..1.32m tall)
    body_parts.append(add_ellipsoid("Torso", (0.0, 0.0, 0.72), (0.20, 0.145, 0.23), m_coat, segs=18, rings=12))
    body_parts.append(add_box("CoatHem", (0.0, 0.0, 0.53), (0.37, 0.25, 0.17), m_coat, bevel=0.04))
    body_parts.append(add_box("Belt", (0.0, 0.0, 0.56), (0.39, 0.265, 0.055), m_visor, bevel=0.012))
    if cfg.get("vest_stripe"):
        body_parts.append(add_box("ReflectStripe", (0.0, 0.0, 0.69), (0.405, 0.29, 0.065), m_trim, bevel=0.012))
    if cfg.get("scarf"):
        body_parts.append(add_ellipsoid("ScarfRing", (0.0, -0.01, 0.92), (0.145, 0.14, 0.065), m_trim, segs=14, rings=8))
        body_parts.append(add_box("ScarfTail", (0.07, -0.14, 0.79), (0.09, 0.04, 0.22), m_trim, rot=(0.15, 0.0, -0.08), bevel=0.012))
    if cfg.get("messenger_bag"):
        body_parts.append(add_box("Messenger", (-0.21, 0.06, 0.55), (0.08, 0.21, 0.20), m_bag, bevel=0.02))
        body_parts.append(add_capsule_limb("BagStrap", (-0.18, 0.02, 0.58), (0.14, -0.02, 0.90), 0.025, 0.025, m_visor))
    if cfg.get("fur_collar"):
        body_parts.append(add_ellipsoid("FurCollar", (0.0, 0.01, 0.92), (0.17, 0.15, 0.07), m_visor, segs=14, rings=8))

    body = join_with_pivot("Body", body_parts, (0.0, 0.0, 0.0), smooth=True)

    # Head with face, eyewear/beard, hat & optional headlamp
    head_parts = [
        add_ellipsoid("Cranium", (0.0, -0.01, 1.07), (0.135, 0.135, 0.145), m_skin, segs=18, rings=12),
        add_box("Eyes", (0.0, -0.13, 1.08), (0.15, 0.045, 0.045), m_visor, bevel=0.01),
    ]
    if cfg.get("head_style") == "platok":
        head_parts.append(add_ellipsoid("PlatokCrown", (0.0, 0.01, 1.11), (0.165, 0.165, 0.14), m_hat, segs=16, rings=10))
        head_parts.append(add_ellipsoid("PlatokBack", (0.0, 0.09, 1.02), (0.155, 0.10, 0.13), m_hat, segs=14, rings=8))
    elif cfg.get("head_style") == "beanie":
        head_parts.append(add_ellipsoid("Beanie", (0.0, 0.01, 1.15), (0.145, 0.145, 0.10), m_hat, segs=16, rings=10))
        head_parts.append(add_ellipsoid("Beard", (0.0, -0.09, 0.99), (0.105, 0.075, 0.075), m_hat, segs=12, rings=8))
        for sx in (-0.15, 0.15):
            head_parts.append(add_cyl(f"EarCup_{sx}", (sx, 0.0, 1.07), 0.048, 0.036, m_trim, rot=(0.0, math.pi * 0.5, 0.0), segs=12, bevel=0.008))
    elif cfg.get("head_style") == "cap":
        head_parts.append(add_ellipsoid("CapCrown", (0.0, 0.01, 1.15), (0.145, 0.15, 0.085), m_hat, segs=16, rings=10))
        head_parts.append(add_box("CapPeak", (0.0, -0.15, 1.12), (0.18, 0.12, 0.028), m_hat, rot=(0.18, 0.0, 0.0), bevel=0.008))
    elif cfg.get("head_style") == "hardhat":
        head_parts.append(add_ellipsoid("HelmetDome", (0.0, 0.0, 1.16), (0.16, 0.17, 0.105), m_hat, segs=18, rings=10))
        head_parts.append(add_box("HelmetBrim", (0.0, -0.15, 1.13), (0.20, 0.10, 0.028), m_hat, bevel=0.008))
        head_parts.append(add_box("Headlamp", (0.0, -0.17, 1.17), (0.07, 0.04, 0.045), m_glow, bevel=0.008))

    head = join_with_pivot("Head", head_parts, (0.0, 0.0, 0.95), smooth=True)
    head.parent = body

    # Articulated legs (pivots at z = 0.48)
    for leg_name, sx in (("LegL", 0.095), ("LegR", -0.095)):
        l_parts = [
            add_capsule_limb(f"{leg_name}_Upper", (sx, 0.0, 0.48), (sx, 0.0, 0.26), 0.075, 0.062, m_pants),
            add_capsule_limb(f"{leg_name}_Shin", (sx, 0.0, 0.26), (sx, 0.0, 0.08), 0.060, 0.052, m_pants),
            add_box(f"{leg_name}_Boot", (sx, -0.035, 0.045), (0.13, 0.21, 0.09), m_shoe, bevel=0.022),
        ]
        leg = join_with_pivot(leg_name, l_parts, (sx, 0.0, 0.48), smooth=True)
        leg.parent = body

    # Articulated arms (pivots at shoulders z = 0.84)
    # Note: in Godot (+X is character's LEFT when facing +Z? Actually Blender +X maps to Godot +X; both swing symmetrically!)
    arm_l_parts = [
        add_capsule_limb("ArmL_Upper", (0.22, 0.0, 0.84), (0.25, -0.03, 0.65), 0.058, 0.048, m_coat),
        add_capsule_limb("ArmL_Fore", (0.25, -0.03, 0.65), (0.24, -0.08, 0.50), 0.046, 0.040, m_coat),
        add_ellipsoid("HandL", (0.24, -0.09, 0.47), (0.045, 0.045, 0.05), m_skin, segs=10, rings=8),
    ]
    arm_l = join_with_pivot("ArmL", arm_l_parts, (0.22, 0.0, 0.84), smooth=True)
    arm_l.parent = body

    # Right arm carries character prop!
    arm_r_parts = [
        add_capsule_limb("ArmR_Upper", (-0.22, 0.0, 0.84), (-0.25, -0.06, 0.66), 0.058, 0.048, m_coat),
        add_capsule_limb("ArmR_Fore", (-0.25, -0.06, 0.66), (-0.24, -0.16, 0.55), 0.046, 0.040, m_coat),
        add_ellipsoid("HandR", (-0.24, -0.18, 0.54), (0.045, 0.045, 0.05), m_skin, segs=10, rings=8),
    ]
    prop_type = cfg["prop_type"]
    if prop_type == "trolley":
        arm_r_parts.append(add_capsule_limb("TrolHandle", (-0.24, -0.18, 0.54), (-0.27, 0.10, 0.34), 0.016, 0.016, m_visor))
        arm_r_parts.append(add_box("TrolBag", (-0.27, 0.14, 0.25), (0.18, 0.20, 0.28), m_bag, rot=(-0.22, 0.0, 0.0), bevel=0.025))
        arm_r_parts.append(add_cyl("TrolWheel", (-0.27, 0.22, 0.06), 0.055, 0.16, m_visor, rot=(0.0, math.pi * 0.5, 0.0), segs=12))
    elif prop_type == "raf_cup":
        arm_r_parts.append(add_cyl("RafCup", (-0.24, -0.22, 0.59), 0.045, 0.13, m_bag, segs=12))
        arm_r_parts.append(add_cyl("RafLid", (-0.24, -0.22, 0.66), 0.049, 0.025, m_glow, segs=12))
    elif prop_type == "broom":
        arm_r_parts.append(add_capsule_limb("BroomShaft", (-0.24, -0.26, 0.92), (-0.24, -0.12, 0.18), 0.018, 0.018, m_wood))
        arm_r_parts.append(add_box("BroomHead", (-0.24, -0.11, 0.12), (0.18, 0.10, 0.16), m_bag, bevel=0.02))
    elif prop_type == "lantern":
        arm_r_parts.append(add_box("LanternFrame", (-0.24, -0.20, 0.42), (0.10, 0.10, 0.14), m_visor, bevel=0.012))
        arm_r_parts.append(add_box("LanternCore", (-0.24, -0.20, 0.42), (0.075, 0.075, 0.09), m_glow, bevel=0.008))

    arm_r = join_with_pivot("ArmR", arm_r_parts, (-0.22, 0.0, 0.84), smooth=True)
    arm_r.parent = body

    export_glb(os.path.join(OUT_DIR, filename))


def main():
    build_delivery_rover()
    build_civilian("civ_babushka.glb", {
        "coat": "#7e2d3b", "pants": "#2a272b", "shoe": "#202226", "hat": "#c74848",
        "trim": "#ede0c8", "prop_col": "#2d6a8e", "head_style": "platok",
        "fur_collar": True, "prop_type": "trolley",
    })
    build_civilian("civ_hipster.glb", {
        "coat": "#2c4856", "pants": "#222830", "shoe": "#dfe5eb", "hat": "#3b2a22",
        "trim": "#e09a38", "prop_col": "#f2efe8", "glow_col": "#b88ef0",
        "head_style": "beanie", "scarf": True, "messenger_bag": True, "prop_type": "raf_cup",
    })
    build_civilian("civ_janitor.glb", {
        "coat": "#eb6618", "pants": "#26313d", "shoe": "#1c2024", "hat": "#26384a",
        "trim": "#d6f25a", "trim_emit": "#d6f25a", "prop_col": "#c89642",
        "head_style": "cap", "vest_stripe": True, "prop_type": "broom",
    })
    build_civilian("civ_metro_worker.glb", {
        "coat": "#f0781a", "pants": "#252f3a", "shoe": "#1c2024", "hat": "#f5ca28",
        "gloss_hat": True, "trim": "#d8fa52", "trim_emit": "#d8fa52",
        "prop_col": "#28323c", "glow_col": "#ffe066",
        "head_style": "hardhat", "vest_stripe": True, "prop_type": "lantern",
    })


if __name__ == "__main__":
    main()
