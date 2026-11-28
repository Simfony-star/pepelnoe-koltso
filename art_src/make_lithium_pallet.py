import math
import os
import bpy
import bmesh
from mathutils import Vector

OUT_PATH = r"C:\Users\Simfony\Desktop\ms\assets\models\lithium_node.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hex_to_rgba(h):
    h = h.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    return (r ** 2.2, g ** 2.2, b ** 2.2, 1.0)


def make_mat(name, hex_color, roughness=0.55, metallic=0.1, emission_hex=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    c = hex_to_rgba(hex_color)
    bsdf.inputs["Base Color"].default_value = c
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex and emission_strength > 0.0:
        ec = hex_to_rgba(emission_hex)
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = ec
            bsdf.inputs["Emission Strength"].default_value = emission_strength
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = ec
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_box(name, loc, scale, mat, rot=(0.0, 0.0, 0.0), bevel=0.0):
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


def add_cyl(name, loc, radius, depth, mat, rot=(0.0, 0.0, 0.0), segs=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    assign_mat(obj, mat)
    return obj


def build_pallet():
    clear_scene()

    m_steel_dark = make_mat("SteelDark", "#2b3238", roughness=0.48, metallic=0.72)
    m_pallet_wood = make_mat("PalletFrame", "#424a52", roughness=0.58, metallic=0.45)
    m_hazard_y = make_mat("HazardYellow", "#f0b624", roughness=0.38, metallic=0.18)
    m_battery_body = make_mat("BatteryCase", "#798694", roughness=0.34, metallic=0.68)
    m_battery_cap = make_mat("BatteryCap", "#1c2329", roughness=0.42, metallic=0.55)
    m_copper = make_mat("CopperBus", "#c96e32", roughness=0.28, metallic=0.88)
    m_strap = make_mat("CargoStrap", "#d97b1e", roughness=0.42, metallic=0.12)
    m_cabinet = make_mat("SwapCabinet", "#e0a524", roughness=0.40, metallic=0.30)
    m_charge_led = make_mat("ChargeLED", "#1b2e1e", roughness=0.22, metallic=0.15)

    # 1. Euro-pallet dark-steel base with fork pockets & yellow corner bumpers (footprint ~1.52 x 1.32m)
    add_box("PalletTopDeck", (0.0, 0.0, 0.13), (1.50, 1.30, 0.05), m_pallet_wood, bevel=0.008)
    for y_skid in (-0.54, 0.0, 0.54):
        add_box(f"PalletSkid_{y_skid}", (0.0, y_skid, 0.02), (1.50, 0.14, 0.04), m_steel_dark, bevel=0.005)
        for x_block in (-0.64, 0.0, 0.64):
            add_box(f"PalletBlock_{x_block}_{y_skid}", (x_block, y_skid, 0.075), (0.16, 0.14, 0.08), m_steel_dark)
    # Hazard yellow-black bumper rails along front/back & corners
    for sy in (-0.65, 0.65):
        for seg_i in range(5):
            bx = -0.56 + seg_i * 0.28
            mat_seg = m_hazard_y if seg_i % 2 == 0 else m_steel_dark
            add_box(f"Bumper_{sy}_{seg_i}", (bx, sy, 0.13), (0.26, 0.04, 0.06), mat_seg, bevel=0.004)
    for cx in (-0.73, 0.73):
        for cy in (-0.63, 0.63):
            add_box(f"CornerPost_{cx}_{cy}", (cx, cy, 0.19), (0.07, 0.07, 0.15), m_hazard_y, bevel=0.006)

    # 2. Stacked Prismatic Li-Ion Battery Modules (left & center bays)
    prismatic_specs = [
        (-0.34, -0.26, 0.34, 0.56, 0.44, 0.36),
        (-0.34, 0.26, 0.34, 0.56, 0.44, 0.36),
        (-0.34, 0.0, 0.68, 0.50, 0.78, 0.30),
    ]
    for pi, (px, py, pz, sx, sy, sz) in enumerate(prismatic_specs):
        add_box(f"BattMod_{pi}", (px, py, pz), (sx, sy, sz), m_battery_body, bevel=0.015)
        add_box(f"BattCap_{pi}", (px, py, pz + sz * 0.5 + 0.015), (sx * 0.94, sy * 0.94, 0.03), m_battery_cap, bevel=0.006)
        # Copper busbar terminals + clean lime charge indicator bar
        for ty in (-sy * 0.28, sy * 0.28):
            add_cyl(f"Term_{pi}_{ty}", (px + sx * 0.25, py + ty, pz + sz * 0.5 + 0.045), 0.038, 0.045, m_copper, segs=12)
        add_box(f"ChargeLED_{pi}", (px - sx * 0.22, py, pz + sz * 0.5 + 0.034), (0.10, sy * 0.56, 0.018), m_charge_led)

    # Heavy orange-amber industrial cargo straps gripping the modules to the pallet
    for y_st in (-0.28, 0.28):
        add_box(f"StrapH_{y_st}", (-0.34, y_st, 0.50), (0.60, 0.055, 0.72), m_strap, bevel=0.004)
    add_box("StrapTop", (-0.34, 0.0, 0.855), (0.07, 0.98, 0.025), m_strap)

    # 3. High-Density Cylindrical Swappable Scooter-Battery Rack (right rear)
    add_box("RackFrame", (0.36, -0.26, 0.44), (0.56, 0.50, 0.58), m_steel_dark, bevel=0.012)
    for row in range(2):
        for col in range(3):
            cx = 0.20 + col * 0.16
            cy = -0.37 + row * 0.22
            add_cyl(f"ScootCell_{row}_{col}", (cx, cy, 0.48), 0.062, 0.62, m_battery_body, segs=14)
            add_cyl(f"ScootCap_{row}_{col}", (cx, cy, 0.80), 0.056, 0.04, m_battery_cap, segs=14)
            add_cyl(f"ScootLED_{row}_{col}", (cx, cy, 0.828), 0.026, 0.016, m_charge_led, segs=10)

    # 4. Compact Yellow-Steel Charging / Distribution Controller Box (right front)
    add_box("SwapCab", (0.36, 0.30, 0.42), (0.54, 0.44, 0.54), m_cabinet, bevel=0.015)
    add_box("SwapRoof", (0.36, 0.30, 0.71), (0.58, 0.48, 0.04), m_steel_dark, bevel=0.008)
    add_cyl("BeaconBase", (0.36, 0.30, 0.750), 0.115, 0.045, m_steel_dark, segs=14)
    add_cyl("BeaconCollar", (0.36, 0.30, 0.782), 0.095, 0.025, m_hazard_y, segs=14)
    for vx in (0.20, 0.28, 0.36, 0.44, 0.52):
        add_box(f"Vent_{vx}", (vx, 0.525, 0.44), (0.04, 0.02, 0.28), m_steel_dark)
    add_box("StatusBar", (0.36, 0.528, 0.61), (0.36, 0.02, 0.045), m_charge_led)

    # Apply ALL modifiers & transforms to vertices BEFORE joining so mesh_objs[0] has scale=(1,1,1),
    # because DistrictArt.Pieces reads mi.mesh directly into a MultiMesh ignoring node transforms!
    bpy.ops.object.select_all(action="DESELECT")
    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for obj in mesh_objs:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in mesh_objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = "LithiumPallet"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for poly in joined.data.polygons:
        poly.use_smooth = False
    dims = joined.dimensions
    assert dims.x < 1.8 and dims.y < 1.6 and dims.z < 1.2, f"Unexpected pallet dims: {dims}"
    print("LITHIUM_PALLET_DIMS:", (round(dims.x, 3), round(dims.y, 3), round(dims.z, 3)))

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=True,
    )
    print("EXPORTED_LITHIUM_PALLET:", OUT_PATH, os.path.getsize(OUT_PATH))


if __name__ == "__main__":
    build_pallet()
