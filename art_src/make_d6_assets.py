"""Build bespoke Blender 5.3 GLB assets for Mission Z6 (Metro-2 D-6 Secret Bunker):
1. d6_proxy_core.glb        - 3x3 armored AI Proxy Core reactor w/ glowing emerald crystal & rings
2. d6_bunker_pillar.glb     - 1x1 ribbed reinforced-concrete Metro-2 bunker column w/ LED strips
3. d6_server_bank.glb       - Classified D-6 mainframe supercomputer rack w/ glowing emerald/amber LEDs
4. d6_laser_turret_gate.glb - Heavy Metro-2 armored bulkhead laser gate frame spanning 4 cells

Each GLB merges all sub-meshes into ONE single multi-material Mesh object resting cleanly at Z=0.
"""

import math
import os
import bpy
from mathutils import Vector

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\d6_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba, metallic: float = 0.35, roughness: float = 0.42, emission=None, em_strength: float = 2.4):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = em_strength
    return mat


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0), smooth: bool = False):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = smooth
    parts.append(obj)
    return obj


def add_cyl(parts: list, name: str, loc, r1: float, r2: float, depth: float, mat, rot=(0.0, 0.0, 0.0), segs: int = 16, smooth: bool = True):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = smooth
    parts.append(obj)
    return obj


def add_beam(parts: list, name: str, p0, p1, w: float, d: float, mat):
    v0 = Vector(p0)
    v1 = Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-4:
        return None
    mid = (v0 + v1) * 0.5
    q = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=mid)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (w, d, length)
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = q
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    parts.append(obj)
    return obj


def export_single_mesh(parts: list, filename: str, anchor_min_z: bool = True):
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if anchor_min_z:
        zs = [v.co.z for v in obj.data.vertices]
        min_z = min(zs)
        if abs(min_z) > 1e-4:
            for v in obj.data.vertices:
                v.co.z -= min_z
            obj.data.update()
    zs2 = [v.co.z for v in obj.data.vertices]
    xs2 = [v.co.x for v in obj.data.vertices]
    ys2 = [v.co.y for v in obj.data.vertices]
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
    )
    print(
        f"D6_GLB_OK {filename} verts={len(obj.data.vertices)} "
        f"x=[{min(xs2):.2f},{max(xs2):.2f}] y=[{min(ys2):.2f},{max(ys2):.2f}] z=[{min(zs2):.2f},{max(zs2):.2f}] "
        f"size={os.path.getsize(path)}"
    )
    return obj


# ==============================================================================
# 1. D-6 AI PROXY CORE REACTOR (Fits 3x3 building cell -> max 6.2 x 6.2 m)
# ==============================================================================
def build_proxy_core():
    clear_scene()
    parts = []
    titanium = make_mat("D6_CoreTitanium", (0.12, 0.16, 0.21, 1.0), metallic=0.72, roughness=0.34)
    armor_slate = make_mat("D6_CoreArmor", (0.20, 0.25, 0.30, 1.0), metallic=0.65, roughness=0.40)
    hazard_yel = make_mat("D6_CoreHazard", (0.94, 0.72, 0.14, 1.0), metallic=0.14, roughness=0.42)
    glow_emerald = make_mat("D6_CoreEmerald", (0.24, 1.00, 0.56, 1.0), metallic=0.05, roughness=0.15, emission=(0.24, 1.00, 0.56), em_strength=3.0)
    glow_cyan = make_mat("D6_CoreCyan", (0.24, 0.90, 1.00, 1.0), metallic=0.05, roughness=0.18, emission=(0.24, 0.90, 1.00), em_strength=2.2)
    glow_red = make_mat("D6_CoreRed", (1.00, 0.24, 0.18, 1.0), metallic=0.05, roughness=0.18, emission=(1.00, 0.24, 0.18), em_strength=2.8)

    # Octagonal stepped armored reactor foundation (max 6.2 x 6.2 m)
    add_cyl(parts, "CorePlinthLo", (0.0, 0.0, 0.22), 3.10, 2.95, 0.44, titanium, segs=8, smooth=False)
    add_cyl(parts, "CorePlinthRim", (0.0, 0.0, 0.48), 2.75, 2.65, 0.12, hazard_yel, segs=8, smooth=False)
    add_cyl(parts, "CoreCoolantRing", (0.0, 0.0, 0.56), 2.35, 2.35, 0.06, glow_emerald, segs=16)

    # 4 radial coolant floor conduits
    for ai in range(4):
        ang = ai * (math.pi * 0.5)
        add_box(parts, f"CoreTrench_{ai}", (math.cos(ang) * 1.85, math.sin(ang) * 1.85, 0.55), (1.90, 0.28, 0.10), glow_cyan, rot=(0.0, 0.0, ang))

    # Central glowing AI Proxy Core crystal column
    add_cyl(parts, "CorePedestal", (0.0, 0.0, 0.92), 1.35, 1.15, 0.72, armor_slate, segs=12)
    add_cyl(parts, "CorePlasmaTube", (0.0, 0.0, 2.55), 0.88, 0.88, 2.65, glow_emerald, segs=16)
    add_cyl(parts, "CoreCrystalApex", (0.0, 0.0, 4.35), 0.78, 0.18, 1.10, glow_cyan, segs=8, smooth=False)

    # 4 heavy angled containment buttresses curving inward to upper crown collar
    for pi in range(4):
        ang = math.radians(45 + 90 * pi)
        ca, sa = math.cos(ang), math.sin(ang)
        add_beam(parts, f"CorePylonLo_{pi}", (ca * 2.45, sa * 2.45, 0.45), (ca * 1.78, sa * 1.78, 2.65), 0.46, 0.56, titanium)
        add_beam(parts, f"CorePylonHi_{pi}", (ca * 1.78, sa * 1.78, 2.65), (ca * 1.18, sa * 1.18, 4.55), 0.38, 0.46, armor_slate)
        add_beam(parts, f"CorePylonGlow_{pi}", (ca * 1.98, sa * 1.98, 0.75), (ca * 1.38, sa * 1.38, 4.25), 0.10, 0.10, glow_emerald)

    # 3 concentric telemetry containment rings + upper crown cap + pulsing threat beacon
    for rz, rr in ((1.75, 1.62), (2.75, 1.50), (3.75, 1.38)):
        add_cyl(parts, f"CoreRingMetal_{rz}", (0.0, 0.0, rz), rr, rr, 0.16, armor_slate, segs=18)
        add_cyl(parts, f"CoreRingGlow_{rz}", (0.0, 0.0, rz), rr + 0.04, rr + 0.04, 0.06, glow_emerald, segs=18)

    add_cyl(parts, "CoreCrownCap", (0.0, 0.0, 4.65), 1.38, 0.92, 0.45, titanium, segs=8, smooth=False)
    add_cyl(parts, "CoreSpire", (0.0, 0.0, 5.38), 0.22, 0.07, 1.05, armor_slate, segs=10)
    add_cyl(parts, "CoreAlertBeacon", (0.0, 0.0, 5.95), 0.24, 0.10, 0.28, glow_red, segs=10)

    return export_single_mesh(parts, "d6_proxy_core.glb", anchor_min_z=True)


# ==============================================================================
# 2. D-6 BUNKER PILLAR (Fits 1x1 cell 2.4 x 2.4 m -> max 1.62 x 1.62 m)
# ==============================================================================
def build_bunker_pillar():
    clear_scene()
    parts = []
    concrete = make_mat("D6_PilConc", (0.30, 0.35, 0.40, 1.0), metallic=0.14, roughness=0.72)
    gunmetal = make_mat("D6_PilMetal", (0.17, 0.21, 0.26, 1.0), metallic=0.72, roughness=0.35)
    hazard_yel = make_mat("D6_PilHazard", (0.94, 0.72, 0.14, 1.0), metallic=0.12, roughness=0.44)
    glow_emerald = make_mat("D6_PilEmerald", (0.26, 0.98, 0.58, 1.0), metallic=0.05, roughness=0.18, emission=(0.26, 0.98, 0.58), em_strength=2.4)

    # Heavy chamfered base plinth + hazard collar
    add_box(parts, "PilBase", (0.0, 0.0, 0.24), (1.58, 1.58, 0.48), gunmetal)
    add_box(parts, "PilHazardBand", (0.0, 0.0, 0.52), (1.42, 1.42, 0.12), hazard_yel)

    # Ribbed reinforced concrete shaft + corner armor plates (Z = 0.56 .. 3.05 m)
    add_box(parts, "PilShaft", (0.0, 0.0, 1.82), (1.06, 1.06, 2.50), concrete)
    for sx in (-0.52, 0.52):
        for sy in (-0.52, 0.52):
            add_box(parts, f"PilCorner_{sx}_{sy}", (sx, sy, 1.82), (0.22, 0.22, 2.46), gunmetal)
    # Recessed emerald guide LEDs on N/S/E/W faces
    for side_ang in (0.0, math.pi * 0.5):
        add_box(parts, f"PilLed_{side_ang:.1f}", (0.0, 0.0, 2.05), (1.14, 0.18, 1.45), glow_emerald, rot=(0.0, 0.0, side_ang))

    # Top capital flange matching wall_h = 3.35 m
    add_box(parts, "PilCapLo", (0.0, 0.0, 3.08), (1.42, 1.42, 0.22), gunmetal)
    add_box(parts, "PilCapHi", (0.0, 0.0, 3.27), (1.62, 1.62, 0.16), concrete)

    return export_single_mesh(parts, "d6_bunker_pillar.glb", anchor_min_z=True)


# ==============================================================================
# 3. D-6 CLASSIFIED SERVER BANK (Fits against bunker wall inside 1x1 cell)
# ==============================================================================
def build_server_bank():
    clear_scene()
    parts = []
    chassis = make_mat("D6_SrvBody", (0.11, 0.14, 0.18, 1.0), metallic=0.68, roughness=0.38)
    rack_face = make_mat("D6_SrvFace", (0.06, 0.08, 0.10, 1.0), metallic=0.45, roughness=0.48)
    steel_bus = make_mat("D6_SrvBus", (0.48, 0.55, 0.62, 1.0), metallic=0.80, roughness=0.28)
    glow_emerald = make_mat("D6_SrvEmerald", (0.26, 0.98, 0.58, 1.0), metallic=0.05, roughness=0.18, emission=(0.26, 0.98, 0.58), em_strength=2.6)
    glow_amber = make_mat("D6_SrvAmber", (1.00, 0.72, 0.18, 1.0), metallic=0.05, roughness=0.20, emission=(1.00, 0.72, 0.18), em_strength=2.0)

    # Plinth + twin armored server cabinet bays (1.84 x 1.18 x 2.45 m)
    add_box(parts, "SrvPlinth", (0.0, 0.0, 0.12), (1.86, 1.20, 0.24), chassis)
    add_box(parts, "SrvCabinet", (0.0, 0.0, 1.26), (1.76, 1.06, 2.04), chassis)
    add_box(parts, "SrvTopTray", (0.0, 0.0, 2.38), (1.84, 1.14, 0.20), steel_bus)

    # Recessed LED server blade arrays facing front (-Y -> +Z) & back (+Y)
    for bx in (-0.44, 0.44):
        add_box(parts, f"SrvBay_{bx}", (bx, 0.0, 1.28), (0.68, 1.10, 1.72), rack_face)
        for bi, bz in enumerate((0.68, 0.98, 1.28, 1.58, 1.88)):
            lmat = glow_amber if (bi == 2 and bx > 0) else glow_emerald
            add_box(parts, f"SrvLed_{bx}_{bi}", (bx, 0.0, bz), (0.52, 1.14, 0.10), lmat)

    add_cyl(parts, "SrvBeacon", (0.0, 0.0, 2.58), 0.16, 0.08, 0.22, glow_emerald, segs=10)

    return export_single_mesh(parts, "d6_server_bank.glb", anchor_min_z=True)


# ==============================================================================
# 4. D-6 LASER BULKHEAD PORTAL GATE (Spans 4-cell door 8.0m+, outer posts X=+-4.2m)
# ==============================================================================
def build_laser_turret_gate():
    clear_scene()
    parts = []
    concrete = make_mat("D6_GateConc", (0.28, 0.33, 0.38, 1.0), metallic=0.18, roughness=0.65)
    steel = make_mat("D6_GateSteel", (0.18, 0.22, 0.27, 1.0), metallic=0.76, roughness=0.34)
    hazard_yel = make_mat("D6_GateHazard", (0.94, 0.72, 0.14, 1.0), metallic=0.14, roughness=0.42)
    glow_emerald = make_mat("D6_GateEmerald", (0.26, 0.98, 0.58, 1.0), metallic=0.05, roughness=0.18, emission=(0.26, 0.98, 0.58), em_strength=2.4)
    glow_red = make_mat("D6_GateRed", (1.00, 0.24, 0.18, 1.0), metallic=0.05, roughness=0.18, emission=(1.00, 0.24, 0.18), em_strength=2.5)

    # Outer heavy concrete/steel jambs flanking 4-cell passage cleanly (at X = +-4.35 m)
    for sx in (-1.0, 1.0):
        px = sx * 4.35
        add_box(parts, f"GateJambFoot_{sx}", (px, 0.0, 0.30), (1.10, 1.35, 0.60), concrete)
        add_box(parts, f"GateJambBody_{sx}", (px, 0.0, 1.85), (0.88, 1.15, 2.55), steel)
        add_box(parts, f"GateJambWarn_{sx}", (px, 0.0, 1.10), (0.94, 1.22, 0.34), hazard_yel)
        add_box(parts, f"GateEmitterPod_{sx}", (px - sx * 0.42, 0.0, 1.80), (0.24, 0.52, 1.65), glow_emerald)
        add_cyl(parts, f"GateBeacon_{sx}", (px, 0.0, 3.30), 0.20, 0.12, 0.32, glow_red, segs=10)

    # Heavy overhead armored lintel beam at Z = 3.05..3.55 m (plenty of vehicle clearance!)
    add_box(parts, "GateLintel", (0.0, 0.0, 3.24), (9.60, 1.18, 0.46), steel)
    add_box(parts, "GateLintelCap", (0.0, 0.0, 3.54), (9.80, 1.28, 0.18), concrete)
    for sy in (-0.61, 0.61):
        add_box(parts, f"GateHeaderLed_{sy}", (0.0, sy, 3.24), (7.60, 0.06, 0.16), glow_emerald)

    return export_single_mesh(parts, "d6_laser_turret_gate.glb", anchor_min_z=True)


# ==============================================================================
# 5. EEVEE RENDER PREVIEW
# ==============================================================================
def render_preview():
    clear_scene()
    glbs = [
        ("d6_proxy_core.glb", (0.0, 3.0, 0.0), 0.3),
        ("d6_bunker_pillar.glb", (-7.0, 1.0, 0.0), 0.2),
        ("d6_server_bank.glb", (6.5, 1.5, 0.0), -0.35),
        ("d6_laser_turret_gate.glb", (0.0, -5.5, 0.0), 0.05),
    ]
    for fn, loc, rot_z in glbs:
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, fn))
        root = bpy.context.selected_objects[0]
        root.location = loc
        root.rotation_euler = (0.0, 0.0, rot_z)

    ground_mat = make_mat("PrevD6Floor", (0.08, 0.10, 0.12, 1.0), metallic=0.20, roughness=0.72)
    bpy.ops.mesh.primitive_plane_add(size=80.0, location=(0.0, 0.0, -0.02))
    g = bpy.context.active_object
    g.data.materials.append(ground_mat)

    world = bpy.data.worlds.new("BunkerD6")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.04, 0.09, 0.10, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    bpy.ops.object.light_add(type="SUN", location=(12.0, -16.0, 22.0))
    sun = bpy.context.active_object
    sun.data.energy = 2.6
    sun.data.color = (0.76, 0.98, 0.90)
    sun.rotation_euler = (math.radians(48.0), math.radians(-18.0), math.radians(24.0))

    bpy.ops.object.camera_add(location=(0.0, -23.0, 13.0))
    cam = bpy.context.active_object
    direction = Vector((0.0, 0.0, 2.2)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 28.0
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1440
    scene.render.resolution_y = 900
    scene.render.filepath = PREVIEW_PNG
    bpy.ops.render.render(write_still=True)
    print(f"PREVIEW_RENDERED {PREVIEW_PNG}")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(os.path.dirname(PREVIEW_PNG), exist_ok=True)
    build_proxy_core()
    build_bunker_pillar()
    build_server_bank()
    build_laser_turret_gate()
    render_preview()


if __name__ == "__main__":
    main()
