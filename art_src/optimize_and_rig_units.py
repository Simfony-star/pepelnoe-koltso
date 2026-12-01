"""Optimize multi-node vehicle GLBs (reducing 21-48 MeshInstance3Ds down to 3-20)
and fix animation rigs for RKN units (spinning wheels, spinning tri-rotor blades,
recoiling railgun/twin-lasers, and full biped stride on rkn_enforcer).
Backups of original GLBs are stored in scratch/unit_glb_backup/ before overwriting.
"""
import os
import shutil
import bpy
from mathutils import Vector, Matrix

MODELS_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
BACKUP_DIR = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\unit_glb_backup"
os.makedirs(BACKUP_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def backup_and_import(filename: str):
    src = os.path.join(MODELS_DIR, filename)
    bak = os.path.join(BACKUP_DIR, filename)
    if not os.path.exists(bak):
        shutil.copy2(src, bak)
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=src)
    # Unparent all mesh objects while keeping world transforms so we can cleanly regroup
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    # Delete any leftover empty nodes
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    return [o for o in bpy.data.objects if o.type == "MESH"]


def merge_group(objs: list, name: str, pivot_world=None):
    """Join objs into one Mesh object whose origin is at pivot_world (default (0,0,0)),
    with identity rotation & scale in world space (critical for Wheel_* rotation.x in Godot!)."""
    objs = [o for o in objs if o is not None and o.name in bpy.data.objects]
    if not objs:
        return None
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    # Bake world transform into mesh vertices, reset object to identity at (0,0,0)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if pivot_world is not None:
        pv = Vector(pivot_world)
        for v in joined.data.vertices:
            v.co -= pv
        joined.data.update()
        joined.location = pv
    return joined


def parent_keep_world(child, parent):
    if child is None or parent is None:
        return
    bpy.context.view_layer.update()
    mw = child.matrix_world.copy()
    child.parent = parent
    child.matrix_parent_inverse = parent.matrix_world.inverted()
    child.matrix_world = mw
    # Simplify local transform cleanly (parent_inverse = identity)
    local_loc = parent.matrix_world.inverted() @ mw.translation
    child.matrix_parent_inverse = Matrix.Identity(4)
    child.location = local_loc
    child.rotation_euler = (0.0, 0.0, 0.0)
    child.scale = (1.0, 1.0, 1.0)


def bbox_center(objs: list) -> Vector:
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    bpy.context.view_layer.update()
    for o in objs:
        for c in o.bound_box:
            wc = o.matrix_world @ Vector(c)
            mn.x = min(mn.x, wc.x); mn.y = min(mn.y, wc.y); mn.z = min(mn.z, wc.z)
            mx.x = max(mx.x, wc.x); mx.y = max(mx.y, wc.y); mx.z = max(mx.z, wc.z)
    return (mn + mx) * 0.5


def export_all(filename: str):
    path = os.path.join(MODELS_DIR, filename)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True,
        export_apply=False, export_yup=True, export_materials="EXPORT",
    )
    verts = sum(len(o.data.vertices) for o in meshes)
    print(f"OPT_UNIT_OK {filename:22s} mesh_nodes={len(meshes):2d} verts={verts:5d} ({os.path.getsize(path)//1024} KB)")


def opt_siege_howitzer():
    meshes = backup_and_import("siege_howitzer.glb")
    by_name = {o.name: o for o in meshes}
    barrel_names = {"MainBarrel", "MuzzleBrake"}
    turret_names = {"SiegeTurret", "Mantlet", "Cupola", "Beacon", "Sleeve", "RecoilCyl_1", "RecoilCyl_-1"}
    barrel_objs = [o for o in meshes if o.name in barrel_names]
    turret_objs = [o for o in meshes if o.name in turret_names]
    hull_objs = [o for o in meshes if o.name not in barrel_names and o.name not in turret_names]

    turret_pivot = Vector((0.0, 0.30, 0.94))  # Blender Y = -Godot Z
    barrel_pivot = Vector((0.0, -0.35, 1.28))
    merge_group(hull_objs, "Hull", (0.0, 0.0, 0.0))
    tur = merge_group(turret_objs, "Turret", turret_pivot)
    bar = merge_group(barrel_objs, "Barrel", barrel_pivot)
    parent_keep_world(bar, tur)
    export_all("siege_howitzer.glb")


def opt_rkn_obelisk():
    meshes = backup_and_import("rkn_obelisk.glb")
    barrel_names = {"RailL", "RailR", "RailCore", "MuzzleBlock"}
    turret_names = {"Turret", "TurretCrown", "AntL", "Cupola"}
    barrel_objs = [o for o in meshes if o.name in barrel_names]
    turret_objs = [o for o in meshes if o.name in turret_names]
    hull_objs = [o for o in meshes if o.name not in barrel_names and o.name not in turret_names]

    turret_pivot = bbox_center([o for o in turret_objs if o.name == "Turret"] or turret_objs)
    barrel_pivot = bbox_center(barrel_objs)
    merge_group(hull_objs, "Hull", (0.0, 0.0, 0.0))
    tur = merge_group(turret_objs, "Turret", turret_pivot)
    bar = merge_group(barrel_objs, "Barrel", barrel_pivot)
    parent_keep_world(bar, tur)
    export_all("rkn_obelisk.glb")


def opt_rkn_firewall():
    meshes = backup_and_import("rkn_firewall.glb")
    bar_l_names = {"Barrel_-0.18", "Muzzle_-0.18"}
    bar_r_names = {"Barrel_0.18", "Muzzle_0.18"}
    turret_names = {"Turret", "TurretAnt", "TurretOptic", "OpticLens", "Shroud_0.18", "Shroud_-0.18"}
    # Group wheel tire+rim pairs by prefix (everything starting with 'W_')
    wheel_groups = {}
    used = set(bar_l_names) | set(bar_r_names) | set(turret_names)
    for o in meshes:
        if o.name.startswith("W_"):
            key = o.name.rsplit("_", 1)[0] if o.name.endswith(("_T", "_R")) else o.name
            wheel_groups.setdefault(key, []).append(o)
            used.add(o.name)
    hull_objs = [o for o in meshes if o.name not in used]
    turret_objs = [o for o in meshes if o.name in turret_names]
    bar_l_objs = [o for o in meshes if o.name in bar_l_names]
    bar_r_objs = [o for o in meshes if o.name in bar_r_names]

    turret_pivot = bbox_center([o for o in turret_objs if o.name == "Turret"] or turret_objs)
    merge_group(hull_objs, "Hull", (0.0, 0.0, 0.0))
    tur = merge_group(turret_objs, "Turret", turret_pivot)
    bl = merge_group(bar_l_objs, "BarrelL", bbox_center(bar_l_objs))
    br = merge_group(bar_r_objs, "BarrelR", bbox_center(bar_r_objs))
    parent_keep_world(bl, tur)
    parent_keep_world(br, tur)
    for idx, wk in enumerate(sorted(wheel_groups.keys())):
        wobjs = wheel_groups[wk]
        merge_group(wobjs, f"Wheel_{idx}", bbox_center(wobjs))
    export_all("rkn_firewall.glb")


def opt_rkn_rover():
    meshes = backup_and_import("rkn_rover.glb")
    wheel_groups = {}
    flag_objs = []
    used = set()
    for o in meshes:
        if o.name == "Flag":
            flag_objs.append(o)
            used.add(o.name)
        elif o.name.startswith("W_"):
            key = o.name.rsplit("_", 1)[0] if o.name.endswith(("_T", "_R")) else o.name
            wheel_groups.setdefault(key, []).append(o)
            used.add(o.name)
    hull_objs = [o for o in meshes if o.name not in used]
    merge_group(hull_objs, "Hull", (0.0, 0.0, 0.0))
    if flag_objs:
        merge_group(flag_objs, "Flag", bbox_center(flag_objs))
    for idx, wk in enumerate(sorted(wheel_groups.keys())):
        wobjs = wheel_groups[wk]
        merge_group(wobjs, f"Wheel_{idx}", bbox_center(wobjs))
    export_all("rkn_rover.glb")


def opt_rkn_censor():
    meshes = backup_and_import("rkn_censor.glb")
    blades = [o for o in meshes if o.name.startswith("Blade_")]
    body_objs = [o for o in meshes if not o.name.startswith("Blade_")]
    merge_group(body_objs, "Body", (0.0, 0.0, 0.0))
    for idx, b in enumerate(sorted(blades, key=lambda o: o.name)):
        merge_group([b], f"Rotor_{idx}", bbox_center([b]))
    export_all("rkn_censor.glb")


def opt_rkn_enforcer():
    meshes = backup_and_import("rkn_enforcer.glb")
    groups = {
        "Pelvis": {"Pelvis"},
        "Torso": {"Torso", "ChestPlate", "ChestCore", "Backpack", "PackGlow", "Pauldron_0.36", "Pauldron_-0.36"},
        "Head": {"Helmet", "Visor", "HeadAnt"},
        "ArmL": {"Shield", "ShieldBar", "ShieldFrame"},
        "ArmR": {"Rifle", "Scope", "Muzzle"},
        "LegL": {"Thigh_-0.17"},
        "ShinL": {"Shin_-0.17", "Knee_-0.17", "Boot_-0.17"},
        "LegR": {"Thigh_0.17"},
        "ShinR": {"Shin_0.17", "Knee_0.17", "Boot_0.17"},
    }
    by_grp = {k: [] for k in groups}
    for o in meshes:
        placed = False
        for k, names in groups.items():
            if o.name in names:
                by_grp[k].append(o)
                placed = True
                break
        if not placed:
            by_grp["Torso"].append(o)

    # Pivots in Blender Z-up (Godot Y = Blender Z)
    piv_pelvis = Vector((0.0, 0.0, 0.80))
    piv_torso = Vector((0.0, 0.0, 0.88))
    piv_head = Vector((0.0, 0.0, 1.32))
    piv_arml = Vector((-0.34, 0.0, 1.18))
    piv_armr = Vector((0.34, 0.0, 1.18))
    piv_legl = Vector((-0.17, 0.0, 0.76))
    piv_shinl = Vector((-0.17, 0.0, 0.44))
    piv_legr = Vector((0.17, 0.0, 0.76))
    piv_shinr = Vector((0.17, 0.0, 0.44))

    pel = merge_group(by_grp["Pelvis"], "Pelvis", piv_pelvis)
    tor = merge_group(by_grp["Torso"], "Torso", piv_torso)
    hd = merge_group(by_grp["Head"], "Head", piv_head)
    al = merge_group(by_grp["ArmL"], "ArmL", piv_arml)
    ar = merge_group(by_grp["ArmR"], "ArmR", piv_armr)
    ll = merge_group(by_grp["LegL"], "LegL", piv_legl)
    sl = merge_group(by_grp["ShinL"], "ShinL", piv_shinl)
    lr = merge_group(by_grp["LegR"], "LegR", piv_legr)
    sr = merge_group(by_grp["ShinR"], "ShinR", piv_shinr)

    parent_keep_world(tor, pel)
    parent_keep_world(hd, tor)
    parent_keep_world(al, tor)
    parent_keep_world(ar, tor)
    parent_keep_world(ll, pel)
    parent_keep_world(sl, ll)
    parent_keep_world(lr, pel)
    parent_keep_world(sr, lr)
    export_all("rkn_enforcer.glb")


def opt_drone_carrier():
    meshes = backup_and_import("drone_carrier.glb")
    by_name = {o.name: o for o in meshes}
    used = set()

    # Wheels: Wheel_0..3 pair with Rim_-1_0..3, Wheel_4..7 pair with Rim_1_0..3
    wheel_map = [
        ("Wheel_0", ["Wheel_0", "Rim_-1_0"]),
        ("Wheel_1", ["Wheel_1", "Rim_-1_1"]),
        ("Wheel_2", ["Wheel_2", "Rim_-1_2"]),
        ("Wheel_3", ["Wheel_3", "Rim_-1_3"]),
        ("Wheel_4", ["Wheel_4", "Rim_1_0"]),
        ("Wheel_5", ["Wheel_5", "Rim_1_1"]),
        ("Wheel_6", ["Wheel_6", "Rim_1_2"]),
        ("Wheel_7", ["Wheel_7", "Rim_1_3"]),
    ]
    for wname, members in wheel_map:
        wobjs = [by_name[m] for m in members if m in by_name]
        for m in members:
            used.add(m)
        if wobjs:
            merge_group(wobjs, wname, bbox_center(wobjs))

    # RadarDish + RadarCore
    radar_objs = [by_name[m] for m in ("RadarDish", "RadarCore") if m in by_name]
    used.update(("RadarDish", "RadarCore"))
    if radar_objs:
        merge_group(radar_objs, "RadarDish", bbox_center([by_name["RadarDish"]] if "RadarDish" in by_name else radar_objs))

    # MiniDrone_1 & MiniDrone_-1 + their eyes & 4 spinning Rotor_* children each
    for sgn in ("1", "-1"):
        md_name = f"MiniDrone_{sgn}"
        eye_name = f"MiniDroneEye_{sgn}"
        md_objs = [by_name[m] for m in (md_name, eye_name) if m in by_name]
        used.update((md_name, eye_name))
        md_piv = bbox_center([by_name[md_name]] if md_name in by_name else md_objs)
        md_node = merge_group(md_objs, md_name, md_piv)
        rot_prefix = f"Rotor_{sgn}_"
        rot_objs = [o for o in list(bpy.data.objects) if o.type == "MESH" and o.name.startswith(rot_prefix)]
        for o in rot_objs:
            used.add(o.name)
            rn = merge_group([o], o.name, bbox_center([o]))
            parent_keep_world(rn, md_node)

    # All remaining static hull/bridge/deck/pad/gun/lamp/mast parts -> 1 single 'Hull' mesh
    keep_names = {"RadarDish", "MiniDrone_1", "MiniDrone_-1"}
    hull_objs = [
        o for o in list(bpy.data.objects)
        if o.type == "MESH"
        and o.name not in keep_names
        and not o.name.startswith(("Wheel_", "Rotor_"))
    ]
    merge_group(hull_objs, "Hull", (0.0, 0.0, 0.0))
    export_all("drone_carrier.glb")


def main():
    opt_siege_howitzer()
    opt_rkn_obelisk()
    opt_rkn_firewall()
    opt_rkn_rover()
    opt_rkn_censor()
    opt_rkn_enforcer()
    opt_drone_carrier()
    print("ALL_UNITS_OPTIMIZED_DONE")


if __name__ == "__main__":
    main()
