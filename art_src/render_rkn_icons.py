import bpy
import math
import os
from mathutils import Vector

MODELS_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\icons\units"
os.makedirs(OUT_DIR, exist_ok=True)

RIM = (1.0, 0.12, 0.42)
ITEMS = [
    ("rkn_rover", ["rkn_rover.glb"], 26, 38),
    ("rkn_censor", ["rkn_censor.glb"], 24, 38),
    ("rkn_enforcer", ["rkn_enforcer.glb"], 20, 32),
    ("rkn_firewall", ["rkn_firewall.glb"], 28, 40),
    ("rkn_obelisk", ["rkn_obelisk.glb"], 28, 42),
    ("yard_2", ["yard_2.glb"], 34, 42),
    ("generator_2", ["generator_2.glb"], 34, 42),
    ("refinery_2", ["refinery_2.glb"], 34, 42),
    ("barracks_2", ["barracks_2.glb"], 34, 42),
    ("factory_2", ["factory_2.glb"], 34, 42),
    ("turret_2", ["turret_base_2.glb", "turret_head_2.glb"], 30, 40),
    ("harvester_2", ["harvester_2.glb"], 28, 42),
]

for out_name, glbs, elev_deg, yaw_deg in ITEMS:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'BLENDER_EEVEE'
    s.render.resolution_x = 192
    s.render.resolution_y = 192
    s.render.film_transparent = True
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA'
    if hasattr(s.eevee, "taa_render_samples"):
        s.eevee.taa_render_samples = 16
    w = bpy.data.worlds.new("W")
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.14, 0.12, 0.18, 1.0)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.85
    bpy.ops.object.light_add(type='SUN', location=(4, -4, 6))
    k = bpy.context.active_object
    k.data.energy = 3.4
    k.rotation_euler = (math.radians(48), math.radians(15), math.radians(35))
    bpy.ops.object.light_add(type='SUN', location=(-4, 4, 4))
    r = bpy.context.active_object
    r.data.energy = 3.2
    r.data.color = RIM
    r.rotation_euler = (math.radians(55), math.radians(-20), math.radians(-140))

    for g in glbs:
        gp = os.path.join(MODELS_DIR, g)
        if os.path.exists(gp):
            bpy.ops.import_scene.gltf(filepath=gp)
            if "turret_head_" in g:
                for o in bpy.context.selected_objects:
                    o.location.z += 0.79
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
    cam.data.ortho_scale = max(sz.x, sz.y, sz.z) * 1.40
    el = math.radians(elev_deg)
    yw = math.radians(yaw_deg)
    dist = sz.length * 2.5 + 3.0
    cam.location = ctr + Vector((math.sin(yw) * math.cos(el) * dist, -math.cos(yw) * math.cos(el) * dist, math.sin(el) * dist))
    cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
    s.camera = cam
    out_p = os.path.join(OUT_DIR, f"{out_name}.png")
    s.render.filepath = out_p
    bpy.ops.render.render(write_still=True)
    print(f"RENDERED {out_name}.png ({os.path.getsize(out_p)} bytes)")
print("ALL_RKN_ICONS_DONE")
