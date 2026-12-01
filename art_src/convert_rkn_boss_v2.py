import math
import os
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

BLEND_IN = r"C:\Users\Simfony\.gemini\antigravity\scratch\roskomnadzor_chan_3d\exports\roskomnadzor_chan.blend"
TEX_DIR = Path(r"C:\Users\Simfony\.gemini\antigravity\scratch\roskomnadzor_chan_3d\textures")
OUT_GLB = r"C:\Users\Simfony\Desktop\ms\assets\models\rkn_boss.glb"
TMP_TEX_DIR = Path(r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\rkn_v2_tex")

SCALE = 0.036  # 160m skull -> 5.76m, 171.5m antenna tips -> 6.174m (matches combat_world height ~6.20m)


def optimize_textures_and_materials():
    TMP_TEX_DIR.mkdir(parents=True, exist_ok=True)
    for img in list(bpy.data.images):
        fname = os.path.basename(bpy.path.abspath(img.filepath)) if img.filepath else img.name
        if not fname.lower().endswith(".png"):
            continue
        disk_src = TEX_DIR / fname
        if not disk_src.exists():
            continue
        is_color_or_emissive = ("BaseColor" in fname) or ("Emissive" in fname)
        target_dim = 1024 if is_color_or_emissive else 512
        # Unpack cleanly and resize from disk source without touching original scratch textures
        if img.packed_file is not None:
            img.unpack(method="REMOVE")
        cs_name = img.colorspace_settings.name
        img.filepath = str(disk_src)
        img.reload()
        img.colorspace_settings.name = cs_name
        if img.size[0] != target_dim or img.size[1] != target_dim:
            img.scale(target_dim, target_dim)
        out_png = TMP_TEX_DIR / fname
        img.filepath_raw = str(out_png)
        img.file_format = "PNG"
        img.save()
        img.filepath = str(out_png)
        img.reload()
        img.colorspace_settings.name = cs_name
        img.pack()
        print(f"OPT_TEX: {fname} -> {img.size[0]}x{img.size[1]} ({out_png.stat().st_size // 1024} KB)")

    em_map = {
        "Mat_Char_Armor": 2.4,
        "Mat_Char_HeadHair": 2.4,
        "Mat_Char_Coat": 2.4,
        "Mat_BanHammer": 3.2,
    }
    for mat in bpy.data.materials:
        if mat.name in em_map and mat.node_tree is not None:
            for node in mat.node_tree.nodes:
                if node.type == "BSDF_PRINCIPLED" and "Emission Strength" in node.inputs:
                    node.inputs["Emission Strength"].default_value = em_map[mat.name]


def _bm_to_obj(name, bm, mats):
    mesh = bpy.data.meshes.new(name + "_mesh")
    for m in mats:
        mesh.materials.append(m)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def _copy_face_to_bm(src_face, dst_bm, vert_map, src_uvs, dst_uvs):
    new_verts = []
    for v in src_face.verts:
        nv = vert_map.get(v.index)
        if nv is None:
            nv = dst_bm.verts.new(v.co)
            vert_map[v.index] = nv
        new_verts.append(nv)
    nf = dst_bm.faces.new(new_verts)
    nf.material_index = src_face.material_index
    nf.smooth = src_face.smooth
    for sl, dl in zip(src_uvs, dst_uvs):
        for src_lp, dst_lp in zip(src_face.loops, nf.loops):
            dst_lp[dl].uv = src_lp[sl].uv
    return nf


def extract_islands(obj):
    """Split obj into standalone mesh objects per connected face island with UVs & materials intact."""
    bm_src = bmesh.new()
    bm_src.from_mesh(obj.data)
    bm_src.transform(obj.matrix_world)
    uv_names = [layer.name for layer in bm_src.loops.layers.uv]
    src_uvs = [bm_src.loops.layers.uv[n] for n in uv_names]
    mats = list(obj.data.materials)

    visited = set()
    items = []
    for f in bm_src.faces:
        if f.index in visited:
            continue
        comp = []
        q = [f]
        visited.add(f.index)
        while q:
            cur = q.pop()
            comp.append(cur)
            for e in cur.edges:
                for nf in e.link_faces:
                    if nf.index not in visited:
                        visited.add(nf.index)
                        q.append(nf)

        bm_dst = bmesh.new()
        dst_uvs = [bm_dst.loops.layers.uv.new(n) for n in uv_names]
        vmap = {}
        xs, ys, zs = [], [], []
        for cf in comp:
            _copy_face_to_bm(cf, bm_dst, vmap, src_uvs, dst_uvs)
            for v in cf.verts:
                xs.append(v.co.x)
                ys.append(v.co.y)
                zs.append(v.co.z)
        iso = _bm_to_obj(f"{obj.name}_isl_{len(items)}", bm_dst, mats)
        items.append({
            "obj": iso,
            "x_avg": sum(xs) / len(xs),
            "y_avg": sum(ys) / len(ys),
            "z_avg": sum(zs) / len(zs),
            "z_min": min(zs),
            "z_max": max(zs),
        })
    bm_src.free()
    return items


def bisect_island_z(obj, z_cut):
    """Split a crossing mesh at z=z_cut into (lower_obj, upper_obj) preserving UVs & materials."""
    mats = list(obj.data.materials)
    halves = []
    for keep_upper in (False, True):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.transform(obj.matrix_world)
        geom = list(bm.verts) + list(bm.edges) + list(bm.faces)
        bmesh.ops.bisect_plane(
            bm,
            geom=geom,
            dist=1e-4,
            plane_co=(0.0, 0.0, z_cut),
            plane_no=(0.0, 0.0, 1.0),
            use_snap_center=False,
            clear_outer=(not keep_upper),
            clear_inner=keep_upper,
        )
        bmesh.ops.transform(bm, matrix=obj.matrix_world.inverted(), verts=bm.verts)
        part = _bm_to_obj(f"{obj.name}_{'up' if keep_upper else 'lo'}", bm, mats)
        halves.append(part)
    bpy.data.objects.remove(obj, do_unlink=True)
    return halves[0], halves[1]


def transform_mesh_verts(obj, mtx):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.transform(bm, matrix=mtx, verts=bm.verts)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def join_and_pivot(name, objs, pivot_world_scaled, parent):
    if not objs:
        raise RuntimeError(f"Empty mesh list for rig node {name}")
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name

    # Scale vertices cleanly by SCALE and shift origin to pivot_world_scaled
    scale_mtx = Matrix.Scale(SCALE, 4)
    shift_mtx = Matrix.Translation(-Vector(pivot_world_scaled))
    bm = bmesh.new()
    bm.from_mesh(joined.data)
    bmesh.ops.transform(bm, matrix=shift_mtx @ scale_mtx @ joined.matrix_world, verts=bm.verts)
    bm.to_mesh(joined.data)
    bm.free()
    joined.matrix_world = Matrix.Translation(Vector(pivot_world_scaled))
    for poly in joined.data.polygons:
        poly.use_smooth = True

    # Parent keeping exact world position
    wm = joined.matrix_world.copy()
    joined.parent = parent
    joined.matrix_parent_inverse = parent.matrix_world.inverted()
    joined.matrix_world = wm
    return joined


def rot_around(pivot, euler_xyz):
    p = Vector(pivot)
    return Matrix.Translation(p) @ Euler(euler_xyz, "XYZ").to_matrix().to_4x4() @ Matrix.Translation(-p)


def build_boss():
    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    optimize_textures_and_materials()

    # Keep references to the 10 source objects
    src = {n: bpy.data.objects[n] for n in [
        "RKN_Armor_Torso", "RKN_Armor_Legs", "RKN_Armor_Arms", "RKN_Hands",
        "RKN_Coat", "RKN_Head_Face", "RKN_Eyes", "RKN_Headgear", "RKN_Hair", "BanHammer"
    ]}

    # Split objects into islands
    torso_isls = extract_islands(src["RKN_Armor_Torso"])
    leg_isls = extract_islands(src["RKN_Armor_Legs"])
    arm_isls = extract_islands(src["RKN_Armor_Arms"])
    hand_isls = extract_islands(src["RKN_Hands"])
    coat_isls = extract_islands(src["RKN_Coat"])
    hair_isls = extract_islands(src["RKN_Hair"])
    face_objs = [src["RKN_Head_Face"], src["RKN_Eyes"], src["RKN_Headgear"]]
    hammer_obj = src["BanHammer"]

    # Partition Torso vs Pelvis (bisecting crossing bodysuit island at waist z=97.5)
    pelvis_objs = []
    torso_objs = []
    for it in torso_isls:
        if it["z_min"] < 93.0 and it["z_max"] > 102.0:
            lo, up = bisect_island_z(it["obj"], 97.5)
            pelvis_objs.append(lo)
            torso_objs.append(up)
        elif it["z_avg"] < 97.5:
            pelvis_objs.append(it["obj"])
        else:
            torso_objs.append(it["obj"])

    # Partition Coat: waist belt & side hinges -> Pelvis, left/right tails -> WingL / WingR
    wing_l_objs = []
    wing_r_objs = []
    for it in coat_isls:
        if it["z_min"] > 85.0:
            pelvis_objs.append(it["obj"])
        elif it["x_avg"] >= 0.0:
            wing_l_objs.append(it["obj"])
        else:
            wing_r_objs.append(it["obj"])

    # Partition Legs: LegL / ShinL / LegR / ShinR
    leg_l_objs, shin_l_objs, leg_r_objs, shin_r_objs = [], [], [], []
    for it in leg_isls:
        if it["x_avg"] >= 0.0:
            if it["z_avg"] >= 52.0:
                leg_l_objs.append(it["obj"])
            else:
                shin_l_objs.append(it["obj"])
        else:
            if it["z_avg"] >= 52.0:
                leg_r_objs.append(it["obj"])
            else:
                shin_r_objs.append(it["obj"])

    # Partition Hair: crown & front bangs -> Head, long back locks -> HairL / HairR
    head_hair_objs = []
    hair_l_objs = []
    hair_r_objs = []
    for it in hair_isls:
        if it["z_min"] < 134.0 and it["y_avg"] > 3.5:
            if it["x_avg"] >= 0.0:
                hair_l_objs.append(it["obj"])
            else:
                hair_r_objs.append(it["obj"])
        else:
            head_hair_objs.append(it["obj"])
    head_objs = face_objs + head_hair_objs

    # Heroic battle pose in 160m space before scaling
    # Left arm (+X): subtle inward +13 deg shoulder relax & -18 deg forward elbow bend
    l_sh = (16.4, 0.5, 128.5)
    l_el = (31.0, 2.0, 104.5)
    m_l_el = rot_around(l_el, (math.radians(-18.0), 0.0, 0.0))
    m_l_sh = rot_around(l_sh, (0.0, math.radians(13.0), 0.0))
    arm_l_objs = []
    for it in arm_isls:
        if it["x_avg"] >= 0.0:
            o = it["obj"]
            if it["z_min"] < 99.0:
                transform_mesh_verts(o, m_l_sh @ m_l_el)
            else:
                transform_mesh_verts(o, m_l_sh)
            arm_l_objs.append(o)
    for it in hand_isls:
        if it["x_avg"] >= 0.0:
            o = it["obj"]
            transform_mesh_verts(o, m_l_sh @ m_l_el)
            arm_l_objs.append(o)

    # Right arm (-X) + Ban Hammer mounted in gripped palm!
    r_sh = (-16.4, 0.5, 128.5)
    r_el = (-31.0, 2.0, 104.5)
    m_r_el = rot_around(r_el, (math.radians(-72.0), 0.0, 0.0))
    m_r_sh = rot_around(r_sh, (0.0, math.radians(-12.0), 0.0))
    m_r_fore = m_r_sh @ m_r_el
    arm_r_objs = []
    for it in arm_isls:
        if it["x_avg"] < 0.0:
            o = it["obj"]
            if it["z_min"] < 99.0:
                transform_mesh_verts(o, m_r_fore)
            else:
                transform_mesh_verts(o, m_r_sh)
            arm_r_objs.append(o)
    for it in hand_isls:
        if it["x_avg"] < 0.0:
            o = it["obj"]
            transform_mesh_verts(o, m_r_fore)
            arm_r_objs.append(o)

    posed_palm = m_r_fore @ Vector((-46.5, -0.6, 77.5))
    hm_mtx = (
        Matrix.Translation(posed_palm)
        @ Euler((math.radians(-14.0), math.radians(-16.0), math.radians(12.0)), "XYZ").to_matrix().to_4x4()
        @ Matrix.Scale(1.08, 4)
        @ Matrix.Translation(Vector((88.0, 0.0, -42.0)))
    )
    transform_mesh_verts(hammer_obj, hm_mtx)
    arm_r_objs.append(hammer_obj)

    # Remove split source objects that were replaced by extracted islands
    for rem_k in ("RKN_Armor_Torso", "RKN_Armor_Legs", "RKN_Armor_Arms", "RKN_Hands", "RKN_Coat", "RKN_Hair"):
        bpy.data.objects.remove(src[rem_k], do_unlink=True)

    # Build 13-node Godot boss hierarchy under BossRig
    rig = bpy.data.objects.new("BossRig", None)
    bpy.context.collection.objects.link(rig)

    def p_scaled(pt):
        return (pt[0] * SCALE, pt[1] * SCALE, pt[2] * SCALE)

    pelvis = join_and_pivot("Pelvis", pelvis_objs, p_scaled((0.0, 0.0, 85.0)), rig)
    leg_l = join_and_pivot("LegL", leg_l_objs, p_scaled((10.6, 0.0, 85.0)), pelvis)
    join_and_pivot("ShinL", shin_l_objs, p_scaled((12.8, 0.0, 51.5)), leg_l)
    leg_r = join_and_pivot("LegR", leg_r_objs, p_scaled((-10.6, 0.0, 85.0)), pelvis)
    join_and_pivot("ShinR", shin_r_objs, p_scaled((-12.8, 0.0, 51.5)), leg_r)
    join_and_pivot("WingL", wing_l_objs, p_scaled((14.0, 4.0, 97.5)), pelvis)
    join_and_pivot("WingR", wing_r_objs, p_scaled((-14.0, 4.0, 97.5)), pelvis)

    torso = join_and_pivot("Torso", torso_objs, p_scaled((0.0, 0.0, 97.5)), pelvis)
    join_and_pivot("ArmL", arm_l_objs, p_scaled(l_sh), torso)
    join_and_pivot("ArmR", arm_r_objs, p_scaled(r_sh), torso)

    head = join_and_pivot("Head", head_objs, p_scaled((0.0, 0.0, 136.5)), torso)
    join_and_pivot("HairL", hair_l_objs, p_scaled((4.5, 6.0, 148.0)), head)
    join_and_pivot("HairR", hair_r_objs, p_scaled((-4.5, 6.0, 148.0)), head)

    # Purge unused orphan data-blocks before export
    bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)

    # Select BossRig + 13 mesh children & export GLB
    bpy.ops.object.select_all(action="DESELECT")
    mesh_objs = []
    for o in bpy.data.objects:
        if o == rig or o.type == "MESH":
            o.select_set(True)
            if o.type == "MESH":
                mesh_objs.append(o)

    xs, ys, zs = [], [], []
    for mo in mesh_objs:
        for c in mo.bound_box:
            wc = mo.matrix_world @ Vector(c)
            xs.append(wc.x); ys.append(wc.y); zs.append(wc.z)
    print(f"RIG_BBOX: X=[{min(xs):.3f}, {max(xs):.3f}] Y=[{min(ys):.3f}, {max(ys):.3f}] Z=[{min(zs):.3f}, {max(zs):.3f}] meshes={len(mesh_objs)}")

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_tangents=True,
        export_apply=False,
        export_materials="EXPORT",
        export_yup=True,
        export_image_format="AUTO",
    )
    print(f"EXPORTED_RKN_BOSS_V2: {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")

    if "--preview" in sys.argv:
        p_idx = sys.argv.index("--preview")
        if p_idx + 1 < len(sys.argv):
            out_png = sys.argv[p_idx + 1]
            render_preview_sheet(out_png)


def render_preview_sheet(out_png):
    scene = bpy.context.scene
    # Dark studio ground plane (excluded from GLB since rendered after export)
    bpy.ops.mesh.primitive_plane_add(size=18.0, location=(0.0, 0.0, -0.01))
    fl = bpy.context.active_object
    fl_mat = bpy.data.materials.new("PreviewFloor")
    fl_mat.use_nodes = True
    bsdf = fl_mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.04, 0.05, 0.08, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.35
    fl.data.materials.append(fl_mat)

    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.06, 0.08, 0.12, 1.0)
    bg.inputs["Strength"].default_value = 1.2
    scene.world = world

    for lspec in (
        ("KEY", "SUN", (4.0, -8.0, 10.0), (0.72, 0.25, -0.40), 3.6),
        ("FILL", "AREA", (-5.0, -6.0, 5.0), (1.05, 0.0, -0.70), 220.0),
        ("RIM", "AREA", (1.5, 6.0, 6.5), (-1.05, 0.0, 0.25), 280.0),
    ):
        ld = bpy.data.lights.new(lspec[0], type=lspec[1])
        ld.energy = lspec[4]
        lo = bpy.data.objects.new(lspec[0], ld)
        bpy.context.collection.objects.link(lo)
        lo.location = lspec[2]
        lo.rotation_euler = lspec[3]

    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = 42.0
    cam_o = bpy.data.objects.new("PreviewCam", cam_d)
    bpy.context.collection.objects.link(cam_o)
    scene.camera = cam_o

    engines = [e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "CYCLES"
    if scene.render.engine == "CYCLES":
        scene.cycles.samples = 24
    scene.render.resolution_x = 540
    scene.render.resolution_y = 680

    target = Vector((-0.25, 0.0, 3.05))
    views = [
        ("front", Vector((0.0, -10.8, 3.25))),
        ("iso3q", Vector((6.2, -9.2, 6.8))),
        ("back", Vector((-1.6, 10.6, 3.45))),
    ]
    tmp_imgs = []
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    for vname, loc in views:
        cam_o.location = loc
        cam_o.rotation_euler = (target - loc).to_track_quat("-Z", "Y").to_euler()
        vp = os.path.join(os.path.dirname(out_png), f"_boss_v2_{vname}.png")
        scene.render.filepath = vp
        bpy.ops.render.render(write_still=True)
        tmp_imgs.append(vp)

    # Composite 3 views side-by-side in pure Python via bpy.data.images
    loaded = [bpy.data.images.load(vp) for vp in tmp_imgs]
    w, h = loaded[0].size[0], loaded[0].size[1]
    sheet = bpy.data.images.new("Sheet", width=w * 3, height=h, alpha=False)
    dst_px = [0.0] * (w * 3 * h * 4)
    for idx, im in enumerate(loaded):
        src_px = list(im.pixels)
        for row in range(h):
            row_start_s = row * w * 4
            row_start_d = (row * (w * 3) + idx * w) * 4
            dst_px[row_start_d : row_start_d + w * 4] = src_px[row_start_s : row_start_s + w * 4]
    sheet.pixels.foreach_set(dst_px)
    sheet.filepath_raw = out_png
    sheet.file_format = "PNG"
    sheet.save()
    print("RENDERED_RKN_BOSS_V2_SHEET:", out_png)


if __name__ == "__main__":
    build_boss()
