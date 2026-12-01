"""Build HQ Blender 5.3 GLBs for Package 2:
- RKN Base Buildings (yard_2, generator_2, refinery_2, barracks_2, factory_2): 1 joined Mesh each,
  beveled obsidian/crimson/steel architecture at canonical footprints (2,000-3,800 verts each).
- RKN Harvester (harvester_2.glb): 2-node structure ('Body' + 'Cargo' at rear bed floor so
  base_world.gd scales Cargo.scale.y dynamically with lithium load!).
- All 3 Factions' Turrets (turret_base_0/1/2.glb & turret_head_0/1/2.glb): 900-1,500 verts each,
  matching Head pivot y=0.79 and procedural Barrel mount (0, 0.25, +0.13) facing +Z in Godot.
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Euler

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hex_rgba(h: str):
    h = h.lstrip("#")
    return (
        (int(h[0:2], 16) / 255.0) ** 2.2,
        (int(h[2:4], 16) / 255.0) ** 2.2,
        (int(h[4:6], 16) / 255.0) ** 2.2,
        1.0,
    )


def make_mat(name: str, col, metallic: float = 0.45, roughness: float = 0.36, emit=None, em_str: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgba = hex_rgba(col) if isinstance(col, str) else (col[0], col[1], col[2], 1.0)
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emit is not None and em_str > 0.0:
        er = hex_rgba(emit) if isinstance(emit, str) else (emit[0], emit[1], emit[2], 1.0)
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = er
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = em_str
    return mat


def rkn_palette():
    return {
        "obs": make_mat("RKN_Obsidian", "#141724", 0.52, 0.34),
        "arm": make_mat("RKN_Armor", "#25293a", 0.62, 0.28),
        "steel": make_mat("RKN_Steel", "#464b58", 0.76, 0.30),
        "crim": make_mat("RKN_Crimson", "#b81434", 0.38, 0.28),
        "haz": make_mat("RKN_Haz", "#e5a82c", 0.25, 0.45),
        "tire": make_mat("RKN_Tire", "#141518", 0.04, 0.86),
        "red": make_mat("RKN_GlowRed", "#5c081a", 0.10, 0.18, "#ff1a58", 3.2),
        "pink": make_mat("RKN_GlowPink", "#5c0c38", 0.10, 0.18, "#ff3898", 2.8),
        "glass": make_mat("RKN_Glass", "#142436", 0.65, 0.10),
    }


def add_bm(parts: list, name: str, bm: bmesh.types.BMesh, mat, smooth: bool = False):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    parts.append(obj)
    return obj


def add_box(parts: list, name: str, loc, size, mat, rot=(0, 0, 0), bevel: float = 0.02, segs: int = 1):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segs, affect="EDGES", clamp_overlap=True)
    if rot != (0, 0, 0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, "XYZ").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_bm(parts, name, bm, mat, smooth=(bevel > 0.0 and segs > 1))


def add_cyl(parts: list, name: str, loc, r1: float, r2: float, h: float, mat, segs: int = 12, rot=(0, 0, 0), smooth: bool = True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=h)
    if rot != (0, 0, 0):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, "XYZ").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add_bm(parts, name, bm, mat, smooth=smooth and segs >= 10)


def add_torus(parts: list, name: str, loc, maj_r: float, min_r: float, mat, segs: int = 24, minor_segs: int = 8, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=segs, minor_segments=minor_segs,
        major_radius=maj_r, minor_radius=min_r, location=loc, rotation=rot,
    )
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for poly in o.data.polygons:
        poly.use_smooth = True
    parts.append(o)
    return o


def add_beam(parts: list, name: str, p0, p1, w: float, d: float, mat):
    v0, v1 = Vector(p0), Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-4:
        return None
    mid = (v0 + v1) * 0.5
    q = Vector((0, 0, 1)).rotation_difference(diff.normalized())
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(w, d, length), verts=bm.verts)
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=q.to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=mid, verts=bm.verts)
    return add_bm(parts, name, bm, mat)


def join_parts(parts: list, name: str, anchor_min_z: bool = True):
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if anchor_min_z:
        min_z = min(v.co.z for v in obj.data.vertices)
        if abs(min_z) > 1e-4:
            for v in obj.data.vertices:
                v.co.z -= min_z
            obj.data.update()
    return obj


def export_selected(objs: list, filename: str):
    bpy.ops.object.select_all(action="DESELECT")
    verts = 0
    for o in objs:
        o.select_set(True)
        verts += len(o.data.vertices)
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True,
        export_apply=True, export_yup=True, export_materials="EXPORT",
    )
    print(f"RKN_TUR_OK {filename:24s} nodes={len(objs)} verts={verts:5d} ({os.path.getsize(path)//1024} KB)")


# ==============================================================================
# RKN BASE BUILDINGS (yard_2, generator_2, refinery_2, barracks_2, factory_2)
# ==============================================================================
def build_yard_2():
    clear_scene()
    pal = rkn_palette()
    p = []
    # 3x3 fortress plinth (5.65 x 5.65m)
    add_box(p, "Plinth", (0, 0, 0.24), (5.60, 5.60, 0.48), pal["obs"], bevel=0.06, segs=2)
    add_box(p, "Trim", (0, 0, 0.50), (5.66, 5.66, 0.08), pal["crim"], bevel=0.02)
    # 4 heavy corner sloped buttresses with cooling louvers & crimson conduits
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(p, f"But_{sx}_{sy}", (sx * 2.02, sy * 2.02, 1.32), (1.15, 1.15, 1.75), pal["obs"], bevel=0.05)
            add_box(p, f"ButCap_{sx}_{sy}", (sx * 2.02, sy * 2.02, 2.24), (0.95, 0.95, 0.16), pal["crim"], bevel=0.02)
            add_box(p, f"Strip_{sx}_{sy}", (sx * 2.58, sy * 2.58, 1.32), (0.14, 0.14, 1.55), pal["red"], bevel=0.01)
            for lz in (0.88, 1.18, 1.48, 1.78):
                add_box(p, f"Lv_{sx}_{sy}_{lz}", (sx * 2.02, sy * 2.61, lz), (0.68, 0.06, 0.10), pal["steel"], bevel=0.01)
    # Main tiered command citadel core
    add_box(p, "CoreLow", (0, 0, 1.38), (3.85, 3.85, 1.85), pal["arm"], bevel=0.06, segs=2)
    add_box(p, "CoreMid", (0, 0, 2.65), (2.75, 2.75, 0.95), pal["obs"], bevel=0.05, segs=2)
    add_box(p, "CoreRing", (0, 0, 2.30), (3.95, 3.95, 0.12), pal["red"], bevel=0.01)
    # Server bay armored doors on front (-Y -> +Z in Godot) & side vents
    add_box(p, "BayFrame", (0, -2.02, 1.18), (1.92, 0.28, 1.42), pal["obs"], bevel=0.03)
    add_box(p, "BayGlow", (0, -2.14, 1.16), (1.48, 0.08, 1.05), pal["red"], bevel=0.01)
    add_box(p, "Ramp", (0, -2.42, 0.46), (1.85, 0.65, 0.10), pal["steel"], bevel=0.01)
    for sx in (-1.96, 1.96):
        for vz in (0.95, 1.35, 1.75):
            add_box(p, f"SV_{sx}_{vz}", (sx, 0, vz), (0.12, 1.65, 0.18), pal["steel"], bevel=0.01)
    # Central faceted crimson prism spire + tilted orbital censor rings
    add_cyl(p, "SpirePed", (0, 0, 3.25), 1.15, 0.92, 0.35, pal["arm"], segs=8, smooth=False)
    add_cyl(p, "SpireOut", (0, 0, 3.95), 0.85, 0.10, 1.35, pal["obs"], segs=4, rot=(0, 0, math.pi * 0.25), smooth=False)
    add_cyl(p, "SpireCore", (0, 0, 3.92), 0.52, 0.08, 1.15, pal["red"], segs=4, rot=(0, 0, math.pi * 0.25), smooth=False)
    add_torus(p, "Ring1", (0, 0, 3.55), 1.55, 0.08, pal["pink"], segs=24, minor_segs=6, rot=(0.24, 0.18, 0))
    add_torus(p, "Ring2", (0, 0, 3.55), 1.25, 0.06, pal["steel"], segs=20, minor_segs=6, rot=(-0.22, -0.25, 0))
    # Crane-scanner arm projecting over front apron
    add_beam(p, "ScanArm", (-1.45, 0.65, 2.85), (1.35, -1.65, 3.35), 0.22, 0.22, pal["steel"])
    add_box(p, "ScanHead", (1.35, -1.65, 3.22), (0.42, 0.42, 0.28), pal["crim"], bevel=0.02)
    add_cyl(p, "ScanLens", (1.35, -1.65, 3.04), 0.14, 0.14, 0.10, pal["pink"], segs=10)
    obj = join_parts(p, "Body")
    export_selected([obj], "yard_2.glb")


def build_generator_2():
    clear_scene()
    pal = rkn_palette()
    p = []
    # 2x2 (3.74 x 3.74m)
    add_box(p, "Plinth", (0, 0, 0.20), (3.70, 3.70, 0.40), pal["obs"], bevel=0.05, segs=2)
    add_box(p, "Trim", (0, 0, 0.42), (3.74, 3.74, 0.07), pal["crim"], bevel=0.015)
    # Twin crimson plasma containment cores with 6 radial heatsink fins each
    for sx in (-0.88, 0.88):
        add_cyl(p, f"CBase_{sx}", (sx, 0, 0.68), 0.76, 0.68, 0.52, pal["arm"], segs=12)
        add_cyl(p, f"CGlow_{sx}", (sx, 0, 1.62), 0.46, 0.46, 1.55, pal["red"], segs=14)
        add_cyl(p, f"CGlass_{sx}", (sx, 0, 1.62), 0.56, 0.56, 1.42, pal["glass"], segs=14)
        add_cyl(p, f"CCap_{sx}", (sx, 0, 2.52), 0.70, 0.54, 0.34, pal["obs"], segs=12)
        add_torus(p, f"CRing_{sx}", (sx, 0, 1.62), 0.62, 0.055, pal["pink"], segs=18, minor_segs=6)
        for fi in range(6):
            fa = fi * (math.tau / 6.0)
            add_box(p, f"Fin_{sx}_{fi}", (sx + math.cos(fa) * 0.62, math.sin(fa) * 0.62, 1.62), (0.12, 0.24, 1.58), pal["steel"], rot=(0, 0, fa), bevel=0.01)
    # High-voltage transformer cabinet + busbar bridge + telemetry spire
    add_box(p, "Bridge", (0, 0, 1.62), (0.95, 0.72, 0.44), pal["obs"], bevel=0.03)
    add_box(p, "TransCab", (0, 1.25, 0.92), (2.25, 0.75, 1.05), pal["arm"], bevel=0.04)
    for ix in (-0.65, 0.0, 0.65):
        add_cyl(p, f"Ins_{ix}", (ix, 1.25, 1.68), 0.10, 0.07, 0.52, pal["steel"], segs=8)
        add_torus(p, f"InsR_{ix}", (ix, 1.25, 1.75), 0.12, 0.03, pal["crim"], segs=10, minor_segs=5)
    add_cyl(p, "Spire", (0, 0, 2.48), 0.08, 0.04, 1.15, pal["steel"], segs=8)
    add_box(p, "Beacon", (0, 0, 3.08), (0.24, 0.24, 0.24), pal["pink"], bevel=0.02)
    obj = join_parts(p, "Body")
    export_selected([obj], "generator_2.glb")


def build_refinery_2():
    clear_scene()
    pal = rkn_palette()
    p = []
    # 3x2 (5.65 x 3.74m)
    add_box(p, "Plinth", (0, 0, 0.20), (5.62, 3.70, 0.40), pal["obs"], bevel=0.05, segs=2)
    add_box(p, "Trim", (0, 0, 0.42), (5.66, 3.74, 0.07), pal["crim"], bevel=0.015)
    # Rear armored server-smelter hall
    add_box(p, "Hall", (-0.88, 0.52, 1.32), (3.45, 2.25, 1.85), pal["arm"], bevel=0.05, segs=2)
    add_box(p, "HallCap", (-0.88, 0.52, 2.34), (3.15, 1.98, 0.26), pal["obs"], bevel=0.03)
    add_box(p, "HallStripe", (-0.88, -0.62, 1.65), (3.30, 0.08, 0.14), pal["red"], bevel=0.01)
    # 3 cylindrical crimson data-silos with connecting pipes
    for sx in (-1.92, -0.88, 0.16):
        add_cyl(p, f"Silo_{sx}", (sx, 0.52, 2.82), 0.38, 0.36, 0.82, pal["red"], segs=12)
        add_cyl(p, f"SiloCap_{sx}", (sx, 0.52, 3.28), 0.42, 0.30, 0.16, pal["obs"], segs=12)
        add_torus(p, f"SiloR_{sx}", (sx, 0.52, 2.82), 0.41, 0.035, pal["steel"], segs=14, minor_segs=5)
    add_beam(p, "PipeTop", (-1.92, 0.52, 3.12), (0.16, 0.52, 3.12), 0.09, 0.09, pal["steel"])
    # Open right/front harvester unloading dock + laser scanner gantry arch
    add_box(p, "DockPad", (1.72, -0.45, 0.44), (1.75, 2.35, 0.10), pal["steel"], bevel=0.01)
    for gi in range(5):
        add_box(p, f"Grate_{gi}", (1.72, -1.25 + gi * 0.40, 0.51), (1.45, 0.16, 0.04), pal["obs"], bevel=0.005)
    for px in (0.95, 2.48):
        add_box(p, f"ArchP_{px}", (px, -0.65, 1.38), (0.36, 0.42, 1.92), pal["obs"], bevel=0.03)
        add_box(p, f"ArchH_{px}", (px, -1.55, 0.68), (0.24, 0.24, 0.45), pal["haz"], bevel=0.02)
    add_box(p, "ArchTop", (1.72, -0.65, 2.42), (1.95, 0.52, 0.34), pal["crim"], bevel=0.03)
    add_box(p, "ScanBeam", (1.72, -0.65, 2.22), (1.35, 0.12, 0.10), pal["pink"], bevel=0.01)
    obj = join_parts(p, "Body")
    export_selected([obj], "refinery_2.glb")


def build_barracks_2():
    clear_scene()
    pal = rkn_palette()
    p = []
    # 2x2 (3.74 x 3.74m)
    add_box(p, "Plinth", (0, 0, 0.20), (3.70, 3.70, 0.40), pal["obs"], bevel=0.05, segs=2)
    add_box(p, "Body", (0, 0.18, 1.12), (3.20, 2.85, 1.52), pal["arm"], bevel=0.06, segs=2)
    add_box(p, "Brow", (0, 0.18, 1.62), (3.32, 2.96, 0.20), pal["crim"], bevel=0.02)
    add_box(p, "Roof", (0, 0.18, 1.98), (2.78, 2.42, 0.28), pal["obs"], bevel=0.04)
    # Armored side buttresses & cooling grilles
    for sx in (-1.62, 1.62):
        for sy in (-0.65, 0.65):
            add_box(p, f"Rib_{sx}_{sy}", (sx, sy, 1.05), (0.20, 0.34, 1.45), pal["obs"], bevel=0.02)
    # Illuminated rover/enforcer deployment bay
    add_box(p, "BayFrame", (0, -1.28, 0.98), (1.88, 0.24, 1.24), pal["obs"], bevel=0.03)
    add_box(p, "BayGlow", (0, -1.38, 0.94), (1.46, 0.08, 0.92), pal["red"], bevel=0.01)
    add_box(p, "BayRamp", (0, -1.66, 0.42), (1.65, 0.52, 0.08), pal["steel"], bevel=0.01)
    # Rooftop radar dome + twin antennas + HVAC fans
    add_cyl(p, "RadarBase", (-0.65, 0.35, 2.24), 0.42, 0.36, 0.26, pal["steel"], segs=12)
    add_cyl(p, "RadarDish", (-0.65, 0.25, 2.58), 0.46, 0.12, 0.24, pal["crim"], segs=14, rot=(0.55, 0, 0))
    for ax in (0.55, 0.95):
        add_cyl(p, f"Ant_{ax}", (ax, 0.65, 2.62), 0.05, 0.03, 1.05, pal["steel"], segs=6)
        add_box(p, f"Tip_{ax}", (ax, 0.65, 3.16), (0.14, 0.14, 0.14), pal["red"], bevel=0.01)
    for fx in (-0.45, 0.45):
        add_cyl(p, f"Fan_{fx}", (fx, -0.45, 2.18), 0.28, 0.28, 0.14, pal["steel"], segs=10)
    obj = join_parts(p, "Body")
    export_selected([obj], "barracks_2.glb")


def build_factory_2():
    clear_scene()
    pal = rkn_palette()
    p = []
    # 3x3 (5.68 x 5.68m)
    add_box(p, "Plinth", (0, 0, 0.22), (5.64, 5.64, 0.44), pal["obs"], bevel=0.06, segs=2)
    add_box(p, "Trim", (0, 0, 0.46), (5.68, 5.68, 0.08), pal["crim"], bevel=0.02)
    # Wide armored assembly foundry hall
    add_box(p, "MainHall", (0, 0.52, 1.42), (4.72, 3.72, 2.02), pal["arm"], bevel=0.06, segs=2)
    add_box(p, "UpperDeck", (0, 0.82, 2.68), (3.62, 2.55, 0.62), pal["obs"], bevel=0.05)
    # Side buttresses & glowing crimson stripes
    for sx in (-2.42, 2.42):
        add_box(p, f"Str_{sx}", (sx, 0.52, 1.62), (0.10, 3.45, 0.18), pal["red"], bevel=0.01)
        for sy in (-0.75, 0.52, 1.78):
            add_box(p, f"But_{sx}_{sy}", (sx, sy, 1.32), (0.34, 0.44, 1.85), pal["obs"], bevel=0.03)
    # Front roll-out heavy vehicle bay (+Z in Godot -> -Y in Blender)
    add_box(p, "BayArch", (0, -1.36, 1.24), (2.75, 0.52, 1.68), pal["obs"], bevel=0.04)
    add_box(p, "BayGlow", (0, -1.56, 1.15), (2.15, 0.10, 1.30), pal["red"], bevel=0.01)
    add_box(p, "Ramp", (0, -2.18, 0.46), (2.35, 1.28, 0.10), pal["steel"], bevel=0.02)
    for hx in (-1.28, 1.28):
        add_box(p, f"Haz_{hx}", (hx, -2.35, 0.62), (0.26, 0.42, 0.34), pal["haz"], bevel=0.02)
    # Rooftop gantry crane + beacon tower + twin exhaust stacks
    for gx in (0.35, 1.65):
        add_box(p, f"GantP_{gx}", (gx, 0.82, 3.25), (0.18, 0.18, 0.82), pal["steel"], bevel=0.01)
    add_box(p, "GantBeam", (1.00, 0.82, 3.68), (1.65, 0.28, 0.24), pal["crim"], bevel=0.02)
    add_cyl(p, "CommTower", (-1.15, 0.95, 3.42), 0.44, 0.12, 1.05, pal["obs"], segs=8)
    add_box(p, "Beacon", (-1.15, 0.95, 4.02), (0.28, 0.28, 0.28), pal["pink"], bevel=0.02)
    for ex in (-1.55, -0.95):
        add_cyl(p, f"Ex_{ex}", (ex, 1.85, 2.85), 0.18, 0.16, 1.15, pal["steel"], segs=10)
    obj = join_parts(p, "Body")
    export_selected([obj], "factory_2.glb")


# ==============================================================================
# RKN HARVESTER (harvester_2.glb): EXACTLY 2 NODES ('Body' + 'Cargo')
# ==============================================================================
def build_harvester_2():
    clear_scene()
    pal = rkn_palette()
    bp = []
    # Chassis & armored cab (front = -Y in Blender -> +Z in Godot)
    add_box(bp, "Chassis", (0, 0, 0.48), (1.32, 2.12, 0.36), pal["obs"], bevel=0.04, segs=2)
    add_box(bp, "SideSkirtL", (-0.68, 0, 0.56), (0.14, 1.92, 0.24), pal["arm"], bevel=0.02)
    add_box(bp, "SideSkirtR", (0.68, 0, 0.56), (0.14, 1.92, 0.24), pal["arm"], bevel=0.02)
    add_box(bp, "NeonL", (-0.76, 0, 0.58), (0.04, 1.55, 0.08), pal["red"], bevel=0.005)
    add_box(bp, "NeonR", (0.76, 0, 0.58), (0.04, 1.55, 0.08), pal["red"], bevel=0.005)
    # Armored forward cab + glowing crimson visor + lidar puck
    add_box(bp, "Cab", (0, -0.68, 0.86), (1.16, 0.78, 0.50), pal["arm"], bevel=0.05, segs=2)
    add_box(bp, "Visor", (0, -1.07, 0.88), (0.94, 0.08, 0.20), pal["red"], bevel=0.01)
    add_cyl(bp, "Lidar", (0, -0.68, 1.20), 0.18, 0.16, 0.16, pal["obs"], segs=12)
    add_cyl(bp, "LidarRing", (0, -0.68, 1.22), 0.19, 0.19, 0.05, pal["pink"], segs=12)
    # Front articulated laser-scoop jaws
    add_box(bp, "ScoopBar", (0, -1.24, 0.34), (1.42, 0.18, 0.22), pal["steel"], bevel=0.02)
    for tx in (-0.56, -0.28, 0.0, 0.28, 0.56):
        add_box(bp, f"Tooth_{tx}", (tx, -1.38, 0.24), (0.10, 0.24, 0.12), pal["haz"], rot=(0.35, 0, 0), bevel=0.01)
    # Rear cargo hopper frame (open bed for separate 'Cargo' mesh!)
    add_box(bp, "BedFloor", (0, 0.42, 0.68), (1.18, 1.12, 0.10), pal["steel"], bevel=0.01)
    for sx in (-0.58, 0.58):
        add_box(bp, f"BedWall_{sx}", (sx, 0.42, 0.88), (0.10, 1.14, 0.34), pal["crim"], bevel=0.02)
    add_box(bp, "BedBack", (0, 0.96, 0.88), (1.22, 0.10, 0.34), pal["obs"], bevel=0.02)
    # 6 detailed treaded wheels with alloy hubs
    for sx in (-0.70, 0.70):
        for sy in (-0.68, 0.0, 0.68):
            add_cyl(bp, f"Tire_{sx}_{sy}", (sx, sy, 0.28), 0.28, 0.28, 0.20, pal["tire"], segs=14, rot=(0, math.pi * 0.5, 0))
            add_cyl(bp, f"Hub_{sx}_{sy}", (sx + (0.06 if sx > 0 else -0.06), sy, 0.28), 0.14, 0.14, 0.12, pal["steel"], segs=10, rot=(0, math.pi * 0.5, 0))
    body_obj = join_parts(bp, "Body", anchor_min_z=True)

    # Separate 'Cargo' object anchored at bed floor (0, 0.42, 0.72) -> Godot (0, 0.72, -0.42)
    cp = []
    for cx in (-0.32, 0.0, 0.32):
        h = 0.44 if cx == 0.0 else 0.34
        add_box(cp, f"Cell_{cx}", (cx, 0, h * 0.5), (0.26, 0.84, h), pal["obs"], bevel=0.02)
        add_box(cp, f"CellGlow_{cx}", (cx, 0, h + 0.03), (0.18, 0.72, 0.06), pal["pink"], bevel=0.005)
    cargo_obj = join_parts(cp, "Cargo", anchor_min_z=True)
    cargo_obj.location = (0.0, 0.42, 0.72)
    export_selected([body_obj, cargo_obj], "harvester_2.glb")


# ==============================================================================
# HQ TURRETS FOR ALL 3 FACTIONS (turret_base_0/1/2 & turret_head_0/1/2)
# ==============================================================================
def build_turrets():
    # --- Faction 0: Syndicate (Cyan / Slate / Alloy) ---
    clear_scene()
    m_conc = make_mat("SynConc", "#3a454f", 0.12, 0.72)
    m_sea = make_mat("SynSea", "#1a428a", 0.42, 0.36)
    m_alloy = make_mat("SynAlloy", "#8fa0ad", 0.76, 0.28)
    m_cyan = make_mat("SynCyan", "#28e8ff", 0.10, 0.18, "#28e8ff", 2.8)
    m_glass = make_mat("SynGlass", "#152b3c", 0.62, 0.10)

    bp = []
    add_cyl(bp, "Pad", (0, 0, 0.14), 0.94, 0.88, 0.28, m_conc, segs=8, smooth=False)
    add_cyl(bp, "Plinth", (0, 0, 0.42), 0.76, 0.62, 0.34, m_sea, segs=8, smooth=False)
    add_cyl(bp, "YawRing", (0, 0, 0.68), 0.54, 0.54, 0.20, m_alloy, segs=16)
    add_torus(bp, "GlowRing", (0, 0, 0.62), 0.60, 0.035, m_cyan, segs=16, minor_segs=6)
    for i in range(4):
        a = i * math.pi * 0.5 + math.pi * 0.25
        add_box(bp, f"Rib_{i}", (math.cos(a) * 0.72, math.sin(a) * 0.72, 0.34), (0.18, 0.34, 0.38), m_alloy, rot=(0, 0, a), bevel=0.02)
    add_box(bp, "BeaconPad", (-0.49, -0.32, 0.66), (0.24, 0.24, 0.14), m_alloy, bevel=0.015)
    export_selected([join_parts(bp, "Body", anchor_min_z=True)], "turret_base_0.glb")

    clear_scene()
    m_sea = make_mat("SynSeaH", "#1a428a", 0.42, 0.36)
    m_alloy = make_mat("SynAlloyH", "#8fa0ad", 0.76, 0.28)
    m_cyan = make_mat("SynCyanH", "#28e8ff", 0.10, 0.18, "#28e8ff", 2.8)
    m_glass = make_mat("SynGlassH", "#152b3c", 0.62, 0.10)
    hp = []
    # Main angular stealth turret housing (front = -Y in Blender -> +Z in Godot)
    add_box(hp, "Core", (0, 0.08, 0.26), (1.02, 1.06, 0.46), m_sea, bevel=0.06, segs=2)
    add_box(hp, "Roof", (0, 0.12, 0.52), (0.78, 0.82, 0.14), m_alloy, bevel=0.03)
    add_box(hp, "Mantlet", (-0.13, -0.44, 0.26), (0.44, 0.24, 0.34), m_alloy, bevel=0.03)
    # Right-side cyber optical rangefinder pod
    add_box(hp, "OptPod", (0.38, -0.34, 0.30), (0.28, 0.54, 0.28), m_alloy, bevel=0.02)
    add_box(hp, "OptLens", (0.38, -0.62, 0.30), (0.18, 0.05, 0.14), m_glass, bevel=0.005)
    add_box(hp, "OptGlow", (0.38, -0.62, 0.39), (0.16, 0.04, 0.04), m_cyan, bevel=0.005)
    # Side neon strips & rear radiator louvers
    for sx in (-0.52, 0.52):
        add_box(hp, f"Neon_{sx}", (sx, 0.08, 0.28), (0.04, 0.74, 0.08), m_cyan, bevel=0.005)
    for vz in (0.18, 0.30, 0.42):
        add_box(hp, f"Vent_{vz}", (0, 0.62, vz), (0.68, 0.08, 0.07), m_alloy, bevel=0.01)
    export_selected([join_parts(hp, "Body", anchor_min_z=True)], "turret_head_0.glb")

    # --- Faction 1: Order (Cement / Oxide / Saffron / Steel) ---
    clear_scene()
    m_cem = make_mat("OrdCem", "#9e9688", 0.06, 0.82)
    m_ox = make_mat("OrdOx", "#a64822", 0.40, 0.44)
    m_saf = make_mat("OrdSaf", "#e89834", 0.32, 0.42)
    m_st = make_mat("OrdSt", "#3c464a", 0.74, 0.34)
    m_amb = make_mat("OrdAmb", "#ffaa33", 0.10, 0.20, "#ffaa33", 2.6)

    bp = []
    add_cyl(bp, "Pad", (0, 0, 0.14), 0.94, 0.90, 0.28, m_cem, segs=8, smooth=False)
    add_cyl(bp, "Bunker", (0, 0, 0.42), 0.78, 0.66, 0.34, m_cem, segs=8, smooth=False)
    add_cyl(bp, "Collar", (0, 0, 0.68), 0.56, 0.56, 0.20, m_st, segs=16)
    for i in range(4):
        a = i * math.pi * 0.5 + math.pi * 0.25
        add_box(bp, f"Bag_{i}", (math.cos(a) * 0.74, math.sin(a) * 0.74, 0.32), (0.36, 0.22, 0.34), m_ox, rot=(0, 0, a), bevel=0.03)
        add_box(bp, f"Stripe_{i}", (math.cos(a) * 0.84, math.sin(a) * 0.84, 0.18), (0.14, 0.20, 0.10), m_saf, rot=(0, 0, a), bevel=0.01)
    add_box(bp, "BeaconPad", (-0.49, -0.32, 0.66), (0.24, 0.24, 0.14), m_st, bevel=0.015)
    export_selected([join_parts(bp, "Body", anchor_min_z=True)], "turret_base_1.glb")

    clear_scene()
    m_ox = make_mat("OrdOxH", "#a64822", 0.40, 0.44)
    m_saf = make_mat("OrdSafH", "#e89834", 0.32, 0.42)
    m_st = make_mat("OrdStH", "#3c464a", 0.74, 0.34)
    m_amb = make_mat("OrdAmbH", "#ffaa33", 0.10, 0.20, "#ffaa33", 2.6)
    hp = []
    # Heavy cast-steel armored twin-autocannon turret dome
    add_box(hp, "Main", (0, 0.08, 0.25), (1.12, 1.04, 0.44), m_ox, bevel=0.07, segs=2)
    add_box(hp, "TopCap", (0, 0.10, 0.50), (0.86, 0.80, 0.16), m_saf, bevel=0.04, segs=2)
    # Twin gun mantlet housings aligned at x = +-0.28 for procedural barrels
    for sx in (-0.28, 0.28):
        add_box(hp, f"Mant_{sx}", (sx, -0.44, 0.26), (0.28, 0.24, 0.30), m_st, bevel=0.03)
    # Side ammo boxes & commander cupola periscope
    for sx in (-0.60, 0.60):
        add_box(hp, f"Ammo_{sx}", (sx, 0.10, 0.26), (0.16, 0.58, 0.28), m_st, bevel=0.02)
    add_cyl(hp, "Cupola", (0.22, 0.18, 0.62), 0.18, 0.16, 0.14, m_st, segs=10)
    add_box(hp, "Optic", (0, -0.48, 0.44), (0.22, 0.12, 0.12), m_amb, bevel=0.01)
    export_selected([join_parts(hp, "Body", anchor_min_z=True)], "turret_head_1.glb")

    # --- Faction 2: RKN (Obsidian / Crimson / GlowRed) ---
    clear_scene()
    pal = rkn_palette()
    bp = []
    add_cyl(bp, "Pad", (0, 0, 0.14), 0.94, 0.88, 0.28, pal["obs"], segs=8, smooth=False)
    add_cyl(bp, "Plinth", (0, 0, 0.42), 0.74, 0.60, 0.34, pal["arm"], segs=8, smooth=False)
    add_cyl(bp, "YawRing", (0, 0, 0.68), 0.54, 0.54, 0.20, pal["obs"], segs=16)
    add_torus(bp, "GlowRing", (0, 0, 0.64), 0.62, 0.04, pal["red"], segs=18, minor_segs=6)
    for i in range(4):
        a = i * math.pi * 0.5 + math.pi * 0.25
        add_box(bp, f"Fin_{i}", (math.cos(a) * 0.72, math.sin(a) * 0.72, 0.34), (0.16, 0.32, 0.38), pal["crim"], rot=(0, 0, a), bevel=0.02)
    export_selected([join_parts(bp, "Body", anchor_min_z=True)], "turret_base_2.glb")

    clear_scene()
    pal = rkn_palette()
    hp = []
    add_box(hp, "Body", (0, 0.06, 0.26), (1.00, 1.06, 0.46), pal["obs"], bevel=0.06, segs=2)
    add_box(hp, "Armor", (0, 0.10, 0.44), (1.06, 0.72, 0.24), pal["crim"], bevel=0.04)
    add_box(hp, "Eye", (0, -0.49, 0.28), (0.52, 0.12, 0.22), pal["red"], bevel=0.015)
    add_cyl(hp, "Fin", (0, 0.18, 0.68), 0.26, 0.05, 0.34, pal["arm"], segs=4, rot=(0, 0, math.pi * 0.25), smooth=False)
    for sx in (-0.54, 0.54):
        for fy in (-0.18, 0.08, 0.34):
            add_box(hp, f"Sink_{sx}_{fy}", (sx, fy, 0.26), (0.08, 0.14, 0.30), pal["steel"], bevel=0.01)
    export_selected([join_parts(hp, "Body", anchor_min_z=True)], "turret_head_2.glb")


def main():
    build_yard_2()
    build_generator_2()
    build_refinery_2()
    build_barracks_2()
    build_factory_2()
    build_harvester_2()
    build_turrets()
    print("ALL_RKN_AND_TURRETS_HQ_DONE")


if __name__ == "__main__":
    main()
