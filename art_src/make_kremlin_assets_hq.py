import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\kremlin_hq_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.08, roughness=0.58, emit=None, emit_strength=0.0):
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


def add_torus(objs, name, loc, major_r, minor_r, mat, segs=32, minor_segs=10, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=segs, minor_segments=minor_segs,
        major_radius=major_r, minor_radius=minor_r,
        location=loc, rotation=rot
    )
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    objs.append(o)
    return o


def add_sculpted_onion_dome(objs, name, base_loc, radius, height, mat_a, mat_b, mat_gold, ribs=12, twist=0.85, striped=True, rings=9):
    """True architectural Russian onion dome with S-curve profile, 3D sculpted helical/melon ribs, alternating colors & Orthodox cross."""
    bm_a = bmesh.new()
    bm_b = bmesh.new()
    segs = ribs * 2

    def profile(t):
        # Authentic onion dome curve: narrow neck -> full bulb -> pinched S-curve spire
        if t < 0.14:
            r = radius * (0.62 + 0.34 * (t / 0.14))
        elif t < 0.45:
            u = (t - 0.14) / 0.31
            r = radius * (0.96 + 0.12 * math.sin(u * math.pi))
        else:
            u = (t - 0.45) / 0.55
            r = radius * 0.96 * pow(max(0.0, 1.0 - u), 1.65) + 0.015
        z = height * t
        return r, z

    # Build alternating vertical/helical gore strips with 3D rib protrusion
    for s in range(segs):
        bm = bm_a if (not striped or (s % 2 == 0)) else bm_b
        ang0 = (s / segs) * math.tau
        ang1 = ((s + 1) / segs) * math.tau
        ang_m = (ang0 + ang1) * 0.5
        ring_rows = []
        for ri in range(rings + 1):
            t = ri / rings
            r_base, z = profile(t)
            tw = twist * t * math.pi * (1.0 - 0.25 * t)
            rib_bulge = 1.0 + 0.14 * math.sin(t * math.pi)
            p0 = Vector((math.cos(ang0 + tw) * r_base, math.sin(ang0 + tw) * r_base, z)) + Vector(base_loc)
            pm = Vector((math.cos(ang_m + tw) * r_base * rib_bulge, math.sin(ang_m + tw) * r_base * rib_bulge, z)) + Vector(base_loc)
            p1 = Vector((math.cos(ang1 + tw) * r_base, math.sin(ang1 + tw) * r_base, z)) + Vector(base_loc)
            ring_rows.append((bm.verts.new(p0), bm.verts.new(pm), bm.verts.new(p1)))
        for ri in range(rings):
            a0, am, a1 = ring_rows[ri]
            b0, bm_v, b1 = ring_rows[ri + 1]
            try:
                bm.faces.new((a0, am, bm_v, b0))
                bm.faces.new((am, a1, b1, bm_v))
            except ValueError:
                pass

    add_mesh_obj(objs, name + "_dome_a", bm_a, mat_a)
    if striped and len(bm_b.verts) > 0:
        add_mesh_obj(objs, name + "_dome_b", bm_b, mat_b)
    else:
        bm_b.free()

    # Golden ball (yabloko) + Orthodox 3-bar cross
    top_z = base_loc[2] + height
    add_cyl(objs, name + "_ball", (base_loc[0], base_loc[1], top_z + 0.12), 0.14, 0.14, 0.22, mat_gold, verts=10)
    add_cyl(objs, name + "_spire", (base_loc[0], base_loc[1], top_z + 0.62), 0.04, 0.025, 0.95, mat_gold, verts=8)
    add_box(objs, name + "_cross_main", (base_loc[0], base_loc[1], top_z + 0.80), (0.44, 0.05, 0.06), mat_gold)
    add_box(objs, name + "_cross_top", (base_loc[0], base_loc[1], top_z + 0.98), (0.22, 0.045, 0.05), mat_gold)
    add_box(objs, name + "_cross_low", (base_loc[0], base_loc[1], top_z + 0.56), (0.24, 0.045, 0.05), mat_gold, rot=(0.0, 0.35, 0.0))


def add_kokoshnik_ring(objs, name, center_xy, z_base, radius, count, w, h, mat_stone, mat_brick):
    for i in range(count):
        ang = (i / count) * math.tau
        px = center_xy[0] + math.cos(ang) * radius
        py = center_xy[1] + math.sin(ang) * radius
        # Pointed ogee arch silhouette
        add_box(objs, f"{name}_k_{i}", (px, py, z_base + h * 0.45), (w, 0.16, h * 0.72), mat_stone, rot=(0, 0, ang + math.pi * 0.5), bevel=0.0)
        add_cyl(objs, f"{name}_kt_{i}", (px, py, z_base + h * 0.88), w * 0.48, 0.03, h * 0.42, mat_stone, verts=4, rot=(0, 0, ang + math.pi * 0.25))
        add_box(objs, f"{name}_ki_{i}", (px + math.cos(ang) * 0.04, py + math.sin(ang) * 0.04, z_base + h * 0.38), (w * 0.56, 0.14, h * 0.48), mat_brick, rot=(0, 0, ang + math.pi * 0.5))


def add_ruby_star(objs, name, loc, radius, mat_ruby, mat_gold):
    """True 3D faceted 5-pointed Kremlin ruby star."""
    bm = bmesh.new()
    front = bm.verts.new(Vector((0, -radius * 0.28, 0)) + Vector(loc))
    back = bm.verts.new(Vector((0, radius * 0.28, 0)) + Vector(loc))
    ring = []
    for i in range(10):
        ang = math.pi * 0.5 + i * (math.tau / 10.0)
        r = radius if (i % 2 == 0) else radius * 0.40
        ring.append(bm.verts.new(Vector((math.cos(ang) * r, 0.0, math.sin(ang) * r)) + Vector(loc)))
    for i in range(10):
        v0 = ring[i]
        v1 = ring[(i + 1) % 10]
        bm.faces.new((front, v0, v1))
        bm.faces.new((back, v1, v0))
    add_mesh_obj(objs, name + "_ruby", bm, mat_ruby)
    add_cyl(objs, name + "_mount", (loc[0], loc[1], loc[2] - radius * 0.75), 0.14, 0.08, 0.55, mat_gold, verts=8)


def join_and_export(objs, filename):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    # Apply smooth shading with sharp edge angle via auto-normals
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_materials='EXPORT',
        export_yup=True,
    )
    print(f"EXPORTED {out_path} ({os.path.getsize(out_path)} bytes, polys={len(obj.data.polygons)})")
    return obj


# ==============================================================================
# 1. SPASSKAYA TOWER (kremlin_spasskaya.glb) - High-Detail Architectural Landmark
# ==============================================================================
def build_spasskaya():
    clear_scene()
    objs = []
    m_brick = make_mat("SpBrick", (0.48, 0.14, 0.11), 0.05, 0.78)
    m_brick_dk = make_mat("SpBrickDk", (0.34, 0.09, 0.08), 0.05, 0.82)
    m_stone = make_mat("SpStone", (0.86, 0.83, 0.77), 0.04, 0.65)
    m_stone_sh = make_mat("SpStoneSh", (0.68, 0.64, 0.58), 0.04, 0.72)
    m_roof = make_mat("SpRoof", (0.09, 0.34, 0.25), 0.25, 0.42)
    m_roof_rib = make_mat("SpRoofRib", (0.14, 0.46, 0.34), 0.30, 0.36)
    m_gold = make_mat("SpGold", (0.94, 0.76, 0.26), 0.88, 0.20, (0.94, 0.72, 0.20), 0.35)
    m_clock = make_mat("SpClock", (0.04, 0.06, 0.11), 0.30, 0.22)
    m_gate = make_mat("SpGate", (0.08, 0.07, 0.08), 0.65, 0.42)
    m_ruby = make_mat("SpRuby", (0.95, 0.06, 0.12), 0.25, 0.12, (1.0, 0.10, 0.16), 4.2)
    m_win = make_mat("SpWin", (0.98, 0.78, 0.38), 0.10, 0.25, (1.0, 0.76, 0.32), 1.4)

    # Stepped white-stone plinth & foundation
    add_box(objs, "Plinth0", (0, 0, 0.22), (5.5, 5.5, 0.44), m_stone_sh, bevel=0.06)
    add_box(objs, "Plinth1", (0, 0, 0.62), (5.1, 5.1, 0.40), m_stone, bevel=0.05)

    # Short Kremlin wall wings with swallowtail merlons on Left & Right
    for sx in (-1, 1):
        add_box(objs, f"WallWing_{sx}", (sx * 2.85, 0, 1.45), (1.1, 1.35, 2.5), m_brick, bevel=0.04)
        add_box(objs, f"WallCap_{sx}", (sx * 2.85, 0, 2.76), (1.16, 1.44, 0.16), m_stone)
        for mx in (-0.28, 0.28):
            add_box(objs, f"MerlonL_{sx}_{mx}", (sx * 2.85 + mx - 0.10, -0.52, 3.16), (0.16, 0.22, 0.68), m_brick)
            add_box(objs, f"MerlonR_{sx}_{mx}", (sx * 2.85 + mx + 0.10, -0.52, 3.16), (0.16, 0.22, 0.68), m_brick)
            add_box(objs, f"MerlonB_{sx}_{mx}", (sx * 2.85 + mx, -0.52, 2.95), (0.36, 0.22, 0.26), m_brick)

    # Main brick quadrangular body (chetverik)
    add_box(objs, "BodyMain", (0, 0, 2.95), (4.45, 4.45, 4.4), m_brick, bevel=0.05)

    # Corner rusticated buttresses & white-stone Gothic pinnacles
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(objs, f"Butt_{sx}_{sy}", (sx * 2.22, sy * 2.22, 2.95), (0.58, 0.58, 4.5), m_brick_dk, bevel=0.04)
            add_box(objs, f"ButtCap_{sx}_{sy}", (sx * 2.22, sy * 2.22, 5.25), (0.72, 0.72, 0.28), m_stone, bevel=0.03)
            # Corner Gothic turret pinnacles
            add_cyl(objs, f"PinBase_{sx}_{sy}", (sx * 2.15, sy * 2.15, 5.85), 0.28, 0.24, 1.0, m_stone, verts=8)
            add_cyl(objs, f"PinSpire_{sx}_{sy}", (sx * 2.15, sy * 2.15, 6.85), 0.24, 0.02, 1.05, m_stone, verts=8)
            add_cyl(objs, f"PinBall_{sx}_{sy}", (sx * 2.15, sy * 2.15, 7.42), 0.08, 0.08, 0.14, m_gold, verts=8)

    # Recessed ornamental wall panels + front & back pass-through arched portal
    for side in range(4):
        ang = side * math.pi * 0.5
        nx, ny = math.sin(ang), -math.cos(ang)
        if side in (0, 2):
            # Grand arched gateway portal
            add_box(objs, f"PortFrame_{side}", (nx * 2.28, ny * 2.28, 1.75), (2.25, 0.36, 2.7), m_stone, rot=(0, 0, ang), bevel=0.04)
            add_box(objs, f"PortRecess_{side}", (nx * 2.34, ny * 2.34, 1.55), (1.42, 0.28, 2.15), m_gate, rot=(0, 0, ang))
            add_cyl(objs, f"PortArch_{side}", (nx * 2.34, ny * 2.34, 2.55), 0.71, 0.71, 0.28, m_gate, verts=16, rot=(math.pi * 0.5, 0, ang))
            # Gold icon niche (kiot) above arch
            add_box(objs, f"KiotFrame_{side}", (nx * 2.32, ny * 2.32, 3.72), (1.15, 0.26, 0.92), m_stone, rot=(0, 0, ang), bevel=0.03)
            add_box(objs, f"KiotIcon_{side}", (nx * 2.38, ny * 2.38, 3.72), (0.72, 0.16, 0.58), m_gold, rot=(0, 0, ang))
            # Portal flanking columns
            for cx in (-0.95, 0.95):
                px = nx * 2.42 + math.cos(ang) * cx
                py = ny * 2.42 + math.sin(ang) * cx
                add_cyl(objs, f"PortCol_{side}_{cx}", (px, py, 1.72), 0.14, 0.13, 2.55, m_stone, verts=10)
        else:
            # Side arched blind niches & warm illuminated windows
            for ox in (-1.05, 0.0, 1.05):
                px = nx * 2.24 + math.cos(ang) * ox
                py = ny * 2.24 + math.sin(ang) * ox
                add_box(objs, f"Niche_{side}_{ox}", (px, py, 2.85), (0.62, 0.16, 1.85), m_brick_dk, rot=(0, 0, ang))
                add_box(objs, f"SideWin_{side}_{ox}", (px + nx * 0.04, py + ny * 0.04, 3.15), (0.34, 0.12, 0.72), m_win, rot=(0, 0, ang))

    # Rich white-stone cornice & kokoshnik frieze belt at z=5.25
    add_box(objs, "BeltLower", (0, 0, 5.18), (4.85, 4.85, 0.26), m_stone, bevel=0.04)
    add_box(objs, "BeltUpper", (0, 0, 5.52), (4.62, 4.62, 0.36), m_brick_dk, bevel=0.03)
    add_box(objs, "BeltTop", (0, 0, 5.76), (4.88, 4.88, 0.22), m_stone, bevel=0.04)

    # Clock tier (z = 5.85 .. 8.85) with 4-sided ornate golden Kremlin Chimes!
    add_box(objs, "ClockTier", (0, 0, 7.35), (3.55, 3.55, 2.95), m_brick, bevel=0.04)
    add_box(objs, "ClockCornice", (0, 0, 8.90), (3.92, 3.92, 0.28), m_stone, bevel=0.04)
    for side in range(4):
        ang = side * math.pi * 0.5
        nx, ny = math.sin(ang), -math.cos(ang)
        cpos = (nx * 1.80, ny * 1.80, 7.35)
        # Ornate white-stone gable frame around clock
        add_box(objs, f"ClockGable_{side}", (nx * 1.76, ny * 1.76, 8.85), (2.25, 0.24, 0.65), m_stone, rot=(0, 0, ang), bevel=0.03)
        add_cyl(objs, f"ClockFace_{side}", cpos, 0.96, 0.96, 0.14, m_clock, verts=24, rot=(math.pi * 0.5, 0, ang))
        add_torus(objs, f"ClockRim_{side}", (nx * 1.86, ny * 1.86, 7.35), 0.98, 0.085, m_gold, segs=24, minor_segs=8, rot=(math.pi * 0.5, 0, ang))
        # 12 golden hour markers
        for h_i in range(12):
            ha = h_i * (math.tau / 12.0)
            hx = math.cos(ha) * 0.78
            hz = math.sin(ha) * 0.78
            mx = nx * 1.89 + math.cos(ang) * hx
            my = ny * 1.89 + math.sin(ang) * hx
            add_box(objs, f"Tick_{side}_{h_i}", (mx, my, 7.35 + hz), (0.07, 0.05, 0.15), m_gold, rot=(0, -ha + math.pi * 0.5, ang))
        # Hands (12:00 / 10:10 iconic pose)
        add_box(objs, f"HandM_{side}", (nx * 1.91, ny * 1.91, 7.62), (0.08, 0.06, 0.66), m_gold, rot=(0, 0, ang))
        hx2 = nx * 1.91 + math.cos(ang) * 0.22
        hy2 = ny * 1.91 + math.sin(ang) * 0.22
        add_box(objs, f"HandH_{side}", (hx2, hy2, 7.38), (0.48, 0.06, 0.09), m_gold, rot=(0, 0.25, ang))

    # Openwork octagonal belfry tier (z = 9.05 .. 10.95) with 8 columns & inner golden bell
    add_cyl(objs, "BelfryBase", (0, 0, 9.18), 1.95, 1.88, 0.32, m_stone, verts=8)
    add_cyl(objs, "BelfryCore", (0, 0, 10.05), 1.05, 1.05, 1.45, m_brick_dk, verts=8)
    # Visible golden bell inside arches
    add_cyl(objs, "Bell", (0, 0, 10.0), 0.45, 0.22, 0.65, m_gold, verts=14)
    for i in range(8):
        ang = i * (math.tau / 8.0) + math.pi / 8.0
        px, py = math.cos(ang) * 1.56, math.sin(ang) * 1.56
        add_cyl(objs, f"BelCol_{i}", (px, py, 10.05), 0.16, 0.15, 1.55, m_stone, verts=10)
        add_box(objs, f"BelArch_{i}", (px * 0.96, py * 0.96, 10.82), (0.95, 0.22, 0.28), m_stone, rot=(0, 0, ang + math.pi * 0.5))
    add_cyl(objs, "BelfryCap", (0, 0, 11.05), 1.92, 1.78, 0.28, m_stone, verts=8)

    # Ribbed octagonal emerald tent roof (shatyor) with dormers
    add_cyl(objs, "TentMain", (0, 0, 12.65), 1.65, 0.18, 3.05, m_roof, verts=8)
    for i in range(8):
        ang = i * (math.tau / 8.0)
        # Raised rib along each octagon edge
        rx, ry = math.cos(ang) * 0.92, math.sin(ang) * 0.92
        add_box(objs, f"TentRib_{i}", (rx, ry, 12.65), (0.12, 0.14, 3.35), m_stone, rot=(0, 0.46, ang))
        # Dormer windows on 4 main facets
        if i % 2 == 0:
            da = ang + math.pi / 8.0
            dx, dy = math.cos(da) * 1.18, math.sin(da) * 1.18
            add_box(objs, f"Dormer_{i}", (dx, dy, 12.05), (0.48, 0.36, 0.58), m_stone, rot=(0, 0, da + math.pi * 0.5))
            add_box(objs, f"DormerW_{i}", (dx * 1.06, dy * 1.06, 12.05), (0.26, 0.30, 0.34), m_win, rot=(0, 0, da + math.pi * 0.5))

    # Spire + glowing 3D 5-pointed Ruby Star at top (z = 15.1)
    add_cyl(objs, "SpireShaft", (0, 0, 14.35), 0.16, 0.08, 0.85, m_gold, verts=10)
    add_ruby_star(objs, "KremlinStar", (0, 0, 15.35), 0.82, m_ruby, m_gold)

    return join_and_export(objs, "kremlin_spasskaya.glb")


# ==============================================================================
# 2. ST. BASIL'S CATHEDRAL (kremlin_basil.glb) - Sculpted Multi-Dome Masterpiece
# ==============================================================================
def build_basil():
    clear_scene()
    objs = []
    m_brick = make_mat("BsBrick", (0.56, 0.16, 0.13), 0.05, 0.74)
    m_brick_dk = make_mat("BsBrickDk", (0.38, 0.10, 0.09), 0.05, 0.80)
    m_stone = make_mat("BsStone", (0.90, 0.87, 0.81), 0.04, 0.62)
    m_gold = make_mat("BsGold", (0.96, 0.78, 0.24), 0.90, 0.18, (0.95, 0.74, 0.22), 0.30)
    m_red = make_mat("BsRed", (0.82, 0.12, 0.12), 0.15, 0.36)
    m_white = make_mat("BsWhite", (0.95, 0.94, 0.90), 0.10, 0.38)
    m_green = make_mat("BsGreen", (0.08, 0.54, 0.30), 0.22, 0.34)
    m_blue = make_mat("BsBlue", (0.10, 0.34, 0.78), 0.22, 0.32)
    m_teal = make_mat("BsTeal", (0.08, 0.62, 0.66), 0.22, 0.34)
    m_yellow = make_mat("BsYellow", (0.92, 0.72, 0.14), 0.24, 0.32)
    m_dark = make_mat("BsDark", (0.10, 0.09, 0.12), 0.10, 0.65)
    m_win = make_mat("BsWin", (0.98, 0.78, 0.40), 0.10, 0.25, (1.0, 0.76, 0.35), 1.3)

    # High white-stone & brick vaulted podklet (basement gallery)
    add_box(objs, "PodkletBase", (0, 0, 0.32), (5.8, 5.8, 0.64), m_stone, bevel=0.08)
    add_box(objs, "PodkletMid", (0, 0, 1.15), (5.35, 5.35, 1.15), m_brick, bevel=0.06)
    add_box(objs, "PodkletRim", (0, 0, 1.82), (5.65, 5.65, 0.24), m_stone, bevel=0.04)

    # Perimeter arcade arches around podklet
    for side in range(4):
        ang = side * math.pi * 0.5
        nx, ny = math.sin(ang), -math.cos(ang)
        for ox in (-1.65, -0.55, 0.55, 1.65):
            px = nx * 2.68 + math.cos(ang) * ox
            py = ny * 2.68 + math.sin(ang) * ox
            add_box(objs, f"Arc_{side}_{ox}", (px, py, 1.10), (0.68, 0.18, 0.92), m_dark, rot=(0, 0, ang))
            add_cyl(objs, f"ArcTop_{side}_{ox}", (px, py, 1.52), 0.34, 0.34, 0.18, m_dark, verts=12, rot=(math.pi * 0.5, 0, ang))

    # Central Intercession Church (Pokrovskaya): tall brick octagon + 3 kokoshnik tiers + ribbed tent + golden dome
    add_cyl(objs, "CentBase", (0, 0, 3.45), 1.48, 1.42, 3.2, m_brick, verts=8)
    add_cyl(objs, "CentBelt", (0, 0, 5.10), 1.58, 1.52, 0.28, m_stone, verts=8)
    add_kokoshnik_ring(objs, "CentK1", (0, 0), 5.18, 1.42, 8, 0.72, 0.78, m_stone, m_brick)
    add_kokoshnik_ring(objs, "CentK2", (0, 0), 5.82, 1.24, 8, 0.60, 0.68, m_stone, m_brick)
    add_cyl(objs, "CentTent", (0, 0, 7.85), 1.18, 0.26, 3.35, m_stone, verts=8)
    # Decorative green/gold ribs along central tent
    for i in range(8):
        ang = i * (math.tau / 8.0)
        add_box(objs, f"CTRib_{i}", (math.cos(ang) * 0.72, math.sin(ang) * 0.72, 7.85), (0.10, 0.12, 3.55), m_green, rot=(0, 0.28, ang))
    add_cyl(objs, "CentDrum", (0, 0, 9.75), 0.36, 0.36, 0.65, m_stone, verts=12)
    add_sculpted_onion_dome(objs, "CentDome", (0, 0, 10.05), 0.68, 1.25, m_gold, m_gold, m_gold, ribs=8, twist=0.0, striped=False, rings=8)

    # 4 Major Cardinal Chapel Towers (N, S, E, W) with sculpted striped/spiral onion domes
    major_specs = [
        ((0.0, -2.05), 0.92, 3.45, m_red, m_white, 1.10, 0.86, 1.48),
        ((0.0, 2.05),  0.92, 3.35, m_blue, m_gold, 0.0,  0.84, 1.45),
        ((2.05, 0.0),  0.92, 3.40, m_green, m_yellow, 0.95, 0.85, 1.46),
        ((-2.05, 0.0), 0.92, 3.35, m_teal, m_white, -0.95, 0.84, 1.44),
    ]
    for idx, (xy, tr, th, ma, mb, tw, dr, dh) in enumerate(major_specs):
        tz = 1.90 + th * 0.5
        add_cyl(objs, f"MajTower_{idx}", (xy[0], xy[1], tz), tr, tr * 0.94, th, m_brick, verts=8)
        add_cyl(objs, f"MajCorn_{idx}", (xy[0], xy[1], 1.90 + th), tr * 1.06, tr * 1.02, 0.24, m_stone, verts=8)
        add_kokoshnik_ring(objs, f"MajK_{idx}", xy, 1.95 + th, tr * 0.92, 8, 0.46, 0.55, m_stone, m_brick)
        drum_z = 2.45 + th
        add_cyl(objs, f"MajDrum_{idx}", (xy[0], xy[1], drum_z + 0.48), tr * 0.72, tr * 0.70, 1.05, m_stone, verts=10)
        # Tall narrow drum windows
        for wi in range(6):
            wa = wi * (math.tau / 6.0)
            wx = xy[0] + math.cos(wa) * (tr * 0.71)
            wy = xy[1] + math.sin(wa) * (tr * 0.71)
            add_box(objs, f"MW_{idx}_{wi}", (wx, wy, drum_z + 0.50), (0.18, 0.08, 0.56), m_win, rot=(0, 0, wa + math.pi * 0.5))
        add_sculpted_onion_dome(objs, f"MajDome_{idx}", (xy[0], xy[1], drum_z + 0.95), dr, dh, ma, mb, m_gold, ribs=8, twist=tw, striped=True, rings=8)

    # 4 Minor Diagonal Chapel Towers (NE, NW, SE, SW) with varied colorful domes
    minor_specs = [
        ((1.58, -1.58), 0.66, 2.35, m_green, m_white, 0.75, 0.64, 1.15),
        ((-1.58, -1.58), 0.66, 2.30, m_blue, m_white, -0.75, 0.62, 1.12),
        ((1.58, 1.58), 0.66, 2.25, m_red, m_yellow, 0.80, 0.62, 1.12),
        ((-1.58, 1.58), 0.66, 2.30, m_teal, m_gold, 0.0, 0.63, 1.14),
    ]
    for idx, (xy, tr, th, ma, mb, tw, dr, dh) in enumerate(minor_specs):
        tz = 1.90 + th * 0.5
        add_cyl(objs, f"MinTower_{idx}", (xy[0], xy[1], tz), tr, tr * 0.92, th, m_brick_dk, verts=8)
        add_kokoshnik_ring(objs, f"MinK_{idx}", xy, 1.92 + th, tr * 0.90, 6, 0.38, 0.45, m_stone, m_brick)
        drum_z = 2.32 + th
        add_cyl(objs, f"MinDrum_{idx}", (xy[0], xy[1], drum_z + 0.36), tr * 0.68, tr * 0.66, 0.78, m_stone, verts=8)
        add_sculpted_onion_dome(objs, f"MinDome_{idx}", (xy[0], xy[1], drum_z + 0.70), dr, dh, ma, mb, m_gold, ribs=6, twist=tw, striped=True, rings=7)

    return join_and_export(objs, "kremlin_basil.glb")


# ==============================================================================
# 3. AI CITADEL "NADZOR-9000" (kremlin_ai_citadel.glb) - Cyber-Brutalist Ziggurat
# ==============================================================================
def build_ai_citadel():
    clear_scene()
    objs = []
    m_armor = make_mat("CitArmor", (0.09, 0.11, 0.15), 0.82, 0.28)
    m_dark = make_mat("CitDark", (0.04, 0.05, 0.08), 0.65, 0.42)
    m_trim = make_mat("CitTrim", (0.24, 0.28, 0.34), 0.88, 0.22)
    m_cyan = make_mat("CitCyan", (0.14, 0.96, 0.88), 0.20, 0.15, (0.16, 1.0, 0.92), 4.2)
    m_mag = make_mat("CitMag", (0.96, 0.16, 0.68), 0.20, 0.15, (1.0, 0.18, 0.72), 4.2)
    m_core = make_mat("CitCore", (1.0, 0.22, 0.38), 0.15, 0.10, (1.0, 0.24, 0.42), 6.0)

    # 3-Tier Armored Octagonal Ziggurat Plinth
    add_cyl(objs, "Plinth0", (0, 0, 0.38), 3.95, 3.65, 0.76, m_dark, verts=8)
    add_cyl(objs, "Plinth1", (0, 0, 1.15), 3.35, 2.95, 0.82, m_armor, verts=8)
    add_cyl(objs, "Plinth2", (0, 0, 1.88), 2.75, 2.52, 0.68, m_trim, verts=8)

    # Illuminated base power bus rings
    add_torus(objs, "BusRingLow", (0, 0, 0.78), 3.62, 0.075, m_cyan, segs=32, minor_segs=8)
    add_torus(objs, "BusRingMid", (0, 0, 2.22), 2.58, 0.065, m_mag, segs=32, minor_segs=8)

    # Central Armored Server Reactor Column with horizontal heatsink fins
    add_cyl(objs, "CoreShaft", (0, 0, 5.25), 1.48, 1.12, 6.2, m_dark, verts=8)
    for fi in range(7):
        fz = 2.65 + fi * 0.78
        fr = 1.68 - fi * 0.06
        add_cyl(objs, f"Fin_{fi}", (0, 0, fz), fr, fr * 0.96, 0.18, m_armor, verts=8)
        if fi % 2 == 0:
            add_torus(objs, f"FinGlow_{fi}", (0, 0, fz + 0.12), fr * 0.92, 0.04, m_cyan if fi % 4 == 0 else m_mag, segs=24, minor_segs=6)

    # 8 Radial Cyber-Blade Buttress Pylons (sculpted angled armor blades + LED indicator strips + cooling louvers)
    for i in range(8):
        ang = i * (math.tau / 8.0)
        is_major = (i % 2 == 0)
        rad = 2.48 if is_major else 2.22
        h = 8.4 if is_major else 6.4
        px, py = math.cos(ang) * rad, math.sin(ang) * rad
        # Main angled armor blade
        add_box(objs, f"Blade_{i}", (px, py, 2.0 + h * 0.5), (0.95 if is_major else 0.72, 0.52 if is_major else 0.40, h), m_armor, rot=(0, -0.08, ang), bevel=0.05)
        # Outer sloped buttress foot
        fx, fy = math.cos(ang) * (rad + 0.72), math.sin(ang) * (rad + 0.72)
        add_box(objs, f"Foot_{i}", (fx, fy, 1.55), (1.15, 0.44, 2.45), m_trim, rot=(0, 0.42, ang), bevel=0.04)
        # Vertical glowing LED telemetry strip along outer face
        gx, gy = math.cos(ang) * (rad + 0.46), math.sin(ang) * (rad + 0.46)
        add_box(objs, f"Strip_{i}", (gx, gy, 2.35 + h * 0.46), (0.10, 0.14, h * 0.78), m_cyan if is_major else m_mag, rot=(0, -0.08, ang))
        # Upper spire antenna on major blades
        if is_major:
            ax, ay = math.cos(ang) * (rad - 0.18), math.sin(ang) * (rad - 0.18)
            add_cyl(objs, f"Ant_{i}", (ax, ay, 2.0 + h + 1.15), 0.10, 0.025, 2.4, m_trim, verts=8)
            add_cyl(objs, f"AntTip_{i}", (ax, ay, 2.0 + h + 2.38), 0.13, 0.13, 0.22, m_mag, verts=8)

    # Crown Cradle & Levitating Gyroscopic Eye of NADZOR-9000 (z = 9.2 .. 13.4)
    add_cyl(objs, "CrownBase", (0, 0, 8.65), 1.65, 1.32, 0.65, m_trim, verts=8)
    # 3 nested tilted gimbal rings around the levitating core
    add_torus(objs, "Gimbal0", (0, 0, 11.15), 1.85, 0.09, m_trim, segs=32, minor_segs=8, rot=(0.45, 0.30, 0.0))
    add_torus(objs, "Gimbal0G", (0, 0, 11.15), 1.78, 0.045, m_cyan, segs=32, minor_segs=6, rot=(0.45, 0.30, 0.0))
    add_torus(objs, "Gimbal1", (0, 0, 11.15), 1.48, 0.08, m_armor, segs=28, minor_segs=8, rot=(-0.55, 0.40, 0.5))
    add_torus(objs, "Gimbal1G", (0, 0, 11.15), 1.42, 0.045, m_mag, segs=28, minor_segs=6, rot=(-0.55, 0.40, 0.5))

    # Faceted Icosahedron Core
    bm_c = bmesh.new()
    bmesh.ops.create_icosphere(bm_c, subdivisions=1, radius=0.88)
    bmesh.ops.translate(bm_c, vec=(0, 0, 11.15), verts=bm_c.verts)
    add_mesh_obj(objs, "EyeCore", bm_c, m_core)

    return join_and_export(objs, "kremlin_ai_citadel.glb")


# ==============================================================================
# Render 3-in-1 Visual Preview Sheet
# ==============================================================================
def render_preview():
    clear_scene()
    files = [
        ("kremlin_spasskaya.glb", (-7.2, 0.0, 0.0)),
        ("kremlin_ai_citadel.glb", (0.0, 0.0, 0.0)),
        ("kremlin_basil.glb", (7.2, 0.0, 0.0)),
    ]
    for fn, pos in files:
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, fn))
        for o in bpy.context.selected_objects:
            o.location.x += pos[0]
            o.location.y += pos[1]
            o.location.z += pos[2]

    # Ground plane
    bpy.ops.mesh.primitive_plane_add(size=45, location=(0, 0, 0))
    g = bpy.context.active_object
    g.data.materials.append(make_mat("PrevGround", (0.14, 0.13, 0.16), 0.1, 0.85))

    # Dramatic studio lighting
    bpy.ops.object.light_add(type='SUN', location=(12, -16, 22), rotation=(math.radians(52), 0, math.radians(32)))
    bpy.context.active_object.data.energy = 3.2
    bpy.ops.object.light_add(type='AREA', location=(-12, -12, 12), rotation=(math.radians(65), 0, math.radians(-42)))
    bpy.context.active_object.data.energy = 600
    bpy.context.active_object.data.color = (0.55, 0.82, 1.0)
    bpy.ops.object.light_add(type='AREA', location=(10, 10, 10), rotation=(math.radians(65), 0, math.radians(135)))
    bpy.context.active_object.data.energy = 450
    bpy.context.active_object.data.color = (1.0, 0.55, 0.72)

    bpy.ops.object.camera_add(location=(0, -34.0, 17.5), rotation=(math.radians(67), 0, 0))
    cam = bpy.context.active_object
    cam.data.lens = 38
    bpy.context.scene.camera = cam

    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x = 1280
    sc.render.resolution_y = 640
    sc.render.filepath = PREVIEW_PNG
    sc.world = bpy.data.worlds.new("PrevWorld")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.04, 0.05, 0.08, 1.0)
    bpy.ops.render.render(write_still=True)
    print("PREVIEW_RENDERED", PREVIEW_PNG)


if __name__ == "__main__":
    build_spasskaya()
    build_basil()
    build_ai_citadel()
    render_preview()
