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

SCALE = 0.036  # 160m skull -> 5.76m (matches combat_world height & test bounds)

ATLAS_HEADHAIR = {
    "face_skin":   (0.00, 0.50, 0.50, 1.00),
    "eye_optic":   (0.50, 0.50, 1.00, 1.00),
    "hair_silver": (0.00, 0.00, 0.75, 0.50),
    "lash_dark":   (0.75, 0.00, 1.00, 0.50),
}

ATLAS_ARMOR_SUB = {
    "armor_darksteel":     (0.50, 0.50, 0.75, 0.75),
    "armor_royal_blue":    (0.00, 0.25, 0.25, 0.50),
    "armor_emissive_blue": (0.25, 0.25, 0.50, 0.50),
}


def optimize_textures_and_materials():
    TMP_TEX_DIR.mkdir(parents=True, exist_ok=True)
    for img in list(bpy.data.images):
        fname = os.path.basename(bpy.path.abspath(img.filepath)) if img.filepath else img.name
        if not fname.lower().endswith(".png"):
            continue
        upgraded_src = TMP_TEX_DIR / fname
        disk_src = upgraded_src if upgraded_src.exists() else (TEX_DIR / fname)
        if not disk_src.exists():
            continue
        is_color_or_emissive = ("BaseColor" in fname) or ("Emissive" in fname)
        target_dim = 1024 if is_color_or_emissive else 512
        if img.packed_file is not None:
            img.unpack(method="REMOVE")
        cs_name = img.colorspace_settings.name
        img.filepath = str(disk_src)
        img.reload()
        img.colorspace_settings.name = cs_name
        if img.size[0] != target_dim or img.size[1] != target_dim:
            img.scale(target_dim, target_dim)
            if not upgraded_src.exists():
                img.filepath_raw = str(upgraded_src)
                img.file_format = "PNG"
                img.save()
                img.filepath = str(upgraded_src)
                img.reload()
                img.colorspace_settings.name = cs_name
        img.pack()
        print(f"OPT_TEX: {fname} -> {img.size[0]}x{img.size[1]} ({disk_src.stat().st_size // 1024} KB)")

    em_map = {
        "Mat_Char_Armor": 2.4,
        "Mat_Char_HeadHair": 2.6,
        "Mat_Char_Coat": 2.4,
        "Mat_BanHammer": 3.2,
    }
    for mat in bpy.data.materials:
        if mat.name in em_map and mat.node_tree is not None:
            for node in mat.node_tree.nodes:
                if node.type == "BSDF_PRINCIPLED" and "Emission Strength" in node.inputs:
                    node.inputs["Emission Strength"].default_value = em_map[mat.name]


def _bm_to_obj(name, bm, mats):
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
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


# ---------------------------------------------------------------------------
# Procedural Sculpting Helpers (Smooth Anime Head/Neck, Eyes, Bangs, Choker)
# ---------------------------------------------------------------------------

def _uv_map_rect(uv_rect, su, sv, margin=0.015):
    u0, v0, u1, v1 = uv_rect
    du = (u1 - u0) * (1.0 - 2.0 * margin)
    dv = (v1 - v0) * (1.0 - 2.0 * margin)
    uo = u0 + (u1 - u0) * margin
    vo = v0 + (v1 - v0) * margin
    return (uo + max(0.0, min(1.0, su)) * du, vo + max(0.0, min(1.0, sv)) * dv)


def _loft_rings(bm, rings, cap_start=True, cap_end=True):
    n = len(rings[0])
    v_rings = [[bm.verts.new(p) for p in ring] for ring in rings]
    faces = []
    for r in range(len(v_rings) - 1):
        r0, r1 = v_rings[r], v_rings[r + 1]
        for c in range(n):
            cn = (c + 1) % n
            try:
                faces.append(bm.faces.new((r0[c], r0[cn], r1[cn], r1[c])))
            except ValueError:
                pass

    def _cap(rv, rev):
        center = sum((v.co for v in rv), Vector((0.0, 0.0, 0.0))) / len(rv)
        vc = bm.verts.new(center)
        for c in range(len(rv)):
            cn = (c + 1) % len(rv)
            vs = (rv[cn], rv[c], vc) if rev else (rv[c], rv[cn], vc)
            try:
                faces.append(bm.faces.new(vs))
            except ValueError:
                pass

    if cap_start:
        _cap(v_rings[0], True)
    if cap_end:
        _cap(v_rings[-1], False)
    return faces


def _eval_catmull_rom(pts, samples_per_seg=4):
    pts = [Vector(p) for p in pts]
    if len(pts) < 2:
        return pts
    ext = [pts[0] + (pts[0] - pts[1])] + pts + [pts[-1] + (pts[-1] - pts[-2])]
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for s in range(samples_per_seg):
            t = s / samples_per_seg
            t2, t3 = t * t, t * t * t
            pos = 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
            out.append(pos)
    out.append(pts[-1])
    return out


def _add_ribbon_strand(bm, uv_layer, ctrl_pts, widths, thicknesses, uv_rect,
                       samples_per_seg=4, outward_hint=None):
    spline = _eval_catmull_rom(ctrl_pts, samples_per_seg=samples_per_seg)
    m = len(spline)

    def _interp(arr, t):
        f = t * (len(arr) - 1)
        idx = min(int(f), len(arr) - 2)
        frac = f - idx
        return arr[idx] * (1.0 - frac) + arr[idx + 1] * frac

    prof = [
        (0.0, 0.60),
        (0.65, 0.25),
        (1.0, 0.0),
        (0.55, -0.45),
        (-0.55, -0.45),
        (-1.0, 0.0),
        (-0.65, 0.25),
    ]
    n_prof = len(prof)
    v_rings = []
    for i, pos in enumerate(spline):
        t = i / max(1, m - 1)
        if i == 0:
            tan = (spline[1] - spline[0]).normalized()
        elif i == m - 1:
            tan = (spline[-1] - spline[-2]).normalized()
        else:
            tan = (spline[i + 1] - spline[i - 1]).normalized()
        hint = Vector(outward_hint) if outward_hint is not None else Vector((pos.x, pos.y, 0.0))
        if hint.length < 1e-4:
            hint = Vector((0.0, -1.0, 0.0))
        else:
            hint.normalize()
        lateral = hint.cross(tan)
        if lateral.length < 1e-4:
            lateral = Vector((1.0, 0.0, 0.0)).cross(tan)
        lateral.normalize()
        normal = tan.cross(lateral).normalized()
        w_i = max(0.06, _interp(widths, t) * 0.5)
        th_i = max(0.05, _interp(thicknesses, t) * 0.5)
        ring = [bm.verts.new(pos + lateral * (px * w_i) + normal * (py * th_i)) for px, py in prof]
        v_rings.append((ring, t))

    u0, v0, u1, v1 = uv_rect
    ua = u0 + 0.05 * (u1 - u0)
    ub = u0 + 0.95 * (u1 - u0)
    for r in range(len(v_rings) - 1):
        r0, t0 = v_rings[r]
        r1, t1 = v_rings[r + 1]
        vv0 = v1 - t0 * (v1 - v0) * 0.94 - 0.03 * (v1 - v0)
        vv1 = v1 - t1 * (v1 - v0) * 0.94 - 0.03 * (v1 - v0)
        for c in range(n_prof):
            cn = (c + 1) % n_prof
            uc0 = ua + (c / n_prof) * (ub - ua)
            uc1 = ua + ((c + 1) / n_prof) * (ub - ua)
            try:
                f = bm.faces.new((r0[c], r0[cn], r1[cn], r1[c]))
                f.loops[0][uv_layer].uv = (uc0, vv0)
                f.loops[1][uv_layer].uv = (uc1, vv0)
                f.loops[2][uv_layer].uv = (uc1, vv1)
                f.loops[3][uv_layer].uv = (uc0, vv1)
            except ValueError:
                pass

    for ring_idx, rev in ((0, True), (-1, False)):
        ring_v, tr = v_rings[ring_idx]
        vv = v1 - tr * (v1 - v0) * 0.94 - 0.03 * (v1 - v0)
        center_p = sum((v.co for v in ring_v), Vector((0, 0, 0))) / n_prof
        if not rev:
            tip_dir = (spline[-1] - spline[-2]).normalized()
            center_p = center_p + tip_dir * max(0.35, widths[-1] * 0.45)
        vc = bm.verts.new(center_p)
        for c in range(n_prof):
            cn = (c + 1) % n_prof
            verts = (ring_v[cn], ring_v[c], vc) if rev else (ring_v[c], ring_v[cn], vc)
            try:
                f = bm.faces.new(verts)
                for lp in f.loops:
                    lp[uv_layer].uv = (0.5 * (ua + ub), vv)
            except ValueError:
                pass


def build_smooth_head_face(mat_head_hair):
    """Smooth adult anime head & seamless neck without chin step, planar UVs clamped inside face_skin."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    def head_ring(z, rx, ry_f, ry_b, yc=0.2, chin_p=0.0, nose=0.0, lip=0.0, socket=0.0, n=48):
        pts = []
        for k in range(n):
            th = 2.0 * math.pi * k / n
            sx, cy = math.sin(th), math.cos(th)
            ry = ry_f if cy >= 0.0 else ry_b
            x = sx * rx * (1.0 - chin_p * max(0.0, cy) * (1.0 - abs(sx) * 0.42))
            y = yc - cy * ry
            if nose > 0.0 and cy > 0.72:
                y -= nose * math.exp(-((sx / 0.14) ** 2))
            if lip != 0.0 and cy > 0.72:
                y -= lip * math.exp(-((sx / 0.22) ** 2))
            if socket > 0.0 and cy > 0.58:
                y += socket * math.exp(-(((abs(x) - 2.95) / 1.25) ** 2))
            pts.append(Vector((x, y, z)))
        return pts

    ring_specs = [
        # (z,     rx,   ry_f, ry_b, yc,   chin,  nose, lip,  socket)
        (131.0,  4.15, 3.85, 3.95, 0.80, 0.00, 0.00,  0.00, 0.00),
        (133.5,  3.20, 3.15, 3.30, 0.70, 0.00, 0.00,  0.00, 0.00),
        (136.5,  2.95, 2.95, 3.10, 0.60, 0.00, 0.00,  0.00, 0.00),
        (138.2,  3.05, 3.40, 3.30, 0.48, 0.12, 0.00,  0.00, 0.00),
        (139.0,  2.75, 5.45, 3.80, 0.30, 0.30, 0.00,  0.00, 0.00),
        (139.8,  3.10, 6.55, 4.15, 0.20, 0.28, 0.00,  0.00, 0.00),
        (141.0,  4.35, 6.80, 4.75, 0.10, 0.20, 0.00,  0.00, 0.00),
        (142.3,  5.30, 6.95, 5.40, 0.00, 0.12, 0.00,  0.24, 0.00),
        (143.4,  5.85, 6.92, 5.95, 0.00, 0.06, 0.34, -0.04, 0.00),
        (144.4,  6.35, 6.98, 6.50, 0.00, 0.02, 0.82,  0.00, 0.00),
        (145.6,  6.80, 6.96, 7.05, 0.00, 0.00, 0.62,  0.00, 0.28),
        (147.4,  7.18, 6.92, 7.60, 0.00, 0.00, 0.36,  0.00, 0.58),
        (150.2,  7.12, 7.12, 7.85, 0.00, 0.00, 0.16,  0.00, 0.18),
        (153.0,  6.90, 7.20, 7.90, 0.00, 0.00, 0.00,  0.00, 0.00),
        (155.8,  6.40, 6.85, 7.50, 0.00, 0.00, 0.00,  0.00, 0.00),
        (158.2,  5.25, 5.75, 6.30, 0.10, 0.00, 0.00,  0.00, 0.00),
        (159.6,  3.25, 3.65, 3.95, 0.20, 0.00, 0.00,  0.00, 0.00),
        (160.2,  1.10, 1.25, 1.35, 0.20, 0.00, 0.00,  0.00, 0.00),
    ]
    rings = [head_ring(*s) for s in ring_specs]
    faces = _loft_rings(bm, rings, cap_start=True, cap_end=True)

    # Planar UV clamped strictly within [0.015, 0.985] of face_skin -> zero mip bleed into hair_silver!
    u0, v0, u1, v1 = ATLAS_HEADHAIR["face_skin"]
    orig = Vector((-9.5, 0.0, 136.5))
    for f in faces:
        for lp in f.loops:
            rel = lp.vert.co - orig
            su = max(0.015, min(0.985, rel.x / 19.0))
            sv = max(0.015, min(0.985, rel.z / 27.0))
            lp[uv_layer].uv = (u0 + su * (u1 - u0), v0 + sv * (v1 - v0))

    return _bm_to_obj("RKN_Head_Face_V2", bm, [mat_head_hair])


def build_expressive_eyes(mat_head_hair):
    """Larger sapphire-cyan anime eyes, winged arched upper lashes, crease & asymmetric brows."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    u0, v0, u1, v1 = ATLAS_HEADHAIR["eye_optic"]
    lash_rect = ATLAS_HEADHAIR["lash_dark"]

    for sign in (-1.0, 1.0):
        rows, cols = 8, 10
        eye_v = [[None for _ in range(cols)] for _ in range(rows)]
        for r in range(rows):
            vt = r / (rows - 1)
            for c in range(cols):
                ut = c / (cols - 1)
                x_e = sign * (1.25 + ut * 3.55)
                almond = math.sin(ut * math.pi) ** 0.45
                tilt_z = 0.30 * ut
                z_cur = 147.25 + tilt_z + (vt - 0.5) * (2.48 * (0.34 + 0.66 * almond))
                bulge = math.sin(ut * math.pi) * math.sin(vt * math.pi)
                y_e = -6.16 - 0.54 * bulge + 0.52 * (ut ** 2)
                eye_v[r][c] = bm.verts.new(Vector((x_e, y_e, z_cur)))

        for r in range(rows - 1):
            for c in range(cols - 1):
                if sign > 0:
                    verts = (eye_v[r][c], eye_v[r][c + 1], eye_v[r + 1][c + 1], eye_v[r + 1][c])
                    uvs = (
                        (0.10 + (c / (cols - 1)) * 0.80, 0.16 + (r / (rows - 1)) * 0.70),
                        (0.10 + ((c + 1) / (cols - 1)) * 0.80, 0.16 + (r / (rows - 1)) * 0.70),
                        (0.10 + ((c + 1) / (cols - 1)) * 0.80, 0.16 + ((r + 1) / (rows - 1)) * 0.70),
                        (0.10 + (c / (cols - 1)) * 0.80, 0.16 + ((r + 1) / (rows - 1)) * 0.70),
                    )
                else:
                    verts = (eye_v[r][c], eye_v[r + 1][c], eye_v[r + 1][c + 1], eye_v[r][c + 1])
                    uvs = (
                        (0.10 + (1.0 - c / (cols - 1)) * 0.80, 0.16 + (r / (rows - 1)) * 0.70),
                        (0.10 + (1.0 - c / (cols - 1)) * 0.80, 0.16 + ((r + 1) / (rows - 1)) * 0.70),
                        (0.10 + (1.0 - (c + 1) / (cols - 1)) * 0.80, 0.16 + ((r + 1) / (rows - 1)) * 0.70),
                        (0.10 + (1.0 - (c + 1) / (cols - 1)) * 0.80, 0.16 + (r / (rows - 1)) * 0.70),
                    )
                f = bm.faces.new(verts)
                for lp, (su, sv) in zip(f.loops, uvs):
                    lp[uv_layer].uv = (u0 + su * (u1 - u0), v0 + sv * (v1 - v0))

        # Lush sleek winged upper eyelash framing top arc
        lash_pts, lash_w, lash_t = [], [], []
        for k in range(9):
            t = k / 8.0
            xl = 1.12 + t * 3.92
            al = math.sin(min(1.0, t * 0.93) * math.pi) ** 0.45
            zl = 147.25 + 0.30 * t + 1.18 * (0.34 + 0.66 * al) + (0.28 if t > 0.82 else 0.0)
            yl = -6.32 - 0.48 * math.sin(t * math.pi) + 0.56 * (t ** 2)
            lash_pts.append(Vector((sign * xl, yl, zl)))
            lash_w.append(0.20 + 0.30 * math.sin(t * math.pi) + (0.20 if t > 0.72 else 0.0))
            lash_t.append(0.28)
        _add_ribbon_strand(bm, uv_layer, lash_pts, lash_w, lash_t, lash_rect, samples_per_seg=2,
                           outward_hint=Vector((0.0, -1.0, 0.18)))

        # Subtle double-eyelid crease arc
        crease_pts = [
            Vector((sign * 1.55, -6.52, 148.62)),
            Vector((sign * 2.85, -6.72, 149.02)),
            Vector((sign * 4.20, -6.24, 149.06)),
        ]
        _add_ribbon_strand(bm, uv_layer, crease_pts, [0.04, 0.055, 0.04], [0.08, 0.08, 0.06], lash_rect,
                           samples_per_seg=2, outward_hint=Vector((0.0, -1.0, 0.1)))

        # Tiny outer-corner lower lash accent (tight to eye rim so zero under-eye lines)
        low_pts = [
            Vector((sign * 3.75, -6.22, 146.32)),
            Vector((sign * 4.35, -5.98, 146.52)),
            Vector((sign * 4.82, -5.68, 146.92)),
        ]
        _add_ribbon_strand(bm, uv_layer, low_pts, [0.04, 0.055, 0.04], [0.09, 0.09, 0.07], lash_rect,
                           samples_per_seg=2, outward_hint=Vector((0.0, -1.0, -0.05)))

        # Expressive asymmetric confident eyebrow (character left +X raised +0.24 for playful smirk attitude!)
        brow_lift = 0.24 if sign > 0 else -0.05
        brow_pts = [
            Vector((sign * 1.15, -7.06, 149.58 + brow_lift * 0.5)),
            Vector((sign * 2.35, -6.96, 150.08 + brow_lift)),
            Vector((sign * 3.65, -6.52, 150.40 + brow_lift * 0.85)),
            Vector((sign * 4.82, -5.86, 150.28 + brow_lift * 0.3)),
        ]
        _add_ribbon_strand(bm, uv_layer, brow_pts, [0.22, 0.25, 0.19, 0.08], [0.22, 0.22, 0.18, 0.12],
                           lash_rect, samples_per_seg=2, outward_hint=Vector((0.0, -1.0, 0.1)))

    return _bm_to_obj("RKN_Eyes_V2", bm, [mat_head_hair])


def build_cyber_choker(mat_armor):
    """Sleek dark-graphite cyber-choker collar with royal blue trims & cyan data-jewel bridging neck to chest."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    def _add_collar_band(z0, z1, r_in, r_out, y_c, uv_rect, n=32):
        # Closed ring tube (outer, top, inner, bottom)
        rings = []
        for px_r, pz in ((r_in, z0), (r_out, z0 + 0.08), (r_out, z1 - 0.08), (r_in, z1)):
            ring = []
            for k in range(n):
                th = 2.0 * math.pi * k / n
                ring.append(Vector((math.sin(th) * px_r, y_c - math.cos(th) * px_r, pz)))
            rings.append(ring)
        # Re-order as axial-profile closed tube: wait _loft_rings connects ring r -> r+1 around loop;
        # we want cross-section around th! So let's loft the 4 profile corners around k!
        prof_pts = [(r_in, z0), (r_out, z0 + 0.10), (r_out, z1 - 0.10), (r_in, z1)]
        v_grid = []
        for k in range(n):
            th = 2.0 * math.pi * k / n
            sx, cy = math.sin(th), math.cos(th)
            v_grid.append([bm.verts.new(Vector((sx * pr, y_c - cy * pr, pz))) for pr, pz in prof_pts])
        for k in range(n):
            kn = (k + 1) % n
            for j in range(4):
                jn = (j + 1) % 4
                try:
                    f = bm.faces.new((v_grid[k][j], v_grid[kn][j], v_grid[kn][jn], v_grid[k][jn]))
                    su0, su1 = (k % 8) / 8.0, ((k % 8) + 1) / 8.0
                    sv0, sv1 = j / 4.0, (j + 1) / 4.0
                    f.loops[0][uv_layer].uv = _uv_map_rect(uv_rect, su0, sv0, 0.04)
                    f.loops[1][uv_layer].uv = _uv_map_rect(uv_rect, su1, sv0, 0.04)
                    f.loops[2][uv_layer].uv = _uv_map_rect(uv_rect, su1, sv1, 0.04)
                    f.loops[3][uv_layer].uv = _uv_map_rect(uv_rect, su0, sv1, 0.04)
                except ValueError:
                    pass

    # Main dark graphite choker band + royal blue top & bottom trim collars
    _add_collar_band(132.35, 135.05, 2.75, 3.55, 0.70, ATLAS_ARMOR_SUB["armor_darksteel"])
    _add_collar_band(135.00, 135.42, 2.82, 3.62, 0.68, ATLAS_ARMOR_SUB["armor_royal_blue"])
    _add_collar_band(131.95, 132.42, 2.88, 3.72, 0.72, ATLAS_ARMOR_SUB["armor_royal_blue"])

    # Glowing cyan front data-jewel clasp bar at front of choker
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    for v in verts:
        v.co.x = v.co.x * 2.15
        v.co.y = v.co.y * 0.72 - 3.62 + 0.70
        v.co.z = v.co.z * 1.15 + 133.70
    b_edges = list({e for v in verts for e in v.link_edges})
    bmesh.ops.bevel(bm, geom=b_edges, offset=0.14, offset_type="OFFSET", segments=1, affect="EDGES", clamp_overlap=True)
    jewel_faces = list({f for v in verts if v.is_valid for f in v.link_faces})
    for f in jewel_faces:
        for lp in f.loops:
            su = 0.5 + (lp.vert.co.x / 2.4) * 0.35
            sv = 0.5 + ((lp.vert.co.z - 133.70) / 1.4) * 0.35
            lp[uv_layer].uv = _uv_map_rect(ATLAS_ARMOR_SUB["armor_emissive_blue"], su, sv, 0.05)

    return _bm_to_obj("RKN_Choker", bm, [mat_armor])


def build_lush_crown_bangs_ahoge(mat_head_hair):
    """Smooth high-density silver crown dome, fuller curved layered bangs clearing both eyes, and cute ahoge."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    uv_rect = ATLAS_HEADHAIR["hair_silver"]

    # 1. Smooth volumetric crown dome (Z=152.2..160.8, 48 segs, blends smoothly into rear locks)
    dome_specs = [
        (152.0, 7.25, 5.20, 7.65, 0.20),
        (154.5, 7.25, 7.05, 7.80, 0.20),
        (156.6, 6.85, 7.30, 7.75, 0.22),
        (158.4, 5.90, 6.45, 7.05, 0.25),
        (159.8, 4.15, 4.65, 5.05, 0.28),
        (160.6, 1.80, 2.05, 2.25, 0.32),
    ]
    cap_rings = []
    for z, rx, ryf, ryb, yc in dome_specs:
        ring = []
        for k in range(48):
            th = 2.0 * math.pi * k / 48
            sx, cy = math.sin(th), math.cos(th)
            ry = ryf if cy >= 0.0 else ryb
            z_off = 1.2 * max(0.0, cy - 0.25) if z < 155.5 else 0.0
            ring.append(Vector((sx * rx, yc - cy * ry, z + z_off)))
        cap_rings.append(ring)

    cap_faces = _loft_rings(bm, cap_rings, cap_start=True, cap_end=True)
    # Cylindrical UVs over crown dome inside hair_silver (v=1 root top -> v=0 lower edge)
    u0, v0, u1, v1 = uv_rect
    pad_u = (u1 - u0) * 0.04
    pad_v = (v1 - v0) * 0.04
    for f in cap_faces:
        for lp in f.loops:
            rel = lp.vert.co - Vector((0.0, 0.2, 160.8))
            sv = max(0.0, min(1.0, 1.0 + rel.z / 9.0))
            ang = math.atan2(rel.x, -rel.y)
            su = max(0.0, min(1.0, 0.5 + ang / (2.0 * math.pi)))
            lp[uv_layer].uv = (u0 + pad_u + su * (u1 - u0 - 2 * pad_u),
                               v0 + pad_v + sv * (v1 - v0 - 2 * pad_v))

    # 2. Fuller gracefully curved overlapping anime bangs (11 tapered curved ribbons framing brows/eyes cleanly)
    bangs = [
        # Center delicate parted wisp between brows
        ([(0.2, -5.6, 159.4), (0.35, -7.65, 155.2), (0.15, -7.75, 151.6), (-0.15, -7.42, 148.2)],
         [1.45, 1.65, 1.05, 0.10], [0.75, 0.85, 0.58, 0.14]),
        # Asymmetric overlapping left-center & right-center arched forehead sweeps
        ([(1.15, -5.4, 159.3), (1.30, -7.55, 155.2), (0.88, -7.60, 151.8), (0.45, -7.30, 148.8)],
         [1.50, 1.70, 1.12, 0.10], [0.75, 0.85, 0.58, 0.14]),
        ([(-1.05, -5.4, 159.3), (-1.20, -7.55, 155.2), (-0.92, -7.60, 151.8), (-0.68, -7.28, 149.0)],
         [1.50, 1.70, 1.12, 0.10], [0.75, 0.85, 0.58, 0.14]),
        # Mid-brow layered sweeps curving naturally above outer brow arcs
        ([(2.35, -4.9, 159.1), (2.95, -7.22, 155.0), (3.55, -7.08, 152.2), (4.05, -6.58, 150.3)],
         [1.75, 1.95, 1.30, 0.12], [0.82, 0.92, 0.62, 0.16]),
        ([(-2.35, -4.9, 159.1), (-2.95, -7.22, 155.0), (-3.55, -7.08, 152.2), (-4.05, -6.58, 150.3)],
         [1.75, 1.95, 1.30, 0.12], [0.82, 0.92, 0.62, 0.16]),
        # Upper feather-layer filling gaps cleanly
        ([(1.75, -5.2, 159.2), (2.15, -7.48, 155.4), (2.40, -7.38, 152.6), (2.55, -7.08, 150.6)],
         [1.65, 1.85, 1.25, 0.12], [0.78, 0.90, 0.60, 0.15]),
        ([(-1.75, -5.2, 159.2), (-2.15, -7.48, 155.4), (-2.40, -7.38, 152.6), (-2.55, -7.08, 150.6)],
         [1.65, 1.85, 1.25, 0.12], [0.78, 0.90, 0.60, 0.15]),
        # Outer temple swoops curving past cheekbones
        ([(3.55, -4.2, 158.8), (4.85, -6.38, 154.6), (5.55, -6.12, 150.2), (5.05, -5.85, 145.4)],
         [1.75, 2.00, 1.40, 0.12], [0.85, 0.95, 0.65, 0.16]),
        ([(-3.55, -4.2, 158.8), (-4.85, -6.38, 154.6), (-5.55, -6.12, 150.2), (-5.05, -5.85, 145.4)],
         [1.75, 2.00, 1.40, 0.12], [0.85, 0.95, 0.65, 0.16]),
        # Soft side-swept inner-corner framing wisps
        ([(4.20, -3.5, 158.4), (5.65, -5.65, 153.8), (6.15, -5.35, 148.2), (5.35, -5.35, 142.4)],
         [1.85, 2.15, 1.45, 0.12], [0.88, 0.98, 0.68, 0.16]),
        ([(-4.20, -3.5, 158.4), (-5.65, -5.65, 153.8), (-6.15, -5.35, 148.2), (-5.35, -5.35, 142.4)],
         [1.85, 2.15, 1.45, 0.12], [0.88, 0.98, 0.68, 0.16]),
    ]
    for pts, ws, ts in bangs:
        _add_ribbon_strand(bm, uv_layer, pts, ws, ts, uv_rect, samples_per_seg=4,
                           outward_hint=Vector((pts[1][0] * 0.35, -1.0, 0.12)))

    # 3. Expressive lively curved Ahoge lock atop crown
    ahoge_pts = [
        Vector((0.2, -0.4, 159.8)),
        Vector((0.9, -0.8, 162.4)),
        Vector((2.3, -1.4, 164.0)),
        Vector((3.7, -1.7, 162.6)),
    ]
    _add_ribbon_strand(bm, uv_layer, ahoge_pts, [1.20, 1.15, 0.72, 0.08], [0.65, 0.60, 0.42, 0.12],
                       uv_rect, samples_per_seg=4, outward_hint=Vector((0.0, -1.0, 0.35)))

    return _bm_to_obj("RKN_Hair_Crown_V2", bm, [mat_head_hair])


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

    src = {n: bpy.data.objects[n] for n in [
        "RKN_Armor_Torso", "RKN_Armor_Legs", "RKN_Armor_Arms", "RKN_Hands",
        "RKN_Coat", "RKN_Head_Face", "RKN_Eyes", "RKN_Headgear", "RKN_Hair", "BanHammer"
    ]}

    mat_armor = bpy.data.materials["Mat_Char_Armor"]
    mat_head_hair = bpy.data.materials["Mat_Char_HeadHair"]

    # Split body source objects into connected islands
    torso_isls = extract_islands(src["RKN_Armor_Torso"])
    leg_isls = extract_islands(src["RKN_Armor_Legs"])
    arm_isls = extract_islands(src["RKN_Armor_Arms"])
    hand_isls = extract_islands(src["RKN_Hands"])
    coat_isls = extract_islands(src["RKN_Coat"])
    hair_isls = extract_islands(src["RKN_Hair"])
    hammer_obj = src["BanHammer"]

    # Rebuild smooth Head/Face/Neck, expressive Eyes, plush Bangs/Crown/Ahoge, and Cyber-Choker!
    new_head_obj = build_smooth_head_face(mat_head_hair)
    new_eyes_obj = build_expressive_eyes(mat_head_hair)
    new_crown_obj = build_lush_crown_bangs_ahoge(mat_head_hair)
    choker_obj = build_cyber_choker(mat_armor)
    headgear_obj = src["RKN_Headgear"]

    # Partition Torso vs Pelvis (bisecting crossing bodysuit island at waist z=97.5)
    pelvis_objs = []
    torso_objs = [choker_obj]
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

    # Partition Hair from source RKN_Hair:
    # Keep long flowing rear HairL / HairR + graceful cheekbone side-locks (z_min < 143.0 and y_avg <= 3.5);
    # discard old faceted scalp dome & spiky bangs in favor of new_crown_obj!
    head_hair_objs = [new_crown_obj]
    hair_l_objs = []
    hair_r_objs = []
    for it in hair_isls:
        if it["z_min"] < 134.0 and it["y_avg"] > 3.5:
            if it["x_avg"] >= 0.0:
                hair_l_objs.append(it["obj"])
            else:
                hair_r_objs.append(it["obj"])
        elif it["z_min"] < 143.0 and it["y_avg"] <= 3.5:
            head_hair_objs.append(it["obj"])
        else:
            bpy.data.objects.remove(it["obj"], do_unlink=True)

    head_objs = [new_head_obj, new_eyes_obj, headgear_obj] + head_hair_objs

    # ------------------------------------------------------------------
    # Heroic Expressive Boss Stance in 160m Space (Before Scaling)
    # ------------------------------------------------------------------
    # 1. Grounded athletic leg stance (Right planted wider, Left subtly stepped forward)
    l_hip = Vector((10.6, 0.0, 85.0))
    l_knee = Vector((12.8, 0.0, 51.5))
    r_hip = Vector((-10.6, 0.0, 85.0))
    r_knee = Vector((-12.8, 0.0, 51.5))

    m_leg_l = rot_around(l_hip, (math.radians(-4.0), math.radians(-3.5), math.radians(6.0)))
    m_shin_l = rot_around(m_leg_l @ l_knee, (math.radians(5.0), 0.0, 0.0)) @ m_leg_l
    m_leg_r = rot_around(r_hip, (math.radians(1.5), math.radians(4.5), math.radians(-6.0)))
    m_shin_r = rot_around(m_leg_r @ r_knee, (math.radians(1.0), 0.0, 0.0)) @ m_leg_r

    for o in leg_l_objs:
        transform_mesh_verts(o, m_leg_l)
    for o in shin_l_objs:
        transform_mesh_verts(o, m_shin_l)
    for o in leg_r_objs:
        transform_mesh_verts(o, m_leg_r)
    for o in shin_r_objs:
        transform_mesh_verts(o, m_shin_r)

    # Dynamic coat wing flare so blue trims & double-headed eagle frame her legs boldly
    wing_l_piv = Vector((14.0, 4.0, 97.5))
    wing_r_piv = Vector((-14.0, 4.0, 97.5))
    m_wing_l = rot_around(wing_l_piv, (math.radians(4.0), math.radians(-11.0), math.radians(-6.0)))
    m_wing_r = rot_around(wing_r_piv, (math.radians(4.0), math.radians(11.0), math.radians(6.0)))
    for o in wing_l_objs:
        transform_mesh_verts(o, m_wing_l)
    for o in wing_r_objs:
        transform_mesh_verts(o, m_wing_r)

    # 2. Subtle charismatic upper-body contrapposto around waist (0, 0, 97.5)
    waist_piv = Vector((0.0, 0.0, 97.5))
    m_torso = rot_around(waist_piv, (math.radians(-2.5), math.radians(-1.5), math.radians(5.5)))

    l_sh = m_torso @ Vector((16.4, 0.5, 128.5))
    l_el = m_torso @ Vector((31.0, 2.0, 104.5))
    r_sh = m_torso @ Vector((-16.4, 0.5, 128.5))
    r_el = m_torso @ Vector((-31.0, 2.0, 104.5))
    head_piv = m_torso @ Vector((0.0, 0.0, 136.5))
    hair_l_piv = m_torso @ Vector((4.5, 6.0, 148.0))
    hair_r_piv = m_torso @ Vector((-4.5, 6.0, 148.0))

    for o in torso_objs:
        transform_mesh_verts(o, m_torso)

    # 3. Expressive head turn back toward viewer + charming tilt + slight confident chin angle
    m_head = rot_around(head_piv, (math.radians(2.5), math.radians(4.5), math.radians(-5.5)))
    for o in head_objs:
        transform_mesh_verts(o, m_head @ m_torso)

    m_hair_l = m_head @ m_torso
    m_hair_r = m_head @ m_torso
    hair_l_piv = m_head @ hair_l_piv
    hair_r_piv = m_head @ hair_r_piv
    m_breeze_l = rot_around(hair_l_piv, (math.radians(5.0), math.radians(-5.0), 0.0))
    m_breeze_r = rot_around(hair_r_piv, (math.radians(5.0), math.radians(5.0), 0.0))
    for o in hair_l_objs:
        transform_mesh_verts(o, m_breeze_l @ m_hair_l)
    for o in hair_r_objs:
        transform_mesh_verts(o, m_breeze_r @ m_hair_r)

    # 4. Left arm (+X): confident forward-inward waist/command poise
    m_l_el = rot_around(l_el, (math.radians(-52.0), 0.0, math.radians(-18.0)))
    m_l_sh = rot_around(l_sh, (math.radians(14.0), math.radians(12.0), 0.0))
    m_l_fore = m_l_sh @ m_l_el @ m_torso
    m_l_upper = m_l_sh @ m_torso
    arm_l_objs = []
    for it in arm_isls:
        if it["x_avg"] >= 0.0:
            o = it["obj"]
            transform_mesh_verts(o, m_l_fore if it["z_min"] < 99.0 else m_l_upper)
            arm_l_objs.append(o)
    for it in hand_isls:
        if it["x_avg"] >= 0.0:
            o = it["obj"]
            transform_mesh_verts(o, m_l_fore)
            arm_l_objs.append(o)

    # 5. Right arm (-X) + Ban Hammer proudly held forward/upward
    m_r_el = rot_around(r_el, (math.radians(-64.0), 0.0, 0.0))
    m_r_sh = rot_around(r_sh, (math.radians(-6.0), math.radians(-14.0), 0.0))
    m_r_fore = m_r_sh @ m_r_el @ m_torso
    m_r_upper = m_r_sh @ m_torso
    arm_r_objs = []
    for it in arm_isls:
        if it["x_avg"] < 0.0:
            o = it["obj"]
            transform_mesh_verts(o, m_r_fore if it["z_min"] < 99.0 else m_r_upper)
            arm_r_objs.append(o)
    for it in hand_isls:
        if it["x_avg"] < 0.0:
            o = it["obj"]
            transform_mesh_verts(o, m_r_fore)
            arm_r_objs.append(o)

    posed_palm = m_r_fore @ Vector((-46.5, -0.6, 77.5))
    hm_mtx = (
        Matrix.Translation(posed_palm)
        @ Euler((math.radians(-11.0), math.radians(-20.0), math.radians(15.0)), "XYZ").to_matrix().to_4x4()
        @ Matrix.Scale(1.08, 4)
        @ Matrix.Translation(Vector((88.0, 0.0, -42.0)))
    )
    transform_mesh_verts(hammer_obj, hm_mtx)
    arm_r_objs.append(hammer_obj)

    # Remove replaced/discarded source objects
    for rem_k in (
        "RKN_Armor_Torso", "RKN_Armor_Legs", "RKN_Armor_Arms", "RKN_Hands",
        "RKN_Coat", "RKN_Hair", "RKN_Head_Face", "RKN_Eyes"
    ):
        if rem_k in src and src[rem_k].name in bpy.data.objects:
            bpy.data.objects.remove(src[rem_k], do_unlink=True)

    # Ground exact lowest boot vertex onto Z = 0.000 after leg posing
    all_parts = (
        pelvis_objs + leg_l_objs + shin_l_objs + leg_r_objs + shin_r_objs +
        wing_l_objs + wing_r_objs + torso_objs + arm_l_objs + arm_r_objs +
        head_objs + hair_l_objs + hair_r_objs
    )
    min_boot_z = min(
        v.co.z for o in (shin_l_objs + shin_r_objs) for v in o.data.vertices
    )
    z_ground = -min_boot_z
    if abs(z_ground) > 1e-4:
        gm = Matrix.Translation(Vector((0.0, 0.0, z_ground)))
        for o in all_parts:
            transform_mesh_verts(o, gm)
        l_knee.z += z_ground
        r_knee.z += z_ground
        wing_l_piv.z += z_ground
        wing_r_piv.z += z_ground
        waist_piv.z += z_ground
        l_sh.z += z_ground
        r_sh.z += z_ground
        head_piv.z += z_ground
        hair_l_piv.z += z_ground
        hair_r_piv.z += z_ground

    # Build 13-node Godot boss hierarchy under BossRig
    rig = bpy.data.objects.new("BossRig", None)
    bpy.context.collection.objects.link(rig)

    def p_scaled(pt):
        return (pt[0] * SCALE, pt[1] * SCALE, pt[2] * SCALE)

    pelvis = join_and_pivot("Pelvis", pelvis_objs, p_scaled((0.0, 0.0, 85.0 + z_ground)), rig)
    leg_l = join_and_pivot("LegL", leg_l_objs, p_scaled((10.6, 0.0, 85.0 + z_ground)), pelvis)
    join_and_pivot("ShinL", shin_l_objs, p_scaled(m_leg_l @ l_knee), leg_l)
    leg_r = join_and_pivot("LegR", leg_r_objs, p_scaled((-10.6, 0.0, 85.0 + z_ground)), pelvis)
    join_and_pivot("ShinR", shin_r_objs, p_scaled(m_leg_r @ r_knee), leg_r)
    join_and_pivot("WingL", wing_l_objs, p_scaled(wing_l_piv), pelvis)
    join_and_pivot("WingR", wing_r_objs, p_scaled(wing_r_piv), pelvis)

    torso = join_and_pivot("Torso", torso_objs, p_scaled(waist_piv), pelvis)
    join_and_pivot("ArmL", arm_l_objs, p_scaled(l_sh), torso)
    join_and_pivot("ArmR", arm_r_objs, p_scaled(r_sh), torso)

    head = join_and_pivot("Head", head_objs, p_scaled(head_piv), torso)
    join_and_pivot("HairL", hair_l_objs, p_scaled(hair_l_piv), head)
    join_and_pivot("HairR", hair_r_objs, p_scaled(hair_r_piv), head)

    bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)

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
    bg.inputs["Color"].default_value = (0.07, 0.09, 0.14, 1.0)
    bg.inputs["Strength"].default_value = 1.25
    scene.world = world

    for lspec in (
        ("KEY", "SUN", (4.0, -8.0, 10.0), (0.72, 0.25, -0.40), 3.6),
        ("FILL", "AREA", (-5.0, -6.0, 5.0), (1.05, 0.0, -0.70), 240.0),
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
    out_dir = os.path.dirname(out_png)
    os.makedirs(out_dir, exist_ok=True)
    for vname, loc in views:
        cam_o.location = loc
        cam_o.rotation_euler = (target - loc).to_track_quat("-Z", "Y").to_euler()
        vp = os.path.join(out_dir, f"_boss_v3_{vname}.png")
        scene.render.filepath = vp
        bpy.ops.render.render(write_still=True)
        tmp_imgs.append(vp)

    # Dedicated close-up head/face/choker portrait
    head_target = Vector((0.0, 0.0, 5.28))
    head_loc = Vector((0.0, -2.55, 5.38))
    cam_o.location = head_loc
    cam_o.rotation_euler = (head_target - head_loc).to_track_quat("-Z", "Y").to_euler()
    head_png = os.path.join(out_dir, "rkn_v3_head.png")
    scene.render.filepath = head_png
    bpy.ops.render.render(write_still=True)
    print("RENDERED_RKN_HEAD_CLOSEUP:", head_png)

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
    print("RENDERED_RKN_BOSS_V3_SHEET:", out_png)


if __name__ == "__main__":
    build_boss()
