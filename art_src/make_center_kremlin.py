import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler

OUT_PATH = r"C:\Users\Simfony\Desktop\ms\assets\models\center_kremlin.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.06, roughness=0.65, emit=None, emit_strength=0.0):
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


def add_mesh_obj(objs, name, bm, mat):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    objs.append(obj)
    return obj


def add_box(objs, name, loc, size, mat, rot=(0.0, 0.0, 0.0), bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect='EDGES', clamp_overlap=True)
    if rot != (0.0, 0.0, 0.0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, 'XYZ').to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_mesh_obj(objs, name, bm, mat)


def add_cyl(objs, name, loc, r1, r2, h, mat, verts=16, rot=(0.0, 0.0, 0.0)):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts, radius1=r1, radius2=r2, depth=h)
    if rot != (0.0, 0.0, 0.0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, 'XYZ').to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_mesh_obj(objs, name, bm, mat)


def add_onion_dome(objs, name, loc_xyz, radius, height, mat_gold):
    """Compact gilded Russian onion dome + cross."""
    bm = bmesh.new()
    segs = 14
    rings = 7

    def profile(t):
        if t < 0.16:
            r = radius * (0.64 + 0.34 * (t / 0.16))
        elif t < 0.46:
            u = (t - 0.16) / 0.30
            r = radius * (0.98 + 0.10 * math.sin(u * math.pi))
        else:
            u = (t - 0.46) / 0.54
            r = radius * 0.98 * pow(max(0.0, 1.0 - u), 1.6) + 0.015
        return r, height * t

    rows = []
    for ri in range(rings + 1):
        t = ri / rings
        r, z = profile(t)
        ring = []
        for s in range(segs):
            a = (s / segs) * math.tau
            p = Vector((loc_xyz[0] + math.cos(a) * r, loc_xyz[1] + math.sin(a) * r, loc_xyz[2] + z))
            ring.append(bm.verts.new(p))
        rows.append(ring)
    for ri in range(rings):
        for s in range(segs):
            ns = (s + 1) % segs
            bm.faces.new((rows[ri][s], rows[ri][ns], rows[ri + 1][ns], rows[ri + 1][s]))
    add_mesh_obj(objs, name + "_dome", bm, mat_gold)
    top_z = loc_xyz[2] + height
    add_cyl(objs, name + "_spire", (loc_xyz[0], loc_xyz[1], top_z + 0.28), 0.035, 0.018, 0.56, mat_gold, verts=6)
    add_box(objs, name + "_cross", (loc_xyz[0], loc_xyz[1], top_z + 0.40), (0.28, 0.04, 0.045), mat_gold)


def add_ruby_star(objs, name, loc, radius, mat_ruby, mat_gold):
    bm = bmesh.new()
    front = bm.verts.new(Vector((radius * 0.26, 0.0, 0.0)) + Vector(loc))
    back = bm.verts.new(Vector((-radius * 0.26, 0.0, 0.0)) + Vector(loc))
    ring = []
    for i in range(10):
        ang = math.pi * 0.5 + i * (math.tau / 10.0)
        r = radius if (i % 2 == 0) else radius * 0.40
        ring.append(bm.verts.new(Vector((0.0, math.cos(ang) * r, math.sin(ang) * r)) + Vector(loc)))
    for i in range(10):
        v0 = ring[i]
        v1 = ring[(i + 1) % 10]
        bm.faces.new((front, v0, v1))
        bm.faces.new((back, v1, v0))
    add_mesh_obj(objs, name + "_ruby", bm, mat_ruby)
    add_cyl(objs, name + "_mount", (loc[0], loc[1], loc[2] - radius * 0.8), 0.11, 0.06, 0.44, mat_gold, verts=8)


def add_corner_tower(objs, name, x, y, round_tower, m_brick, m_brick_dk, m_stone, m_roof, m_gold):
    if round_tower:
        add_cyl(objs, name + "_plinth", (x, y, 0.85), 0.88, 0.82, 1.15, m_stone, verts=16)
        add_cyl(objs, name + "_shaft", (x, y, 2.35), 0.76, 0.74, 2.05, m_brick, verts=16)
        add_cyl(objs, name + "_cornice", (x, y, 3.45), 0.86, 0.80, 0.24, m_stone, verts=16)
        add_cyl(objs, name + "_watch", (x, y, 3.85), 0.56, 0.56, 0.62, m_brick_dk, verts=12)
        add_cyl(objs, name + "_roof", (x, y, 5.10), 0.72, 0.06, 1.95, m_roof, verts=12)
        add_cyl(objs, name + "_fin", (x, y, 6.25), 0.05, 0.02, 0.45, m_gold, verts=8)
    else:
        add_box(objs, name + "_plinth", (x, y, 0.85), (1.62, 1.62, 1.10), m_stone, bevel=0.03)
        add_box(objs, name + "_shaft", (x, y, 2.35), (1.42, 1.42, 2.00), m_brick, bevel=0.03)
        add_box(objs, name + "_cornice", (x, y, 3.42), (1.60, 1.60, 0.24), m_stone, bevel=0.02)
        add_box(objs, name + "_watch", (x, y, 3.86), (1.06, 1.06, 0.68), m_brick_dk)
        add_cyl(objs, name + "_roof", (x, y, 5.12), 0.82, 0.06, 1.90, m_roof, verts=4, rot=(0.0, 0.0, math.pi * 0.25))
        add_cyl(objs, name + "_fin", (x, y, 6.22), 0.05, 0.02, 0.45, m_gold, verts=8)


def build_center_kremlin():
    clear_scene()
    objs = []

    # Authentic Kremlin materials (matte red brick kept <= 0.46 R so no accidental brick glow!)
    m_brick = make_mat("KrBrick", (0.46, 0.14, 0.11), 0.04, 0.80)
    m_brick_dk = make_mat("KrBrickDk", (0.33, 0.10, 0.08), 0.04, 0.84)
    m_stone = make_mat("KrStone", (0.86, 0.83, 0.77), 0.04, 0.68)
    m_stone_dk = make_mat("KrStoneDk", (0.64, 0.60, 0.54), 0.04, 0.76)
    m_courtyard = make_mat("KrCourtyard", (0.69, 0.64, 0.56), 0.02, 0.86)
    m_lawn = make_mat("KrLawn", (0.24, 0.38, 0.19), 0.02, 0.90)
    m_roof = make_mat("KrRoof", (0.10, 0.35, 0.25), 0.22, 0.44)
    m_dome_green = make_mat("KrDomeGreen", (0.28, 0.56, 0.42), 0.18, 0.42)
    m_senate = make_mat("KrSenate", (0.90, 0.79, 0.46), 0.04, 0.72)
    m_palace = make_mat("KrPalace", (0.92, 0.86, 0.66), 0.04, 0.68)
    m_cathedral = make_mat("KrCathedral", (0.91, 0.89, 0.84), 0.04, 0.66)
    m_gold = make_mat("KrGold", (0.95, 0.77, 0.24), 0.88, 0.20, (0.94, 0.72, 0.20), 0.28)
    m_clock = make_mat("KrClock", (0.04, 0.06, 0.11), 0.30, 0.24)
    m_gate = make_mat("KrGate", (0.08, 0.07, 0.08), 0.55, 0.48)
    m_win = make_mat("KrWin", (0.18, 0.23, 0.28), 0.20, 0.32)
    m_ruby = make_mat("KrRuby", (0.96, 0.06, 0.12), 0.24, 0.14, (1.0, 0.10, 0.16), 4.0)

    # Footprint strictly inside X in [-5.4, 5.4], Y_blender in [-6.3, 6.3] (PLOTS["kremlin"] = 12x14 world units)
    half_x = 4.55
    half_y = 5.40

    # 1. Stepped stone foundation + solid courtyard cobblestone deck (no hollow gaps!)
    add_box(objs, "PlinthBase", (0.0, 0.0, 0.18), (10.5, 12.2, 0.36), m_stone_dk, bevel=0.04)
    add_box(objs, "CourtyardDeck", (0.0, 0.0, 0.40), (9.3, 11.0, 0.16), m_courtyard)
    # Interior garden lawns along West & South inner edges
    add_box(objs, "GardenWest", (-3.55, 0.2, 0.49), (1.1, 7.6, 0.04), m_lawn)
    add_box(objs, "GardenSouth", (0.6, -4.55, 0.49), (5.8, 0.9, 0.04), m_lawn)

    # 2. Continuous 4-sided Red-Brick Kremlin Walls + White-Stone Cornice + Swallowtail Merlons
    wall_h = 1.95
    wall_z = 0.42 + wall_h * 0.5
    wall_top = 0.42 + wall_h
    wall_specs = [
        ("East",  ( half_x, 0.0, wall_z), (0.58, half_y * 2.0, wall_h), False),
        ("West",  (-half_x, 0.0, wall_z), (0.58, half_y * 2.0, wall_h), False),
        ("North", (0.0,  half_y, wall_z), (half_x * 2.0, 0.58, wall_h), True),
        ("South", (0.0, -half_y, wall_z), (half_x * 2.0, 0.58, wall_h), True),
    ]
    for wname, loc, sz, horiz in wall_specs:
        add_box(objs, f"Wall_{wname}", loc, sz, m_brick, bevel=0.02)
        cap_sz = (sz[0] + 0.06, sz[1] + 0.06, 0.14)
        add_box(objs, f"WallCap_{wname}", (loc[0], loc[1], wall_top + 0.05), cap_sz, m_stone)
        # Merlons (zubtsy)
        span = (half_x * 2.0 - 1.6) if horiz else (half_y * 2.0 - 1.6)
        n_m = 10 if horiz else 12
        for mi in range(n_m):
            u = -span * 0.5 + (mi + 0.5) * (span / n_m)
            mx = u if horiz else (loc[0] + (0.14 if loc[0] > 0 else -0.14))
            my = (loc[1] + (0.14 if loc[1] > 0 else -0.14)) if horiz else u
            # Skip merlons right through Spasskaya footprint on East wall
            if wname == "East" and abs(my - 0.35) < 1.25:
                continue
            msz = (0.36, 0.18, 0.24) if horiz else (0.18, 0.36, 0.24)
            add_box(objs, f"MerlonB_{wname}_{mi}", (mx, my, wall_top + 0.22), msz, m_brick)
            for sgn in (-0.10, 0.10):
                px = mx + (sgn if horiz else 0.0)
                py = my + (0.0 if horiz else sgn)
                psz = (0.12, 0.18, 0.26) if horiz else (0.18, 0.12, 0.26)
                add_box(objs, f"MerlonT_{wname}_{mi}_{sgn}", (px, py, wall_top + 0.42), psz, m_brick)

    # 3. Four Corner Towers + West Borovitskaya Gate Tower
    add_corner_tower(objs, "Tower_SE",  half_x, -half_y, True,  m_brick, m_brick_dk, m_stone, m_roof, m_gold)
    add_corner_tower(objs, "Tower_SW", -half_x, -half_y, True,  m_brick, m_brick_dk, m_stone, m_roof, m_gold)
    add_corner_tower(objs, "Tower_NE",  half_x,  half_y, False, m_brick, m_brick_dk, m_stone, m_roof, m_gold)
    add_corner_tower(objs, "Tower_NW", -half_x,  half_y, False, m_brick, m_brick_dk, m_stone, m_roof, m_gold)
    add_corner_tower(objs, "Tower_W",  -half_x, -0.40,   False, m_brick, m_brick_dk, m_stone, m_roof, m_gold)

    # 4. Hero Spasskaya Tower centered cleanly in the East wall facing Red Square!
    sp_x, sp_y = half_x + 0.08, 0.35
    add_box(objs, "Sp_Plinth", (sp_x, sp_y, 0.72), (2.45, 2.45, 0.72), m_stone, bevel=0.04)
    add_box(objs, "Sp_Body",   (sp_x, sp_y, 2.38), (2.05, 2.05, 2.68), m_brick, bevel=0.03)
    # Gate arch facing East (+X) toward Red Square & West (-X) toward courtyard
    for sgn in (1.0, -1.0):
        add_box(objs, f"Sp_PortFrame_{sgn}", (sp_x + sgn * 1.04, sp_y, 1.48), (0.22, 1.24, 1.72), m_stone)
        add_box(objs, f"Sp_Gate_{sgn}", (sp_x + sgn * 1.09, sp_y, 1.38), (0.16, 0.76, 1.38), m_gate)
        add_cyl(objs, f"Sp_GateArch_{sgn}", (sp_x + sgn * 1.09, sp_y, 2.02), 0.38, 0.38, 0.16, m_gate, verts=12, rot=(0.0, math.pi * 0.5, 0.0))
        add_box(objs, f"Sp_Icon_{sgn}", (sp_x + sgn * 1.08, sp_y, 2.75), (0.16, 0.56, 0.42), m_gold)
    # Stone belt + Gothic corner pinnacles
    add_box(objs, "Sp_Belt", (sp_x, sp_y, 3.82), (2.28, 2.28, 0.24), m_stone, bevel=0.02)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            px, py = sp_x + sx * 1.02, sp_y + sy * 1.02
            add_cyl(objs, f"Sp_Pin_{sx}_{sy}", (px, py, 4.42), 0.16, 0.03, 0.95, m_stone, verts=6)
    # Clock tier with 4 ornate Kremlin Chime faces
    add_box(objs, "Sp_ClockTier", (sp_x, sp_y, 4.92), (1.68, 1.68, 1.98), m_brick, bevel=0.02)
    add_box(objs, "Sp_ClockCap",  (sp_x, sp_y, 6.00), (1.92, 1.92, 0.22), m_stone, bevel=0.02)
    for side in range(4):
        a = side * math.pi * 0.5
        nx, ny = math.cos(a), math.sin(a)
        rot_c = (0.0, math.pi * 0.5, a)
        add_cyl(objs, f"Sp_ClockDial_{side}", (sp_x + nx * 0.86, sp_y + ny * 0.86, 4.92), 0.54, 0.54, 0.10, m_clock, verts=18, rot=rot_c)
        add_cyl(objs, f"Sp_ClockRim_{side}",  (sp_x + nx * 0.84, sp_y + ny * 0.84, 4.92), 0.62, 0.62, 0.08, m_gold,  verts=18, rot=rot_c)
        add_box(objs, f"Sp_HandV_{side}",     (sp_x + nx * 0.92, sp_y + ny * 0.92, 5.06), (0.05, 0.05, 0.36), m_gold, rot=(0.0, 0.0, a))
        add_box(objs, f"Sp_HandH_{side}",     (sp_x + nx * 0.92 + math.sin(a) * 0.12, sp_y + ny * 0.92 - math.cos(a) * 0.12, 4.92), (0.05, 0.28, 0.05), m_gold, rot=(0.0, 0.0, a))
    # Octagonal belfry + ribbed emerald tent roof + glowing ruby Kremlin Star
    add_cyl(objs, "Sp_BelfryBase", (sp_x, sp_y, 6.24), 1.04, 0.98, 0.26, m_stone, verts=8)
    add_cyl(objs, "Sp_BelfryCore", (sp_x, sp_y, 6.84), 0.56, 0.56, 0.96, m_brick_dk, verts=8)
    for bi in range(8):
        ba = bi * (math.tau / 8.0) + math.pi / 8.0
        add_cyl(objs, f"Sp_BelCol_{bi}", (sp_x + math.cos(ba) * 0.84, sp_y + math.sin(ba) * 0.84, 6.84), 0.10, 0.09, 0.98, m_stone, verts=8)
    add_cyl(objs, "Sp_BelfryCap", (sp_x, sp_y, 7.42), 1.02, 0.92, 0.22, m_stone, verts=8)
    add_cyl(objs, "Sp_Tent",      (sp_x, sp_y, 8.65), 0.94, 0.10, 2.30, m_roof, verts=8)
    add_cyl(objs, "Sp_Spire",     (sp_x, sp_y, 10.12), 0.10, 0.05, 0.72, m_gold, verts=8)
    add_ruby_star(objs, "Sp_Star", (sp_x, sp_y, 10.90), 0.56, m_ruby, m_gold)

    # 5. Interior Ensemble: Senate Palace (North), Grand Kremlin Palace (SW), Uspensky Cathedral & Ivan Bell Tower (Center)
    # 5a. Kremlin Senate (yellow neoclassical facade + emerald rotunda dome in North court)
    add_box(objs, "Senate_Body", (0.15, 2.75, 1.32), (4.85, 3.10, 1.72), m_senate, bevel=0.03)
    add_box(objs, "Senate_Trim", (0.15, 2.75, 2.22), (5.05, 3.28, 0.18), m_stone)
    add_box(objs, "Senate_Roof", (0.15, 2.75, 2.42), (4.55, 2.85, 0.26), m_roof)
    add_box(objs, "Senate_Portico", (2.58, 2.75, 1.32), (0.36, 1.45, 1.68), m_stone)
    add_cyl(objs, "Senate_Drum", (0.15, 2.75, 2.75), 0.98, 0.96, 0.54, m_stone, verts=16)
    add_cyl(objs, "Senate_Dome", (0.15, 2.75, 3.28), 0.96, 0.26, 0.62, m_dome_green, verts=16)
    add_cyl(objs, "Senate_Mast", (0.15, 2.75, 4.00), 0.04, 0.025, 0.95, m_gold, verts=8)
    add_box(objs, "Senate_Flag", (0.40, 2.75, 4.30), (0.48, 0.05, 0.28), m_gold)
    for wx in (-1.4, -0.5, 0.4, 1.3):
        add_box(objs, f"Senate_Win_{wx}", (wx, 1.18, 1.42), (0.40, 0.08, 0.84), m_win)

    # 5b. Grand Kremlin Palace (cream-gold long palace overlooking South-West court)
    add_box(objs, "Palace_Body", (-1.15, -3.55, 1.35), (4.10, 1.65, 1.78), m_palace, bevel=0.03)
    add_box(objs, "Palace_Cornice", (-1.15, -3.55, 2.30), (4.26, 1.80, 0.16), m_stone)
    add_box(objs, "Palace_Roof", (-1.15, -3.55, 2.52), (3.85, 1.45, 0.30), m_roof)
    add_box(objs, "Palace_Cupola", (-1.15, -3.55, 2.85), (0.75, 0.75, 0.42), m_palace)
    add_cyl(objs, "Palace_Cap", (-1.15, -3.55, 3.22), 0.42, 0.04, 0.42, m_dome_green, verts=8)
    for wx in (-2.5, -1.8, -1.1, -0.4, 0.2):
        add_box(objs, f"Palace_Win_{wx}", (wx, -4.39, 1.42), (0.34, 0.08, 0.82), m_win)

    # 5c. Uspensky Cathedral (white-stone + 5 gilded onion domes in center court)
    ux, uy = -1.25, -0.65
    add_box(objs, "Usp_Body", (ux, uy, 1.48), (2.55, 2.85, 2.02), m_cathedral, bevel=0.03)
    add_box(objs, "Usp_Cornice", (ux, uy, 2.54), (2.70, 3.00, 0.16), m_stone)
    add_cyl(objs, "Usp_MainDrum", (ux, uy, 2.95), 0.56, 0.54, 0.72, m_cathedral, verts=12)
    add_onion_dome(objs, "Usp_MainDome", (ux, uy, 3.30), 0.64, 0.82, m_gold)
    for dx in (-0.74, 0.74):
        for dy in (-0.82, 0.82):
            add_cyl(objs, f"Usp_Drum_{dx}_{dy}", (ux + dx, uy + dy, 2.82), 0.32, 0.30, 0.48, m_cathedral, verts=10)
            add_onion_dome(objs, f"Usp_Dome_{dx}_{dy}", (ux + dx, uy + dy, 3.05), 0.36, 0.52, m_gold)

    # 5d. Ivan the Great Bell Tower (tall white octagonal belfry with golden cupola)
    ix, iy = 1.45, -1.45
    add_box(objs, "Ivan_Base", (ix, iy, 0.86), (1.58, 1.58, 0.84), m_stone, bevel=0.03)
    add_cyl(objs, "Ivan_Tier1", (ix, iy, 2.52), 0.68, 0.64, 2.50, m_cathedral, verts=8)
    add_cyl(objs, "Ivan_Belt1", (ix, iy, 3.82), 0.74, 0.70, 0.18, m_stone, verts=8)
    add_cyl(objs, "Ivan_Tier2", (ix, iy, 4.70), 0.54, 0.50, 1.60, m_cathedral, verts=8)
    add_cyl(objs, "Ivan_Drum",  (ix, iy, 5.75), 0.42, 0.42, 0.56, m_gold, verts=10)
    add_onion_dome(objs, "Ivan_Dome", (ix, iy, 6.02), 0.50, 0.74, m_gold)

    # Join & export Y-up GLB
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format='GLB',
        use_selection=True,
        export_materials='EXPORT',
        export_yup=True,
    )
    print(f"EXPORTED {OUT_PATH} ({os.path.getsize(OUT_PATH)} bytes, polys={len(obj.data.polygons)})")


if __name__ == "__main__":
    build_center_kremlin()
