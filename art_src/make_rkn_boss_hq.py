import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

OUT_GLB = r"C:\Users\Simfony\Desktop\ms\assets\models\rkn_boss.glb"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\rkn_boss_hq_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.25, roughness=0.38, emit=None, emit_strength=0.0):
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


def make_part_mesh(name, parts, pivot=(0.0, 0.0, 0.0), parent=None):
    """Build one multi-material mesh object whose local origin is at world `pivot` and cleanly parented."""
    px, py, pz = pivot
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if parent is not None:
        bpy.context.view_layer.update()
        parent_w = parent.matrix_world.translation
        obj.parent = parent
        obj.location = (px - parent_w.x, py - parent_w.y, pz - parent_w.z)
    else:
        obj.location = (px, py, pz)

    bm_all = bmesh.new()
    mat_list = []

    def mat_index(mat):
        if mat not in mat_list:
            mat_list.append(mat)
        return mat_list.index(mat)

    for p in parts:
        kind = p["kind"]
        loc = Vector(p["loc"]) - Vector((px, py, pz))
        rot = p.get("rot", (0.0, 0.0, 0.0))
        mat = p["mat"]
        mi = mat_index(mat)

        bm = bmesh.new()
        if kind == "box":
            bmesh.ops.create_cube(bm, size=1.0)
            bmesh.ops.scale(bm, vec=p["size"], verts=bm.verts)
            bev = p.get("bevel", 0.025)
            if bev > 0.0:
                bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bev, segments=2, affect='EDGES', clamp_overlap=True)
        elif kind == "cyl":
            bmesh.ops.create_cone(
                bm, cap_ends=True, cap_tris=False,
                segments=p.get("verts", 14),
                radius1=p["r1"], radius2=p["r2"], depth=p["h"]
            )
        elif kind == "sphere":
            bmesh.ops.create_uvsphere(bm, u_segments=p.get("u", 16), v_segments=p.get("v", 12), radius=p["r"])
            if "scale" in p:
                bmesh.ops.scale(bm, vec=p["scale"], verts=bm.verts)
        elif kind == "ico":
            bmesh.ops.create_icosphere(bm, subdivisions=p.get("sub", 1), radius=p["r"])

        if rot != (0.0, 0.0, 0.0):
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, 'XYZ').to_matrix(), verts=bm.verts)
        bmesh.ops.translate(bm, vec=loc, verts=bm.verts)

        # Merge into bm_all with material index
        vmap = {}
        for v in bm.verts:
            vmap[v.index] = bm_all.verts.new(v.co)
        for f in bm.faces:
            try:
                nf = bm_all.faces.new([vmap[v.index] for v in f.verts])
                nf.material_index = mi
                nf.smooth = p.get("smooth", False)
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

    # Palette: White-ceramic + Dark-titanium Evangelion/Armored Core mecha with Magenta/Cyan RKN glow
    m_white = make_mat("BossWhite", (0.90, 0.92, 0.96), 0.28, 0.26)
    m_dark = make_mat("BossDark", (0.08, 0.09, 0.13), 0.82, 0.28)
    m_gun = make_mat("BossGunmetal", (0.20, 0.23, 0.29), 0.88, 0.24)
    m_mag = make_mat("BossMagenta", (0.98, 0.14, 0.56), 0.20, 0.14, (1.0, 0.16, 0.60), 4.6)
    m_cyan = make_mat("BossCyan", (0.12, 0.96, 0.88), 0.20, 0.14, (0.16, 1.0, 0.92), 4.2)
    m_hair = make_mat("BossHair", (0.20, 0.10, 0.34), 0.35, 0.30, (0.38, 0.10, 0.55), 0.65)
    m_visor = make_mat("BossVisor", (0.03, 0.04, 0.08), 0.90, 0.08)
    m_skin = make_mat("BossFacePlate", (0.95, 0.86, 0.82), 0.08, 0.38)
    m_gold = make_mat("BossGold", (0.96, 0.78, 0.26), 0.90, 0.20)

    # Root rig empty (facing +Y in Blender => -Z/+Z aligned with Godot forward)
    # Note: In Godot unit models face +Z (which is -Y in Blender Y-up export? Let's match Blender +Y -> Godot -Z, wait: in Godot glTF export_yup=True maps Blender -Y to Godot +Z!)
    # So front of the mecha faces -Y in Blender (faces +Z in Godot)!
    rig = bpy.data.objects.new("BossRig", None)
    bpy.context.collection.objects.link(rig)

    # 1. PELVIS & ARMORED SKIRT (pivot at hip height z = 2.65)
    pelvis_parts = [
        {"kind": "box", "loc": (0, 0, 2.68), "size": (1.28, 0.78, 0.52), "mat": m_dark, "bevel": 0.06},
        {"kind": "box", "loc": (0, -0.34, 2.70), "size": (0.72, 0.22, 0.56), "mat": m_white, "bevel": 0.04},
        {"kind": "box", "loc": (0, -0.44, 2.72), "size": (0.28, 0.08, 0.32), "mat": m_mag, "bevel": 0.01},
        # Front armored mecha skirt plates
        {"kind": "box", "loc": (-0.42, -0.42, 2.22), "size": (0.52, 0.14, 0.76), "rot": (-0.18, 0, 0.15), "mat": m_white, "bevel": 0.03},
        {"kind": "box", "loc": (0.42, -0.42, 2.22), "size": (0.52, 0.14, 0.76), "rot": (-0.18, 0, -0.15), "mat": m_white, "bevel": 0.03},
        # Side hip thruster skirts
        {"kind": "box", "loc": (-0.78, 0.02, 2.38), "size": (0.22, 0.72, 0.88), "rot": (0, -0.22, 0), "mat": m_dark, "bevel": 0.03},
        {"kind": "box", "loc": (0.78, 0.02, 2.38), "size": (0.22, 0.72, 0.88), "rot": (0, 0.22, 0), "mat": m_dark, "bevel": 0.03},
        {"kind": "box", "loc": (-0.88, 0.02, 2.38), "size": (0.06, 0.52, 0.12), "mat": m_cyan, "bevel": 0.01},
        {"kind": "box", "loc": (0.88, 0.02, 2.38), "size": (0.06, 0.52, 0.12), "mat": m_cyan, "bevel": 0.01},
    ]
    pelvis = make_part_mesh("Pelvis", pelvis_parts, pivot=(0.0, 0.0, 2.65), parent=rig)

    # 2. LEGS (LegL, LegR) — separate articulated objects pivoting at hip joints!
    for side_name, sx in (("LegL", -0.52), ("LegR", 0.52)):
        leg_parts = [
            # Hip joint sphere
            {"kind": "sphere", "loc": (sx, 0, 2.52), "r": 0.24, "mat": m_gun, "smooth": True},
            # Armored thigh
            {"kind": "cyl", "loc": (sx, 0, 1.92), "r1": 0.24, "r2": 0.30, "h": 1.10, "verts": 10, "mat": m_white},
            {"kind": "box", "loc": (sx + math.copysign(0.18, sx), 0, 1.92), "size": (0.16, 0.42, 0.92), "mat": m_dark, "bevel": 0.03},
            {"kind": "box", "loc": (sx, -0.24, 1.92), "size": (0.22, 0.12, 0.75), "mat": m_mag, "bevel": 0.01},
            # Knee joint + pointed mecha knee guard
            {"kind": "cyl", "loc": (sx, 0, 1.32), "r1": 0.22, "r2": 0.22, "h": 0.44, "rot": (0, math.pi * 0.5, 0), "verts": 12, "mat": m_gun},
            {"kind": "box", "loc": (sx, -0.28, 1.38), "size": (0.34, 0.24, 0.46), "rot": (-0.25, 0, 0), "mat": m_white, "bevel": 0.03},
            {"kind": "box", "loc": (sx, -0.38, 1.42), "size": (0.14, 0.08, 0.22), "mat": m_cyan, "bevel": 0.01},
            # Heavy sculpted shin greave
            {"kind": "cyl", "loc": (sx, 0.04, 0.72), "r1": 0.32, "r2": 0.22, "h": 1.10, "verts": 10, "mat": m_dark},
            {"kind": "box", "loc": (sx, -0.22, 0.72), "size": (0.36, 0.22, 0.96), "rot": (0.08, 0, 0), "mat": m_white, "bevel": 0.04},
            {"kind": "box", "loc": (sx + math.copysign(0.24, sx), 0.04, 0.72), "size": (0.12, 0.34, 0.78), "mat": m_mag, "bevel": 0.02},
            # Heavy mechanical foot + heel stabilizer
            {"kind": "box", "loc": (sx, -0.18, 0.14), "size": (0.48, 0.82, 0.26), "mat": m_dark, "bevel": 0.04},
            {"kind": "box", "loc": (sx, -0.44, 0.12), "size": (0.44, 0.36, 0.20), "rot": (0.18, 0, 0), "mat": m_white, "bevel": 0.03},
            {"kind": "box", "loc": (sx, 0.30, 0.14), "size": (0.32, 0.26, 0.24), "mat": m_gun, "bevel": 0.03},
        ]
        leg = make_part_mesh(side_name, leg_parts, pivot=(sx, 0.0, 2.55), parent=pelvis)

    # 3. TORSO & CHEST REACTOR (pivot at waist z = 2.85)
    torso_parts = [
        # Slim articulated waist spine
        {"kind": "cyl", "loc": (0, 0, 3.12), "r1": 0.42, "r2": 0.38, "h": 0.65, "verts": 12, "mat": m_gun},
        {"kind": "box", "loc": (0, -0.34, 3.12), "size": (0.46, 0.16, 0.48), "mat": m_dark, "bevel": 0.02},
        {"kind": "box", "loc": (0, -0.42, 3.12), "size": (0.32, 0.06, 0.10), "mat": m_cyan, "bevel": 0.01},
        # Broad sculpted anime-mecha chest plate
        {"kind": "box", "loc": (0, 0.02, 3.92), "size": (1.62, 0.92, 1.12), "mat": m_dark, "bevel": 0.08},
        {"kind": "box", "loc": (0, -0.34, 3.96), "size": (1.42, 0.44, 0.92), "rot": (-0.12, 0, 0), "mat": m_white, "bevel": 0.06},
        # Glowing Chest Core "451" Reactor
        {"kind": "cyl", "loc": (0, -0.58, 3.98), "r1": 0.32, "r2": 0.28, "h": 0.14, "rot": (math.pi * 0.5, 0, 0), "verts": 6, "mat": m_gold},
        {"kind": "cyl", "loc": (0, -0.63, 3.98), "r1": 0.23, "r2": 0.23, "h": 0.10, "rot": (math.pi * 0.5, 0, 0), "verts": 6, "mat": m_mag},
        # High armored collar framing head
        {"kind": "box", "loc": (-0.42, 0.05, 4.56), "size": (0.20, 0.56, 0.44), "rot": (0, -0.22, 0), "mat": m_white, "bevel": 0.03},
        {"kind": "box", "loc": (0.42, 0.05, 4.56), "size": (0.20, 0.56, 0.44), "rot": (0, 0.22, 0), "mat": m_white, "bevel": 0.03},
        {"kind": "box", "loc": (0, 0.34, 4.56), "size": (0.86, 0.22, 0.46), "mat": m_dark, "bevel": 0.03},
        # Backpack thruster unit
        {"kind": "box", "loc": (0, 0.62, 3.98), "size": (1.16, 0.54, 1.18), "mat": m_dark, "bevel": 0.06},
        {"kind": "cyl", "loc": (-0.34, 0.78, 3.42), "r1": 0.20, "r2": 0.14, "h": 0.42, "rot": (0.25, 0, 0), "verts": 10, "mat": m_gun},
        {"kind": "cyl", "loc": (0.34, 0.78, 3.42), "r1": 0.20, "r2": 0.14, "h": 0.42, "rot": (0.25, 0, 0), "verts": 10, "mat": m_gun},
        {"kind": "cyl", "loc": (-0.34, 0.84, 3.24), "r1": 0.15, "r2": 0.15, "h": 0.10, "rot": (0.25, 0, 0), "verts": 10, "mat": m_cyan},
        {"kind": "cyl", "loc": (0.34, 0.84, 3.24), "r1": 0.15, "r2": 0.15, "h": 0.10, "rot": (0.25, 0, 0), "verts": 10, "mat": m_cyan},
    ]
    torso = make_part_mesh("Torso", torso_parts, pivot=(0.0, 0.0, 2.85), parent=pelvis)

    # 4. BACK ENERGY WINGS (WingL, WingR) — 4 fan-shaped cyber-blades per side!
    for wname, sx in (("WingL", -1.0), ("WingR", 1.0)):
        piv = (sx * 0.62, 0.66, 4.30)
        wparts = [
            {"kind": "box", "loc": (sx * 0.82, 0.76, 4.38), "size": (0.48, 0.26, 0.42), "mat": m_gun, "bevel": 0.03},
        ]
        for bi in range(4):
            ang = 0.25 + bi * 0.28
            blen = 2.65 - bi * 0.30
            cx = sx * (0.95 + math.cos(ang) * blen * 0.52)
            cz = 4.35 + math.sin(ang) * blen * 0.52 - bi * 0.22
            cy = 0.86 + bi * 0.10
            wparts.append({
                "kind": "box", "loc": (cx, cy, cz),
                "size": (blen, 0.10, 0.28),
                "rot": (0.12, -sx * ang, 0.16 * sx),
                "mat": m_dark, "bevel": 0.02
            })
            wparts.append({
                "kind": "box", "loc": (cx + sx * 0.06, cy - 0.05, cz),
                "size": (blen * 0.88, 0.05, 0.10),
                "rot": (0.12, -sx * ang, 0.16 * sx),
                "mat": m_mag if (bi % 2 == 0) else m_cyan, "bevel": 0.01
            })
        wing = make_part_mesh(wname, wparts, pivot=piv, parent=torso)

    # 5. LEFT ARM + GIANT HEXAGONAL FIREWALL ENERGY SHIELD (ArmL)
    arm_l_piv = (-1.08, 0.0, 4.28)
    arm_l_parts = [
        # Heavy Evangelion-style shoulder pauldron + vertical fin
        {"kind": "box", "loc": (-1.22, 0.0, 4.38), "size": (0.68, 0.74, 0.66), "mat": m_white, "bevel": 0.06},
        {"kind": "box", "loc": (-1.34, 0.0, 4.92), "size": (0.22, 0.56, 0.82), "rot": (0, 0.16, 0), "mat": m_dark, "bevel": 0.03},
        {"kind": "box", "loc": (-1.42, 0.0, 4.92), "size": (0.06, 0.14, 0.68), "rot": (0, 0.16, 0), "mat": m_mag, "bevel": 0.01},
        # Upper arm + forearm
        {"kind": "cyl", "loc": (-1.24, -0.06, 3.68), "r1": 0.20, "r2": 0.22, "h": 0.82, "verts": 10, "mat": m_gun},
        {"kind": "box", "loc": (-1.26, -0.34, 3.12), "size": (0.34, 0.78, 0.36), "mat": m_white, "bevel": 0.04},
        # Giant Hexagonal "FIREWALL" Shield mounted on left forearm
        {"kind": "cyl", "loc": (-1.56, -0.68, 3.15), "r1": 1.18, "r2": 1.18, "h": 0.16, "rot": (0, math.pi * 0.5, 0.22), "verts": 6, "mat": m_dark},
        {"kind": "cyl", "loc": (-1.64, -0.70, 3.15), "r1": 0.96, "r2": 0.96, "h": 0.08, "rot": (0, math.pi * 0.5, 0.22), "verts": 6, "mat": m_cyan},
        {"kind": "cyl", "loc": (-1.68, -0.71, 3.15), "r1": 0.52, "r2": 0.52, "h": 0.10, "rot": (0, math.pi * 0.5, 0.22), "verts": 6, "mat": m_mag},
    ]
    arm_l = make_part_mesh("ArmL", arm_l_parts, pivot=arm_l_piv, parent=torso)

    # 6. RIGHT ARM + MASSIVE RAILGUN "BANHAMMER-451" (ArmR)
    arm_r_piv = (1.08, 0.0, 4.28)
    arm_r_parts = [
        # Shoulder pauldron + vertical fin
        {"kind": "box", "loc": (1.22, 0.0, 4.38), "size": (0.68, 0.74, 0.66), "mat": m_white, "bevel": 0.06},
        {"kind": "box", "loc": (1.34, 0.0, 4.92), "size": (0.22, 0.56, 0.82), "rot": (0, -0.16, 0), "mat": m_dark, "bevel": 0.03},
        {"kind": "box", "loc": (1.42, 0.0, 4.92), "size": (0.06, 0.14, 0.68), "rot": (0, -0.16, 0), "mat": m_cyan, "bevel": 0.01},
        # Upper arm + armored forearm
        {"kind": "cyl", "loc": (1.24, -0.06, 3.68), "r1": 0.20, "r2": 0.22, "h": 0.82, "verts": 10, "mat": m_gun},
        {"kind": "box", "loc": (1.26, -0.34, 3.12), "size": (0.34, 0.78, 0.36), "mat": m_white, "bevel": 0.04},
        # Twin-rail Plasma Cannon "BANHAMMER-451" pointing forward (-Y)
        {"kind": "box", "loc": (1.34, -1.15, 3.18), "size": (0.48, 1.85, 0.52), "mat": m_dark, "bevel": 0.04},
        {"kind": "box", "loc": (1.34, -2.25, 3.28), "size": (0.14, 1.35, 0.14), "mat": m_gun, "bevel": 0.02},
        {"kind": "box", "loc": (1.34, -2.25, 3.06), "size": (0.14, 1.35, 0.14), "mat": m_gun, "bevel": 0.02},
        {"kind": "box", "loc": (1.34, -2.22, 3.17), "size": (0.10, 1.45, 0.10), "mat": m_mag, "bevel": 0.01},
        # Glowing accelerator coils
        {"kind": "box", "loc": (1.34, -1.78, 3.17), "size": (0.34, 0.10, 0.42), "mat": m_cyan, "bevel": 0.01},
        {"kind": "box", "loc": (1.34, -2.18, 3.17), "size": (0.30, 0.10, 0.38), "mat": m_cyan, "bevel": 0.01},
        {"kind": "box", "loc": (1.34, -2.58, 3.17), "size": (0.26, 0.10, 0.34), "mat": m_mag, "bevel": 0.01},
    ]
    arm_r = make_part_mesh("ArmR", arm_r_parts, pivot=arm_r_piv, parent=torso)

    # 7. ANIME-MECHA HEAD + VISOR + CROWN + ARTICULATED TWINTAILS (Head, HairL, HairR)
    head_piv = (0.0, 0.0, 4.78)
    head_parts = [
        {"kind": "cyl", "loc": (0, 0, 4.74), "r1": 0.22, "r2": 0.20, "h": 0.30, "verts": 10, "mat": m_gun},
        # Sculpted face/head silhouette
        {"kind": "sphere", "loc": (0, -0.02, 5.18), "r": 0.44, "scale": (0.94, 0.96, 1.04), "mat": m_skin, "smooth": True},
        # White mecha helmet + anime hair bangs
        {"kind": "sphere", "loc": (0, 0.05, 5.26), "r": 0.48, "scale": (1.02, 1.04, 1.02), "mat": m_white, "smooth": True},
        {"kind": "box", "loc": (0, -0.34, 5.42), "size": (0.72, 0.26, 0.26), "rot": (-0.25, 0, 0), "mat": m_hair, "bevel": 0.03},
        # Glowing cyber-visor & anime eyes
        {"kind": "box", "loc": (0, -0.40, 5.20), "size": (0.68, 0.16, 0.22), "mat": m_visor, "bevel": 0.02},
        {"kind": "box", "loc": (-0.17, -0.47, 5.20), "size": (0.18, 0.05, 0.09), "mat": m_mag, "bevel": 0.01},
        {"kind": "box", "loc": (0.17, -0.47, 5.20), "size": (0.18, 0.05, 0.09), "mat": m_mag, "bevel": 0.01},
        # V-fin cyber crown / RKN crest
        {"kind": "box", "loc": (-0.26, -0.38, 5.68), "size": (0.58, 0.08, 0.10), "rot": (0, -0.58, 0.18), "mat": m_gold, "bevel": 0.01},
        {"kind": "box", "loc": (0.26, -0.38, 5.68), "size": (0.58, 0.08, 0.10), "rot": (0, 0.58, -0.18), "mat": m_gold, "bevel": 0.01},
        {"kind": "ico", "loc": (0, -0.44, 5.56), "r": 0.11, "mat": m_cyan},
        # Side cyber-headphones
        {"kind": "cyl", "loc": (-0.50, 0.02, 5.22), "r1": 0.20, "r2": 0.18, "h": 0.14, "rot": (0, math.pi * 0.5, 0), "verts": 12, "mat": m_dark},
        {"kind": "cyl", "loc": (0.50, 0.02, 5.22), "r1": 0.20, "r2": 0.18, "h": 0.14, "rot": (0, math.pi * 0.5, 0), "verts": 12, "mat": m_dark},
        {"kind": "cyl", "loc": (-0.57, 0.02, 5.22), "r1": 0.13, "r2": 0.13, "h": 0.05, "rot": (0, math.pi * 0.5, 0), "verts": 12, "mat": m_mag},
        {"kind": "cyl", "loc": (0.57, 0.02, 5.22), "r1": 0.13, "r2": 0.13, "h": 0.05, "rot": (0, math.pi * 0.5, 0), "verts": 12, "mat": m_mag},
    ]
    head = make_part_mesh("Head", head_parts, pivot=head_piv, parent=torso)

    # Long Articulated Cyber-Twintails (HairL, HairR)
    for hname, sx in (("HairL", -1.0), ("HairR", 1.0)):
        hpiv = (sx * 0.56, 0.16, 5.28)
        hparts = [
            {"kind": "cyl", "loc": (sx * 0.72, 0.30, 4.72), "r1": 0.22, "r2": 0.14, "h": 1.15, "rot": (0.28, sx * 0.22, 0), "verts": 10, "mat": m_hair},
            {"kind": "cyl", "loc": (sx * 0.88, 0.52, 3.68), "r1": 0.10, "r2": 0.22, "h": 1.25, "rot": (0.18, sx * 0.12, 0), "verts": 10, "mat": m_hair},
            {"kind": "box", "loc": (sx * 0.78, 0.34, 4.35), "size": (0.08, 0.08, 1.55), "rot": (0.22, sx * 0.16, 0), "mat": m_cyan, "bevel": 0.01},
            {"kind": "cyl", "loc": (sx * 0.58, 0.18, 5.26), "r1": 0.16, "r2": 0.16, "h": 0.12, "rot": (0, math.pi * 0.5, 0), "verts": 10, "mat": m_mag},
        ]
        hair = make_part_mesh(hname, hparts, pivot=hpiv, parent=head)

    # Export full articulated hierarchy (DO NOT JOIN!)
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
    # Render dramatic 3/4 front hero view of the new articulated mecha
    bpy.ops.mesh.primitive_plane_add(size=22, location=(0, 0, 0))
    bpy.context.active_object.data.materials.append(make_mat("Floor", (0.09, 0.08, 0.12), 0.2, 0.8))

    bpy.ops.object.light_add(type='SUN', location=(6, -10, 14), rotation=(math.radians(52), 0, math.radians(28)))
    bpy.context.active_object.data.energy = 3.0
    bpy.ops.object.light_add(type='AREA', location=(-6, -6, 6), rotation=(math.radians(65), 0, math.radians(-45)))
    bpy.context.active_object.data.energy = 380
    bpy.context.active_object.data.color = (0.35, 0.90, 1.0)
    bpy.ops.object.light_add(type='AREA', location=(6, 4, 6), rotation=(math.radians(65), 0, math.radians(135)))
    bpy.context.active_object.data.energy = 420
    bpy.context.active_object.data.color = (1.0, 0.28, 0.65)

    bpy.ops.object.camera_add(location=(3.4, -9.8, 4.4), rotation=(math.radians(78), 0, math.radians(19)))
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
        bg.inputs["Color"].default_value = (0.03, 0.04, 0.07, 1.0)
    bpy.ops.render.render(write_still=True)
    print("BOSS_PREVIEW_RENDERED", PREVIEW_PNG)


if __name__ == "__main__":
    build_rkn_boss()
    render_preview()
