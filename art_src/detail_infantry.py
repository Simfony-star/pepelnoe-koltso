import bpy
import bmesh
import math
import os
from mathutils import Vector

MODELS = r"C:\Users\Simfony\Desktop\ms\assets\models"
ICONS = r"C:\Users\Simfony\Desktop\ms\assets\icons\units"
TMP = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch"
os.makedirs(TMP, exist_ok=True)


def make_mat(name, rgba, metallic=0.45, roughness=0.38, em_rgba=None, em_str=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if em_rgba is not None and em_str > 0.0:
        bsdf.inputs["Emission Color"].default_value = em_rgba
        bsdf.inputs["Emission Strength"].default_value = em_str
    return mat


def palette():
    return {
        "steel": make_mat("Inf_Steel", (0.28, 0.30, 0.34, 1.0), 0.78, 0.28),
        "dark": make_mat("Inf_Dark", (0.11, 0.13, 0.16, 1.0), 0.55, 0.38),
        "pack": make_mat("Inf_Pack", (0.18, 0.21, 0.24, 1.0), 0.22, 0.62),
        "khaki": make_mat("Inf_Khaki", (0.36, 0.33, 0.24, 1.0), 0.15, 0.70),
        "brass": make_mat("Inf_Brass", (0.74, 0.52, 0.22, 1.0), 0.80, 0.26),
        "copper": make_mat("Inf_Copper", (0.78, 0.38, 0.18, 1.0), 0.76, 0.28),
        "cyan": make_mat("Inf_Cyan", (0.10, 0.35, 0.45, 1.0), 0.1, 0.15, (0.22, 0.88, 1.0, 1.0), 3.0),
        "amber": make_mat("Inf_Amber", (0.45, 0.25, 0.06, 1.0), 0.1, 0.15, (1.0, 0.70, 0.18, 1.0), 3.0),
        "orange": make_mat("Inf_Orange", (0.45, 0.16, 0.04, 1.0), 0.1, 0.15, (1.0, 0.42, 0.10, 1.0), 3.2),
    }


def add_box(name, loc, scale, mat, rot=(0, 0, 0), bevel=0.015, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect='EDGES', clamp_overlap=True)
        bm.to_mesh(o.data)
        bm.free()
    o.data.materials.append(mat)
    if parent:
        o.parent = parent
    return o


def add_cyl(name, loc, r, d, mat, verts=10, rot=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    if parent:
        o.parent = parent
    return o


def add_torus(name, loc, maj, minr, mat, segs=18, rot=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_torus_add(major_segments=segs, minor_segments=6, major_radius=maj, minor_radius=minr, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    if parent:
        o.parent = parent
    return o


def process_unit(glb, icon_name, rim, fn):
    path = os.path.join(MODELS, glb)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    objs = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}
    fn(objs, palette())
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        use_selection=True,
        export_apply=False,
        export_yup=True,
        export_materials='EXPORT',
    )
    print(f"DETAILED {glb} ({os.path.getsize(path)} bytes)")

    # Render after-preview (220x220 dark) and updated 96x96 transparent icon
    s = bpy.context.scene
    s.render.engine = 'BLENDER_EEVEE'
    if hasattr(s.eevee, 'taa_render_samples'):
        s.eevee.taa_render_samples = 16
    w = bpy.data.worlds.new('W')
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.04, 0.055, 0.08, 1.0)
    w.node_tree.nodes['Background'].inputs[1].default_value = 0.78
    bpy.ops.object.light_add(type='SUN')
    l1 = bpy.context.active_object
    l1.data.energy = 3.4
    l1.rotation_euler = (0.85, 0.25, 0.65)
    bpy.ops.object.light_add(type='SUN')
    l2 = bpy.context.active_object
    l2.data.energy = 3.0
    l2.data.color = rim
    l2.rotation_euler = (0.95, -0.3, -2.4)

    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    bpy.context.view_layer.update()
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in meshes:
        for c in o.bound_box:
            wc = o.matrix_world @ Vector(c)
            mn.x = min(mn.x, wc.x); mn.y = min(mn.y, wc.y); mn.z = min(mn.z, wc.z)
            mx.x = max(mx.x, wc.x); mx.y = max(mx.y, wc.y); mx.z = max(mx.z, wc.z)
    ctr = (mn + mx) * 0.5
    sz = mx - mn
    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = max(sz.x, sz.y, sz.z) * 1.42
    el = math.radians(22)
    yw = math.radians(34)
    dist = sz.length * 2.5 + 3.0
    cam.location = ctr + Vector((math.sin(yw) * math.cos(el) * dist, -math.cos(yw) * math.cos(el) * dist, math.sin(el) * dist))
    cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
    s.camera = cam

    s.render.resolution_x = 220; s.render.resolution_y = 220; s.render.film_transparent = False
    s.render.filepath = os.path.join(TMP, 'after_' + glb + '.png')
    bpy.ops.render.render(write_still=True)

    s.render.resolution_x = 96; s.render.resolution_y = 96; s.render.film_transparent = True
    s.render.filepath = os.path.join(ICONS, f"{icon_name}.png")
    bpy.ops.render.render(write_still=True)


def d_scout(objs, m):
    b = objs.get("Body")
    if not b:
        return
    # LED headlight on handlebar stem + neon deck rails + thermo delivery cube on back
    add_box("G_Headlamp", (0, -0.44, 0.92), (0.14, 0.08, 0.08), m["cyan"], bevel=0.01, parent=b)
    for sx in (-0.16, 0.16):
        add_box(f"G_DeckGlow_{sx}", (sx, -0.02, 0.24), (0.04, 0.72, 0.04), m["cyan"], bevel=0.006, parent=b)
    add_box("G_ThermoCube", (0, 0.30, 0.96), (0.34, 0.26, 0.36), m["dark"], bevel=0.03, parent=b)
    add_box("G_CubeStripe", (0, 0.44, 0.98), (0.28, 0.03, 0.08), m["cyan"], bevel=0.006, parent=b)


def d_streamer(objs, m):
    t = objs.get("Torso")
    if not t:
        return
    # Shoulder ring-light on mini-tripod + neon headphones + powerbank on belt
    add_cyl("G_Stand", (0.24, 0.12, 0.62), 0.018, 0.42, m["steel"], verts=6, parent=t)
    add_torus("G_RingLight", (0.24, 0.10, 0.86), 0.14, 0.025, m["cyan"], segs=18, rot=(math.pi * 0.5, 0, 0), parent=t)
    for sx in (-0.17, 0.17):
        add_cyl(f"G_Ear_{sx}", (sx, 0.0, 0.62), 0.065, 0.05, m["cyan"], verts=10, rot=(0, math.pi * 0.5, 0), parent=t)
    add_box("G_Powerbank", (0, 0.18, 0.24), (0.24, 0.12, 0.18), m["dark"], bevel=0.02, parent=t)


def d_drone(objs, m):
    t = objs.get("Torso")
    q = objs.get("Quadrotor")
    if t:
        add_box("G_RadioPack", (0, 0.20, 0.34), (0.30, 0.16, 0.34), m["pack"], bevel=0.025, parent=t)
        add_cyl("G_Ant1", (-0.11, 0.24, 0.68), 0.014, 0.44, m["steel"], verts=6, parent=t)
        add_cyl("G_Ant2", (0.11, 0.24, 0.64), 0.014, 0.36, m["steel"], verts=6, parent=t)
        add_box("G_Tablet", (0, -0.26, 0.30), (0.24, 0.04, 0.16), m["cyan"], rot=(0.55, 0, 0), bevel=0.008, parent=t)
    if q:
        add_cyl("G_DroneEye", (0, -0.18, -0.06), 0.07, 0.08, m["cyan"], verts=10, rot=(math.pi * 0.5, 0, 0), parent=q)
        add_box("G_DroneBeacon", (0, 0, 0.14), (0.09, 0.09, 0.06), m["amber"], bevel=0.01, parent=q)


def d_survivor(objs, m):
    t = objs.get("Torso")
    if not t:
        return
    # Tactical vest pouches + hiking backpack with rolled bedroll + amber headlamp
    add_box("G_Vest", (0, -0.14, 0.30), (0.32, 0.10, 0.24), m["khaki"], bevel=0.02, parent=t)
    add_box("G_Pack", (0, 0.22, 0.34), (0.32, 0.20, 0.38), m["khaki"], bevel=0.03, parent=t)
    add_cyl("G_Bedroll", (0, 0.22, 0.58), 0.075, 0.36, m["dark"], verts=10, rot=(0, math.pi * 0.5, 0), parent=t)
    add_box("G_Headlamp", (0, -0.16, 0.68), (0.10, 0.06, 0.06), m["amber"], bevel=0.01, parent=t)


def d_barista(objs, m):
    t = objs.get("Torso")
    if not t:
        return
    # Twin copper espresso-fuel tanks on back with glowing orange pressure cores
    for sx in (-0.11, 0.11):
        add_cyl(f"G_Tank_{sx}", (sx, 0.24, 0.36), 0.095, 0.44, m["copper"], verts=12, parent=t)
        add_cyl(f"G_Cap_{sx}", (sx, 0.24, 0.60), 0.065, 0.06, m["brass"], verts=10, parent=t)
    add_box("G_Gauge", (0, 0.34, 0.40), (0.16, 0.04, 0.10), m["orange"], bevel=0.008, parent=t)
    add_box("G_Apron", (0, -0.16, 0.20), (0.28, 0.06, 0.28), m["dark"], bevel=0.015, parent=t)


def d_engineer(objs, m):
    t = objs.get("Torso")
    if not t:
        return
    # Welding generator pack + amber beacon + protective helmet visor
    add_box("G_GenPack", (0, 0.22, 0.34), (0.34, 0.20, 0.34), m["steel"], bevel=0.025, parent=t)
    add_cyl("G_Beacon", (0.12, 0.24, 0.56), 0.055, 0.09, m["amber"], verts=10, parent=t)
    add_box("G_Visor", (0, -0.16, 0.64), (0.22, 0.06, 0.08), m["amber"], bevel=0.01, parent=t)
    add_box("G_BeltKit", (-0.20, -0.02, 0.12), (0.10, 0.16, 0.14), m["brass"], bevel=0.015, parent=t)


process_unit("scout.glb", "scout", (0.2, 0.85, 1.0), d_scout)
process_unit("streamer.glb", "streamer", (0.2, 0.85, 1.0), d_streamer)
process_unit("drone.glb", "drone", (0.2, 0.85, 1.0), d_drone)
process_unit("survivor.glb", "survivor", (1.0, 0.68, 0.22), d_survivor)
process_unit("barista.glb", "barista", (1.0, 0.68, 0.22), d_barista)
process_unit("engineer.glb", "engineer", (1.0, 0.68, 0.22), d_engineer)
print("ALL_INFANTRY_DETAILED")
