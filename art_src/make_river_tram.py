import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler

OUT_GLB = r"C:\Users\Simfony\Desktop\ms\assets\models\moscow_river_tram.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.15, roughness=0.35, emit=None, emit_strength=0.0):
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


def add_mesh(objs, name, bm, mat):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(mat)
    objs.append(o)
    return o


def add_box(objs, name, loc, size, mat, rot=(0, 0, 0), bevel=0.02):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect='EDGES', clamp_overlap=True)
    if rot != (0, 0, 0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, 'XYZ').to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_mesh(objs, name, bm, mat)


def add_cyl(objs, name, loc, r1, r2, h, mat, verts=12, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts, radius1=r1, radius2=r2, depth=h)
    if rot != (0, 0, 0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, 'XYZ').to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_mesh(objs, name, bm, mat)


def build_sinichka():
    clear_scene()
    objs = []

    m_white = make_mat("SinWhite", (0.93, 0.95, 0.98), 0.25, 0.24)
    m_navy = make_mat("SinNavy", (0.07, 0.16, 0.28), 0.45, 0.32)
    m_dark = make_mat("SinDark", (0.12, 0.15, 0.20), 0.72, 0.30)
    m_glass = make_mat("SinGlass", (0.12, 0.38, 0.58), 0.85, 0.08)
    m_cyan = make_mat("SinCyan", (0.16, 0.94, 0.86), 0.20, 0.15, (0.18, 0.98, 0.90), 2.8)
    m_warm = make_mat("SinCabin", (1.0, 0.82, 0.45), 0.10, 0.25, (1.0, 0.80, 0.40), 2.2)
    m_red = make_mat("SinRed", (1.0, 0.15, 0.15), 0.1, 0.2, (1.0, 0.15, 0.15), 3.2)
    m_green = make_mat("SinGreen", (0.15, 1.0, 0.35), 0.1, 0.2, (0.15, 1.0, 0.35), 3.2)

    # Sculpted tapered hull along X axis (bow at +X, stern at -X, length ~3.8m, width ~1.25m)
    bm_hull = bmesh.new()
    # Cross-section stations along X: (x, half_w_bot, half_w_top, z_bot, z_top)
    stations = [
        (-1.85, 0.44, 0.56, 0.02, 0.42),
        (-1.20, 0.52, 0.62, 0.00, 0.44),
        (0.60,  0.52, 0.62, 0.00, 0.44),
        (1.40,  0.34, 0.46, 0.04, 0.46),
        (1.92,  0.04, 0.08, 0.14, 0.48),
    ]
    rows = []
    for x, wb, wt, zb, zt in stations:
        rows.append([
            bm_hull.verts.new((x, -wb, zb)),
            bm_hull.verts.new((x, wb, zb)),
            bm_hull.verts.new((x, wt, zt)),
            bm_hull.verts.new((x, -wt, zt)),
        ])
    for i in range(len(rows) - 1):
        r0, r1 = rows[i], rows[i + 1]
        for s in range(4):
            sn = (s + 1) % 4
            bm_hull.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    bm_hull.faces.new(list(reversed(rows[0])))
    bm_hull.faces.new(rows[-1])
    add_mesh(objs, "Hull", bm_hull, m_white)

    # Dark navy waterline bumper & stern transom
    add_box(objs, "BumpL", (-0.15, -0.63, 0.22), (2.95, 0.06, 0.14), m_navy, bevel=0.015)
    add_box(objs, "BumpR", (-0.15, 0.63, 0.22), (2.95, 0.06, 0.14), m_navy, bevel=0.015)
    # Glowing Moscow Transport cyan side stripes
    add_box(objs, "StripeL", (-0.10, -0.62, 0.36), (2.85, 0.04, 0.06), m_cyan, bevel=0.01)
    add_box(objs, "StripeR", (-0.10, 0.62, 0.36), (2.85, 0.04, 0.06), m_cyan, bevel=0.01)

    # Sleek panoramic passenger cabin with sloped windshield & glowing warm interior
    add_box(objs, "CabinCore", (-0.12, 0.0, 0.68), (2.25, 0.88, 0.44), m_warm, bevel=0.02)
    add_box(objs, "CabinGlass", (-0.12, 0.0, 0.70), (2.42, 1.06, 0.46), m_glass, bevel=0.04)
    # Sloped aerodynamic nose windshield
    add_box(objs, "Windshield", (1.16, 0.0, 0.66), (0.48, 0.96, 0.42), m_glass, rot=(0, 0.48, 0), bevel=0.03)
    # Crisp window mullions along sides
    for mx in (-1.05, -0.45, 0.15, 0.75):
        add_box(objs, f"Mul_{mx}", (mx, 0.0, 0.70), (0.07, 1.10, 0.48), m_dark, bevel=0.01)

    # Aerodynamic white cabin roof + dark solar panels + radar mast + nav lights
    add_box(objs, "Roof", (-0.16, 0.0, 0.96), (2.52, 1.02, 0.10), m_white, bevel=0.03)
    add_box(objs, "Solar", (-0.30, 0.0, 1.02), (1.75, 0.76, 0.04), m_navy, bevel=0.01)
    # Mast & radar dome
    add_cyl(objs, "Mast", (0.72, 0.0, 1.24), 0.04, 0.025, 0.52, m_dark, verts=8)
    add_box(objs, "Radar", (0.72, 0.0, 1.38), (0.14, 0.46, 0.08), m_white, bevel=0.02)
    add_cyl(objs, "TopLight", (0.72, 0.0, 1.54), 0.05, 0.05, 0.08, m_warm, verts=8)
    # Port (Red) & Starboard (Green) navigation lights + bow headlight
    add_box(objs, "NavRed", (0.85, 0.54, 0.94), (0.12, 0.07, 0.07), m_red, bevel=0.01)
    add_box(objs, "NavGreen", (0.85, -0.54, 0.94), (0.12, 0.07, 0.07), m_green, bevel=0.01)
    add_box(objs, "BowLamp", (1.88, 0.0, 0.40), (0.08, 0.18, 0.09), m_warm, bevel=0.01)
    # Stern deck bench & safety railings
    add_box(objs, "SternBench", (-1.56, 0.0, 0.52), (0.34, 0.78, 0.12), m_dark, bevel=0.02)

    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format='GLB',
        use_selection=True,
        export_materials='EXPORT',
        export_yup=True,
    )
    print(f"EXPORTED {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")


if __name__ == "__main__":
    build_sinichka()
