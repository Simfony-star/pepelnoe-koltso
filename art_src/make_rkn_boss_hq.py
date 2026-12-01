import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler

OUT_GLB = r"C:\Users\Simfony\Desktop\ms\assets\models\rkn_boss.glb"
TEX_DIR = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch"
ART_DIR = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.12, roughness=0.38, emit=None, emit_strength=0.0):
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


def make_tex_mat(name, img_path, metallic=0.08, roughness=0.38, emit_strength=0.0):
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
    if emit_strength > 0.0:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m


def _append_loft(bm, rings_spec, segs, mi, pivot, cap_start=True, cap_end=True):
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
    if cap_start and rows:
        try:
            f = bm.faces.new(list(reversed(rows[0])))
            f.material_index = mi
            f.smooth = True
        except ValueError:
            pass
    if cap_end and rows:
        try:
            f = bm.faces.new(rows[-1])
            f.material_index = mi
            f.smooth = True
        except ValueError:
            pass


def _append_curve_tube(bm, pts_r, segs, mi, pivot):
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
    for cap in (list(reversed(rows[0])), rows[-1]):
        try:
            f = bm.faces.new(cap)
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
            _append_loft(bm_all, p["rings"], p.get("segs", 20), mi, pivot)
            continue
        if kind == "tube":
            _append_curve_tube(bm_all, p["pts"], p.get("segs", 14), mi, pivot)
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

        local_cos = {v.index: v.co.copy() for v in bm.verts}
        if rot != (0.0, 0.0, 0.0):
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, 'XYZ').to_matrix(), verts=bm.verts)
        bmesh.ops.translate(bm, vec=loc, verts=bm.verts)

        vmap = {v.index: bm_all.verts.new(v.co) for v in bm.verts}
        uv_mode = p.get("uv_mode", "")
        for f in bm.faces:
            try:
                nf = bm_all.faces.new([vmap[v.index] for v in f.verts])
                nf.material_index = mi
                nf.smooth = p.get("smooth", True)
                if kind == "plane" and len(nf.loops) == 4:
                    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
                    for li, lp in enumerate(nf.loops):
                        lp[uv_layer].uv = uvs[li]
                elif uv_mode == "face_front":
                    fc = sum((local_cos[v.index] for v in f.verts), Vector()) / len(f.verts)
                    if fc.y < -0.08:
                        for v_orig, lp in zip(f.verts, nf.loops):
                            c = local_cos[v_orig.index]
                            u = 0.5 + (c.x / 0.68)
                            v_uv = 0.49 + (c.z / 0.68)
                            lp[uv_layer].uv = (max(0.01, min(0.99, u)), max(0.01, min(0.99, v_uv)))
                    else:
                        for lp in nf.loops:
                            lp[uv_layer].uv = (0.03, 0.03)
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
    clear_scene()

    # Exact Technical Reference Palette ("РОСКОМНАДЗОР ТЯН — ГИГАНТСКИЙ МЕХА-КАЙДЗЮ")
    m_white = make_mat("MechaWhite", (0.93, 0.95, 0.98), metallic=0.14, roughness=0.30)
    m_lgrey = make_mat("MechaLightGrey", (0.72, 0.76, 0.82), metallic=0.26, roughness=0.36)
    m_dark = make_mat("MechaDarkFrame", (0.12, 0.14, 0.18), metallic=0.58, roughness=0.42)
    m_steel = make_mat("MechaTitanium", (0.30, 0.34, 0.40), metallic=0.84, roughness=0.28)
    m_blue = make_mat("MechaRoyalBlue", (0.08, 0.36, 0.82), metallic=0.22, roughness=0.34)
    m_led_b = make_mat("LEDBlue", (0.14, 0.62, 1.0), metallic=0.05, roughness=0.18, emit=(0.10, 0.54, 1.0), emit_strength=3.2)
    m_led_r = make_mat("LEDRedBan", (1.0, 0.16, 0.20), metallic=0.05, roughness=0.18, emit=(1.0, 0.14, 0.18), emit_strength=3.4)
    m_skin = make_mat("AnimeSkin", (0.99, 0.91, 0.87), metallic=0.02, roughness=0.45)
    m_hair = make_mat("SilverHair", (0.85, 0.89, 0.95), metallic=0.12, roughness=0.34)

    m_face = make_tex_mat("MechaFace", os.path.join(TEX_DIR, "rkn_mecha_face.png"), metallic=0.02, roughness=0.44)
    m_ban = make_tex_mat("HammerBan", os.path.join(TEX_DIR, "rkn_hammer_ban.png"), metallic=0.20, roughness=0.25, emit_strength=2.2)
    m_nowifi = make_tex_mat("HammerNoWifi", os.path.join(TEX_DIR, "rkn_hammer_nowifi.png"), metallic=0.20, roughness=0.25, emit_strength=2.2)
    m_emblem = make_tex_mat("RKNEmblem", os.path.join(TEX_DIR, "rkn_emblem_blue.png"), metallic=0.14, roughness=0.32)
    m_cape_f = make_tex_mat("CapeFront", os.path.join(TEX_DIR, "rkn_cape_front.png"), metallic=0.08, roughness=0.40)
    m_cape_b = make_tex_mat("CapeBack", os.path.join(TEX_DIR, "rkn_cape_back.png"), metallic=0.08, roughness=0.40)

    rig = bpy.data.objects.new("BossRig", None)
    bpy.context.collection.objects.link(rig)

    # 1. PELVIS & HIP SERVO CORE (pivot z=2.76)
    pelvis_parts = [
        # Dark-titanium inner pelvic core
        {"kind": "loft", "segs": 20, "mat": m_dark, "rings": [
            (0, 0, 2.42, 0.34, 0.26),
            (0, 0, 2.74, 0.44, 0.32),
            (0, 0, 3.00, 0.36, 0.26),
        ]},
        # White segmented armored front crotch/pelvis plate + blue LED core
        {"kind": "box", "loc": (0.0, -0.28, 2.66), "size": (0.36, 0.14, 0.50), "mat": m_white, "bevel": 0.04},
        {"kind": "box", "loc": (0.0, -0.35, 2.76), "size": (0.10, 0.04, 0.18), "mat": m_led_b},
        # Rear pelvic armor + spine bridge
        {"kind": "box", "loc": (0.0, 0.28, 2.72), "size": (0.56, 0.18, 0.42), "mat": m_dark, "bevel": 0.05},
        {"kind": "box", "loc": (0.0, 0.36, 2.76), "size": (0.10, 0.05, 0.24), "mat": m_led_b},
        # Side hip servo drums ("Узел бедра") with glowing cobalt LED rings
        {"kind": "cyl", "loc": (-0.42, 0.0, 2.68), "r1": 0.20, "r2": 0.20, "h": 0.18, "rot": (0, math.pi * 0.5, 0), "mat": m_lgrey},
        {"kind": "cyl", "loc": (0.42, 0.0, 2.68), "r1": 0.20, "r2": 0.20, "h": 0.18, "rot": (0, math.pi * 0.5, 0), "mat": m_lgrey},
        {"kind": "cyl", "loc": (-0.50, 0.0, 2.68), "r1": 0.12, "r2": 0.12, "h": 0.06, "rot": (0, math.pi * 0.5, 0), "mat": m_led_b},
        {"kind": "cyl", "loc": (0.50, 0.0, 2.68), "r1": 0.12, "r2": 0.12, "h": 0.06, "rot": (0, math.pi * 0.5, 0), "mat": m_led_b},
    ]
    pelvis = make_part_mesh("Pelvis", pelvis_parts, pivot=(0.0, 0.0, 2.76), parent=rig)

    # 2. ARTICULATED MECHA LEGS: LegL -> ShinL, LegR -> ShinR
    for leg_name, shin_name, sx in (("LegL", "ShinL", -0.34), ("LegR", "ShinR", 0.34)):
        s = -1.0 if sx < 0 else 1.0
        leg_parts = [
            # Dark-titanium inner thigh frame
            {"kind": "loft", "segs": 18, "mat": m_dark, "rings": [
                (sx, 0.00, 1.44, 0.17, 0.18),
                (sx, 0.00, 1.98, 0.23, 0.24),
                (sx, 0.00, 2.58, 0.26, 0.26),
            ]},
            # Sculpted white outer & front thigh armor plates
            {"kind": "box", "loc": (sx + s * 0.08, -0.05, 2.04), "size": (0.34, 0.44, 0.94), "rot": (0.04, -s * 0.06, 0.0), "mat": m_white, "bevel": 0.06},
            {"kind": "box", "loc": (sx, 0.14, 2.02), "size": (0.32, 0.24, 0.84), "mat": m_lgrey, "bevel": 0.05},
            # Glowing blue thigh vent LEDs
            {"kind": "box", "loc": (sx + s * 0.25, -0.06, 2.04), "size": (0.04, 0.10, 0.44), "mat": m_led_b},
            {"kind": "box", "loc": (sx, -0.27, 2.16), "size": (0.10, 0.04, 0.28), "mat": m_led_b},
        ]
        leg_obj = make_part_mesh(leg_name, leg_parts, pivot=(sx, 0.0, 2.60), parent=pelvis)

        shin_parts = [
            # Mechanical double-drum knee joint ("Узел колена") with glowing blue lateral LED rings
            {"kind": "cyl", "loc": (sx, -0.02, 1.44), "r1": 0.21, "r2": 0.21, "h": 0.40, "rot": (0, math.pi * 0.5, 0), "mat": m_dark},
            {"kind": "cyl", "loc": (sx + s * 0.20, -0.02, 1.44), "r1": 0.12, "r2": 0.12, "h": 0.06, "rot": (0, math.pi * 0.5, 0), "mat": m_led_b},
            # Forward pointed white knee armor cap
            {"kind": "box", "loc": (sx, -0.24, 1.48), "size": (0.28, 0.18, 0.36), "rot": (-0.18, 0, 0), "mat": m_white, "bevel": 0.05},
            # Flared heavy white mecha shin/calf greave widening toward ankle
            {"kind": "loft", "segs": 18, "mat": m_white, "rings": [
                (sx, 0.02, 0.28, 0.31, 0.34),
                (sx, 0.04, 0.62, 0.29, 0.31),
                (sx, 0.02, 1.02, 0.24, 0.26),
                (sx, 0.00, 1.36, 0.21, 0.22),
            ]},
            # Dark-titanium inner shin mechanical accents & rear calf thrusters
            {"kind": "box", "loc": (sx - s * 0.12, 0.02, 0.80), "size": (0.22, 0.32, 0.82), "mat": m_dark, "bevel": 0.04},
            {"kind": "box", "loc": (sx, 0.26, 0.78), "size": (0.24, 0.18, 0.68), "mat": m_lgrey, "bevel": 0.04},
            # Vertical glowing blue shin LED vents
            {"kind": "box", "loc": (sx + s * 0.27, -0.04, 0.72), "size": (0.05, 0.09, 0.56), "mat": m_led_b},
            {"kind": "box", "loc": (sx, -0.27, 0.86), "size": (0.08, 0.05, 0.36), "mat": m_led_b},
            # Articulated heavy mecha sabaton foot ("Узел стопы")
            {"kind": "box", "loc": (sx, -0.14, 0.13), "size": (0.44, 0.78, 0.24), "mat": m_dark, "bevel": 0.05},
            {"kind": "box", "loc": (sx, -0.22, 0.21), "size": (0.38, 0.48, 0.22), "rot": (0.16, 0, 0), "mat": m_white, "bevel": 0.05},
            {"kind": "box", "loc": (sx, 0.24, 0.16), "size": (0.34, 0.26, 0.28), "mat": m_lgrey, "bevel": 0.04},
            {"kind": "box", "loc": (sx, -0.49, 0.14), "size": (0.24, 0.08, 0.10), "mat": m_led_b},
        ]
        make_part_mesh(shin_name, shin_parts, pivot=(sx, 0.0, 1.44), parent=leg_obj)

    # 3. SPLIT WHITE MECHA COATTAIL CAPE PANELS (WingL, WingR — animated to music in combat_world.gd!)
    for wname, sx in (("WingL", -1.0), ("WingR", 1.0)):
        wpiv = (sx * 0.40, 0.06, 2.86)
        wparts = [
            # Outer side armored cape skirt panel (shows RKN diamond + РОСКОМНАДЗОР on outer face!)
            {"kind": "box", "loc": (sx * 0.56, 0.08, 1.98), "size": (0.07, 0.76, 1.80), "rot": (0.04, -sx * 0.18, sx * 0.08), "mat": m_white, "bevel": 0.02},
            {"kind": "plane", "loc": (sx * 0.61, 0.08, 1.98), "size": (0.72, 1.72), "rot": (0.04, -sx * 0.18, sx * math.pi * 0.5), "mat": m_cape_f, "smooth": False},
            # Rear split cape skirt panel (shows dark heraldic crest on back face!)
            {"kind": "box", "loc": (sx * 0.30, 0.44, 1.96), "size": (0.58, 0.07, 1.84), "rot": (0.16, sx * 0.08, -sx * 0.08), "mat": m_white, "bevel": 0.02},
            {"kind": "plane", "loc": (sx * 0.30, 0.49, 1.96), "size": (0.54, 1.76), "rot": (-0.16, -sx * 0.08, math.pi), "mat": m_cape_b, "smooth": False},
            # Glowing blue LED hem accent bar
            {"kind": "box", "loc": (sx * 0.58, 0.08, 1.14), "size": (0.09, 0.68, 0.07), "rot": (0.04, -sx * 0.18, sx * 0.08), "mat": m_led_b},
        ]
        make_part_mesh(wname, wparts, pivot=wpiv, parent=pelvis)

    # 4. SEGMENTED MECHA TORSO, CHEST ARMOR WITH BLUE RKN EMBLEM & SPINE REACTOR
    torso_parts = [
        # Dark-titanium articulated waist & ribcage core
        {"kind": "loft", "segs": 22, "mat": m_dark, "rings": [
            (0, 0.00, 3.00, 0.35, 0.25),
            (0, 0.00, 3.36, 0.31, 0.23),
            (0, -0.02, 3.74, 0.42, 0.30),
            (0, -0.02, 4.18, 0.50, 0.30),
            (0, 0.00, 4.40, 0.42, 0.24),
        ]},
        # Glowing vertical blue abdominal/sternum LED core
        {"kind": "box", "loc": (0.0, -0.26, 3.44), "size": (0.10, 0.06, 0.38), "mat": m_led_b},
        # Sculpted white chest armor breastplate (heroic mecha-anime silhouette)
        {"kind": "loft", "segs": 24, "mat": m_white, "rings": [
            (0, -0.06, 3.62, 0.44, 0.33),
            (0, -0.14, 3.88, 0.50, 0.41),
            (0, -0.08, 4.16, 0.52, 0.34),
            (0, -0.02, 4.34, 0.44, 0.26),
        ]},
        # Blue RKN Diamond Emblem plate cleanly inset on front chest
        {"kind": "plane", "loc": (0.0, -0.555, 3.96), "size": (0.34, 0.34), "rot": (0.14, 0.0, 0.0), "mat": m_emblem, "smooth": False},
        # Glowing blue collarbone & under-chest LED slits
        {"kind": "box", "loc": (-0.24, -0.34, 4.24), "size": (0.20, 0.06, 0.06), "rot": (0, 0, 0.22), "mat": m_led_b},
        {"kind": "box", "loc": (0.24, -0.34, 4.24), "size": (0.20, 0.06, 0.06), "rot": (0, 0, -0.22), "mat": m_led_b},
        {"kind": "box", "loc": (0.0, -0.44, 3.64), "size": (0.24, 0.06, 0.06), "mat": m_led_b},
        # Upper-back segmented white scapula plates & glowing blue spine LEDs ("верх спины")
        {"kind": "box", "loc": (-0.28, 0.29, 3.96), "size": (0.36, 0.16, 0.62), "rot": (0.08, 0.12, 0.0), "mat": m_white, "bevel": 0.05},
        {"kind": "box", "loc": (0.28, 0.29, 3.96), "size": (0.36, 0.16, 0.62), "rot": (0.08, -0.12, 0.0), "mat": m_white, "bevel": 0.05},
        {"kind": "box", "loc": (0.0, 0.32, 3.74), "size": (0.12, 0.10, 0.88), "mat": m_dark, "bevel": 0.02},
        {"kind": "box", "loc": (0.0, 0.38, 4.02), "size": (0.07, 0.04, 0.18), "mat": m_led_b},
        {"kind": "box", "loc": (0.0, 0.38, 3.74), "size": (0.07, 0.04, 0.18), "mat": m_led_b},
        {"kind": "box", "loc": (0.0, 0.38, 3.46), "size": (0.07, 0.04, 0.18), "mat": m_led_b},
        # High armored mecha collar
        {"kind": "cyl", "loc": (0, 0.02, 4.46), "r1": 0.26, "r2": 0.28, "h": 0.24, "verts": 20, "mat": m_dark},
        {"kind": "box", "loc": (0, -0.24, 4.44), "size": (0.24, 0.10, 0.18), "mat": m_white, "bevel": 0.03},
        {"kind": "box", "loc": (0, -0.30, 4.44), "size": (0.08, 0.04, 0.08), "mat": m_led_b},
    ]
    torso = make_part_mesh("Torso", torso_parts, pivot=(0.0, 0.0, 3.02), parent=pelvis)

    # 5. LEFT MECHA ARM (ArmL): White Pauldron + Shoulder Insignia + Heavy Gauntlet + 5-Finger Mecha Hand
    arm_l_piv = (-0.62, 0.0, 4.26)
    arm_l_parts = [
        # Heavy sculpted white shoulder pauldron + blue trim + insignia panel
        {"kind": "sphere", "loc": (-0.64, 0.0, 4.26), "r": 0.28, "scale": (1.15, 1.05, 1.00), "mat": m_white},
        {"kind": "box", "loc": (-0.82, 0.0, 4.02), "size": (0.14, 0.44, 0.56), "rot": (0.0, 0.16, 0.0), "mat": m_white, "bevel": 0.04},
        {"kind": "plane", "loc": (-0.91, 0.0, 4.02), "size": (0.38, 0.50), "rot": (0.0, 0.16, -math.pi * 0.5), "mat": m_cape_f, "smooth": False},
        # Dark-titanium upper arm + elbow servo
        {"kind": "tube", "segs": 14, "mat": m_dark, "pts": [
            (-0.66, 0.00, 4.18, 0.16),
            (-0.78, -0.05, 3.74, 0.14),
            (-0.86, -0.18, 3.30, 0.15),
        ]},
        # Heavy white forearm gauntlet + glowing blue channel
        {"kind": "box", "loc": (-0.87, -0.22, 3.24), "size": (0.34, 0.36, 0.68), "rot": (0.38, 0.10, 0.0), "mat": m_white, "bevel": 0.06},
        {"kind": "box", "loc": (-1.04, -0.24, 3.24), "size": (0.05, 0.09, 0.44), "rot": (0.38, 0.10, 0.0), "mat": m_led_b},
        # Articulated 5-finger mecha hand ("Кисть") with white backplate & blue LED fingertips
        {"kind": "box", "loc": (-0.92, -0.44, 2.86), "size": (0.22, 0.24, 0.22), "rot": (0.40, 0.12, 0.0), "mat": m_dark, "bevel": 0.03},
        {"kind": "box", "loc": (-0.98, -0.42, 2.88), "size": (0.12, 0.18, 0.18), "rot": (0.40, 0.12, 0.0), "mat": m_white, "bevel": 0.02},
    ]
    for fi in range(5):
        fy = -0.38 - fi * 0.05
        fz = 2.66 - (0.04 if fi in (1, 2) else 0.0)
        fx = -0.96 + (0.09 if fi == 0 else -0.02 * fi)
        arm_l_parts.append({"kind": "box", "loc": (fx, fy, fz), "size": (0.055, 0.055, 0.22), "rot": (0.45, 0.14, 0.0), "mat": m_dark, "bevel": 0.01})
        arm_l_parts.append({"kind": "box", "loc": (fx, fy - 0.04, fz - 0.11), "size": (0.045, 0.045, 0.05), "mat": m_led_b})
    make_part_mesh("ArmL", arm_l_parts, pivot=arm_l_piv, parent=torso)

    # 6. RIGHT MECHA ARM + GIANT MECHA-KAIJU BAN-HAMMER ("БАН" + NO-WIFI) (ArmR)
    arm_r_piv = (0.62, 0.0, 4.26)
    # Tilted outward (+Y roll) so the giant hammer towers proudly beside her right shoulder without blocking her face!
    hm_rot = (0.08, 0.34, 0.0)
    hm_mat = Euler(hm_rot, 'XYZ').to_matrix()
    grip = Vector((1.06, -0.44, 3.44))

    def hm_pt(lx, ly, lz):
        return tuple(grip + hm_mat @ Vector((lx, ly, lz)))

    def hm_rot_local(lx, ly, lz):
        return tuple((hm_mat @ Euler((lx, ly, lz), 'XYZ').to_matrix()).to_euler('XYZ'))

    arm_r_parts = [
        {"kind": "sphere", "loc": (0.64, 0.0, 4.26), "r": 0.28, "scale": (1.15, 1.05, 1.00), "mat": m_white},
        {"kind": "box", "loc": (0.82, 0.0, 4.02), "size": (0.14, 0.44, 0.56), "rot": (0.0, -0.16, 0.0), "mat": m_white, "bevel": 0.04},
        {"kind": "plane", "loc": (0.91, 0.0, 4.02), "size": (0.38, 0.50), "rot": tuple((Euler((0.0, -0.16, 0.0), 'XYZ').to_matrix() @ Euler((0, 0, math.pi * 0.5), 'XYZ').to_matrix()).to_euler('XYZ')), "mat": m_cape_f, "smooth": False},
        {"kind": "tube", "segs": 14, "mat": m_dark, "pts": [
            (0.66, 0.00, 4.18, 0.16),
            (0.84, -0.12, 3.84, 0.14),
            (0.98, -0.32, 3.54, 0.15),
        ]},
        {"kind": "box", "loc": (0.94, -0.26, 3.62), "size": (0.34, 0.36, 0.66), "rot": (0.52, -0.26, 0.0), "mat": m_white, "bevel": 0.06},
        {"kind": "box", "loc": (1.11, -0.26, 3.62), "size": (0.05, 0.09, 0.42), "rot": (0.52, -0.26, 0.0), "mat": m_led_b},
        {"kind": "sphere", "loc": tuple(grip), "r": 0.18, "mat": m_dark},

        # === GIANT MECHA BAN-HAMMER ("БАН" + CROSSED-OUT WI-FI + RKN BLUE EMBLEM) ===
        {"kind": "cyl", "loc": hm_pt(0, 0, 0.62), "r1": 0.09, "r2": 0.10, "h": 4.30, "rot": hm_rot, "verts": 16, "mat": m_dark},
        {"kind": "cyl", "loc": hm_pt(0, 0, -1.56), "r1": 0.14, "r2": 0.22, "h": 0.42, "rot": hm_rot, "verts": 16, "mat": m_steel},
        {"kind": "sphere", "loc": hm_pt(0, 0, -1.80), "r": 0.14, "mat": m_led_b},
        {"kind": "cyl", "loc": hm_pt(0, 0, -0.80), "r1": 0.14, "r2": 0.14, "h": 0.12, "rot": hm_rot, "verts": 16, "mat": m_led_b},
        {"kind": "cyl", "loc": hm_pt(0, 0, 0.90), "r1": 0.14, "r2": 0.14, "h": 0.12, "rot": hm_rot, "verts": 16, "mat": m_led_b},
        {"kind": "cyl", "loc": hm_pt(0, 0, 1.85), "r1": 0.15, "r2": 0.15, "h": 0.12, "rot": hm_rot, "verts": 16, "mat": m_led_b},
        {"kind": "cyl", "loc": hm_pt(0, 0, 2.18), "r1": 0.28, "r2": 0.18, "h": 0.36, "rot": hm_rot, "verts": 16, "mat": m_steel},

        # Heavy chamfered dark-titanium hammer body (1.44m tall so both БАН + No-WiFi fit cleanly inside!)
        {"kind": "box", "loc": hm_pt(0, 0, 3.00), "size": (2.28, 1.24, 1.44), "rot": hm_rot, "mat": m_dark, "bevel": 0.14, "smooth": False},
        # White mecha armor corner bumpers & upper rib
        {"kind": "box", "loc": hm_pt(-1.08, 0, 3.00), "size": (0.30, 1.34, 1.54), "rot": hm_rot, "mat": m_white, "bevel": 0.08, "smooth": False},
        {"kind": "box", "loc": hm_pt(1.08, 0, 3.00), "size": (0.30, 1.34, 1.54), "rot": hm_rot, "mat": m_white, "bevel": 0.08, "smooth": False},
        {"kind": "box", "loc": hm_pt(0, 0, 3.74), "size": (1.88, 0.88, 0.14), "rot": hm_rot, "mat": m_lgrey, "bevel": 0.04, "smooth": False},
        # Glowing crimson corner warning LED strips
        {"kind": "box", "loc": hm_pt(-0.88, -0.62, 3.00), "size": (0.08, 0.06, 1.06), "rot": hm_rot, "mat": m_led_r},
        {"kind": "box", "loc": hm_pt(0.88, -0.62, 3.00), "size": (0.08, 0.06, 1.06), "rot": hm_rot, "mat": m_led_r},
        {"kind": "box", "loc": hm_pt(-0.88, 0.62, 3.00), "size": (0.08, 0.06, 1.06), "rot": hm_rot, "mat": m_led_r},
        {"kind": "box", "loc": hm_pt(0.88, 0.62, 3.00), "size": (0.08, 0.06, 1.06), "rot": hm_rot, "mat": m_led_r},

        # Glowing Crimson "БАН" LED screens cleanly centered in upper half of front (-Y) and back (+Y)
        {"kind": "plane", "loc": hm_pt(0, -0.64, 3.24), "size": (1.56, 0.72), "rot": hm_rot_local(0, 0, 0), "mat": m_ban, "smooth": False},
        {"kind": "plane", "loc": hm_pt(0, 0.64, 3.24), "size": (1.56, 0.72), "rot": hm_rot_local(0, 0, math.pi), "mat": m_ban, "smooth": False},
        # Glowing Crimson Crossed-out Wi-Fi screen cleanly inset in lower half of front & back faces
        {"kind": "plane", "loc": hm_pt(0, -0.64, 2.60), "size": (0.50, 0.50), "rot": hm_rot_local(0, 0, 0), "mat": m_nowifi, "smooth": False},
        {"kind": "plane", "loc": hm_pt(0, 0.64, 2.60), "size": (0.50, 0.50), "rot": hm_rot_local(0, 0, math.pi), "mat": m_nowifi, "smooth": False},
        # Crisp RKN Blue Diamond striking faces 100% FLUSH on Left (-X) & Right (+X) ends of hammer!
        {"kind": "plane", "loc": hm_pt(-1.245, 0, 3.00), "size": (1.00, 1.00), "rot": hm_rot_local(0, 0, -math.pi * 0.5), "mat": m_emblem, "smooth": False},
        {"kind": "plane", "loc": hm_pt(1.245, 0, 3.00), "size": (1.00, 1.00), "rot": hm_rot_local(0, 0, math.pi * 0.5), "mat": m_emblem, "smooth": False},
    ]
    make_part_mesh("ArmR", arm_r_parts, pivot=arm_r_piv, parent=torso)

    # 7. HEAD + GLOWING BLUE-EYE ANIME FACE + CYBER MECHA HEADSET / ANTENNA FINS
    head_piv = (0.0, 0.0, 4.60)
    head_parts = [
        {"kind": "cyl", "loc": (0, 0, 4.64), "r1": 0.13, "r2": 0.12, "h": 0.28, "verts": 16, "mat": m_skin},
        # Smooth anime head with HUD-blue eyes projected onto front hemisphere
        {"kind": "sphere", "loc": (0, -0.02, 5.06), "r": 0.48, "scale": (0.93, 0.94, 1.02), "u": 32, "v": 24, "mat": m_face, "uv_mode": "face_front"},
        # Silver-white anime hair crown
        {"kind": "sphere", "loc": (0, 0.06, 5.16), "r": 0.52, "scale": (1.02, 1.00, 0.98), "u": 26, "v": 18, "mat": m_hair},
        # Sculpted layered pointed anime bangs across forehead (matches reference!)
        {"kind": "tube", "segs": 10, "mat": m_hair, "pts": [
            (0.0, -0.26, 5.54, 0.14), (0.0, -0.45, 5.34, 0.11), (0.0, -0.48, 5.14, 0.03),
        ]},
        {"kind": "tube", "segs": 10, "mat": m_hair, "pts": [
            (-0.16, -0.24, 5.52, 0.14), (-0.22, -0.42, 5.32, 0.11), (-0.20, -0.46, 5.10, 0.03),
        ]},
        {"kind": "tube", "segs": 10, "mat": m_hair, "pts": [
            (0.16, -0.24, 5.52, 0.14), (0.22, -0.42, 5.32, 0.11), (0.20, -0.46, 5.10, 0.03),
        ]},
        {"kind": "tube", "segs": 10, "mat": m_hair, "pts": [
            (-0.30, -0.18, 5.46, 0.13), (-0.36, -0.34, 5.24, 0.10), (-0.34, -0.38, 5.00, 0.03),
        ]},
        {"kind": "tube", "segs": 10, "mat": m_hair, "pts": [
            (0.30, -0.18, 5.46, 0.13), (0.36, -0.34, 5.24, 0.10), (0.34, -0.38, 5.00, 0.03),
        ]},
        # Cheek-framing silver hair locks
        {"kind": "tube", "segs": 12, "mat": m_hair, "pts": [
            (-0.40, -0.16, 5.24, 0.12), (-0.46, -0.20, 4.88, 0.10), (-0.42, -0.22, 4.50, 0.06), (-0.34, -0.20, 4.24, 0.02),
        ]},
        {"kind": "tube", "segs": 12, "mat": m_hair, "pts": [
            (0.40, -0.16, 5.24, 0.12), (0.46, -0.20, 4.88, 0.10), (0.42, -0.22, 4.50, 0.06), (0.34, -0.20, 4.24, 0.02),
        ]},
        # Signature Cyber Mecha Headset ("Уши / антенны"): ear pods, swept-up white horn fins & rear LED headband!
        {"kind": "box", "loc": (0.0, 0.48, 5.16), "size": (0.78, 0.12, 0.14), "mat": m_dark, "bevel": 0.03},
        {"kind": "box", "loc": (0.0, 0.55, 5.16), "size": (0.14, 0.05, 0.10), "mat": m_led_b},
    ]
    for hs in (-1.0, 1.0):
        # Dark-titanium ear pod + glowing blue LED core
        head_parts.append({"kind": "cyl", "loc": (hs * 0.50, 0.04, 5.10), "r1": 0.16, "r2": 0.16, "h": 0.16, "rot": (0, math.pi * 0.5, 0), "mat": m_dark})
        head_parts.append({"kind": "cyl", "loc": (hs * 0.59, 0.04, 5.10), "r1": 0.09, "r2": 0.09, "h": 0.05, "rot": (0, math.pi * 0.5, 0), "mat": m_led_b})
        # Sleek swept-up white mecha antenna/horn fin rising above each temple
        head_parts.append({"kind": "box", "loc": (hs * 0.54, 0.08, 5.56), "size": (0.09, 0.18, 0.86), "rot": (-0.28, hs * 0.24, 0.0), "mat": m_white, "bevel": 0.02})
        head_parts.append({"kind": "box", "loc": (hs * 0.58, 0.06, 5.54), "size": (0.04, 0.06, 0.54), "rot": (-0.28, hs * 0.24, 0.0), "mat": m_led_b})
        # Secondary swept-back horizontal ear winglet
        head_parts.append({"kind": "box", "loc": (hs * 0.62, 0.20, 4.98), "size": (0.34, 0.12, 0.10), "rot": (0.0, -hs * 0.42, hs * 0.24), "mat": m_white, "bevel": 0.02})

    head = make_part_mesh("Head", head_parts, pivot=head_piv, parent=torso)

    # 8. LONG FLOWING SILVER-WHITE HAIR CASCADES DOWN HER BACK (HairL, HairR — matches 5-angle reference!)
    for hname, sx in (("HairL", -1.0), ("HairR", 1.0)):
        hpiv = (sx * 0.24, 0.28, 5.06)
        hparts = [
            # Main lush cascading silver back hair lock
            {"kind": "tube", "segs": 16, "mat": m_hair, "pts": [
                (sx * 0.22, 0.28, 5.08, 0.24),
                (sx * 0.34, 0.40, 4.54, 0.29),
                (sx * 0.46, 0.48, 3.92, 0.27),
                (sx * 0.54, 0.52, 3.30, 0.22),
                (sx * 0.58, 0.54, 2.74, 0.14),
                (sx * 0.54, 0.52, 2.28, 0.03),
            ]},
            # Inner flowing center-back silver cascade
            {"kind": "tube", "segs": 14, "mat": m_hair, "pts": [
                (sx * 0.10, 0.32, 5.04, 0.20),
                (sx * 0.16, 0.44, 4.42, 0.23),
                (sx * 0.20, 0.52, 3.74, 0.20),
                (sx * 0.22, 0.54, 3.08, 0.14),
                (sx * 0.18, 0.50, 2.52, 0.03),
            ]},
            # Outer wind-swept silver wisp
            {"kind": "tube", "segs": 12, "mat": m_hair, "pts": [
                (sx * 0.42, 0.24, 4.94, 0.13),
                (sx * 0.62, 0.34, 4.38, 0.14),
                (sx * 0.74, 0.42, 3.76, 0.11),
                (sx * 0.76, 0.44, 3.16, 0.06),
                (sx * 0.68, 0.40, 2.70, 0.02),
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


def render_previews():
    bpy.ops.mesh.primitive_plane_add(size=28, location=(0, 0, 0))
    bpy.context.active_object.data.materials.append(make_mat("Floor", (0.08, 0.10, 0.14), 0.15, 0.75))

    bpy.ops.object.light_add(type='SUN', location=(4, -12, 14), rotation=(math.radians(48), 0, math.radians(18)))
    bpy.context.active_object.data.energy = 3.0
    bpy.ops.object.light_add(type='AREA', location=(-6, -8, 6), rotation=(math.radians(65), 0, math.radians(-35)))
    bpy.context.active_object.data.energy = 380
    bpy.context.active_object.data.color = (0.76, 0.90, 1.0)
    bpy.ops.object.light_add(type='AREA', location=(7, 8, 7), rotation=(math.radians(62), 0, math.radians(145)))
    bpy.context.active_object.data.energy = 360
    bpy.context.active_object.data.color = (0.85, 0.92, 1.0)

    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x = 800
    sc.render.resolution_y = 900
    sc.world = bpy.data.worlds.new("BossWorld")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.04, 0.06, 0.10, 1.0)

    target = Vector((0.35, 0.0, 3.25))
    views = [
        ("rkn_boss_front.png", Vector((0.35, -11.4, 3.45))),
        ("rkn_boss_three_quarter.png", Vector((6.2, -9.6, 3.85))),
        ("rkn_boss_back.png", Vector((-4.6, 10.6, 3.65))),
    ]
    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    cam.data.lens = 38
    sc.camera = cam

    for fname, loc in views:
        cam.location = loc
        direction = target - loc
        cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
        out_p = os.path.join(ART_DIR, fname)
        sc.render.filepath = out_p
        bpy.ops.render.render(write_still=True)
        print("RENDERED", out_p)


if __name__ == "__main__":
    build_rkn_boss()
    render_previews()
