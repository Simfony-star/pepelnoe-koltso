import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
PREVIEW_PNG = r"C:\Users\Simfony\Desktop\ms\art_src\kremlin_assets_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.1, roughness=0.55, emit=None, emit_strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emit is not None and emit_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (emit[0], emit[1], emit[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m


def add_box(objs, name, loc, size, mat, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    o.data.materials.append(mat)
    objs.append(o)
    return o


def add_cyl(objs, name, loc, r, h, mat, verts=16, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    objs.append(o)
    return o


def add_cone(objs, name, loc, r1, r2, h, mat, verts=16, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    objs.append(o)
    return o


def add_onion_dome(objs, name, base_loc, radius, height, mat_body, mat_gold):
    # Onion dome sculpted via UV sphere + pointed finial spire
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=radius, location=(base_loc[0], base_loc[1], base_loc[2] + radius * 0.78))
    o = bpy.context.active_object
    o.name = name + "_bulb"
    o.scale = (1.0, 1.0, height / max(0.01, radius * 2.0))
    o.data.materials.append(mat_body)
    objs.append(o)

    add_cone(objs, name + "_tip", (base_loc[0], base_loc[1], base_loc[2] + height * 0.88), radius * 0.42, 0.04, height * 0.55, mat_body, verts=12)
    add_cyl(objs, name + "_spire", (base_loc[0], base_loc[1], base_loc[2] + height * 1.24), 0.055, height * 0.45, mat_gold, verts=8)
    add_box(objs, name + "_cross", (base_loc[0], base_loc[1], base_loc[2] + height * 1.38), (0.32, 0.06, 0.07), mat_gold)


def add_torus(objs, name, loc, major_r, minor_r, mat, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=28, minor_segments=10,
        major_radius=major_r, minor_radius=minor_r,
        location=loc, rotation=rot
    )
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    objs.append(o)
    return o


def join_and_export(objs, filename):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if len(objs) > 1:
        bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = os.path.splitext(filename)[0]
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR', center='MEDIAN')
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    print("EXPORTED:", out_path)
    return merged


# 1. SPASSKAYA TOWER (fits 3x3 = 6x6 m, height ~13.5 m)
def build_spasskaya():
    clear_scene()
    objs = []
    m_brick = make_mat("KremlinBrick", (0.52, 0.14, 0.11), 0.05, 0.72)
    m_brick_dark = make_mat("KremlinBrickDark", (0.34, 0.09, 0.08), 0.05, 0.78)
    m_white = make_mat("WhiteLimestone", (0.88, 0.84, 0.75), 0.05, 0.58)
    m_green = make_mat("EmeraldSpire", (0.09, 0.36, 0.22), 0.25, 0.38)
    m_slate = make_mat("ClockFaceDark", (0.06, 0.07, 0.09), 0.4, 0.35)
    m_gold = make_mat("ClockGold", (0.96, 0.76, 0.22), 0.85, 0.24, emit=(1.0, 0.78, 0.22), emit_strength=1.4)
    m_ruby = make_mat("RubyStar", (1.0, 0.12, 0.14), 0.3, 0.2, emit=(1.0, 0.15, 0.18), emit_strength=3.6)

    # Granite plinth & lower red-brick gatehouse
    add_box(objs, "plinth", (0, 0, 0.35), (5.2, 5.2, 0.70), m_white)
    add_box(objs, "base_body", (0, 0, 2.75), (4.5, 4.5, 4.2), m_brick)
    # Recessed dark archway front/back
    add_box(objs, "arch_front", (0, 2.24, 1.55), (1.6, 0.18, 2.4), m_brick_dark)
    add_box(objs, "arch_back", (0, -2.24, 1.55), (1.6, 0.18, 2.4), m_brick_dark)
    add_box(objs, "arch_frame_f", (0, 2.30, 2.85), (2.1, 0.22, 0.32), m_white)
    # Corner white pilasters & cornices
    for sx in (-2.18, 2.18):
        for sy in (-2.18, 2.18):
            add_box(objs, f"pil_{sx}_{sy}", (sx, sy, 2.75), (0.36, 0.36, 4.3), m_white)
    add_box(objs, "cornice_1", (0, 0, 4.95), (4.95, 4.95, 0.32), m_white)

    # White-stone decorative battlements + 4 corner pinnacles
    for sx in (-2.15, 2.15):
        for sy in (-2.15, 2.15):
            add_cone(objs, f"pin_{sx}_{sy}", (sx, sy, 5.75), 0.34, 0.05, 1.35, m_white, verts=4)

    # Clock tier (Kremlin Kuranty)
    add_box(objs, "clock_tier", (0, 0, 6.45), (3.55, 3.55, 2.75), m_brick)
    add_box(objs, "clock_trim_bot", (0, 0, 5.20), (3.85, 3.85, 0.26), m_white)
    add_box(objs, "clock_trim_top", (0, 0, 7.88), (3.90, 3.90, 0.30), m_white)

    # 4 glowing clock dials
    dial_dirs = [
        ((0, 1.82, 6.45), (math.pi * 0.5, 0, 0)),
        ((0, -1.82, 6.45), (math.pi * 0.5, 0, 0)),
        ((1.82, 0, 6.45), (0, math.pi * 0.5, 0)),
        ((-1.82, 0, 6.45), (0, math.pi * 0.5, 0)),
    ]
    for i, (pos, rot) in enumerate(dial_dirs):
        add_cyl(objs, f"dial_bg_{i}", pos, 0.96, 0.12, m_slate, verts=20, rot=rot)
        add_torus(objs, f"dial_rim_{i}", pos, 0.92, 0.09, m_gold, rot=rot)
        # Hands
        if i < 2:
            add_box(objs, f"hand_a_{i}", (pos[0], pos[1] + (0.08 if i == 0 else -0.08), pos[2] + 0.22), (0.09, 0.06, 0.52), m_gold)
            add_box(objs, f"hand_b_{i}", (pos[0] + 0.24, pos[1] + (0.08 if i == 0 else -0.08), pos[2]), (0.48, 0.06, 0.09), m_gold)
        else:
            add_box(objs, f"hand_a_{i}", (pos[0] + (0.08 if i == 2 else -0.08), pos[1], pos[2] + 0.22), (0.06, 0.09, 0.52), m_gold)
            add_box(objs, f"hand_b_{i}", (pos[0] + (0.08 if i == 2 else -0.08), pos[1] + 0.24, pos[2]), (0.06, 0.48, 0.09), m_gold)

    # Octagonal white belfry + green hipped spire
    add_cyl(objs, "belfry", (0, 0, 8.75), 1.52, 1.55, m_white, verts=8)
    add_cone(objs, "spire", (0, 0, 11.15), 1.58, 0.18, 3.45, m_green, verts=8)
    add_cyl(objs, "star_mast", (0, 0, 13.05), 0.11, 0.70, m_gold, verts=8)

    # Ruby Kremlin 5-pointed star (2 intersecting diamonds + glowing core)
    add_box(objs, "star_a", (0, 0, 13.65), (0.95, 0.24, 0.95), m_ruby, rot=(0, math.pi * 0.25, 0))
    add_box(objs, "star_b", (0, 0, 13.65), (0.24, 0.95, 0.95), m_ruby, rot=(math.pi * 0.25, 0, 0))
    add_cyl(objs, "star_core", (0, 0, 13.65), 0.34, 0.32, m_ruby, verts=12)

    return join_and_export(objs, "kremlin_spasskaya.glb")


# 2. ST. BASIL'S CATHEDRAL (fits 3x3 = 6x6 m, height ~11.8 m)
def build_basil():
    clear_scene()
    objs = []
    m_brick = make_mat("BasilBrick", (0.64, 0.21, 0.16), 0.05, 0.68)
    m_white = make_mat("BasilWhite", (0.91, 0.87, 0.78), 0.05, 0.55)
    m_gold = make_mat("BasilGold", (0.96, 0.75, 0.20), 0.88, 0.22, emit=(0.98, 0.74, 0.18), emit_strength=0.6)
    m_blue = make_mat("DomeBlue", (0.12, 0.42, 0.82), 0.30, 0.32, emit=(0.14, 0.45, 0.85), emit_strength=0.25)
    m_green = make_mat("DomeGreen", (0.12, 0.62, 0.36), 0.30, 0.32, emit=(0.14, 0.62, 0.38), emit_strength=0.25)
    m_red = make_mat("DomeRed", (0.82, 0.18, 0.20), 0.30, 0.32, emit=(0.82, 0.22, 0.22), emit_strength=0.25)
    m_saffron = make_mat("DomeSaffron", (0.94, 0.58, 0.14), 0.35, 0.30, emit=(0.94, 0.56, 0.14), emit_strength=0.28)

    # Stepped podium & cruciform lower sanctuary
    add_box(objs, "podium", (0, 0, 0.45), (5.3, 5.3, 0.90), m_white)
    add_box(objs, "body_x", (0, 0, 1.95), (4.8, 3.0, 2.2), m_brick)
    add_box(objs, "body_y", (0, 0, 1.95), (3.0, 4.8, 2.2), m_brick)
    add_box(objs, "white_band", (0, 0, 3.12), (4.5, 4.5, 0.24), m_white)

    # Central octagonal sanctuary & tall tented spire
    add_cyl(objs, "center_drum", (0, 0, 4.55), 1.38, 2.8, m_brick, verts=8)
    add_cyl(objs, "center_kokoshnik", (0, 0, 5.95), 1.48, 0.36, m_white, verts=8)
    add_cone(objs, "center_tent", (0, 0, 7.85), 1.35, 0.28, 3.55, m_white, verts=8)
    add_onion_dome(objs, "dome_center", (0, 0, 9.55), 0.62, 1.35, m_gold, m_gold)

    # 4 corner colorful chapel towers with onion domes
    corners = [
        (1.65, 1.65, m_blue, 4.6),
        (-1.65, -1.65, m_green, 4.6),
        (1.65, -1.65, m_red, 4.3),
        (-1.65, 1.65, m_saffron, 4.3),
    ]
    for i, (cx, cy, dmat, th) in enumerate(corners):
        add_cyl(objs, f"drum_{i}", (cx, cy, th * 0.5 + 1.1), 0.72, th - 1.0, m_brick, verts=8)
        add_cyl(objs, f"collar_{i}", (cx, cy, th + 0.55), 0.80, 0.24, m_white, verts=8)
        add_onion_dome(objs, f"dome_{i}", (cx, cy, th + 0.65), 0.82, 1.65, dmat, m_gold)

    # 4 smaller cardinal domes for unmistakable silhouette
    cards = [
        (0.0, 2.05, m_green),
        (0.0, -2.05, m_blue),
        (2.05, 0.0, m_saffron),
        (-2.05, 0.0, m_red),
    ]
    for i, (cx, cy, dmat) in enumerate(cards):
        add_cyl(objs, f"cdrum_{i}", (cx, cy, 3.55), 0.48, 1.5, m_white, verts=8)
        add_onion_dome(objs, f"cdome_{i}", (cx, cy, 4.25), 0.56, 1.15, dmat, m_gold)

    return join_and_export(objs, "kremlin_basil.glb")


# 3. AI CITADEL (fits 4x4 = 8x8 m, height ~12.8 m)
def build_ai_citadel():
    clear_scene()
    objs = []
    m_obs = make_mat("ObsidianArmor", (0.06, 0.08, 0.11), 0.68, 0.30)
    m_slate = make_mat("CyberSlate", (0.12, 0.16, 0.22), 0.55, 0.36)
    m_em = make_mat("RKNEmerald", (0.18, 0.98, 0.66), 0.2, 0.2, emit=(0.16, 1.0, 0.64), emit_strength=3.2)
    m_crim = make_mat("RKNCrimson", (1.0, 0.18, 0.32), 0.2, 0.2, emit=(1.0, 0.16, 0.32), emit_strength=3.6)

    # Armored octagonal fortress plinth
    add_cyl(objs, "base_plinth", (0, 0, 0.65), 3.75, 1.30, m_obs, verts=8)
    add_cyl(objs, "mid_tier", (0, 0, 2.05), 3.05, 1.65, m_slate, verts=8)
    add_torus(objs, "base_ring", (0, 0, 1.32), 3.45, 0.10, m_em)

    # Central towering monolith core
    add_cyl(objs, "core_shaft", (0, 0, 5.65), 1.45, 7.6, m_obs, verts=8)
    add_cone(objs, "core_crown", (0, 0, 10.65), 1.42, 0.32, 2.6, m_obs, verts=8)

    # 4 colossal slanted SEELE monolith fins around core
    for i in range(4):
        ang = i * math.pi * 0.5 + math.pi * 0.25
        fx = math.cos(ang) * 2.55
        fy = math.sin(ang) * 2.55
        add_box(objs, f"fin_{i}", (fx, fy, 4.85), (1.35, 0.58, 7.4), m_obs, rot=(0, 0, ang))
        add_box(objs, f"fin_glow_{i}", (fx * 1.08, fy * 1.08, 5.35), (0.95, 0.14, 5.8), m_em, rot=(0, 0, ang))

    # Hovering twin holographic halo rings (tilted for anime-boss vibe)
    add_torus(objs, "halo_1", (0, 0, 7.95), 2.85, 0.11, m_em, rot=(0.26, 0.12, 0.0))
    add_torus(objs, "halo_2", (0, 0, 9.35), 2.15, 0.10, m_crim, rot=(-0.28, 0.18, 0.0))

    # Crimson eye prism at crown
    add_box(objs, "eye_core", (0, 0, 12.15), (0.85, 0.85, 0.85), m_crim, rot=(math.pi * 0.25, math.pi * 0.25, 0))

    return join_and_export(objs, "kremlin_ai_citadel.glb")


# 4. KREMLIN TACTICAL BANNER / JAMMER NODE (replaces street metro pavilions on F7)
def build_banner_node():
    clear_scene()
    objs = []
    m_granite = make_mat("NodeGranite", (0.28, 0.26, 0.27), 0.12, 0.65)
    m_brick = make_mat("NodeBrick", (0.48, 0.15, 0.12), 0.08, 0.68)
    m_obs = make_mat("NodeObsidian", (0.09, 0.12, 0.16), 0.65, 0.30)
    m_em = make_mat("NodeEmerald", (0.20, 0.96, 0.72), 0.2, 0.2, emit=(0.18, 1.0, 0.72), emit_strength=3.0)
    m_gold = make_mat("NodeGold", (0.95, 0.75, 0.24), 0.85, 0.25, emit=(1.0, 0.78, 0.25), emit_strength=1.2)

    # Octagonal granite + red-brick Kremlin pedestal
    add_cyl(objs, "ped_granite", (0, 0, 0.22), 1.38, 0.44, m_granite, verts=8)
    add_cyl(objs, "ped_brick", (0, 0, 0.68), 1.08, 0.52, m_brick, verts=8)
    # Central armored obelisk pylon
    add_cone(objs, "obelisk", (0, 0, 2.35), 0.56, 0.22, 2.95, m_obs, verts=4)
    # 4 vertical antenna fins + glowing ring
    for i in range(4):
        ang = i * math.pi * 0.5
        add_box(objs, f"nfin_{i}", (math.cos(ang) * 0.58, math.sin(ang) * 0.58, 1.95), (0.34, 0.10, 1.85), m_obs, rot=(0, 0, ang))
    add_torus(objs, "beacon_ring", (0, 0, 3.15), 0.66, 0.075, m_em)
    add_box(objs, "beacon_gem", (0, 0, 4.15), (0.42, 0.42, 0.42), m_gold, rot=(math.pi * 0.25, math.pi * 0.25, 0))

    return join_and_export(objs, "kremlin_banner_node.glb")


def render_preview():
    clear_scene()
    files = [
        ("kremlin_spasskaya.glb", (-10.0, 0.0, 0.0)),
        ("kremlin_basil.glb", (-3.2, 0.0, 0.0)),
        ("kremlin_ai_citadel.glb", (4.5, 0.0, 0.0)),
        ("kremlin_banner_node.glb", (11.0, 0.0, 0.0)),
    ]
    for fn, loc in files:
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, fn))
        for o in bpy.context.selected_objects:
            o.location = (o.location.x + loc[0], o.location.y + loc[1], o.location.z + loc[2])

    # Ground plane
    bpy.ops.mesh.primitive_plane_add(size=42.0, location=(0.5, 0.0, 0.0))
    gp = bpy.context.active_object
    gp.data.materials.append(make_mat("Ground", (0.08, 0.09, 0.12), 0.1, 0.85))

    # Lighting + World
    world = bpy.data.worlds.new("PreviewWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.04, 0.06, 0.10, 1.0)
    bg.inputs["Strength"].default_value = 0.7

    bpy.ops.object.light_add(type='SUN', location=(8, -14, 18), rotation=(0.75, 0.2, 0.4))
    bpy.context.active_object.data.energy = 3.2
    bpy.ops.object.light_add(type='AREA', location=(-8, -10, 10), rotation=(0.9, 0.0, -0.5))
    bpy.context.active_object.data.energy = 260.0
    bpy.context.active_object.data.size = 8.0

    bpy.ops.object.camera_add(location=(0.5, -24.5, 13.5), rotation=(1.12, 0.0, 0.0))
    cam = bpy.context.active_object
    cam.data.lens = 36
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 640
    scene.render.filepath = PREVIEW_PNG
    bpy.ops.render.render(write_still=True)
    print("PREVIEW_RENDERED:", PREVIEW_PNG)


if __name__ == "__main__":
    build_spasskaya()
    build_basil()
    build_ai_citadel()
    build_banner_node()
    render_preview()
