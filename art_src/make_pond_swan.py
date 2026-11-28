import math
import os
import bpy
import bmesh
from mathutils import Vector

OUT_PATH = r"C:\Users\Simfony\Desktop\ms\assets\models\pond_swan.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hex_to_rgba(h):
    h = h.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    return (r ** 2.2, g ** 2.2, b ** 2.2, 1.0)


def make_mat(name, hex_color, roughness=0.45, metallic=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_ellipsoid(name, loc, scale, mat, rot=(0.0, 0.0, 0.0), segs=18, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    assign_mat(obj, mat)
    return obj


def add_tube_chain(name, pts_r, mat, segs=14):
    # pts_r: list of ((x, y, z), radius)
    bm = bmesh.new()
    rings = []
    for i, (pt, r) in enumerate(pts_r):
        v = Vector(pt)
        if i == 0:
            tangent = (Vector(pts_r[1][0]) - v).normalized()
        elif i == len(pts_r) - 1:
            tangent = (v - Vector(pts_r[i - 1][0])).normalized()
        else:
            tangent = (Vector(pts_r[i + 1][0]) - Vector(pts_r[i - 1][0])).normalized()
        rot = Vector((0.0, 0.0, 1.0)).rotation_difference(tangent)
        ring = []
        for si in range(segs):
            ang = 2.0 * math.pi * si / segs
            local = Vector((math.cos(ang) * r, math.sin(ang) * r, 0.0))
            vert = bm.verts.new(v + (rot @ local))
            ring.append(vert)
        rings.append(ring)
    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        for si in range(segs):
            ns = (si + 1) % segs
            bm.faces.new((r0[si], r0[ns], r1[ns], r1[si]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    assign_mat(obj, mat)
    return obj


def join_with_pivot(name, objs, pivot_world):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    # Shift vertices so object origin sits cleanly at pivot_world
    pw = Vector(pivot_world)
    bm = bmesh.new()
    bm.from_mesh(joined.data)
    bmesh.ops.translate(bm, verts=bm.verts, vec=joined.location - pw)
    bm.to_mesh(joined.data)
    bm.free()
    joined.location = pw
    for poly in joined.data.polygons:
        poly.use_smooth = True
    return joined


def build_swan():
    clear_scene()

    m_white = make_mat("SwanPlumage", "#faf6ed", roughness=0.46, metallic=0.0)
    m_belly = make_mat("SwanShade", "#dde3e8", roughness=0.52, metallic=0.0)
    m_beak = make_mat("SwanBeak", "#f27322", roughness=0.35, metallic=0.0)
    m_black = make_mat("SwanKnobEye", "#181a1f", roughness=0.22, metallic=0.05)

    # Note coordinate convention: Blender -Y becomes Godot +Z (forward), Blender +Z becomes Godot +Y (up).
    # 1. BODY (Teardrop plump torso + chest + sculpted tail feathers)
    body_parts = []
    torso = add_ellipsoid("Torso", (0.0, 0.02, 0.13), (0.20, 0.36, 0.14), m_white, rot=(0.06, 0.0, 0.0), segs=22, rings=14)
    body_parts.append(torso)
    under_hull = add_ellipsoid("UnderHull", (0.0, 0.02, 0.05), (0.185, 0.33, 0.075), m_belly, segs=18, rings=10)
    body_parts.append(under_hull)
    breast = add_ellipsoid("Breast", (0.0, -0.22, 0.15), (0.15, 0.15, 0.12), m_white, rot=(-0.22, 0.0, 0.0))
    body_parts.append(breast)
    # Layered lifted tail feathers (+Y back)
    tail_main = add_ellipsoid("TailMain", (0.0, 0.35, 0.22), (0.10, 0.19, 0.065), m_white, rot=(-0.48, 0.0, 0.0))
    body_parts.append(tail_main)
    for side in (-1.0, 1.0):
        t_side = add_ellipsoid(f"TailSide_{side}", (side * 0.055, 0.32, 0.20), (0.055, 0.14, 0.045), m_belly, rot=(-0.38, side * 0.14, -side * 0.22))
        body_parts.append(t_side)

    bpy.ops.object.select_all(action="DESELECT")
    for p in body_parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = torso
    bpy.ops.object.join()
    body = bpy.context.active_object
    body.name = "Body"
    for poly in body.data.polygons:
        poly.use_smooth = True

    # 2. NECK PIVOT (Graceful S-curved swan neck, sculpted head, eyes, black knob, orange beak)
    neck_pivot_pos = (0.0, -0.23, 0.17)
    neck_pts = [
        ((0.0, -0.23, 0.16), 0.078),
        ((0.0, -0.27, 0.24), 0.058),
        ((0.0, -0.28, 0.34), 0.046),
        ((0.0, -0.25, 0.44), 0.040),
        ((0.0, -0.22, 0.53), 0.038),
        ((0.0, -0.24, 0.60), 0.042),
        ((0.0, -0.29, 0.635), 0.048),
    ]
    neck_mesh = add_tube_chain("NeckSpline", neck_pts, m_white, segs=14)
    head = add_ellipsoid("Head", (0.0, -0.32, 0.64), (0.056, 0.078, 0.052), m_white, rot=(0.15, 0.0, 0.0), segs=16, rings=10)
    beak = add_ellipsoid("Beak", (0.0, -0.405, 0.618), (0.028, 0.068, 0.022), m_beak, rot=(-0.20, 0.0, 0.0), segs=14, rings=8)
    knob = add_ellipsoid("Knob", (0.0, -0.372, 0.642), (0.022, 0.024, 0.020), m_black, segs=10, rings=8)
    head_parts = [neck_mesh, head, beak, knob]
    for side in (-1.0, 1.0):
        lore = add_ellipsoid(f"Lore_{side}", (side * 0.026, -0.355, 0.645), (0.015, 0.032, 0.015), m_black, segs=8, rings=6)
        eye = add_ellipsoid(f"Eye_{side}", (side * 0.043, -0.342, 0.652), (0.010, 0.013, 0.013), m_black, segs=8, rings=6)
        head_parts.extend([lore, eye])
    join_with_pivot("NeckPivot", head_parts, neck_pivot_pos)

    # 3. LEFT & RIGHT SCULPTED WING SHELLS (pivoted cleanly at shoulder hinge for flapping/ruffling)
    for w_name, side in (("WingL", -1.0), ("WingR", 1.0)):
        pivot_pt = (side * 0.145, -0.05, 0.21)
        w1 = add_ellipsoid(f"{w_name}_Upper", (side * 0.185, 0.05, 0.205), (0.065, 0.25, 0.10), m_white, rot=(-0.12, side * 0.24, side * 0.12), segs=16, rings=10)
        w2 = add_ellipsoid(f"{w_name}_Tips", (side * 0.155, 0.21, 0.225), (0.045, 0.15, 0.065), m_belly, rot=(-0.22, side * 0.18, side * 0.20), segs=14, rings=8)
        join_with_pivot(w_name, [w1, w2], pivot_pt)

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=True,
    )
    print("EXPORTED_POND_SWAN:", OUT_PATH, os.path.getsize(OUT_PATH))


if __name__ == "__main__":
    build_swan()
