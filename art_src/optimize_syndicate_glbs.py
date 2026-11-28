import bpy
import os
from mathutils import Vector

MODELS_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
PREVIEW_PNG = r"C:\Users\Simfony\Desktop\ms\art_src\optimized_glbs_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_and_join(filename):
    clear_scene()
    path = os.path.join(MODELS_DIR, filename)
    bpy.ops.import_scene.gltf(filepath=path)
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    if not meshes:
        raise RuntimeError("No meshes in " + filename)
    bpy.ops.object.select_all(action='DESELECT')
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    # Remove any non-mesh empties so export is clean
    for o in list(bpy.context.scene.objects):
        if o != obj:
            bpy.data.objects.remove(o, do_unlink=True)
    return obj


def get_world_bbox(obj):
    pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    return (min(xs), max(xs), min(ys), max(ys), min(zs), max(zs))


def export_glb(obj, filename):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    out_path = os.path.join(MODELS_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    bb = get_world_bbox(obj)
    print(f"SAVED {filename}: tris={tris} size=({bb[1]-bb[0]:.2f}, {bb[3]-bb[2]:.2f}, {bb[5]-bb[4]:.2f}) minZ={bb[4]:+.2f}")


def decimate_mesh(filename, target_ratio, ground_z=True):
    obj = import_and_join(filename)
    before = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    mod = obj.modifiers.new("Decimate", 'DECIMATE')
    mod.decimate_type = 'COLLAPSE'
    mod.ratio = target_ratio
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    if ground_z:
        bb = get_world_bbox(obj)
        obj.location.z -= bb[4]
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    print(f"DECIMATED {filename}: {before} -> {sum(len(p.vertices) - 2 for p in obj.data.polygons)}")
    export_glb(obj, filename)


def fit_footprint(filename, max_x, max_y):
    # Note: in Blender Z-up, horizontal plane is X and Y (which maps to X and Z in Godot Y-up)
    obj = import_and_join(filename)
    bb = get_world_bbox(obj)
    sx = bb[1] - bb[0]
    sy = bb[3] - bb[2]
    scale_x = min(1.0, max_x / max(0.01, sx))
    scale_y = min(1.0, max_y / max(0.01, sy))
    scale_z = min(1.0, (scale_x + scale_y) * 0.5 + 0.04)
    obj.scale = (scale_x, scale_y, scale_z)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    # Re-ground to Z=0
    bb2 = get_world_bbox(obj)
    obj.location.z -= bb2[4]
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    export_glb(obj, filename)


def render_preview():
    clear_scene()
    files = [
        ("lithium_node.glb", (-4.2, 0.0, 0.0)),
        ("krylov_monument.glb", (0.0, 0.0, 0.0)),
        ("pond_swan.glb", (4.0, 0.0, 1.1)),
    ]
    for fn, loc in files:
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS_DIR, fn))
        for o in bpy.context.selected_objects:
            o.location = (o.location.x + loc[0], o.location.y + loc[1], o.location.z + loc[2])

    bpy.ops.mesh.primitive_plane_add(size=24.0, location=(0.0, 0.0, 0.0))
    world = bpy.data.worlds.new("W")
    bpy.context.scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.08, 0.11, 0.16, 1.0)
    bpy.ops.object.light_add(type='SUN', location=(5, -8, 10), rotation=(0.75, 0.2, 0.4))
    bpy.context.active_object.data.energy = 3.0
    bpy.ops.object.camera_add(location=(0.0, -9.5, 4.8), rotation=(1.15, 0.0, 0.0))
    bpy.context.scene.camera = bpy.context.active_object
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x = 960
    sc.render.resolution_y = 480
    sc.render.filepath = PREVIEW_PNG
    bpy.ops.render.render(write_still=True)
    print("PREVIEW_OK:", PREVIEW_PNG)


def decimate_keep_names(filename, target_ratio):
    clear_scene()
    path = os.path.join(MODELS_DIR, filename)
    bpy.ops.import_scene.gltf(filepath=path)
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    before = 0
    after = 0
    for obj in meshes:
        before += sum(len(p.vertices) - 2 for p in obj.data.polygons)
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        mod = obj.modifiers.new("Decimate", 'DECIMATE')
        mod.decimate_type = 'COLLAPSE'
        mod.ratio = target_ratio
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        after += sum(len(p.vertices) - 2 for p in obj.data.polygons)
    bpy.ops.object.select_all(action='SELECT')
    out_path = os.path.join(MODELS_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    print(f"DECIMATED_KEEP_NAMES {filename}: {before} -> {after} ({[o.name for o in meshes]})")


if __name__ == "__main__":
    # 1. Performance optimization (decimate + single-mesh merge)
    decimate_mesh("lithium_node.glb", 0.14, ground_z=True)
    decimate_keep_names("krylov_monument.glb", 0.10)
    decimate_keep_names("pond_swan.glb", 0.16)

    # 2. Exact footprint fit so landmarks never protrude onto walkable roads
    fit_footprint("mkad_ikea_hangar.glb", 11.6, 7.6)
    fit_footprint("mkad_secret_lab.glb", 9.6, 5.6)
    fit_footprint("ostankino_studio.glb", 7.6, 5.6)
    fit_footprint("city_federation_tower.glb", 5.8, 5.8)
    fit_footprint("city_evolution_tower.glb", 5.8, 5.8)
    fit_footprint("city_mercury_tower.glb", 5.8, 5.8)

    render_preview()
