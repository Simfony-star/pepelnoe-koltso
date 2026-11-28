import math
import os
import bpy
import bmesh
from mathutils import Vector, Euler

OUT_PATH = r"C:\Users\Simfony\Desktop\ms\assets\models\rkn_boss.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, hex_color, roughness=0.55, metallic=0.0, emission_hex=None, emission_strength=0.0):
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


def hex_to_rgba(h):
    h = h.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    return (r ** 2.2, g ** 2.2, b ** 2.2, 1.0)


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_ellipsoid(name, loc, scale, mat, rot=(0.0, 0.0, 0.0), segs=20, rings=14):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    assign_mat(obj, mat)
    return obj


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


def add_cyl(name, p0, p1, r0, r1, mat, segs=16):
    v0 = Vector(p0)
    v1 = Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-4:
        return None
    mid = (v0 + v1) * 0.5
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=r0,
        radius2=r1,
        depth=length,
    )
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = mid
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
    obj.rotation_euler = quat.to_euler()
    assign_mat(obj, mat)
    return obj


def add_cone(name, loc, r0, r1, depth, mat, rot=(0.0, 0.0, 0.0), segs=24):
    bpy.ops.mesh.primitive_cone_add(
        vertices=segs, radius1=r0, radius2=r1, depth=depth, location=loc, rotation=rot
    )
    obj = bpy.context.active_object
    obj.name = name
    assign_mat(obj, mat)
    return obj


def add_torus(name, loc, major_r, minor_r, mat, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=24,
        minor_segments=10,
        major_radius=major_r,
        minor_radius=minor_r,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    assign_mat(obj, mat)
    return obj


def build_boss():
    clear_scene()

    # Palette faithful to assets/campaign/portraits/mos_admin.jpg
    m_skin = make_mat("Skin", "#f5d8c8", roughness=0.62)
    m_coat = make_mat("Coat", "#1b4aa6", roughness=0.45, metallic=0.08)
    m_skirt = make_mat("Skirt", "#112858", roughness=0.48, metallic=0.10)
    m_ruffle = make_mat("Ruffle", "#f0f4f8", roughness=0.52)
    m_tie = make_mat("Tie", "#141924", roughness=0.45)
    m_boot = make_mat("Boot", "#171e2b", roughness=0.35, metallic=0.22)
    m_hair = make_mat("Hair", "#dde6f0", roughness=0.38, metallic=0.08)
    m_hair_shadow = make_mat("HairShadow", "#bcc9d8", roughness=0.42)
    m_silver = make_mat("Silver", "#d6e0ea", roughness=0.20, metallic=0.88)
    m_eye_glow = make_mat("EyeGlow", "#38d8ff", roughness=0.12, emission_hex="#38e8ff", emission_strength=3.2)
    m_eye_dark = make_mat("EyeDark", "#121a28", roughness=0.20)
    m_cyan_glow = make_mat("CyanGlow", "#34f5e0", roughness=0.15, emission_hex="#34f5e0", emission_strength=3.6)
    m_cube_blue = make_mat("CubeBlue", "#1a52b8", roughness=0.28, metallic=0.30)

    # Scale: ~6.0m tall towering boss! (Standard soldier ~1.3m, EVA-015 ~2.85m)
    S = 3.25  # Base human (~1.84m) * 3.25 ~= 6.0m

    # --- 1. Boots & Legs ---
    for side in (-1.0, 1.0):
        hx = side * 0.14 * S
        fx = side * 0.16 * S
        # Boot sole + platform heel
        add_box(f"BootSole_{side}", (fx, -0.04 * S, 0.04 * S), (0.14 * S, 0.28 * S, 0.08 * S), m_boot, bevel=0.015 * S)
        # Calf boot shaft
        add_cyl(f"BootCalf_{side}", (fx, 0.02 * S, 0.07 * S), (hx * 1.03, 0.0, 0.56 * S), 0.068 * S, 0.082 * S, m_boot)
        # Glowing cyan knee cuff ring on cyber-boots
        add_torus(f"BootTrim_{side}", (hx * 1.02, 0.0, 0.56 * S), 0.084 * S, 0.012 * S, m_cyan_glow)
        # Thigh
        add_cyl(f"Thigh_{side}", (hx * 1.02, 0.0, 0.55 * S), (hx * 0.90, 0.0, 0.90 * S), 0.082 * S, 0.095 * S, m_skin)

    # --- 2. Pleated Skirt, Coat Torso, Ruffles & Tie ---
    add_cone("SkirtMain", (0.0, 0.0, 0.91 * S), 0.30 * S, 0.17 * S, 0.30 * S, m_skirt)
    # Coat lower flare
    add_cone("CoatFlap", (0.0, 0.02 * S, 0.96 * S), 0.25 * S, 0.17 * S, 0.26 * S, m_coat)
    # Waist / Ribcage / Bust silhouette (royal-blue double-breasted coat)
    add_cyl("Torso", (0.0, 0.0, 1.00 * S), (0.0, 0.0, 1.38 * S), 0.15 * S, 0.20 * S, m_coat)
    add_ellipsoid("Chest", (0.0, -0.06 * S, 1.24 * S), (0.19 * S, 0.15 * S, 0.13 * S), m_coat)
    # Double-breasted lapel seam + 4 silver metallic buttons (matching portrait!)
    add_box("CoatLapel", (0.0, -0.165 * S, 1.18 * S), (0.16 * S, 0.04 * S, 0.34 * S), m_coat, rot=(0.0, 0.0, 0.0))
    for bx in (-0.055 * S, 0.055 * S):
        for bz in (1.10 * S, 1.21 * S):
            add_ellipsoid(f"Btn_{bx}_{bz}", (bx, -0.185 * S, bz), (0.018 * S, 0.012 * S, 0.018 * S), m_silver)
    # White ruffled collar & neck tie
    add_torus("CollarRuffle", (0.0, -0.02 * S, 1.40 * S), 0.105 * S, 0.032 * S, m_ruffle, rot=(0.18, 0.0, 0.0))
    add_cyl("NeckTie", (0.0, -0.155 * S, 1.38 * S), (0.0, -0.185 * S, 1.22 * S), 0.022 * S, 0.032 * S, m_tie)
    # Shoulder epaulettes + glowing cyan arm badge on left sleeve
    for side in (-1.0, 1.0):
        add_box(f"Epaulette_{side}", (side * 0.20 * S, 0.0, 1.41 * S), (0.12 * S, 0.08 * S, 0.025 * S), m_skirt, rot=(0.0, side * 0.18, 0.0))

    # --- 3. Arms & Giant Glowing Handcuffs ---
    # Left arm: hand on hip in commanding pose
    l_sh = (-0.22 * S, 0.0, 1.36 * S)
    l_el = (-0.34 * S, 0.04 * S, 1.16 * S)
    l_ha = (-0.21 * S, -0.06 * S, 1.02 * S)
    add_cyl("LArmUpper", l_sh, l_el, 0.062 * S, 0.054 * S, m_coat)
    add_cyl("LArmFore", l_el, l_ha, 0.054 * S, 0.048 * S, m_coat)
    add_torus("LCuff", l_ha, 0.052 * S, 0.015 * S, m_ruffle)
    add_ellipsoid("LHand", (-0.19 * S, -0.08 * S, 1.01 * S), (0.048 * S, 0.048 * S, 0.048 * S), m_skin)
    add_box("RKNBadge", (-0.275 * S, -0.03 * S, 1.27 * S), (0.02 * S, 0.08 * S, 0.08 * S), m_cyan_glow, rot=(0.0, -0.35, 0.0))

    # Right arm: raised forward holding oversized silver-cyan handcuffs (iconic pose from portrait!)
    r_sh = (0.22 * S, 0.0, 1.36 * S)
    r_el = (0.34 * S, -0.16 * S, 1.22 * S)
    r_ha = (0.28 * S, -0.28 * S, 1.44 * S)
    add_cyl("RArmUpper", r_sh, r_el, 0.062 * S, 0.054 * S, m_coat)
    add_cyl("RArmFore", r_el, r_ha, 0.054 * S, 0.048 * S, m_coat)
    add_torus("RCuff", r_ha, 0.052 * S, 0.015 * S, m_ruffle)
    add_ellipsoid("RHand", (0.27 * S, -0.30 * S, 1.46 * S), (0.050 * S, 0.050 * S, 0.050 * S), m_skin)

    # Oversized glowing handcuffs & chain held up by right hand
    cuff1 = (0.27 * S, -0.34 * S, 1.38 * S)
    cuff2 = (0.12 * S, -0.35 * S, 1.26 * S)
    add_torus("HandcuffRing1", cuff1, 0.082 * S, 0.018 * S, m_silver, rot=(math.pi * 0.5, 0.25, 0.0))
    add_torus("HandcuffGlow1", cuff1, 0.084 * S, 0.008 * S, m_cyan_glow, rot=(math.pi * 0.5, 0.25, 0.0))
    add_torus("HandcuffRing2", cuff2, 0.088 * S, 0.020 * S, m_silver, rot=(math.pi * 0.5, -0.20, 0.2))
    add_torus("HandcuffGlow2", cuff2, 0.090 * S, 0.009 * S, m_cyan_glow, rot=(math.pi * 0.5, -0.20, 0.2))
    add_cyl("HandcuffChain", (0.22 * S, -0.34 * S, 1.33 * S), (0.16 * S, -0.345 * S, 1.30 * S), 0.015 * S, 0.015 * S, m_silver)

    # --- 4. Neck, Head, Face & Silver Hair ---
    add_cyl("Neck", (0.0, 0.0, 1.38 * S), (0.0, -0.01 * S, 1.48 * S), 0.055 * S, 0.050 * S, m_skin)
    head_c = (0.0, -0.01 * S, 1.60 * S)
    add_ellipsoid("Head", head_c, (0.155 * S, 0.150 * S, 0.165 * S), m_skin)

    # Eyes & Smug Brows (facing Blender -Y)
    for side in (-1.0, 1.0):
        ex = side * 0.058 * S
        add_ellipsoid(f"EyeLash_{side}", (ex, -0.142 * S, 1.595 * S), (0.036 * S, 0.016 * S, 0.030 * S), m_eye_dark)
        add_ellipsoid(f"EyeIris_{side}", (ex, -0.150 * S, 1.590 * S), (0.026 * S, 0.014 * S, 0.024 * S), m_eye_glow)
        add_box(f"Brow_{side}", (ex, -0.144 * S, 1.635 * S), (0.055 * S, 0.012 * S, 0.012 * S), m_hair_shadow, rot=(0.0, side * -0.18, 0.0))
    # Subtle smirk line
    add_box("Smirk", (0.01 * S, -0.146 * S, 1.525 * S), (0.055 * S, 0.010 * S, 0.008 * S), m_eye_dark, rot=(0.0, 0.08, 0.0))

    # Hair helmet + layered straight bangs + side locks
    add_ellipsoid("HairCrown", (0.0, 0.015 * S, 1.64 * S), (0.172 * S, 0.170 * S, 0.165 * S), m_hair)
    for bi in range(-2, 3):
        bx = bi * 0.042 * S
        add_box(
            f"Bang_{bi}",
            (bx, -0.138 * S + abs(bi) * 0.01 * S, 1.66 * S),
            (0.052 * S, 0.035 * S, 0.11 * S),
            m_hair,
            rot=(0.18, bi * -0.06, 0.0),
            bevel=0.008 * S,
        )
    for side in (-1.0, 1.0):
        add_cyl(
            f"SideLock_{side}",
            (side * 0.145 * S, -0.07 * S, 1.64 * S),
            (side * 0.155 * S, -0.09 * S, 1.44 * S),
            0.042 * S,
            0.016 * S,
            m_hair,
        )

    # --- 5. Iconic Geometric Cube Hair Ties & Sweeping Twin-Tails ---
    for side in (-1.0, 1.0):
        tie_pos = (side * 0.21 * S, 0.04 * S, 1.72 * S)
        # Blue RKN cube hair tie + glowing cyan wireframe cube ring
        add_box(f"CubeTie_{side}", tie_pos, (0.095 * S, 0.095 * S, 0.095 * S), m_cube_blue, rot=(0.25, side * 0.35, 0.20), bevel=0.01 * S)
        add_box(f"CubeTrim_{side}", tie_pos, (0.104 * S, 0.025 * S, 0.104 * S), m_cyan_glow, rot=(0.25, side * 0.35, 0.20))

        # Sweeping segmented twin-tail arcs billowing out symmetrically
        pts = [
            (side * 0.22 * S, 0.04 * S, 1.72 * S, 0.055 * S),
            (side * 0.36 * S, 0.07 * S, 1.74 * S, 0.088 * S),
            (side * 0.44 * S, 0.10 * S, 1.56 * S, 0.092 * S),
            (side * 0.42 * S, 0.12 * S, 1.28 * S, 0.076 * S),
            (side * 0.34 * S, 0.13 * S, 0.98 * S, 0.050 * S),
            (side * 0.26 * S, 0.14 * S, 0.74 * S, 0.016 * S),
        ]
        for k in range(len(pts) - 1):
            x0, y0, z0, r0 = pts[k]
            x1, y1, z1, r1 = pts[k + 1]
            add_cyl(f"TwinTail_{side}_{k}", (x0, y0, z0), (x1, y1, z1), r0, r1, m_hair, segs=18)

    # Select all mesh objects, apply modifiers cleanly, smooth shade, and export GLB
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)
            for mod in list(obj.modifiers):
                bpy.ops.object.modifier_apply(modifier=mod.name)
            for poly in obj.data.polygons:
                poly.use_smooth = True

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=True,
    )
    print("EXPORTED_RKN_BOSS:", OUT_PATH, os.path.getsize(OUT_PATH))


if __name__ == "__main__":
    build_boss()
