"""Split/articulate existing vehicle and scooter GLBs into Turret, Barrel, Wheel_*, RadarDish, MiniDrone_* pivots.

Preserves all vertex colors and PBR materials, backing up originals to art_src/vehicle_orig_backup/.
"""

import os
import shutil
import bpy
import bmesh
from mathutils import Matrix, Vector

MODEL_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
BACKUP_DIR = r"C:\Users\Simfony\Desktop\ms\art_src\vehicle_orig_backup"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def backup_and_open(filename: str):
    os.makedirs(BACKUP_DIR, exist_ok=True)
    src = os.path.join(MODEL_DIR, filename)
    bak = os.path.join(BACKUP_DIR, filename)
    if not os.path.exists(bak):
        shutil.copy2(src, bak)
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=bak)
    return src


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
        ys = [p.y for p in pts]
        zs = [p.z for p in pts]
        islands.append((comp, min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)))
    return islands


def extract_filtered_mesh(src_obj, name: str, keep_pred, pivot_world: Vector | None = None):
    mesh_copy = src_obj.data.copy()
    mesh_copy.name = name + "_Mesh"
    obj_copy = bpy.data.objects.new(name, mesh_copy)
    bpy.context.collection.objects.link(obj_copy)

    bm = bmesh.new()
    bm.from_mesh(obj_copy.data)
    islands = collect_islands(bm, src_obj.matrix_world)
    del_verts = []
    kept = []
    for comp, x0, x1, y0, y1, z0, z1 in islands:
        if keep_pred(x0, x1, y0, y1, z0, z1):
            kept.append((x0, x1, y0, y1, z0, z1))
        else:
            del_verts.extend(comp)
    assert kept, f"No islands matched predicate for {src_obj.name} -> {name}"
    if del_verts:
        bmesh.ops.delete(bm, geom=del_verts, context="VERTS")
    bm.to_mesh(obj_copy.data)
    bm.free()

    if pivot_world is None:
        cx = 0.5 * (min(k[0] for k in kept) + max(k[1] for k in kept))
        cy = 0.5 * (min(k[2] for k in kept) + max(k[3] for k in kept))
        cz = 0.5 * (min(k[4] for k in kept) + max(k[5] for k in kept))
        pivot_world = Vector((cx, cy, cz))

    xf = src_obj.matrix_world
    me = obj_copy.data
    for v in me.vertices:
        v.co = (xf @ v.co) - pivot_world
    me.update()
    obj_copy.location = (pivot_world.x, pivot_world.y, pivot_world.z)
    obj_copy.rotation_euler = (0.0, 0.0, 0.0)
    obj_copy.scale = (1.0, 1.0, 1.0)
    return obj_copy


def parent_keep_world(child, parent):
    bpy.context.view_layer.update()
    world_pos = child.matrix_world.translation.copy()
    parent_pos = parent.matrix_world.translation.copy()
    child.parent = parent
    child.matrix_parent_inverse = Matrix.Identity(4)
    child.location = world_pos - parent_pos


def export_glb(path: str):
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=False,
    )


def rig_craft_tank():
    out_path = backup_and_open("craft_tank.glb")
    body = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]

    def is_keg(x0, x1, y0, y1, z0, z1):
        return y0 > 0.42 and z1 < 0.99 and abs(0.5 * (x0 + x1)) > 0.25

    def is_barrel(x0, x1, y0, y1, z0, z1):
        return z0 >= 0.78 and abs(0.5 * (x0 + x1)) <= 0.25 and y0 <= -0.68

    def is_turret(x0, x1, y0, y1, z0, z1):
        return (not is_keg(x0, x1, y0, y1, z0, z1)) and (not is_barrel(x0, x1, y0, y1, z0, z1)) and z0 >= 0.68

    hull = extract_filtered_mesh(body, "Hull", lambda *b: (not is_barrel(*b)) and (not is_turret(*b)), Vector((0.0, 0.0, 0.0)))
    turret = extract_filtered_mesh(body, "Turret", is_turret, Vector((0.0, 0.16, 0.76)))
    barrel = extract_filtered_mesh(body, "Barrel", is_barrel, Vector((0.0, -0.35, 0.96)))
    bpy.data.objects.remove(body, do_unlink=True)

    parent_keep_world(turret, hull)
    parent_keep_world(barrel, turret)
    export_glb(out_path)
    print("RIGGED_CRAFT_TANK: Hull -> Turret -> Barrel")


def rig_neuro_tank():
    out_path = backup_and_open("neuro_tank.glb")
    body = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]

    def is_barrel(x0, x1, y0, y1, z0, z1):
        return z0 >= 0.76 and y0 <= -0.58 and abs(0.5 * (x0 + x1)) <= 0.38

    def is_turret(x0, x1, y0, y1, z0, z1):
        return (not is_barrel(x0, x1, y0, y1, z0, z1)) and ((z0 >= 0.76) or (z0 >= 0.63 and y1 <= 0.70))

    hull = extract_filtered_mesh(body, "Hull", lambda *b: (not is_barrel(*b)) and (not is_turret(*b)), Vector((0.0, 0.0, 0.0)))
    turret = extract_filtered_mesh(body, "Turret", is_turret, Vector((0.0, 0.12, 0.68)))
    barrel = extract_filtered_mesh(body, "Barrel", is_barrel, Vector((0.0, -0.20, 0.94)))
    bpy.data.objects.remove(body, do_unlink=True)

    parent_keep_world(turret, hull)
    parent_keep_world(barrel, turret)
    export_glb(out_path)
    print("RIGGED_NEURO_TANK: Hull -> Turret -> Barrel")


def rig_office_apc():
    out_path = backup_and_open("office_apc.glb")
    body = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]

    def is_wheel(x0, x1, y0, y1, z0, z1):
        return abs(0.5 * (x0 + x1)) >= 0.56 and z1 <= 0.58

    def is_barrel(x0, x1, y0, y1, z0, z1):
        return z0 >= 1.05 and y0 <= -0.18

    def is_turret(x0, x1, y0, y1, z0, z1):
        return (not is_barrel(x0, x1, y0, y1, z0, z1)) and z0 >= 0.94

    hull = extract_filtered_mesh(body, "Hull", lambda *b: (not is_wheel(*b)) and (not is_barrel(*b)) and (not is_turret(*b)), Vector((0.0, 0.0, 0.0)))
    turret = extract_filtered_mesh(body, "Turret", is_turret, Vector((0.0, 0.24, 0.96)))
    barrel = extract_filtered_mesh(body, "Barrel", is_barrel, Vector((0.08, -0.05, 1.15)))

    wheels = []
    idx = 0
    for sx_neg in (True, False):
        for y_lo, y_hi in ((-1.10, -0.31), (-0.31, 0.31), (0.31, 1.10)):
            w_obj = extract_filtered_mesh(
                body,
                f"Wheel_{idx}",
                lambda x0, x1, y0, y1, z0, z1, sn=sx_neg, yl=y_lo, yh=y_hi: (
                    is_wheel(x0, x1, y0, y1, z0, z1)
                    and ((0.5 * (x0 + x1) < 0.0) == sn)
                    and (yl <= 0.5 * (y0 + y1) < yh)
                ),
            )
            wheels.append(w_obj)
            idx += 1

    bpy.data.objects.remove(body, do_unlink=True)
    for w_obj in wheels:
        parent_keep_world(w_obj, hull)
    parent_keep_world(turret, hull)
    parent_keep_world(barrel, turret)
    export_glb(out_path)
    print(f"RIGGED_OFFICE_APC: Hull + {len(wheels)} Wheels + Turret -> Barrel")


def rig_cyber_buggy():
    out_path = backup_and_open("cyber_buggy.glb")
    body = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]

    def is_wheel(x0, x1, y0, y1, z0, z1):
        return abs(0.5 * (x0 + x1)) >= 0.55 and z0 <= 0.10 and z1 <= 0.74

    def is_turret(x0, x1, y0, y1, z0, z1):
        return z0 >= 0.97 and (x1 - x0) <= 0.55

    hull = extract_filtered_mesh(body, "Hull", lambda *b: (not is_wheel(*b)) and (not is_turret(*b)), Vector((0.0, 0.0, 0.0)))
    turret = extract_filtered_mesh(body, "Turret", is_turret)

    wheels = []
    idx = 0
    for sx_neg in (True, False):
        for y_neg in (True, False):
            w_obj = extract_filtered_mesh(
                body,
                f"Wheel_{idx}",
                lambda x0, x1, y0, y1, z0, z1, sn=sx_neg, yn=y_neg: (
                    is_wheel(x0, x1, y0, y1, z0, z1)
                    and ((0.5 * (x0 + x1) < 0.0) == sn)
                    and ((0.5 * (y0 + y1) < 0.0) == yn)
                ),
            )
            wheels.append(w_obj)
            idx += 1

    bpy.data.objects.remove(body, do_unlink=True)
    for w_obj in wheels:
        parent_keep_world(w_obj, hull)
    parent_keep_world(turret, hull)
    export_glb(out_path)
    print(f"RIGGED_CYBER_BUGGY: Hull + {len(wheels)} Wheels + Turret")


def rig_scout():
    out_path = backup_and_open("scout.glb")
    body = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]

    def is_w_front(x0, x1, y0, y1, z0, z1):
        return abs(0.5 * (x0 + x1)) <= 0.12 and y1 <= -0.34 and z1 <= 0.38

    def is_w_rear(x0, x1, y0, y1, z0, z1):
        return abs(0.5 * (x0 + x1)) <= 0.12 and y0 >= 0.26 and z1 <= 0.38

    chassis = extract_filtered_mesh(body, "ScoutChassis", lambda *b: (not is_w_front(*b)) and (not is_w_rear(*b)), Vector((0.0, 0.0, 0.0)))
    w0 = extract_filtered_mesh(body, "Wheel_0", is_w_front)
    w1 = extract_filtered_mesh(body, "Wheel_1", is_w_rear)
    bpy.data.objects.remove(body, do_unlink=True)
    chassis.name = "Body"

    parent_keep_world(w0, chassis)
    parent_keep_world(w1, chassis)
    export_glb(out_path)
    print("RIGGED_SCOUT: Body + Wheel_0 + Wheel_1")


def _bake_to_world_origin(obj):
    if obj.data.users > 1:
        obj.data = obj.data.copy()
    xf = obj.matrix_world.copy()
    me = obj.data
    for v in me.vertices:
        v.co = xf @ v.co
    me.update()
    obj.matrix_world = Matrix.Identity(4)
    return obj


def _center_object_origin(obj):
    if obj.data.users > 1:
        obj.data = obj.data.copy()
    bpy.context.view_layer.update()
    pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    center = sum(pts, Vector((0.0, 0.0, 0.0))) / 8.0
    xf = obj.matrix_world.copy()
    me = obj.data
    for v in me.vertices:
        v.co = (xf @ v.co) - center
    me.update()
    obj.matrix_world = Matrix.Translation(center)
    return obj


def rig_drone_carrier():
    out_path = backup_and_open("drone_carrier.glb")
    objs = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH"}

    # Center radar & minidrones on their own geometry bounds before parenting sub-parts
    for key in ("RadarDish", "MiniDrone_-1", "MiniDrone_1"):
        if key in objs:
            _center_object_origin(objs[key])

    if "RadarCore" in objs and "RadarDish" in objs:
        _bake_to_world_origin(objs["RadarCore"])
        parent_keep_world(objs["RadarCore"], objs["RadarDish"])

    for side in ("-1", "1"):
        drone_key = f"MiniDrone_{side}"
        if drone_key not in objs:
            continue
        drone_obj = objs[drone_key]
        eye_key = f"MiniDroneEye_{side}"
        if eye_key in objs:
            _bake_to_world_origin(objs[eye_key])
            parent_keep_world(objs[eye_key], drone_obj)
        for nm, o in list(objs.items()):
            if nm.startswith(f"Rotor_{side}_"):
                _center_object_origin(o)
                parent_keep_world(o, drone_obj)

    w_idx = 0
    for nm in sorted(list(objs.keys())):
        if nm.startswith("Tire_"):
            suffix = nm[len("Tire_"):]
            tire_obj = _center_object_origin(objs[nm])
            tire_obj.name = f"Wheel_{w_idx}"
            rim_nm = "Rim_" + suffix
            if rim_nm in objs:
                _bake_to_world_origin(objs[rim_nm])
                parent_keep_world(objs[rim_nm], tire_obj)
            w_idx += 1

    export_glb(out_path)
    print(f"RIGGED_DRONE_CARRIER: RadarDish + 2 MiniDrones + {w_idx} Wheels")


def rig_siege_howitzer():
    out_path = backup_and_open("siege_howitzer.glb")
    objs = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH"}

    turret_pivot = Vector((0.0, 0.30, 0.94))
    turret_empty = bpy.data.objects.new("Turret", None)
    turret_empty.empty_display_size = 0.25
    bpy.context.collection.objects.link(turret_empty)
    turret_empty.location = turret_pivot

    barrel_pivot = Vector((0.0, -0.35, 1.28))
    barrel_empty = bpy.data.objects.new("Barrel", None)
    barrel_empty.empty_display_size = 0.20
    bpy.context.collection.objects.link(barrel_empty)
    barrel_empty.location = barrel_pivot
    parent_keep_world(barrel_empty, turret_empty)

    for nm in ("SiegeTurret", "Cupola", "Beacon", "Mantlet", "Sleeve", "RecoilCyl_-1", "RecoilCyl_1"):
        if nm in objs:
            o = objs[nm]
            _bake_to_world_origin(o)
            parent_keep_world(o, turret_empty)

    for nm in ("MainBarrel", "MuzzleBrake"):
        if nm in objs:
            o = objs[nm]
            _bake_to_world_origin(o)
            parent_keep_world(o, barrel_empty)

    export_glb(out_path)
    print("RIGGED_SIEGE_HOWITZER: Hull + Turret -> Barrel")


def main():
    rig_craft_tank()
    rig_neuro_tank()
    rig_office_apc()
    rig_cyber_buggy()
    rig_scout()
    rig_drone_carrier()
    rig_siege_howitzer()


if __name__ == "__main__":
    main()
