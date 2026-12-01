import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector

OUT_PATH = r"C:\Users\Simfony\Desktop\ms\assets\models\water_crocodile.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hex_to_rgba(h):
    h = h.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    return (r ** 2.2, g ** 2.2, b ** 2.2, 1.0)


def make_mat(name, hex_color, roughness=0.44, metallic=0.0, emission_hex=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = hex_to_rgba(emission_hex)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_ellipsoid(name, loc, scale, mat, rot=(0.0, 0.0, 0.0), segs=16, rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    assign_mat(obj, mat)
    return obj


def add_cone(name, loc, radius1, radius2, depth, mat, rot=(0.0, 0.0, 0.0), verts=8):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius1, radius2=radius2, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = rot
    assign_mat(obj, mat)
    return obj


def add_flat_tube(name, pts_rx_rz, mat, segs=16):
    # pts_rx_rz: list of ((x, y, z), rx, rz)
    bm = bmesh.new()
    rings = []
    for i, (pt, rx, rz) in enumerate(pts_rx_rz):
        v = Vector(pt)
        if i == 0:
            tangent = (Vector(pts_rx_rz[1][0]) - v).normalized()
        elif i == len(pts_rx_rz) - 1:
            tangent = (v - Vector(pts_rx_rz[i - 1][0])).normalized()
        else:
            tangent = (Vector(pts_rx_rz[i + 1][0]) - Vector(pts_rx_rz[i - 1][0])).normalized()
        up_ref = Vector((0.0, 0.0, 1.0))
        right = tangent.cross(up_ref)
        if right.length_squared < 1e-6:
            right = Vector((1.0, 0.0, 0.0))
        else:
            right.normalize()
        up = right.cross(tangent).normalized()
        ring = []
        for si in range(segs):
            ang = 2.0 * math.pi * si / segs
            # Slightly flatten belly bottom relative to rounded arched back
            sy = math.sin(ang)
            z_off = sy * rz * (0.72 if sy < 0.0 else 1.05)
            ring.append(bm.verts.new(v + right * (math.cos(ang) * rx) + up * z_off))
        rings.append(ring)
    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        for si in range(segs):
            ns = (si + 1) % segs
            bm.faces.new((r0[si], r0[ns], r1[ns], r1[si]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    assign_mat(obj, mat)
    return obj


def join_with_pivot(name, objs, pivot_world):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    pw = Vector(pivot_world)
    bm = bmesh.new()
    bm.from_mesh(joined.data)
    bmesh.ops.translate(bm, verts=bm.verts, vec=joined.location - pw)
    bm.to_mesh(joined.data)
    bm.free()
    joined.location = pw
    for poly in joined.data.polygons:
        poly.use_smooth = True
    return joined


def parent_keep_world(child_obj, parent_obj):
    world_mtx = child_obj.matrix_world.copy()
    child_obj.parent = parent_obj
    child_obj.matrix_parent_inverse = parent_obj.matrix_world.inverted()
    child_obj.matrix_world = world_mtx


def add_scute_plate(parts_list, name, loc, rx, ry, h, mat, yaw=0.0, tilt=0.0):
    sc = add_cone(name, loc, max(rx, ry), max(rx, ry) * 0.18, h, mat, rot=(tilt, 0.0, yaw), verts=6)
    ratio = ry / max(0.001, rx)
    sc.scale = (1.0, ratio, 1.0)
    parts_list.append(sc)
    return sc


def build_crocodile():
    clear_scene()

    m_hide = make_mat("CrocHide", "#3b6938", roughness=0.40, metallic=0.02)
    m_scute = make_mat("CrocScute", "#213f20", roughness=0.46, metallic=0.03)
    m_belly = make_mat("CrocBelly", "#b5b378", roughness=0.55, metallic=0.0)
    m_eye = make_mat("CrocEyeGlow", "#ffd233", roughness=0.18, emission_hex="#ffcf33", emission_strength=1.35)
    m_pupil = make_mat("CrocPupil", "#101316", roughness=0.20, metallic=0.05)
    m_teeth = make_mat("CrocTeeth", "#f2ecd8", roughness=0.28, metallic=0.0)
    m_mouth = make_mat("CrocMouth", "#6e2c2e", roughness=0.45, metallic=0.0)

    # Coordinate convention: Blender -Y -> Godot +Z (forward), Blender +Z -> Godot +Y (up).
    # Waterline sits near z = 0.0 so armored back, eyes, and dorsal scutes crest prominently above water.

    # 1. BODY (muscular flattened trunk + belly + dorsal armor osteoderms + 4 webbed swimming limbs)
    body_parts = []
    torso_pts = [
        ((0.0, -0.58, 0.08), 0.21, 0.14),
        ((0.0, -0.34, 0.07), 0.27, 0.17),
        ((0.0, -0.02, 0.06), 0.30, 0.18),
        ((0.0, 0.28, 0.07), 0.25, 0.155),
        ((0.0, 0.48, 0.08), 0.19, 0.13),
    ]
    body_parts.append(add_flat_tube("TorsoLoft", torso_pts, m_hide, segs=18))
    body_parts.append(add_ellipsoid("NeckBridge", (0.0, -0.49, 0.09), (0.21, 0.14, 0.12), m_hide, segs=14, rings=10))
    body_parts.append(add_ellipsoid("BellyHull", (0.0, -0.04, 0.005), (0.275, 0.50, 0.10), m_belly, segs=16, rings=10))

    # Paired rows of chunky dorsal osteoderm armor plates along back
    for si in range(6):
        sy = -0.38 + si * 0.165
        spine_w = 0.105 if (1 <= si <= 4) else 0.085
        sc_z = 0.215 if (1 <= si <= 4) else 0.195
        for side in (-1.0, 1.0):
            add_scute_plate(body_parts, f"BackScute_{si}_{int(side)}", (side * spine_w, sy, sc_z), 0.055, 0.072, 0.095, m_scute, tilt=-0.12)

    # 4 splayed swimming limbs tucked beside flanks (shoulder/thigh -> forearm -> webbed paw)
    limb_specs = [
        ("FL", -1.0, -0.32, 0.52),
        ("FR", 1.0, -0.32, -0.52),
        ("BL", -1.0, 0.24, 0.65),
        ("BR", 1.0, 0.24, -0.65),
    ]
    for lname, side, ly, lrot in limb_specs:
        upper = add_ellipsoid(f"{lname}_Upper", (side * 0.27, ly + 0.01, 0.055), (0.135, 0.068, 0.062), m_hide, rot=(0.12, -side * 0.25, lrot * 0.6), segs=12, rings=8)
        fore = add_ellipsoid(f"{lname}_Fore", (side * 0.35, ly + 0.06, 0.025), (0.092, 0.056, 0.048), m_hide, rot=(0.18, -side * 0.18, lrot), segs=12, rings=8)
        foot = add_ellipsoid(f"{lname}_Foot", (side * 0.40, ly + 0.14, 0.008), (0.088, 0.115, 0.032), m_scute, rot=(0.0, 0.0, lrot * 0.45), segs=12, rings=6)
        body_parts.extend([upper, fore, foot])
        for ci in (-1, 0, 1):
            claw = add_cone(f"{lname}_Claw_{ci}", (side * 0.42 + ci * 0.026, ly + 0.245, 0.0), 0.015, 0.002, 0.055, m_teeth, rot=(math.pi * 0.5, 0.0, side * 0.30), verts=5)
            body_parts.append(claw)

    join_with_pivot("Body", body_parts, (0.0, 0.0, 0.0))

    # 2. HEAD PIVOT (armored skull, raised brow domes with glowing amber eyes & vertical slit pupils, elongated snout, upper teeth)
    head_pivot = (0.0, -0.56, 0.13)
    head_parts = []
    # Skull & snout loft
    snout_pts = [
        ((0.0, -0.53, 0.125), 0.205, 0.115),
        ((0.0, -0.71, 0.135), 0.175, 0.105),
        ((0.0, -0.92, 0.118), 0.128, 0.072),
        ((0.0, -1.12, 0.112), 0.108, 0.062),
        ((0.0, -1.26, 0.118), 0.076, 0.048),
    ]
    head_parts.append(add_flat_tube("UpperSnout", snout_pts, m_hide, segs=16))
    head_parts.append(add_ellipsoid("SkullCrown", (0.0, -0.62, 0.175), (0.165, 0.145, 0.075), m_scute, segs=14, rings=8))
    head_parts.append(add_ellipsoid("NoseBulb", (0.0, -1.225, 0.142), (0.068, 0.058, 0.036), m_scute, segs=12, rings=8))
    head_parts.append(add_ellipsoid("UpperPalate", (0.0, -0.92, 0.078), (0.092, 0.28, 0.018), m_mouth, segs=12, rings=6))

    # Perched supraorbital eye ridges, gleaming eyes, pupils & nostril pits
    for side in (-1.0, 1.0):
        brow = add_ellipsoid(f"Brow_{int(side)}", (side * 0.095, -0.67, 0.215), (0.055, 0.072, 0.050), m_scute, rot=(0.08, 0.0, -side * 0.18), segs=12, rings=8)
        eye = add_ellipsoid(f"Eye_{int(side)}", (side * 0.122, -0.68, 0.222), (0.028, 0.034, 0.030), m_eye, segs=12, rings=8)
        pupil = add_ellipsoid(f"Pupil_{int(side)}", (side * 0.142, -0.685, 0.222), (0.010, 0.012, 0.024), m_pupil, segs=8, rings=6)
        nostril = add_ellipsoid(f"Nostril_{int(side)}", (side * 0.028, -1.235, 0.165), (0.014, 0.016, 0.010), m_pupil, segs=8, rings=6)
        head_parts.extend([brow, eye, pupil, nostril])

    # Interlocking upper tooth rows (sticking down visibly along jaw edges)
    for ti in range(7):
        t = ti / 6.0
        ty = -0.78 - t * 0.43
        tx = 0.142 - t * 0.078
        t_len = 0.056 if ti in (1, 4) else 0.042
        for side in (-1.0, 1.0):
            tooth = add_cone(f"UTooth_{ti}_{int(side)}", (side * tx, ty, 0.068), 0.013, 0.002, t_len, m_teeth, rot=(math.pi, 0.0, 0.0), verts=6)
            head_parts.append(tooth)

    head_obj = join_with_pivot("HeadPivot", head_parts, head_pivot)

    # 3. JAW PIVOT (hinged lower jaw + ochre throat + pink-red tongue + lower teeth, parented to HeadPivot)
    jaw_pivot = (0.0, -0.56, 0.06)
    jaw_parts = []
    jaw_pts = [
        ((0.0, -0.54, 0.045), 0.175, 0.058),
        ((0.0, -0.75, 0.040), 0.145, 0.050),
        ((0.0, -0.96, 0.044), 0.105, 0.042),
        ((0.0, -1.16, 0.048), 0.078, 0.036),
        ((0.0, -1.25, 0.054), 0.054, 0.030),
    ]
    jaw_parts.append(add_flat_tube("LowerJawBody", jaw_pts, m_hide, segs=14))
    jaw_parts.append(add_ellipsoid("ThroatSkin", (0.0, -0.84, 0.015), (0.115, 0.30, 0.032), m_belly, segs=12, rings=8))
    jaw_parts.append(add_ellipsoid("Tongue", (0.0, -0.89, 0.068), (0.076, 0.25, 0.020), m_mouth, segs=12, rings=6))
    for ti in range(6):
        t = ti / 5.0
        ty = -0.81 - t * 0.39
        tx = 0.124 - t * 0.065
        t_len = 0.052 if ti == 1 else 0.038
        for side in (-1.0, 1.0):
            tooth = add_cone(f"LTooth_{ti}_{int(side)}", (side * tx, ty, 0.088), 0.012, 0.002, t_len, m_teeth, rot=(0.0, 0.0, 0.0), verts=6)
            jaw_parts.append(tooth)

    jaw_obj = join_with_pivot("JawPivot", jaw_parts, jaw_pivot)

    # 4. TAIL MID (pivot at pelvis y = +0.44)
    tail_mid_pivot = (0.0, 0.44, 0.09)
    tmid_parts = []
    tmid_pts = [
        ((0.0, 0.40, 0.085), 0.195, 0.13),
        ((0.0, 0.66, 0.078), 0.155, 0.11),
        ((0.0, 0.94, 0.070), 0.112, 0.090),
    ]
    tmid_parts.append(add_flat_tube("TailMidSkin", tmid_pts, m_hide, segs=14))
    tmid_parts.append(add_ellipsoid("TailMidBelly", (0.0, 0.65, 0.025), (0.12, 0.24, 0.045), m_belly, segs=12, rings=6))
    for ti in range(4):
        ty = 0.48 + ti * 0.135
        sp = 0.070 - ti * 0.011
        for side in (-1.0, 1.0):
            add_scute_plate(tmid_parts, f"TailMidScute_{ti}_{int(side)}", (side * sp, ty, 0.18 - ti * 0.010), 0.036, 0.052, 0.105, m_scute, tilt=0.14)
    tmid_obj = join_with_pivot("TailMid", tmid_parts, tail_mid_pivot)

    # 5. TAIL TIP (pivot at y = +0.92, serrated dorsal swimming fin crest, parented to TailMid)
    tail_tip_pivot = (0.0, 0.92, 0.075)
    ttip_parts = []
    ttip_pts = [
        ((0.0, 0.89, 0.075), 0.112, 0.095),
        ((0.0, 1.13, 0.072), 0.068, 0.082),
        ((0.0, 1.38, 0.068), 0.022, 0.042),
    ]
    ttip_parts.append(add_flat_tube("TailTipSkin", ttip_pts, m_hide, segs=12))
    for fi in range(5):
        fy = 0.96 + fi * 0.088
        fh = 0.145 - fi * 0.016
        add_scute_plate(ttip_parts, f"TailFin_{fi}", (0.0, fy, 0.165 - fi * 0.010), 0.024, 0.045, fh, m_scute, tilt=0.20)
    ttip_obj = join_with_pivot("TailTip", ttip_parts, tail_tip_pivot)

    # Assemble clean hierarchy
    parent_keep_world(jaw_obj, head_obj)
    parent_keep_world(ttip_obj, tmid_obj)

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=True,
    )
    print("EXPORTED_WATER_CROCODILE:", OUT_PATH, os.path.getsize(OUT_PATH))

    # Optional visual verification preview render (-- --preview path.png)
    if "--preview" in sys.argv:
        p_idx = sys.argv.index("--preview")
        if p_idx + 1 < len(sys.argv):
            preview_path = sys.argv[p_idx + 1]
            os.makedirs(os.path.dirname(preview_path), exist_ok=True)
            bpy.ops.mesh.primitive_plane_add(size=8.0, location=(0.0, 0.0, 0.02))
            water_p = bpy.context.active_object
            water_p.name = "PreviewWater"
            assign_mat(water_p, make_mat("PrevWater", "#153a46", roughness=0.22, metallic=0.1))

            cam_data = bpy.data.cameras.new("PreviewCam")
            cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
            bpy.context.collection.objects.link(cam_obj)
            cam_obj.location = (2.15, -2.05, 1.55)
            direction = Vector((0.0, -0.15, 0.12)) - cam_obj.location
            cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
            bpy.context.scene.camera = cam_obj

            sun_data = bpy.data.lights.new("PreviewSun", type="SUN")
            sun_data.energy = 3.2
            sun_obj = bpy.data.objects.new("PreviewSun", sun_data)
            bpy.context.collection.objects.link(sun_obj)
            sun_obj.rotation_euler = (0.65, 0.35, -0.5)

            fill_data = bpy.data.lights.new("PreviewFill", type="POINT")
            fill_data.energy = 80.0
            fill_obj = bpy.data.objects.new("PreviewFill", fill_data)
            bpy.context.collection.objects.link(fill_obj)
            fill_obj.location = (-1.6, -1.8, 1.4)

            scene = bpy.context.scene
            scene.render.engine = "BLENDER_WORKBENCH" if hasattr(scene.render, "engine") else "CYCLES"
            # Prefer Cycles or Eevee Next if available cleanly; Workbench studio lighting is instant and sharp
            if "BLENDER_EEVEE_NEXT" in [e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items]:
                scene.render.engine = "BLENDER_EEVEE_NEXT"
            else:
                scene.render.engine = "CYCLES"
                scene.cycles.samples = 24
            scene.render.resolution_x = 960
            scene.render.resolution_y = 640
            scene.render.filepath = preview_path
            bpy.ops.render.render(write_still=True)
            print("RENDERED_CROCODILE_PREVIEW:", preview_path)


if __name__ == "__main__":
    build_crocodile()
