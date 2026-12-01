import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

OUT_GLB = r"C:\Users\Simfony\Desktop\ms\assets\models\rkn_boss.glb"
TEX_DIR = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\rkn_boss_hq_preview.png"


def get_texture_paths():
    return (
        os.path.join(TEX_DIR, "rkn_hammer_side.png"),
        os.path.join(TEX_DIR, "rkn_emblem.png"),
        os.path.join(TEX_DIR, "rkn_face.png"),
    )


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.06, roughness=0.45, emit=None, emit_strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emit is not None and emit_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (emit[0], emit[1], emit[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m


def make_tex_mat(name, img_path, metallic=0.05, roughness=0.42):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    tex = nt.nodes.new("ShaderNodeTexImage")
    im = bpy.data.images.load(img_path)
    im.pack()
    tex.image = im
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def _append_loft(bm, uv_layer, rings_spec, segs, mi, pivot, cap_start=True, cap_end=True):
    """Create one completely smooth continuous tube/loft mesh through (center, rx, ry, rot_z) rings."""
    piv = Vector(pivot)
    rows = []
    for cx, cy, cz, rx, ry in rings_spec:
        ring = []
        for s in range(segs):
            a = (s / segs) * math.tau
            vx = cx + math.cos(a) * rx - piv.x
            vy = cy + math.sin(a) * ry - piv.y
            vz = cz - piv.z
            ring.append(bm.verts.new((vx, vy, vz)))
        rows.append(ring)
    for r in range(len(rows) - 1):
        r0, r1 = rows[r], rows[r + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            try:
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.material_index = mi
                f.smooth = True
            except ValueError:
                pass
    if cap_start and len(rows) > 0:
        try:
            f = bm.faces.new(list(reversed(rows[0])))
            f.material_index = mi
            f.smooth = True
        except ValueError:
            pass
    if cap_end and len(rows) > 0:
        try:
            f = bm.faces.new(rows[-1])
            f.material_index = mi
            f.smooth = True
        except ValueError:
            pass


def _append_curve_tube(bm, pts_r, segs, mi, pivot):
    """Completely smooth continuous 3D curved tube along arbitrary 3D points [(x,y,z,r), ...]."""
    piv = Vector(pivot)
    rows = []
    n = len(pts_r)
    for i, (px, py, pz, rad) in enumerate(pts_r):
        p = Vector((px, py, pz))
        if i == 0:
            t = (Vector(pts_r[1][:3]) - p).normalized()
        elif i == n - 1:
            t = (p - Vector(pts_r[i - 1][:3])).normalized()
        else:
            t = (Vector(pts_r[i + 1][:3]) - Vector(pts_r[i - 1][:3])).normalized()
        up = Vector((0, 1, 0)) if abs(t.y) < 0.9 else Vector((1, 0, 0))
        u = t.cross(up).normalized()
        v = t.cross(u).normalized()
        ring = []
        for s in range(segs):
            a = (s / segs) * math.tau
            pos = p + (u * math.cos(a) + v * math.sin(a)) * rad - piv
            ring.append(bm.verts.new(pos))
        rows.append(ring)
    for r in range(n - 1):
        r0, r1 = rows[r], rows[r + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            try:
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.material_index = mi
                f.smooth = True
            except ValueError:
                pass
    try:
        f = bm.faces.new(list(reversed(rows[0])))
        f.material_index = mi
        f.smooth = True
    except ValueError:
        pass
    try:
        f = bm.faces.new(rows[-1])
        f.material_index = mi
        f.smooth = True
    except ValueError:
        pass


def make_part_mesh(name, parts, pivot=(0.0, 0.0, 0.0), parent=None):
    px, py, pz = pivot
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if parent is not None:
        bpy.context.view_layer.update()
        pw = parent.matrix_world.translation
        obj.parent = parent
        obj.location = (px - pw.x, py - pw.y, pz - pw.z)
    else:
        obj.location = (px, py, pz)

    bm_all = bmesh.new()
    uv_layer = bm_all.loops.layers.uv.new("UVMap")
    mat_list = []

    def mat_index(mat):
        if mat not in mat_list:
            mat_list.append(mat)
        return mat_list.index(mat)

    for p in parts:
        kind = p["kind"]
        mat = p["mat"]
        mi = mat_index(mat)

        if kind == "loft":
            _append_loft(bm_all, uv_layer, p["rings"], p.get("segs", 20), mi, pivot)
            continue
        if kind == "tube":
            _append_curve_tube(bm_all, p["pts"], p.get("segs", 16), mi, pivot)
            continue

        loc = Vector(p["loc"]) - Vector((px, py, pz))
        rot = p.get("rot", (0.0, 0.0, 0.0))

        bm = bmesh.new()
        if kind == "box":
            bmesh.ops.create_cube(bm, size=1.0)
            bmesh.ops.scale(bm, vec=p["size"], verts=bm.verts)
            bev = p.get("bevel", 0.0)
            if bev > 0.0:
                bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bev, segments=2, affect='EDGES', clamp_overlap=True)
        elif kind == "cyl":
            bmesh.ops.create_cone(
                bm, cap_ends=True, cap_tris=False,
                segments=p.get("verts", 18),
                radius1=p["r1"], radius2=p["r2"], depth=p["h"]
            )
            if "scale" in p:
                bmesh.ops.scale(bm, vec=p["scale"], verts=bm.verts)
        elif kind == "sphere":
            bmesh.ops.create_uvsphere(bm, u_segments=p.get("u", 24), v_segments=p.get("v", 16), radius=p["r"])
            if "scale" in p:
                bmesh.ops.scale(bm, vec=p["scale"], verts=bm.verts)
        elif kind == "plane":
            w, h = p["size"]
            v0 = bm.verts.new((-w * 0.5, 0.0, -h * 0.5))
            v1 = bm.verts.new((w * 0.5, 0.0, -h * 0.5))
            v2 = bm.verts.new((w * 0.5, 0.0, h * 0.5))
            v3 = bm.verts.new((-w * 0.5, 0.0, h * 0.5))
            bm.faces.new((v0, v1, v2, v3))

        # Keep local coordinates before transform for spherical face UV projection
        local_cos = {v.index: v.co.copy() for v in bm.verts}

        if rot != (0.0, 0.0, 0.0):
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, 'XYZ').to_matrix(), verts=bm.verts)
        bmesh.ops.translate(bm, vec=loc, verts=bm.verts)

        vmap = {}
        for v in bm.verts:
            vmap[v.index] = bm_all.verts.new(v.co)
        face_uv_mode = p.get("uv_mode", "")
        for f in bm.faces:
            try:
                nf = bm_all.faces.new([vmap[v.index] for v in f.verts])
                nf.material_index = mi
                nf.smooth = p.get("smooth", True)
                if kind == "plane" and len(nf.loops) == 4:
                    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
                    for li, lp in enumerate(nf.loops):
                        lp[uv_layer].uv = uvs[li]
                elif face_uv_mode == "face_front":
                    # Project anime face onto front hemisphere (-Y) of the smooth sculpted head!
                    fc = sum((local_cos[v.index] for v in f.verts), Vector()) / len(f.verts)
                    if fc.y < -0.10:
                        for v_orig, lp in zip(f.verts, nf.loops):
                            c = local_cos[v_orig.index]
                            u = 0.5 + (c.x / 0.86)
                            v_uv = 0.52 + (c.z / 0.86)
                            lp[uv_layer].uv = (max(0.01, min(0.99, u)), max(0.01, min(0.99, v_uv)))
                    else:
                        for lp in nf.loops:
                            lp[uv_layer].uv = (0.04, 0.04)  # clean skin corner
            except ValueError:
                pass
        bm.free()

    bm_all.normal_update()
    bm_all.to_mesh(mesh)
    bm_all.free()
    for m in mat_list:
        obj.data.materials.append(m)
    return obj


def build_rkn_boss():
    h_tex, e_tex, f_tex = get_texture_paths()
    clear_scene()

    # Exact Roskomnadzor-chan palette from the reference art
    m_coat = make_mat("RKNCoatBlue", (0.07, 0.36, 0.68), 0.10, 0.48)
    m_coat_dk = make_mat("RKNCoatDark", (0.04, 0.19, 0.42), 0.12, 0.52)
    m_trim = make_mat("RKNCyanTrim", (0.12, 0.62, 0.94), 0.14, 0.36, (0.12, 0.62, 0.94), 0.20)
    m_tights = make_mat("RKNIceTights", (0.74, 0.93, 0.99), 0.06, 0.40)
    m_boots = make_mat("RKNBoots", (0.05, 0.17, 0.36), 0.28, 0.34)
    m_white = make_mat("RKNWhiteShirt", (0.96, 0.97, 0.99), 0.04, 0.48)
    m_skin = make_mat("RKNSkin", (0.99, 0.91, 0.87), 0.02, 0.46)
    m_hair = make_mat("RKNSilverHair", (0.86, 0.91, 0.95), 0.14, 0.34)
    m_steel = make_mat("RKNSteel", (0.72, 0.76, 0.82), 0.82, 0.28)
    m_steel_dk = make_mat("RKNSteelDark", (0.46, 0.50, 0.58), 0.85, 0.32)

    m_hammer_side = make_tex_mat("RKNHammerZabaneno", h_tex, metallic=0.35, roughness=0.30)
    m_emblem = make_tex_mat("RKNEmblem", e_tex, metallic=0.18, roughness=0.35)
    m_face = make_tex_mat("RKNFace", f_tex, metallic=0.02, roughness=0.45)

    rig = bpy.data.objects.new("BossRig", None)
    bpy.context.collection.objects.link(rig)

    # 1. PELVIS & FLARED BLUE COAT TAILS (pivot z=2.70)
    pelvis_parts = [
        {"kind": "loft", "segs": 22, "mat": m_tights, "rings": [
            (0, 0, 2.40, 0.42, 0.30),
            (0, 0, 2.68, 0.50, 0.36),
            (0, 0, 2.92, 0.44, 0.32),
        ]},
        # Smooth flared blue coat peplum
        {"kind": "loft", "segs": 24, "mat": m_coat, "rings": [
            (0, 0.02, 2.58, 0.62, 0.46),
            (0, 0.01, 2.84, 0.52, 0.38),
            (0, 0.00, 3.12, 0.38, 0.28),
        ]},
        # Pointed front coat flaps with bright cyan trim
        {"kind": "box", "loc": (-0.34, -0.34, 2.34), "size": (0.38, 0.06, 0.82), "rot": (-0.22, 0.18, 0.22), "mat": m_coat, "bevel": 0.02},
        {"kind": "box", "loc": (0.34, -0.34, 2.34), "size": (0.38, 0.06, 0.82), "rot": (-0.22, -0.18, -0.22), "mat": m_coat, "bevel": 0.02},
        {"kind": "box", "loc": (-0.36, -0.36, 2.30), "size": (0.09, 0.05, 0.84), "rot": (-0.22, 0.18, 0.22), "mat": m_trim},
        {"kind": "box", "loc": (0.36, -0.36, 2.30), "size": (0.09, 0.05, 0.84), "rot": (-0.22, -0.18, -0.22), "mat": m_trim},
        # Twin long dark-blue coattails in back
        {"kind": "box", "loc": (-0.28, 0.36, 2.10), "size": (0.44, 0.07, 1.32), "rot": (0.20, 0.10, -0.10), "mat": m_coat_dk, "bevel": 0.02},
        {"kind": "box", "loc": (0.28, 0.36, 2.10), "size": (0.44, 0.07, 1.32), "rot": (0.20, -0.10, 0.10), "mat": m_coat_dk, "bevel": 0.02},
    ]
    pelvis = make_part_mesh("Pelvis", pelvis_parts, pivot=(0.0, 0.0, 2.70), parent=rig)

    # 2. SMOOTH SCULPTED ANIME LEGS IN ICE-BLUE TIGHTS + HIGH DARK-BLUE BOOTS (LegL, LegR)
    for side_name, sx in (("LegL", -0.28), ("LegR", 0.28)):
        leg_parts = [
            # Continuous smooth leg in ice-blue tights from hip down to boot top
            {"kind": "loft", "segs": 20, "mat": m_tights, "rings": [
                (sx, 0.02, 0.84, 0.16, 0.16),
                (sx, 0.01, 1.15, 0.18, 0.18),
                (sx, 0.00, 1.44, 0.18, 0.18),
                (sx, 0.00, 1.95, 0.23, 0.23),
                (sx, 0.00, 2.58, 0.26, 0.25),
            ]},
            # Knee-high dark-blue boot with cyan cuff
            {"kind": "loft", "segs": 20, "mat": m_trim, "rings": [
                (sx, 0.02, 0.80, 0.185, 0.185),
                (sx, 0.02, 0.90, 0.195, 0.195),
            ]},
            {"kind": "loft", "segs": 20, "mat": m_boots, "rings": [
                (sx, 0.00, 0.14, 0.15, 0.17),
                (sx, 0.02, 0.46, 0.16, 0.17),
                (sx, 0.02, 0.81, 0.18, 0.18),
            ]},
            {"kind": "box", "loc": (sx, -0.13, 0.10), "size": (0.28, 0.50, 0.20), "mat": m_boots, "bevel": 0.06},
        ]
        make_part_mesh(side_name, leg_parts, pivot=(sx, 0.0, 2.58), parent=pelvis)

    # 3. SMOOTH TAILORED ROYAL-BLUE RKN UNIFORM TORSO + WHITE FRILL COLLAR + TIE
    torso_parts = [
        # Continuous tailored anime torso loft (slim waist -> sculpted chest -> neat shoulders)
        {"kind": "loft", "segs": 24, "mat": m_coat, "rings": [
            (0, 0.00, 3.04, 0.40, 0.29),
            (0, 0.00, 3.36, 0.34, 0.25),
            (0, -0.04, 3.68, 0.44, 0.33),
            (0, -0.08, 3.92, 0.48, 0.37),
            (0, -0.02, 4.18, 0.52, 0.30),
            (0, 0.00, 4.34, 0.46, 0.25),
        ]},
        # Bright cyan front lapel stripe + 2 white double-breasted buttons
        {"kind": "box", "loc": (0.09, -0.35, 3.48), "size": (0.12, 0.06, 0.92), "mat": m_trim, "bevel": 0.01},
        {"kind": "sphere", "loc": (-0.18, -0.44, 3.88), "r": 0.052, "mat": m_white},
        {"kind": "sphere", "loc": (0.06, -0.44, 3.88), "r": 0.052, "mat": m_white},
        # White shirt V-neck + dark-blue tie + white frill collar
        {"kind": "box", "loc": (0, -0.29, 4.14), "size": (0.32, 0.12, 0.42), "mat": m_white, "bevel": 0.02},
        {"kind": "box", "loc": (0, -0.36, 4.08), "size": (0.10, 0.07, 0.40), "mat": m_coat_dk, "bevel": 0.01},
        {"kind": "cyl", "loc": (0, 0, 4.42), "r1": 0.20, "r2": 0.24, "h": 0.20, "verts": 18, "mat": m_white},
        {"kind": "cyl", "loc": (0, 0, 4.38), "r1": 0.22, "r2": 0.22, "h": 0.07, "verts": 18, "mat": m_coat_dk},
        # Epaulettes
        {"kind": "box", "loc": (-0.44, 0, 4.34), "size": (0.28, 0.16, 0.05), "mat": m_coat_dk},
        {"kind": "box", "loc": (0.44, 0, 4.34), "size": (0.28, 0.16, 0.05), "mat": m_coat_dk},
    ]
    torso = make_part_mesh("Torso", torso_parts, pivot=(0.0, 0.0, 3.04), parent=pelvis)

    # 4. LEFT ARM (ArmL): Smooth curved blue sleeve + RKN shoulder patch + white frill cuff + hand
    arm_l_piv = (-0.58, 0.0, 4.22)
    arm_l_parts = [
        {"kind": "tube", "segs": 16, "mat": m_coat, "pts": [
            (-0.56, 0.00, 4.22, 0.17),
            (-0.70, -0.06, 3.84, 0.15),
            (-0.78, -0.22, 3.44, 0.14),
            (-0.82, -0.44, 3.22, 0.15),
        ]},
        {"kind": "plane", "loc": (-0.78, -0.03, 4.02), "size": (0.28, 0.28), "rot": (0, 0, -math.pi * 0.5), "mat": m_emblem},
        {"kind": "cyl", "loc": (-0.83, -0.49, 3.17), "r1": 0.16, "r2": 0.15, "h": 0.16, "rot": (0.95, 0.12, 0), "verts": 16, "mat": m_trim},
        {"kind": "cyl", "loc": (-0.84, -0.57, 3.10), "r1": 0.15, "r2": 0.15, "h": 0.12, "rot": (0.95, 0.12, 0), "verts": 16, "mat": m_white},
        {"kind": "sphere", "loc": (-0.86, -0.68, 3.04), "r": 0.13, "mat": m_skin},
    ]
    make_part_mesh("ArmL", arm_l_parts, pivot=arm_l_piv, parent=torso)

    # 5. RIGHT ARM + ICONIC GIANT STEEL BANHAMMER "ЗАБАНЕНО" (ArmR)
    arm_r_piv = (0.58, 0.0, 4.22)
    # Build hammer in clean local orientation first, then apply ONE consistent tilt around hand!
    # Hand grip center = (0.86, -0.68, 3.42)
    hm_rot = (0.22, -0.18, 0.0)
    hm_mat = Euler(hm_rot, 'XYZ').to_matrix()
    grip = Vector((0.86, -0.68, 3.42))
    def hm_pt(lx, ly, lz):
        return tuple(grip + hm_mat @ Vector((lx, ly, lz)))

    arm_r_parts = [
        {"kind": "tube", "segs": 16, "mat": m_coat, "pts": [
            (0.56, 0.00, 4.22, 0.17),
            (0.70, -0.14, 3.90, 0.15),
            (0.80, -0.38, 3.62, 0.14),
            (0.84, -0.58, 3.46, 0.15),
        ]},
        {"kind": "cyl", "loc": (0.85, -0.60, 3.45), "r1": 0.16, "r2": 0.15, "h": 0.16, "rot": (1.15, -0.14, 0), "verts": 16, "mat": m_trim},
        {"kind": "cyl", "loc": (0.86, -0.66, 3.43), "r1": 0.15, "r2": 0.15, "h": 0.12, "rot": (1.15, -0.14, 0), "verts": 16, "mat": m_white},
        {"kind": "sphere", "loc": tuple(grip), "r": 0.14, "mat": m_skin},

        # === GIANT STEEL BANHAMMER "ЗАБАНЕНО" (exact aligned local coordinates!) ===
        {"kind": "cyl", "loc": hm_pt(0, 0, 0.70), "r1": 0.075, "r2": 0.085, "h": 4.20, "rot": hm_rot, "verts": 14, "mat": m_steel},
        {"kind": "sphere", "loc": hm_pt(0, 0, -1.46), "r": 0.18, "scale": (1.0, 1.0, 1.35), "rot": hm_rot, "mat": m_steel},
        {"kind": "cyl", "loc": hm_pt(0, 0, 2.38), "r1": 0.22, "r2": 0.13, "h": 0.34, "rot": hm_rot, "verts": 14, "mat": m_steel_dk},
        # Heavy steel hammer head (width X=2.25, depth Y=1.08, height Z=1.10)
        {"kind": "box", "loc": hm_pt(0, 0, 2.95), "size": (2.25, 1.08, 1.10), "rot": hm_rot, "mat": m_steel, "bevel": 0.05, "smooth": False},
        # Raised end caps on left & right of head
        {"kind": "box", "loc": hm_pt(-1.12, 0, 2.95), "size": (0.24, 1.24, 1.26), "rot": hm_rot, "mat": m_steel_dk, "bevel": 0.04, "smooth": False},
        {"kind": "box", "loc": hm_pt(1.12, 0, 2.95), "size": (0.24, 1.24, 1.26), "rot": hm_rot, "mat": m_steel_dk, "bevel": 0.04, "smooth": False},
        # CRISP RED "ЗАБАНЕНО" PLATES strictly +0.02 outside front (-Y) and back (+Y) of head!
        {"kind": "plane", "loc": hm_pt(0, -0.56, 2.95), "size": (1.96, 0.98), "rot": hm_rot, "mat": m_hammer_side, "smooth": False},
        {"kind": "plane", "loc": hm_pt(0, 0.56, 2.95), "size": (1.96, 0.98), "rot": (hm_rot[0], -hm_rot[1], math.pi), "mat": m_hammer_side, "smooth": False},
        # RKN Hexagonal Emblem strictly outside both striking faces!
        {"kind": "plane", "loc": hm_pt(-1.26, 0, 2.95), "size": (0.94, 0.94), "rot": (hm_rot[0], hm_rot[1], -math.pi * 0.5), "mat": m_emblem, "smooth": False},
        {"kind": "plane", "loc": hm_pt(1.26, 0, 2.95), "size": (0.94, 0.94), "rot": (hm_rot[0], hm_rot[1], math.pi * 0.5), "mat": m_emblem, "smooth": False},
    ]
    make_part_mesh("ArmR", arm_r_parts, pivot=arm_r_piv, parent=torso)

    # 6. SMOOTH ANIME HEAD WITH DIRECTLY UV-MAPPED FACE + SILVER BANGS + SIDE LOCKS
    head_piv = (0.0, 0.0, 4.54)
    head_parts = [
        {"kind": "cyl", "loc": (0, 0, 4.58), "r1": 0.13, "r2": 0.12, "h": 0.26, "verts": 16, "mat": m_skin},
        # Smooth sculpted anime head with face UV-projected directly onto its front hemisphere!
        {"kind": "sphere", "loc": (0, -0.02, 5.02), "r": 0.50, "scale": (0.94, 0.94, 1.02), "u": 32, "v": 24, "mat": m_face, "uv_mode": "face_front"},
        # Lush silver-white hair cap covering top & back of head
        {"kind": "sphere", "loc": (0, 0.07, 5.12), "r": 0.53, "scale": (1.02, 1.00, 0.98), "u": 26, "v": 18, "mat": m_hair},
        # Soft curved anime bangs across forehead
        {"kind": "loft", "segs": 18, "mat": m_hair, "rings": [
            (0, -0.34, 5.20, 0.44, 0.18),
            (0, -0.30, 5.34, 0.46, 0.22),
            (0, -0.18, 5.48, 0.42, 0.24),
        ]},
        # Smooth curved cheek-framing hair locks
        {"kind": "tube", "segs": 12, "mat": m_hair, "pts": [
            (-0.42, -0.16, 5.22, 0.13),
            (-0.48, -0.20, 4.88, 0.11),
            (-0.44, -0.22, 4.54, 0.07),
            (-0.36, -0.20, 4.30, 0.02),
        ]},
        {"kind": "tube", "segs": 12, "mat": m_hair, "pts": [
            (0.42, -0.16, 5.22, 0.13),
            (0.48, -0.20, 4.88, 0.11),
            (0.44, -0.22, 4.54, 0.07),
            (0.36, -0.20, 4.30, 0.02),
        ]},
    ]
    head = make_part_mesh("Head", head_parts, pivot=head_piv, parent=torso)

    # 7. TWO COMPLETELY SMOOTH FLOWING SILVER-WHITE ANIME TWINTAILS (HairL, HairR)
    for hname, sx in (("HairL", -1.0), ("HairR", 1.0)):
        hpiv = (sx * 0.50, 0.08, 5.22)
        hparts = [
            # Blue & white RKN hair tie cuff
            {"kind": "cyl", "loc": (sx * 0.50, 0.08, 5.22), "r1": 0.18, "r2": 0.18, "h": 0.22, "rot": (0.2, sx * 0.9, 0.2), "verts": 16, "mat": m_trim},
            {"kind": "cyl", "loc": (sx * 0.51, 0.08, 5.22), "r1": 0.195, "r2": 0.195, "h": 0.09, "rot": (0.2, sx * 0.9, 0.2), "verts": 16, "mat": m_white},
            # Main lush continuous smooth S-curved silver ponytail!
            {"kind": "tube", "segs": 18, "mat": m_hair, "pts": [
                (sx * 0.54, 0.10, 5.22, 0.16),
                (sx * 0.88, 0.16, 5.36, 0.25),
                (sx * 1.24, 0.26, 5.14, 0.30),
                (sx * 1.44, 0.34, 4.62, 0.28),
                (sx * 1.42, 0.40, 3.96, 0.22),
                (sx * 1.28, 0.42, 3.34, 0.15),
                (sx * 1.08, 0.38, 2.80, 0.08),
                (sx * 0.88, 0.32, 2.42, 0.02),
            ]},
            # Secondary flowing anime outer wisp strand
            {"kind": "tube", "segs": 14, "mat": m_hair, "pts": [
                (sx * 1.12, 0.24, 5.10, 0.15),
                (sx * 1.56, 0.34, 4.74, 0.16),
                (sx * 1.78, 0.42, 4.12, 0.12),
                (sx * 1.72, 0.44, 3.48, 0.07),
                (sx * 1.50, 0.40, 2.98, 0.015),
            ]},
        ]
        make_part_mesh(hname, hparts, pivot=hpiv, parent=head)

    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format='GLB',
        use_selection=True,
        export_materials='EXPORT',
        export_yup=True,
    )
    print(f"EXPORTED {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")


def render_preview():
    bpy.ops.mesh.primitive_plane_add(size=24, location=(0, 0, 0))
    bpy.context.active_object.data.materials.append(make_mat("Floor", (0.12, 0.14, 0.18), 0.1, 0.85))

    bpy.ops.object.light_add(type='SUN', location=(4, -12, 14), rotation=(math.radians(52), 0, math.radians(18)))
    bpy.context.active_object.data.energy = 3.2
    bpy.ops.object.light_add(type='AREA', location=(-6, -8, 6), rotation=(math.radians(65), 0, math.radians(-35)))
    bpy.context.active_object.data.energy = 360
    bpy.context.active_object.data.color = (0.75, 0.92, 1.0)
    bpy.ops.object.light_add(type='AREA', location=(7, -4, 7), rotation=(math.radians(62), 0, math.radians(55)))
    bpy.context.active_object.data.energy = 320
    bpy.context.active_object.data.color = (1.0, 0.90, 0.94)

    bpy.ops.object.camera_add(location=(1.2, -11.4, 4.2), rotation=(math.radians(82), 0, math.radians(6)))
    cam = bpy.context.active_object
    cam.data.lens = 40
    bpy.context.scene.camera = cam

    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x = 960
    sc.render.resolution_y = 960
    sc.render.filepath = PREVIEW_PNG
    sc.world = bpy.data.worlds.new("BossWorld")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.06, 0.08, 0.13, 1.0)
    bpy.ops.render.render(write_still=True)
    print("BOSS_PREVIEW_RENDERED", PREVIEW_PNG)


if __name__ == "__main__":
    build_rkn_boss()
    render_preview()
