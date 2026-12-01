import bpy
import math
import os
from mathutils import Vector

MODELS_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\icons\units"
os.makedirs(OUT_DIR, exist_ok=True)

# (output_name, glb_list, rim_color_rgb, cam_elev_deg, yaw_deg)
ITEMS = [
    # Syndicate units (faction 0 -> cyan rim)
    ("scout", ["scout.glb"], (0.20, 0.85, 1.0), 26, 38),
    ("drone", ["drone.glb"], (0.20, 0.85, 1.0), 24, 38),
    ("streamer", ["streamer.glb"], (0.20, 0.85, 1.0), 22, 32),
    ("buggy", ["cyber_buggy.glb"], (0.20, 0.85, 1.0), 28, 40),
    ("neuro", ["neuro_tank.glb"], (0.20, 0.85, 1.0), 30, 42),
    ("carrier", ["drone_carrier.glb"], (0.20, 0.85, 1.0), 30, 42),
    ("eva_mech", ["eva_mech.glb"], (0.20, 0.95, 0.95), 22, 34),
    # Order units (faction 1 -> warm amber rim)
    ("survivor", ["survivor.glb"], (1.0, 0.68, 0.22), 22, 32),
    ("barista", ["barista.glb"], (1.0, 0.68, 0.22), 22, 34),
    ("engineer", ["engineer.glb"], (1.0, 0.68, 0.22), 22, 34),
    ("apc", ["office_apc.glb"], (1.0, 0.68, 0.22), 28, 40),
    ("craft", ["craft_tank.glb"], (1.0, 0.68, 0.22), 30, 42),
    ("howitzer", ["siege_howitzer.glb"], (1.0, 0.68, 0.22), 30, 42),
    ("mammoth_zhek", ["mammoth_zhek.glb"], (1.0, 0.72, 0.20), 28, 42),
    # Buildings (faction 0 & 1)
    ("yard_0", ["yard_0.glb"], (0.20, 0.85, 1.0), 34, 42),
    ("yard_1", ["yard_1.glb"], (1.0, 0.68, 0.22), 34, 42),
    ("generator_0", ["generator_0.glb"], (0.20, 0.85, 1.0), 34, 42),
    ("generator_1", ["generator_1.glb"], (1.0, 0.68, 0.22), 34, 42),
    ("refinery_0", ["refinery_0.glb"], (0.20, 0.85, 1.0), 34, 42),
    ("refinery_1", ["refinery_1.glb"], (1.0, 0.68, 0.22), 34, 42),
    ("barracks_0", ["barracks_0.glb"], (0.20, 0.85, 1.0), 34, 42),
    ("barracks_1", ["barracks_1.glb"], (1.0, 0.68, 0.22), 34, 42),
    ("factory_0", ["factory_0.glb"], (0.20, 0.85, 1.0), 34, 42),
    ("factory_1", ["factory_1.glb"], (1.0, 0.68, 0.22), 34, 42),
    ("turret_0", ["turret_base_0.glb", "turret_head_0.glb"], (0.20, 0.85, 1.0), 30, 40),
    ("turret_1", ["turret_base_1.glb", "turret_head_1.glb"], (1.0, 0.68, 0.22), 30, 40),
    ("harvester_0", ["harvester_0.glb"], (0.20, 0.85, 1.0), 28, 42),
    ("harvester_1", ["harvester_1.glb"], (1.0, 0.68, 0.22), 28, 42),
]


def setup_studio(rim_col):
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 192
    scene.render.resolution_y = 192
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 16

    # World soft ambient
    world = bpy.data.worlds.new("IconWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.16, 0.20, 0.26, 1.0)
        bg.inputs[1].default_value = 0.85

    # Key light (warm crisp)
    bpy.ops.object.light_add(type='SUN', location=(4, -4, 6))
    key = bpy.context.active_object
    key.data.energy = 3.2
    key.data.color = (1.0, 0.96, 0.90)
    key.rotation_euler = (math.radians(48), math.radians(15), math.radians(35))

    # Faction Rim light
    bpy.ops.object.light_add(type='SUN', location=(-4, 4, 4))
    rim = bpy.context.active_object
    rim.data.energy = 2.6
    rim.data.color = rim_col
    rim.rotation_euler = (math.radians(55), math.radians(-20), math.radians(-140))

    # Fill light
    bpy.ops.object.light_add(type='SUN', location=(0, -5, 2))
    fill = bpy.context.active_object
    fill.data.energy = 1.2
    fill.data.color = (0.78, 0.88, 1.0)
    fill.rotation_euler = (math.radians(70), 0, 0)


def compute_bounds(meshes):
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for obj in meshes:
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            mn.x = min(mn.x, wc.x)
            mn.y = min(mn.y, wc.y)
            mn.z = min(mn.z, wc.z)
            mx.x = max(mx.x, wc.x)
            mx.y = max(mx.y, wc.y)
            mx.z = max(mx.z, wc.z)
    return (mn + mx) * 0.5, (mx - mn)


for out_name, glbs, rim_col, elev_deg, yaw_deg in ITEMS:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup_studio(rim_col)
    loaded = False
    for g in glbs:
        gp = os.path.join(MODELS_DIR, g)
        if os.path.exists(gp):
            bpy.ops.import_scene.gltf(filepath=gp)
            loaded = True
            if "turret_head_" in g:
                for o in bpy.context.selected_objects:
                    o.location.z += 0.79
    if not loaded:
        print(f"SKIP {out_name}")
        continue

    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    if not meshes:
        continue
    bpy.context.view_layer.update()
    center, size = compute_bounds(meshes)
    radius = max(0.35, size.length * 0.52)

    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = max(size.x, size.y, size.z) * 1.38
    elev = math.radians(elev_deg)
    yaw = math.radians(yaw_deg)
    dist = radius * 4.0 + 3.0
    cam.location = center + Vector((
        math.sin(yaw) * math.cos(elev) * dist,
        -math.cos(yaw) * math.cos(elev) * dist,
        math.sin(elev) * dist
    ))
    direction = center - cam.location
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.camera = cam

    out_path = os.path.join(OUT_DIR, f"{out_name}.png")
    bpy.context.scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    print(f"RENDERED {out_name}.png ({os.path.getsize(out_path)} bytes)")

print("ALL_3D_ICONS_RENDERED")
