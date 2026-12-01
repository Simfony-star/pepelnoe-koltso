import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler

OUT_GLB = r"C:\Users\Simfony\Desktop\ms\assets\models\moscow_pigeon.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.05, roughness=0.55):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return m


def make_part_mesh(name, parts, pivot=(0, 0, 0), parent=None):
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
    mat_list = []

    def mat_idx(mat):
        if mat not in mat_list:
            mat_list.append(mat)
        return mat_list.index(mat)

    for p in parts:
        bm = bmesh.new()
        kind = p["kind"]
        if kind == "sphere":
            bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=10, radius=p["r"])
            if "scale" in p:
                bmesh.ops.scale(bm, vec=p["scale"], verts=bm.verts)
        elif kind == "cone":
            bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=10, radius1=p["r1"], radius2=p["r2"], depth=p["h"])
        elif kind == "wing":
            # Sculpted aerodynamic tapered bird wing extending along +/-X
            sx = p["side"]
            # 4 airfoil stations from shoulder to tip
            st = [
                (0.00, 0.00, 0.00, 0.085, 0.014),
                (0.08, 0.01, 0.015, 0.078, 0.012),
                (0.16, 0.03, 0.012, 0.056, 0.008),
                (0.24, 0.06, -0.005, 0.020, 0.004),
            ]
            rows = []
            for dx, dy, dz, ch, th in st:
                x = sx * dx
                rows.append([
                    bm.verts.new((x, dy - ch, dz)),
                    bm.verts.new((x, dy, dz + th)),
                    bm.verts.new((x, dy + ch * 0.85, dz)),
                    bm.verts.new((x, dy, dz - th * 0.7)),
                ])
            for i in range(len(rows) - 1):
                r0, r1 = rows[i], rows[i + 1]
                for s in range(4):
                    sn = (s + 1) % 4
                    bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            bm.faces.new(list(reversed(rows[0])))
            bm.faces.new(rows[-1])

        rot = p.get("rot", (0, 0, 0))
        if rot != (0, 0, 0):
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot, 'XYZ').to_matrix(), verts=bm.verts)
        loc = Vector(p["loc"]) - Vector((px, py, pz))
        bmesh.ops.translate(bm, vec=loc, verts=bm.verts)

        mi = mat_idx(p["mat"])
        vmap = {v.index: bm_all.verts.new(v.co) for v in bm.verts}
        for f in bm.faces:
            try:
                nf = bm_all.faces.new([vmap[v.index] for v in f.verts])
                nf.material_index = mi
                nf.smooth = True
            except ValueError:
                pass
        bm.free()

    bm_all.normal_update()
    bm_all.to_mesh(mesh)
    bm_all.free()
    for m in mat_list:
        obj.data.materials.append(m)
    return obj


def build_pigeon():
    clear_scene()
    # Authentic Moscow rock dove (сизый голубь) colors
    m_grey = make_mat("PigeonGrey", (0.58, 0.63, 0.69), 0.05, 0.62)
    m_wing = make_mat("PigeonWing", (0.72, 0.76, 0.80), 0.05, 0.58)
    m_neck = make_mat("PigeonIridescent", (0.20, 0.44, 0.36), 0.25, 0.36)
    m_dark = make_mat("PigeonTail", (0.18, 0.21, 0.26), 0.05, 0.65)
    m_beak = make_mat("PigeonBeak", (0.85, 0.62, 0.28), 0.05, 0.45)

    # Faces -Y in Blender => +Z in Godot
    root = bpy.data.objects.new("PigeonRoot", None)
    bpy.context.collection.objects.link(root)

    body_parts = [
        # Plump rounded dove torso
        {"kind": "sphere", "loc": (0, 0.0, 0.11), "r": 0.095, "scale": (0.88, 1.38, 0.84), "mat": m_grey},
        # Iridescent green-purple neck & breast
        {"kind": "sphere", "loc": (0, -0.09, 0.16), "r": 0.058, "scale": (0.90, 0.92, 1.15), "mat": m_neck},
        # Cute rounded head
        {"kind": "sphere", "loc": (0, -0.12, 0.22), "r": 0.044, "scale": (0.92, 1.05, 0.95), "mat": m_grey},
        # Small pointed beak pointing forward (-Y)
        {"kind": "cone", "loc": (0, -0.175, 0.215), "r1": 0.015, "r2": 0.002, "h": 0.042, "rot": (-math.pi * 0.5, 0, 0), "mat": m_beak},
        # Fanned dark tail feathers pointing backward (+Y)
        {"kind": "sphere", "loc": (0, 0.14, 0.10), "r": 0.075, "scale": (0.92, 1.45, 0.16), "rot": (-0.18, 0, 0), "mat": m_dark},
    ]
    body = make_part_mesh("PigeonBody", body_parts, pivot=(0, 0, 0.11), parent=root)

    # Articulated sculpted Left & Right Wings (pivot right at shoulder!)
    make_part_mesh("WingL", [{"kind": "wing", "side": -1.0, "loc": (-0.07, -0.01, 0.13), "mat": m_wing}], pivot=(-0.07, -0.01, 0.13), parent=body)
    make_part_mesh("WingR", [{"kind": "wing", "side": 1.0, "loc": (0.07, -0.01, 0.13), "mat": m_wing}], pivot=(0.07, -0.01, 0.13), parent=body)

    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format='GLB',
        use_selection=True,
        export_materials='EXPORT',
        export_yup=True,
    )
    print(f"EXPORTED {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")


if __name__ == "__main__":
    build_pigeon()
