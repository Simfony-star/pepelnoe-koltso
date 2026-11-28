import bpy
import math
import os
from mathutils import Vector

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
PREVIEW_PNG = r"C:\Users\Simfony\Desktop\ms\art_src\order_assets_preview.png"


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


def add_cyl(objs, name, loc, r, h, mat, verts=14, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    objs.append(o)
    return o


def add_cone(objs, name, loc, r1, r2, h, mat, verts=14, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    objs.append(o)
    return o


def join_and_export(objs, filename, max_x=None, max_y=None):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if len(objs) > 1:
        bpy.ops.object.join()
    merged = bpy.context.active_object
    merged.name = os.path.splitext(filename)[0]
    # Ground to Z=0 and enforce optional exact horizontal footprint fit
    pts = [merged.matrix_world @ Vector(c) for c in merged.bound_box]
    min_z = min(p.z for p in pts)
    merged.location.z -= min_z
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    if max_x is not None and max_y is not None:
        pts2 = [merged.matrix_world @ Vector(c) for c in merged.bound_box]
        sx = max(p.x for p in pts2) - min(p.x for p in pts2)
        sy = max(p.y for p in pts2) - min(p.y for p in pts2)
        scx = min(1.0, max_x / max(0.01, sx))
        scy = min(1.0, max_y / max(0.01, sy))
        if scx < 1.0 or scy < 1.0:
            merged.scale = (scx, scy, min(1.0, (scx + scy) * 0.5))
            bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    tris = sum(len(p.vertices) - 2 for p in merged.data.polygons)
    print(f"EXPORTED {filename}: tris={tris}")


# 1. M1 ARBAT: MID Stalinist Skyscraper (plot 3x3 = 6x6 m -> fit 5.6x5.6)
def build_arbat_mid():
    clear_scene()
    objs = []
    m_stone = make_mat("MIDStone", (0.82, 0.76, 0.65), 0.05, 0.62)
    m_dark = make_mat("MIDGranite", (0.36, 0.32, 0.30), 0.12, 0.68)
    m_win = make_mat("MIDWindow", (0.14, 0.18, 0.24), 0.4, 0.25, emit=(1.0, 0.82, 0.48), emit_strength=0.65)
    m_gold = make_mat("MIDGold", (0.94, 0.72, 0.22), 0.85, 0.26, emit=(1.0, 0.78, 0.26), emit_strength=0.5)

    add_box(objs, "base", (0, 0, 0.6), (5.5, 5.5, 1.2), m_dark)
    add_box(objs, "wing_x", (0, 0, 2.7), (5.4, 2.8, 3.2), m_stone)
    add_box(objs, "wing_y", (0, 0, 2.7), (2.8, 5.4, 3.2), m_stone)
    add_box(objs, "tier1", (0, 0, 4.8), (3.8, 3.8, 4.2), m_stone)
    add_box(objs, "tier2", (0, 0, 7.9), (2.6, 2.6, 3.0), m_stone)
    add_box(objs, "tier3", (0, 0, 10.2), (1.7, 1.7, 2.0), m_stone)
    add_cone(objs, "spire", (0, 0, 12.8), 0.72, 0.06, 3.4, m_gold, verts=8)
    # Glowing window strips & coat of arms medallion
    for z in (2.4, 4.6, 7.5):
        w = 4.6 if z < 3.0 else (3.3 if z < 6.0 else 2.2)
        add_box(objs, f"win_f_{z}", (0, w * 0.5 + 0.05, z), (w * 0.72, 0.08, 0.7), m_win)
        add_box(objs, f"win_b_{z}", (0, -w * 0.5 - 0.05, z), (w * 0.72, 0.08, 0.7), m_win)
    add_cyl(objs, "emblem", (0, 1.94, 5.8), 0.55, 0.14, m_gold, verts=12, rot=(math.pi * 0.5, 0, 0))
    join_and_export(objs, "arbat_mid_tower.glb", 5.6, 5.6)


# 2. M1 ARBAT: Syndicate Street Stage (plot 2x2 = 4x4 m -> fit 3.7x3.7)
def build_arbat_stage():
    clear_scene()
    objs = []
    m_deck = make_mat("StageDeck", (0.16, 0.19, 0.23), 0.35, 0.58)
    m_truss = make_mat("StageTruss", (0.42, 0.47, 0.53), 0.72, 0.35)
    m_spk = make_mat("Speaker", (0.08, 0.09, 0.11), 0.2, 0.65)
    m_cyan = make_mat("NeonCyan", (0.20, 0.94, 1.0), 0.2, 0.2, emit=(0.20, 0.94, 1.0), emit_strength=3.0)
    m_mag = make_mat("NeonMag", (1.0, 0.24, 0.62), 0.2, 0.2, emit=(1.0, 0.24, 0.62), emit_strength=2.6)

    add_box(objs, "deck", (0, 0, 0.42), (3.6, 3.2, 0.84), m_deck)
    for sx in (-1.55, 1.55):
        add_box(objs, f"post_b_{sx}", (sx, -1.35, 2.05), (0.20, 0.20, 2.7), m_truss)
        add_box(objs, f"post_f_{sx}", (sx, 1.30, 2.05), (0.18, 0.18, 2.7), m_truss)
        add_box(objs, f"spk_{sx}", (sx * 0.82, -0.55, 1.45), (0.72, 0.68, 1.25), m_spk)
    add_box(objs, "canopy", (0, 0, 3.45), (3.5, 3.0, 0.20), m_deck)
    add_box(objs, "light_bar_c", (0, 1.38, 3.18), (2.7, 0.14, 0.24), m_cyan)
    add_box(objs, "backdrop_m", (0, -1.32, 2.05), (2.5, 0.12, 1.5), m_mag)
    join_and_export(objs, "arbat_stage.glb", 3.7, 3.7)


# 3. M3 ZIL: 40-Story Half-Built Concrete Frame (plot 4x4 = 8x8 m -> fit 7.4x7.4)
def build_zil_tower40():
    clear_scene()
    objs = []
    m_conc = make_mat("RawConcrete", (0.58, 0.56, 0.52), 0.05, 0.82)
    m_slab = make_mat("SlabLight", (0.72, 0.70, 0.66), 0.05, 0.78)
    m_orange = make_mat("SafetyOrange", (0.95, 0.36, 0.10), 0.15, 0.50, emit=(0.95, 0.38, 0.10), emit_strength=0.4)
    m_banner = make_mat("ZilBanner", (0.14, 0.42, 0.78), 0.1, 0.55, emit=(0.20, 0.58, 0.95), emit_strength=0.45)

    add_box(objs, "core", (0, 0, 6.2), (3.6, 3.6, 12.4), m_conc)
    for i in range(6):
        z = 0.25 + i * 2.15
        add_box(objs, f"slab_{i}", (0, 0, z), (7.2, 7.2, 0.32), m_slab)
        if i >= 1:
            add_box(objs, f"rail_f_{i}", (0, 3.55, z + 0.35), (7.1, 0.10, 0.38), m_orange)
            add_box(objs, f"rail_b_{i}", (0, -3.55, z + 0.35), (7.1, 0.10, 0.38), m_orange)
    for sx in (-3.2, 0.0, 3.2):
        for sy in (-3.2, 3.2):
            add_box(objs, f"col_{sx}_{sy}", (sx, sy, 6.4), (0.48, 0.48, 12.8), m_conc)
    add_box(objs, "banner", (0, 3.64, 7.5), (5.2, 0.14, 2.2), m_banner)
    join_and_export(objs, "zil_tower40.glb", 7.4, 7.4)


# 4. M3 ZIL: Tower Crane (plot 3x3 = 6x6 m -> fit 5.6x5.6)
def build_zil_crane():
    clear_scene()
    objs = []
    m_yel = make_mat("CraneYellow", (0.95, 0.68, 0.12), 0.35, 0.42)
    m_red = make_mat("CraneRed", (0.82, 0.20, 0.14), 0.35, 0.45)
    m_conc = make_mat("Ballast", (0.46, 0.46, 0.48), 0.1, 0.80)
    m_cab = make_mat("CraneCab", (0.20, 0.56, 0.72), 0.4, 0.25, emit=(0.9, 0.85, 0.55), emit_strength=0.6)

    add_box(objs, "ballast", (0, 0, 0.55), (3.4, 3.4, 1.1), m_conc)
    add_box(objs, "mast", (0, 0, 6.2), (1.05, 1.05, 11.4), m_yel)
    add_cone(objs, "apex", (0, 0, 12.6), 0.75, 0.15, 1.6, m_red, verts=4)
    add_box(objs, "cab", (0.85, 0.0, 10.6), (1.0, 1.1, 1.3), m_cab)
    add_box(objs, "jib", (1.2, 0.0, 11.4), (5.4, 0.75, 0.75), m_red)
    add_box(objs, "counter", (-2.1, 0.0, 11.4), (1.5, 1.1, 1.0), m_conc)
    add_box(objs, "cable", (2.8, 0.0, 8.2), (0.08, 0.08, 6.0), m_conc)
    add_box(objs, "hook", (2.8, 0.0, 5.1), (0.55, 0.35, 0.55), m_yel)
    join_and_export(objs, "zil_crane.glb", 5.6, 5.6)


# 5. M3 ZIL: Brick Factory Hall (plot 4x3 = 8x6 m -> fit 7.6x5.6)
def build_zil_hall():
    clear_scene()
    objs = []
    m_brick = make_mat("ZilBrick", (0.54, 0.24, 0.18), 0.08, 0.76)
    m_roof = make_mat("ZilRoof", (0.26, 0.30, 0.34), 0.45, 0.55)
    m_glass = make_mat("ZilGlass", (0.68, 0.78, 0.85), 0.2, 0.25, emit=(1.0, 0.80, 0.45), emit_strength=0.45)
    m_steel = make_mat("ZilSteel", (0.22, 0.24, 0.27), 0.65, 0.42)

    add_box(objs, "hall", (0, 0, 1.85), (7.4, 5.4, 3.7), m_brick)
    for sx in (-2.2, 0.0, 2.2):
        add_box(objs, f"saw_{sx}", (sx, 0, 4.1), (1.9, 5.2, 1.0), m_roof, rot=(0, 0.35, 0))
    add_box(objs, "win_f", (0, 2.74, 2.3), (6.0, 0.10, 1.2), m_glass)
    add_box(objs, "door", (-1.5, 2.74, 0.95), (2.2, 0.14, 1.9), m_steel)
    add_cyl(objs, "chimney", (2.7, -1.8, 3.6), 0.48, 7.2, m_brick, verts=12)
    add_cyl(objs, "chim_band", (2.7, -1.8, 6.6), 0.54, 0.45, m_steel, verts=12)
    join_and_export(objs, "zil_factory_hall.glb", 7.6, 5.6)


# 6. M4 VDNKH: Triumphal Colonnade Arch (plot 2x3 = 4x6 m -> fit 3.6x5.6)
def build_vdnh_arch():
    clear_scene()
    objs = []
    m_cream = make_mat("VdnhCream", (0.90, 0.84, 0.72), 0.05, 0.58)
    m_base = make_mat("VdnhGranite", (0.48, 0.44, 0.40), 0.12, 0.65)
    m_gold = make_mat("VdnhGold", (0.96, 0.76, 0.22), 0.88, 0.24, emit=(1.0, 0.80, 0.28), emit_strength=0.65)

    add_box(objs, "plinth_l", (0, -2.0, 0.4), (3.2, 1.4, 0.8), m_base)
    add_box(objs, "plinth_r", (0, 2.0, 0.4), (3.2, 1.4, 0.8), m_base)
    for sy in (-2.35, -1.65, 1.65, 2.35):
        for sx in (-1.0, 1.0):
            add_cyl(objs, f"col_{sx}_{sy}", (sx, sy, 2.65), 0.28, 3.7, m_cream, verts=12)
    add_box(objs, "entablature", (0, 0, 4.9), (3.5, 5.5, 1.05), m_cream)
    add_box(objs, "attic", (0, 0, 5.8), (2.4, 3.6, 0.85), m_cream)
    add_cyl(objs, "statue_base", (0, 0, 6.45), 0.65, 0.55, m_gold, verts=10)
    add_cone(objs, "statue_sheaf", (0, 0, 7.25), 0.48, 0.12, 1.25, m_gold, verts=10)
    join_and_export(objs, "vdnh_arch.glb", 3.6, 5.6)


# 7. M4 VDNKH: Golden Fountain "Дружба Тарифов" (plot 2x2 = 4x4 m -> fit 3.8x3.8)
def build_vdnh_fountain():
    clear_scene()
    objs = []
    m_gran = make_mat("FntGranite", (0.64, 0.60, 0.54), 0.1, 0.65)
    m_water = make_mat("FntWater", (0.14, 0.58, 0.74), 0.2, 0.18, emit=(0.16, 0.66, 0.84), emit_strength=0.45)
    m_gold = make_mat("FntGold", (0.98, 0.78, 0.20), 0.90, 0.22, emit=(1.0, 0.82, 0.26), emit_strength=0.75)

    add_cyl(objs, "basin", (0, 0, 0.32), 1.85, 0.64, m_gran, verts=8)
    add_cyl(objs, "pool", (0, 0, 0.56), 1.62, 0.22, m_water, verts=8)
    add_cyl(objs, "pedestal", (0, 0, 1.05), 0.88, 0.95, m_gran, verts=8)
    add_cone(objs, "sheaf_bot", (0, 0, 2.05), 0.75, 0.36, 1.25, m_gold, verts=12)
    add_cone(objs, "sheaf_top", (0, 0, 2.95), 0.28, 0.62, 0.85, m_gold, verts=12)
    for i in range(8):
        ang = i * math.pi * 0.25
        add_cyl(objs, f"fig_{i}", (math.cos(ang) * 1.18, math.sin(ang) * 1.18, 1.25), 0.14, 0.88, m_gold, verts=8)
    join_and_export(objs, "vdnh_fountain.glb", 3.8, 3.8)


# 8. M4 VDNKH: Vostok Space Rocket (plot 3x3 = 6x6 m -> fit 5.4x5.4)
def build_vdnh_rocket():
    clear_scene()
    objs = []
    m_dark = make_mat("StandSteel", (0.24, 0.28, 0.34), 0.68, 0.42)
    m_silv = make_mat("VostokSilver", (0.86, 0.89, 0.92), 0.55, 0.28)
    m_orng = make_mat("VostokOrange", (0.96, 0.44, 0.12), 0.25, 0.35, emit=(1.0, 0.48, 0.14), emit_strength=0.6)

    add_box(objs, "plinth", (0, 0, 0.65), (4.6, 4.6, 1.3), m_dark)
    add_cone(objs, "truss", (0, 0, 2.65), 1.9, 0.85, 2.8, m_dark, verts=4)
    add_cyl(objs, "core_body", (0, 0, 7.6), 0.58, 7.6, m_silv, verts=14)
    add_cone(objs, "nose", (0, 0, 12.2), 0.58, 0.08, 1.8, m_silv, verts=14)
    for i in range(4):
        ang = i * math.pi * 0.5 + math.pi * 0.25
        bx = math.cos(ang) * 0.88
        by = math.sin(ang) * 0.88
        add_cone(objs, f"boost_{i}", (bx, by, 5.8), 0.42, 0.14, 4.4, m_silv, verts=10)
        add_cyl(objs, f"nozz_{i}", (bx, by, 3.55), 0.30, 0.32, m_orng, verts=10)
    add_cyl(objs, "ring_o", (0, 0, 9.8), 0.62, 0.45, m_orng, verts=14)
    join_and_export(objs, "vdnh_rocket.glb", 5.4, 5.4)


# 9. M5 MSU: Main Building Stalinist Skyscraper (plot 5x4 = 10x8 m -> fit 9.4x7.4)
def build_msu_main():
    clear_scene()
    objs = []
    m_sand = make_mat("MSUSandstone", (0.84, 0.78, 0.68), 0.05, 0.62)
    m_base = make_mat("MSUGranite", (0.42, 0.38, 0.36), 0.12, 0.68)
    m_win = make_mat("MSUWindow", (0.16, 0.22, 0.30), 0.35, 0.28, emit=(1.0, 0.86, 0.54), emit_strength=0.7)
    m_gold = make_mat("MSUGold", (0.96, 0.78, 0.24), 0.88, 0.22, emit=(1.0, 0.82, 0.28), emit_strength=1.1)

    add_box(objs, "plinth", (0, 0, 0.6), (9.3, 7.2, 1.2), m_base)
    add_box(objs, "wings", (0, 0, 2.7), (9.0, 4.4, 3.2), m_sand)
    for sx in (-3.6, 3.6):
        add_box(objs, f"side_t_{sx}", (sx, 0, 5.2), (2.0, 3.2, 4.6), m_sand)
        add_cone(objs, f"side_sp_{sx}", (sx, 0, 8.2), 0.55, 0.06, 1.6, m_gold, verts=8)
    add_box(objs, "center_1", (0, 0, 5.4), (4.6, 5.4, 5.8), m_sand)
    add_box(objs, "center_2", (0, 0, 9.6), (3.0, 3.0, 3.4), m_sand)
    add_cyl(objs, "rotunda", (0, 0, 12.1), 1.15, 1.8, m_sand, verts=12)
    add_cone(objs, "spire", (0, 0, 14.6), 0.68, 0.08, 3.4, m_gold, verts=8)
    add_box(objs, "star", (0, 0, 16.5), (0.75, 0.24, 0.75), m_gold, rot=(0, math.pi * 0.25, 0))
    add_box(objs, "win_c", (0, 2.74, 5.4), (3.4, 0.08, 3.8), m_win)
    add_box(objs, "win_b", (0, -2.74, 5.4), (3.4, 0.08, 3.8), m_win)
    join_and_export(objs, "msu_main.glb", 9.4, 7.4)


# 10. M5 MSU: Sparrow Hills Overlook Balustrade (plot 3x2 = 6x4 m -> fit 5.6x3.6)
def build_msu_overlook():
    clear_scene()
    objs = []
    m_gran = make_mat("OverlookGranite", (0.68, 0.64, 0.58), 0.1, 0.66)
    m_iron = make_mat("LampIron", (0.14, 0.17, 0.20), 0.75, 0.35)
    m_glow = make_mat("LampWarm", (1.0, 0.88, 0.60), 0.1, 0.2, emit=(1.0, 0.86, 0.56), emit_strength=2.5)

    add_box(objs, "terrace", (0, 0, 0.36), (5.5, 3.4, 0.72), m_gran)
    add_box(objs, "rail_top", (0, 1.42, 1.25), (5.4, 0.34, 0.18), m_gran)
    for sx in (-2.4, -1.2, 0.0, 1.2, 2.4):
        add_box(objs, f"bal_{sx}", (sx, 1.42, 0.96), (0.28, 0.28, 0.48), m_gran)
    for sx in (-2.2, 2.2):
        add_cyl(objs, f"pole_{sx}", (sx, -1.1, 1.85), 0.08, 2.4, m_iron, verts=8)
        add_cyl(objs, f"globe_{sx}", (sx, -1.1, 3.15), 0.24, 0.34, m_glow, verts=10)
    join_and_export(objs, "msu_overlook.glb", 5.6, 3.6)


# 11. M2 MAYAKOVSKAYA: Iconic Stainless-Steel Ribbed Arch Pillar
def build_mayak_arch():
    clear_scene()
    objs = []
    m_steel = make_mat("MayakSteel", (0.78, 0.82, 0.86), 0.85, 0.22)
    m_rhod = make_mat("RhodonitePink", (0.64, 0.28, 0.34), 0.15, 0.38)
    m_lamp = make_mat("MayakWarm", (1.0, 0.92, 0.72), 0.1, 0.2, emit=(1.0, 0.90, 0.68), emit_strength=2.4)

    add_box(objs, "plinth", (0, 0, 0.22), (1.35, 1.35, 0.44), m_rhod)
    add_box(objs, "core", (0, 0, 1.65), (0.98, 0.98, 2.55), m_rhod)
    for sx in (-0.52, 0.52):
        add_box(objs, f"rib_x_{sx}", (sx, 0, 1.68), (0.16, 1.12, 2.65), m_steel)
    for sy in (-0.52, 0.52):
        add_box(objs, f"rib_y_{sy}", (0, sy, 1.68), (1.12, 0.16, 2.65), m_steel)
    add_box(objs, "cap", (0, 0, 3.05), (1.42, 1.42, 0.28), m_steel)
    add_cyl(objs, "lamp", (0, 0, 3.24), 0.44, 0.14, m_lamp, verts=12)
    join_and_export(objs, "mayak_steel_arch.glb", 1.45, 1.45)


# 12. M6 GOST-74: Soviet BESM-6 Mainframe Tape Cabinet
def build_gost_mainframe():
    clear_scene()
    objs = []
    m_olive = make_mat("SovietOlive", (0.28, 0.34, 0.28), 0.35, 0.52)
    m_dark = make_mat("PanelDark", (0.12, 0.15, 0.14), 0.45, 0.42)
    m_tape = make_mat("TapeReel", (0.76, 0.78, 0.80), 0.75, 0.28)
    m_grn = make_mat("PhosphorGreen", (0.24, 1.0, 0.46), 0.15, 0.2, emit=(0.24, 1.0, 0.46), emit_strength=2.8)

    add_box(objs, "cab", (0, 0, 1.30), (1.75, 1.05, 2.60), m_olive)
    add_box(objs, "face", (0, 0.54, 1.55), (1.48, 0.06, 1.85), m_dark)
    add_cyl(objs, "reel_l", (-0.38, 0.59, 2.02), 0.26, 0.08, m_tape, verts=14, rot=(math.pi * 0.5, 0, 0))
    add_cyl(objs, "reel_r", (0.38, 0.59, 2.02), 0.26, 0.08, m_tape, verts=14, rot=(math.pi * 0.5, 0, 0))
    add_box(objs, "crt", (0, 0.58, 1.25), (0.95, 0.06, 0.42), m_grn)
    join_and_export(objs, "gost_mainframe_bank.glb", 1.8, 1.15)


# 13. M6 GOST-74: Lead Analog Breaker Switch Core (3x3 = 6x6 m -> fit 5.6x5.6)
def build_gost_breaker():
    clear_scene()
    objs = []
    m_iron = make_mat("CastIron", (0.18, 0.21, 0.20), 0.65, 0.45)
    m_olive = make_mat("GostOlive", (0.30, 0.38, 0.30), 0.38, 0.48)
    m_copper = make_mat("BusCopper", (0.82, 0.44, 0.20), 0.88, 0.28)
    m_red = make_mat("SwitchCrimson", (0.92, 0.14, 0.14), 0.25, 0.32, emit=(1.0, 0.18, 0.18), emit_strength=1.8)
    m_grn = make_mat("GostGlow", (0.28, 1.0, 0.48), 0.15, 0.2, emit=(0.28, 1.0, 0.48), emit_strength=3.0)

    add_box(objs, "plinth", (0, 0, 0.45), (5.5, 5.5, 0.90), m_iron)
    add_box(objs, "console", (0, -0.4, 2.35), (4.6, 3.2, 3.1), m_olive)
    # 3 giant copper busbar pillars
    for sx in (-1.5, 0.0, 1.5):
        add_cyl(objs, f"bus_{sx}", (sx, -1.2, 4.35), 0.24, 1.8, m_copper, verts=12)
        add_cyl(objs, f"bulb_{sx}", (sx, -1.2, 5.25), 0.32, 0.42, m_grn, verts=10)
    # Iconic giant analog knife-switch handle tilted forward
    add_box(objs, "lever_l", (-1.1, 1.45, 2.75), (0.24, 1.8, 0.28), m_iron, rot=(0.45, 0, 0))
    add_box(objs, "lever_r", (1.1, 1.45, 2.75), (0.24, 1.8, 0.28), m_iron, rot=(0.45, 0, 0))
    add_cyl(objs, "handle", (0, 2.15, 3.15), 0.26, 2.8, m_red, verts=12, rot=(0, math.pi * 0.5, 0))
    add_box(objs, "dial_strip", (0, 1.24, 1.65), (3.6, 0.08, 0.65), m_grn)
    join_and_export(objs, "gost_analog_breaker.glb", 5.6, 5.6)


def render_preview():
    clear_scene()
    row1 = [
        ("arbat_mid_tower.glb", (-16, 4, 0)),
        ("arbat_stage.glb", (-9, 4, 0)),
        ("zil_tower40.glb", (-2, 4, 0)),
        ("zil_crane.glb", (6, 4, 0)),
        ("zil_factory_hall.glb", (14, 4, 0)),
    ]
    row2 = [
        ("vdnh_arch.glb", (-16, -6, 0)),
        ("vdnh_fountain.glb", (-10, -6, 0)),
        ("vdnh_rocket.glb", (-3, -6, 0)),
        ("msu_main.glb", (5, -6, 0)),
        ("gost_analog_breaker.glb", (14, -6, 0)),
    ]
    for fn, loc in row1 + row2:
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, fn))
        for o in bpy.context.selected_objects:
            o.location = (o.location.x + loc[0], o.location.y + loc[1], o.location.z + loc[2])

    bpy.ops.mesh.primitive_plane_add(size=60.0, location=(0, 0, 0))
    world = bpy.data.worlds.new("W")
    bpy.context.scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.06, 0.08, 0.12, 1.0)
    bpy.ops.object.light_add(type='SUN', location=(12, -20, 24), rotation=(0.75, 0.2, 0.4))
    bpy.context.active_object.data.energy = 3.2
    bpy.ops.object.camera_add(location=(0.0, -34.0, 20.0), rotation=(1.05, 0.0, 0.0))
    cam = bpy.context.active_object
    cam.data.lens = 32
    bpy.context.scene.camera = cam
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x = 1280
    sc.render.resolution_y = 640
    sc.render.filepath = PREVIEW_PNG
    bpy.ops.render.render(write_still=True)
    print("ORDER_PREVIEW_OK:", PREVIEW_PNG)


if __name__ == "__main__":
    build_arbat_mid()
    build_arbat_stage()
    build_zil_tower40()
    build_zil_crane()
    build_zil_hall()
    build_vdnh_arch()
    build_vdnh_fountain()
    build_vdnh_rocket()
    build_msu_main()
    build_msu_overlook()
    build_mayak_arch()
    build_gost_mainframe()
    build_gost_breaker()
    render_preview()
