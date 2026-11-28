import math
import os
import shutil
import bpy
import bmesh
from mathutils import Vector, Matrix

MODEL_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
BACKUP_DIR = r"C:\Users\Simfony\Desktop\ms\art_src\infantry_orig_backup"
TARGETS = ["streamer", "survivor", "barista", "engineer", "drone"]

PELVIS_Z = 0.57
TORSO_Z = 0.60
HIP_Z = 0.56
KNEE_Z = 0.31
HIP_X = 0.105


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_uniform_vertex_color(mesh, rgba):
    if "Color" in mesh.color_attributes:
        ca = mesh.color_attributes["Color"]
    else:
        ca = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    col = (rgba[0], rgba[1], rgba[2], 1.0)
    for item in ca.data:
        item.color = col


def make_part_box(name: str, loc, scale, mat, color_rgba, rot=(0.0, 0.0, 0.0), bevel: float = 0.012):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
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
    set_uniform_vertex_color(obj.data, color_rgba)
    return obj


def make_part_cyl(name: str, loc, r1: float, r2: float, depth: float, mat, color_rgba, rot=(0.0, 0.0, 0.0), segs: int = 12):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    set_uniform_vertex_color(obj.data, color_rgba)
    return obj


def make_part_sphere(name: str, loc, scale, mat, color_rgba, segs: int = 12, rings: int = 8):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    set_uniform_vertex_color(obj.data, color_rgba)
    return obj


def join_parts_at_origin(name: str, objs: list, origin_world: Vector):
    for obj in objs:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    # Shift vertices so pivot sits exactly at origin_world
    me = joined.data
    for v in me.vertices:
        v.co -= origin_world
    me.update()
    joined.location = (0.0, 0.0, 0.0)
    joined.rotation_euler = (0.0, 0.0, 0.0)
    joined.scale = (1.0, 1.0, 1.0)
    for poly in me.polygons:
        poly.use_smooth = True
    return joined


def sample_leg_colors(obj):
    me = obj.data
    ca = me.color_attributes.get("Color")
    pants_samples = []
    boot_samples = []
    if ca is not None:
        for poly in me.polygons:
            zs = [(obj.matrix_world @ me.vertices[vi].co).z for vi in poly.vertices]
            zmid = sum(zs) / len(zs)
            mat_name = me.materials[poly.material_index].name if poly.material_index < len(me.materials) else ""
            if "Paint" not in mat_name:
                continue
            li = poly.loop_indices[0]
            c = ca.data[li].color
            rgb = (float(c[0]), float(c[1]), float(c[2]))
            if zmid < 0.11 and max(rgb) < 0.10:
                boot_samples.append(rgb)
            elif 0.18 < zmid < 0.50 and rgb[1] > rgb[0]:
                pants_samples.append(rgb)
    pants = (0.067, 0.091, 0.084)
    if pants_samples:
        n = len(pants_samples)
        pants = tuple(sum(s[i] for s in pants_samples) / n for i in range(3))
    boots = (0.016, 0.019, 0.021)
    if boot_samples:
        n = len(boot_samples)
        boots = tuple(sum(s[i] for s in boot_samples) / n for i in range(3))
    pad = (pants[0] * 0.55, pants[1] * 0.55, pants[2] * 0.55)
    return pants, pad, boots


def collect_islands(bm, world_xf):
    bm.verts.ensure_lookup_table()
    visited = set()
    islands = []
    for v in bm.verts:
        if v.index in visited:
            continue
        stack = [v]
        comp = []
        visited.add(v.index)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for e in cur.link_edges:
                nb = e.other_vert(cur)
                if nb.index not in visited:
                    visited.add(nb.index)
                    stack.append(nb)
        pts = [world_xf @ u.co for u in comp]
        xs = [p.x for p in pts]
        zs = [p.z for p in pts]
        islands.append((comp, min(xs), max(xs), min(zs), max(zs)))
    return islands


def extract_filtered_mesh(src_obj, name: str, keep_pred, pivot_world: Vector):
    mesh_copy = src_obj.data.copy()
    mesh_copy.name = name + "_Mesh"
    obj_copy = bpy.data.objects.new(name, mesh_copy)
    bpy.context.collection.objects.link(obj_copy)

    bm = bmesh.new()
    bm.from_mesh(obj_copy.data)
    islands = collect_islands(bm, src_obj.matrix_world)
    del_verts = []
    for comp, x0, x1, z0, z1 in islands:
        if not keep_pred(x0, x1, z0, z1):
            del_verts.extend(comp)
    if del_verts:
        bmesh.ops.delete(bm, geom=del_verts, context="VERTS")
    bm.to_mesh(obj_copy.data)
    bm.free()

    # Apply source world transform and shift into pivot_world local space
    xf = src_obj.matrix_world
    me = obj_copy.data
    for v in me.vertices:
        v.co = (xf @ v.co) - pivot_world
    me.update()
    obj_copy.location = (0.0, 0.0, 0.0)
    obj_copy.rotation_euler = (0.0, 0.0, 0.0)
    obj_copy.scale = (1.0, 1.0, 1.0)
    return obj_copy


def build_thigh(side: int, pk_paint, pants_col, pad_col):
    sx = side * HIP_X
    parts = [
        make_part_sphere(f"HipBall_{side}", (sx, 0.0, HIP_Z), (0.080, 0.080, 0.075), pk_paint, pants_col),
        make_part_cyl(
            f"ThighCyl_{side}",
            (sx, -0.006, (HIP_Z + KNEE_Z) * 0.5),
            0.068,
            0.080,
            HIP_Z - KNEE_Z + 0.03,
            pk_paint,
            pants_col,
            segs=14,
        ),
        make_part_box(
            f"Kneepad_{side}",
            (sx, -0.072, KNEE_Z + 0.012),
            (0.112, 0.044, 0.105),
            pk_paint,
            pad_col,
            bevel=0.014,
        ),
    ]
    return join_parts_at_origin(
        "LegL" if side > 0 else "LegR",
        parts,
        Vector((sx, 0.0, HIP_Z)),
    )


def build_shin(side: int, pk_paint, pants_col, boot_col):
    sx = side * HIP_X
    ankle_z = 0.115
    parts = [
        make_part_sphere(f"KneeCap_{side}", (sx, -0.005, KNEE_Z), (0.066, 0.072, 0.066), pk_paint, pants_col),
        make_part_cyl(
            f"ShinCyl_{side}",
            (sx, 0.002, (KNEE_Z + ankle_z) * 0.5),
            0.056,
            0.066,
            KNEE_Z - ankle_z + 0.025,
            pk_paint,
            pants_col,
            segs=14,
        ),
        # Ankle cuff + heavy tactical combat boot flush with world z=0.00, toe facing Blender -Y (Godot +Z)
        make_part_cyl(f"BootCuff_{side}", (sx, 0.004, 0.125), 0.066, 0.072, 0.095, pk_paint, boot_col, segs=12),
        make_part_box(f"BootSole_{side}", (sx, -0.042, 0.030), (0.140, 0.250, 0.060), pk_paint, boot_col, bevel=0.016),
        make_part_box(f"BootToe_{side}", (sx, -0.062, 0.065), (0.132, 0.200, 0.075), pk_paint, boot_col, rot=(0.14, 0.0, 0.0), bevel=0.020),
    ]
    return join_parts_at_origin(
        "ShinL" if side > 0 else "ShinR",
        parts,
        Vector((sx, 0.0, KNEE_Z)),
    )


def rig_unit(name: str):
    os.makedirs(BACKUP_DIR, exist_ok=True)
    src_path = os.path.join(MODEL_DIR, f"{name}.glb")
    bak_path = os.path.join(BACKUP_DIR, f"{name}.glb")
    if not os.path.exists(bak_path):
        shutil.copy2(src_path, bak_path)

    clear_scene()
    bpy.ops.import_scene.gltf(filepath=bak_path)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    assert meshes, f"No mesh found in {bak_path}"
    body_obj = meshes[0]

    pants_col, pad_col, boot_col = sample_leg_colors(body_obj)
    pk_paint = next((m for m in body_obj.data.materials if m and "Paint" in m.name), body_obj.data.materials[0])

    def is_quad_island(x0, x1, z0, z1):
        return name == "drone" and x0 >= 0.02 and z0 >= 1.26

    def is_leg_island(x0, x1, z0, z1):
        return z0 < 0.34 and z1 <= 0.64

    torso_pivot = Vector((0.0, 0.0, TORSO_Z))
    torso_obj = extract_filtered_mesh(
        body_obj,
        "Torso",
        lambda x0, x1, z0, z1: (not is_leg_island(x0, x1, z0, z1)) and (not is_quad_island(x0, x1, z0, z1)),
        torso_pivot,
    )

    quad_obj = None
    quad_pivot = Vector((0.46, 0.14, 1.48))
    if name == "drone":
        quad_obj = extract_filtered_mesh(
            body_obj,
            "Quadrotor",
            lambda x0, x1, z0, z1: is_quad_island(x0, x1, z0, z1),
            quad_pivot,
        )

    bpy.data.objects.remove(body_obj, do_unlink=True)

    # Sculpted tactical pelvis block bridging hip sockets cleanly
    pelvis_parts = [
        make_part_box("PelvisBlock", (0.0, 0.0, PELVIS_Z + 0.015), (0.31, 0.22, 0.14), pk_paint, pants_col, bevel=0.032),
        make_part_box("BeltTrim", (0.0, -0.01, PELVIS_Z + 0.065), (0.33, 0.24, 0.045), pk_paint, boot_col, bevel=0.010),
    ]
    pelvis_obj = join_parts_at_origin("Pelvis", pelvis_parts, Vector((0.0, 0.0, PELVIS_Z)))

    leg_l = build_thigh(1, pk_paint, pants_col, pad_col)
    shin_l = build_shin(1, pk_paint, pants_col, boot_col)
    leg_r = build_thigh(-1, pk_paint, pants_col, pad_col)
    shin_r = build_shin(-1, pk_paint, pants_col, boot_col)

    # Build strict parent-child hierarchy with identity parent inverse
    pelvis_obj.location = (0.0, 0.0, PELVIS_Z)

    torso_obj.parent = pelvis_obj
    torso_obj.matrix_parent_inverse = Matrix.Identity(4)
    torso_obj.location = (0.0, 0.0, TORSO_Z - PELVIS_Z)

    for leg_obj, shin_obj, sx in [(leg_l, shin_l, HIP_X), (leg_r, shin_r, -HIP_X)]:
        leg_obj.parent = pelvis_obj
        leg_obj.matrix_parent_inverse = Matrix.Identity(4)
        leg_obj.location = (sx, 0.0, HIP_Z - PELVIS_Z)

        shin_obj.parent = leg_obj
        shin_obj.matrix_parent_inverse = Matrix.Identity(4)
        shin_obj.location = (0.0, 0.0, KNEE_Z - HIP_Z)

    if quad_obj is not None:
        quad_obj.location = (quad_pivot.x, quad_pivot.y, quad_pivot.z)

    bpy.context.view_layer.update()
    all_objs = [pelvis_obj, torso_obj, leg_l, shin_l, leg_r, shin_r] + ([quad_obj] if quad_obj is not None else [])
    z_min = 99.0
    z_max = -99.0
    for o in all_objs:
        assert "Color" in o.data.color_attributes, f"{name}.{o.name} missing Color vertex attribute!"
        for v in o.data.vertices:
            wp = o.matrix_world @ v.co
            z_min = min(z_min, wp.z)
            z_max = max(z_max, wp.z)
    print(f"RIGGED_{name.upper()}: z=[{z_min:.3f}, {z_max:.3f}] nodes={[o.name for o in all_objs]}")
    assert -0.02 <= z_min <= 0.02, f"{name} feet not grounded: z_min={z_min}"

    bpy.ops.export_scene.gltf(
        filepath=src_path,
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=False,
    )


def main():
    for unit_name in TARGETS:
        rig_unit(unit_name)


if __name__ == "__main__":
    main()
