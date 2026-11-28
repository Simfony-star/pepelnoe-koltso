"""Normalize Mixamo FBX / Tripo / Meshy 3D assets into grounded Godot-ready GLBs using Blender 5.3.

Usage:
  blender.exe --background --python-exit-code 1 --python tools/mixamo_to_glb.py -- --input model.fbx --output out.glb
  blender.exe --background --python-exit-code 1 --python tools/mixamo_to_glb.py -- --self-test
"""

import argparse
import os
import sys
import tempfile
import bpy
from mathutils import Vector, Matrix


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def iter_action_fcurves(action):
    if hasattr(action, "fcurves") and action.fcurves is not None:
        for fc in action.fcurves:
            yield fc
        return
    # Blender 5.0+ layered / slotted Actions API fallback
    for layer in getattr(action, "layers", []):
        for strip in getattr(layer, "strips", []):
            for bag in getattr(strip, "channelbags", []):
                for fc in getattr(bag, "fcurves", []):
                    yield fc


def import_any(path: str):
    ext = os.path.splitext(path)[1].lower()
    if ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=path, automatic_bone_orientation=True)
    elif ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=path)
    elif ext == ".obj":
        bpy.ops.wm.obj_import(filepath=path)
    else:
        raise ValueError(f"Unsupported input format: {ext}")


def strip_mixamo_prefixes():
    for arm_obj in [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]:
        for bone in arm_obj.data.bones:
            if ":" in bone.name:
                bone.name = bone.name.split(":", 1)[1]
    for mesh_obj in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        for vg in mesh_obj.vertex_groups:
            if ":" in vg.name:
                vg.name = vg.name.split(":", 1)[1]
    for action in bpy.data.actions:
        for fc in iter_action_fcurves(action):
            dp = fc.data_path
            if 'pose.bones["' in dp and ":" in dp:
                prefix, rest = dp.split('pose.bones["', 1)
                if '"]' in rest:
                    bname, tail = rest.split('"]', 1)
                    if ":" in bname:
                        fc.data_path = f'{prefix}pose.bones["{bname.split(":", 1)[1]}"]{tail}'


def world_mesh_bounds():
    deps = bpy.context.evaluated_depsgraph_get()
    xs, ys, zs = [], [], []
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        if any(col.name == "glTF_not_exported" for col in obj.users_collection):
            continue
        eval_obj = obj.evaluated_get(deps)
        me = eval_obj.to_mesh()
        xf = eval_obj.matrix_world
        for v in me.vertices:
            wp = xf @ v.co
            xs.append(wp.x)
            ys.append(wp.y)
            zs.append(wp.z)
        eval_obj.to_mesh_clear()
    if not xs:
        raise RuntimeError("Scene has no mesh vertices")
    return min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)


def normalize_and_ground(target_height: float, decimate_ratio: float | None):
    armatures = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]

    if decimate_ratio is not None and 0.02 <= decimate_ratio < 0.99 and not armatures:
        for m in meshes:
            mod = m.modifiers.new(name="AutoDecimate", type="DECIMATE")
            mod.ratio = decimate_ratio
            bpy.ops.object.select_all(action="DESELECT")
            bpy.context.view_layer.objects.active = m
            m.select_set(True)
            bpy.ops.object.modifier_apply(modifier=mod.name)

    x0, x1, y0, y1, z0, z1 = world_mesh_bounds()
    cur_h = max(1e-5, z1 - z0)
    scale_factor = target_height / cur_h if target_height > 0.0 else 1.0

    roots = [o for o in bpy.context.scene.objects if o.parent is None]
    for r in roots:
        r.scale = (r.scale.x * scale_factor, r.scale.y * scale_factor, r.scale.z * scale_factor)
        r.location = r.location * scale_factor

    bpy.context.view_layer.update()
    all_objs = armatures + meshes
    bpy.ops.object.select_all(action="DESELECT")
    for o in all_objs:
        o.select_set(True)
    if all_objs:
        bpy.context.view_layer.objects.active = armatures[0] if armatures else meshes[0]
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.context.view_layer.update()

    x0, x1, y0, y1, z0, z1 = world_mesh_bounds()
    shift = Vector((-(x0 + x1) * 0.5, -(y0 + y1) * 0.5, -z0))
    for r in roots:
        r.location += shift
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    for o in all_objs:
        o.select_set(True)
    if all_objs:
        bpy.context.view_layer.objects.active = armatures[0] if armatures else meshes[0]
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    bpy.context.view_layer.update()

    if armatures and abs(scale_factor - 1.0) > 1e-4:
        for action in bpy.data.actions:
            for fc in iter_action_fcurves(action):
                if fc.data_path.endswith(".location"):
                    for kp in fc.keyframe_points:
                        kp.co.y *= scale_factor
                        kp.handle_left.y *= scale_factor
                        kp.handle_right.y *= scale_factor

    return world_mesh_bounds()


def convert_asset(inp: str, out: str, height: float, decimate: float | None, keep_prefix: bool):
    clear_scene()
    import_any(inp)
    if not keep_prefix:
        strip_mixamo_prefixes()
    bounds = normalize_and_ground(height, decimate)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out,
        export_format="GLB",
        export_materials="EXPORT",
        export_animations=True,
        export_apply=False,
    )
    return bounds


def run_self_test():
    with tempfile.TemporaryDirectory(prefix="pk_mixamo_test_") as tmp:
        fbx_path = os.path.join(tmp, "mixamo_sample.fbx")
        glb_path = os.path.join(tmp, "mixamo_sample.glb")

        # 1. Build a synthetic rigged 2-bone Mixamo FBX with walk animation
        clear_scene()
        arm_data = bpy.data.armatures.new("ArmatureData")
        arm_obj = bpy.data.objects.new("MixamoRig", arm_data)
        bpy.context.collection.objects.link(arm_obj)
        bpy.context.view_layer.objects.active = arm_obj
        bpy.ops.object.mode_set(mode="EDIT")
        b_hips = arm_data.edit_bones.new("mixamorig:Hips")
        b_hips.head = (0.0, 0.0, 0.90)
        b_hips.tail = (0.0, 0.0, 1.80)
        b_leg = arm_data.edit_bones.new("mixamorig:LegL")
        b_leg.parent = b_hips
        b_leg.head = (0.20, 0.0, 0.90)
        b_leg.tail = (0.20, 0.0, 0.05)
        bpy.ops.object.mode_set(mode="OBJECT")

        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.95))
        mesh_obj = bpy.context.active_object
        mesh_obj.scale = (0.60, 0.40, 1.80)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        mesh_obj.parent = arm_obj
        mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm_obj
        vg = mesh_obj.vertex_groups.new(name="mixamorig:LegL")
        vg.add(list(range(len(mesh_obj.data.vertices))), 1.0, "REPLACE")

        bpy.context.view_layer.objects.active = arm_obj
        bpy.ops.object.mode_set(mode="POSE")
        pb_leg = arm_obj.pose.bones["mixamorig:LegL"]
        pb_leg.rotation_mode = "XYZ"
        pb_leg.rotation_euler = (0.0, 0.0, 0.0)
        pb_leg.keyframe_insert("rotation_euler", frame=1)
        pb_leg.rotation_euler = (0.45, 0.0, 0.0)
        pb_leg.keyframe_insert("rotation_euler", frame=15)
        bpy.ops.object.mode_set(mode="OBJECT")

        bpy.ops.export_scene.fbx(filepath=fbx_path, add_leaf_bones=False)

        # 2. Convert FBX -> normalized 1.35m grounded Godot GLB
        bounds = convert_asset(fbx_path, glb_path, height=1.35, decimate=None, keep_prefix=False)
        assert os.path.exists(glb_path) and os.path.getsize(glb_path) > 500, "GLB not created"

        # 3. Re-import GLB and verify stripped bone names, height, grounding, and animation
        clear_scene()
        bpy.ops.import_scene.gltf(filepath=glb_path)
        arms = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
        assert len(arms) == 1, f"Expected 1 Armature, got {len(arms)}"
        bone_names = [b.name for b in arms[0].data.bones]
        assert "Hips" in bone_names and "LegL" in bone_names, f"Mixamo prefix not stripped: {bone_names}"
        assert all(":" not in bn for bn in bone_names), f"Leftover ':' in bones: {bone_names}"
        assert len(bpy.data.actions) >= 1, "Animation action lost during export!"
        x0, x1, y0, y1, z0, z1 = world_mesh_bounds()
        out_h = z1 - z0
        print(f"SELF_TEST_BOUNDS: z=[{z0:.3f},{z1:.3f}] height={out_h:.3f} bones={bone_names} actions={len(bpy.data.actions)}")
        assert -0.02 <= z0 <= 0.02, f"Not grounded at z=0: {z0}"
        assert abs(out_h - 1.35) <= 0.04, f"Height mismatch: {out_h}"
    print("MIXAMO_PIPELINE_SELF_TEST_OK")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Convert Mixamo FBX / Tripo / Meshy 3D asset to Godot GLB")
    ap.add_argument("--input", help="Input .fbx/.glb/.gltf/.obj")
    ap.add_argument("--output", help="Output .glb")
    ap.add_argument("--height", type=float, default=1.35, help="Target height in meters (default: 1.35)")
    ap.add_argument("--decimate", type=float, default=None, help="Optional static-mesh decimate ratio (0.05..0.95)")
    ap.add_argument("--keep-prefix", action="store_true", help="Keep mixamorig: prefixes")
    ap.add_argument("--self-test", action="store_true", help="Run synthetic Mixamo FBX -> GLB roundtrip test")
    args = ap.parse_args(argv)
    if args.self_test:
        run_self_test()
        return
    if not args.input or not args.output:
        ap.error("--input and --output are required unless --self-test is used")
    bounds = convert_asset(args.input, args.output, args.height, args.decimate, args.keep_prefix)
    print(f"CONVERT_GLB_OK: {args.output} bounds={tuple(round(v, 3) for v in bounds)}")


if __name__ == "__main__":
    main()
