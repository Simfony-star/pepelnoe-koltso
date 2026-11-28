"""Inventory all .glb in assets/models via Blender (headless).

Writes art_src/inventory_raw.json. Read-only w.r.t. the project: only imports
models into a throwaway scene inside Blender; nothing in the project is saved.
Run: blender.exe --background --factory-startup --python art_src\inventory_blender.py
"""
import json
import os
import sys
import traceback

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODELS = os.path.join(ROOT, "assets", "models")
OUT = os.path.join(ROOT, "art_src", "inventory_raw.json")


def rnd(v, n=4):
    try:
        return round(float(v), n)
    except Exception:
        return None


def socket_value(node, *names):
    """Return (value, linked_image) for the first matching input socket."""
    for nm in names:
        sock = node.inputs.get(nm)
        if sock is None:
            continue
        img = None
        for link in getattr(sock, "links", []):
            src = link.from_node
            if src.type == "TEX_IMAGE" and getattr(src, "image", None):
                img = src.image.name
        val = sock.default_value
        if hasattr(val, "__len__"):
            val = [rnd(x, 5) for x in val]
        else:
            val = rnd(val, 5)
        return val, img
    return None, None


def material_info(mat):
    info = {
        "name": mat.name,
        "use_nodes": bool(mat.use_nodes),
        "base_color": None,
        "base_color_texture": None,
        "roughness": None,
        "roughness_texture": None,
        "metallic": None,
        "metallic_texture": None,
        "emission_color": None,
        "emission_strength": None,
        "emission_texture": None,
        "alpha_mode": getattr(mat, "surface_render_method", None),
        "blend_method": getattr(mat, "blend_method", None),
        "textures": [],
    }
    if not mat.use_nodes or not mat.node_tree:
        return info
    nodes = mat.node_tree.nodes
    for node in nodes:
        if node.type == "TEX_IMAGE" and getattr(node, "image", None):
            img = node.image
            w = h = None
            try:
                w, h = int(img.size[0]), int(img.size[1])
            except Exception:
                pass
            info["textures"].append(
                {"image": img.name, "width": w, "height": h,
                 "colorspace": img.colorspace_settings.name,
                 "packed": bool(img.packed_file) or bool(img.has_data)}
            )
    principled = next((n for n in nodes if n.type == "BSDF_PRINCIPLED"), None)
    if principled:
        info["base_color"], info["base_color_texture"] = socket_value(
            principled, "Base Color")
        info["roughness"], info["roughness_texture"] = socket_value(
            principled, "Roughness")
        info["metallic"], info["metallic_texture"] = socket_value(
            principled, "Metallic")
        ec, et = socket_value(principled, "Emission Color", "Emission")
        info["emission_color"], info["emission_texture"] = ec, et
        es, _ = socket_value(principled, "Emission Strength")
        info["emission_strength"] = es
    # de-duplicate texture list
    seen = set()
    uniq = []
    for t in info["textures"]:
        key = (t["image"], t["width"], t["height"])
        if key not in seen:
            seen.add(key)
            uniq.append(t)
    info["textures"] = uniq
    return info


def tree_of(objs):
    """Build a name -> {children} hierarchy for the imported objects."""
    by_name = {o.name: o for o in objs}
    roots = [o for o in objs if o.parent is None]
    out = []

    def walk(o, depth):
        node = {
            "name": o.name,
            "type": o.type,
            "depth": depth,
            "parent": o.parent.name if o.parent else None,
            "location": [rnd(x) for x in o.location],
            "rotation": [rnd(x) for x in o.rotation_euler],
            "scale": [rnd(x) for x in o.scale],
            "children": [],
        }
        if o.type == "MESH":
            me = o.data
            me.calc_loop_triangles()
            node["triangles"] = len(me.loop_triangles)
            node["vertices"] = len(me.vertices)
            node["dimensions"] = [rnd(x) for x in o.dimensions]
            node["uv_layers"] = [uv.name for uv in me.uv_layers]
            node["color_attributes"] = [
                {"name": ca.name, "domain": ca.domain, "type": ca.data_type}
                for ca in me.color_attributes
            ]
            node["materials"] = [m.name for m in me.materials if m]
            node["modifiers"] = [m.type for m in o.modifiers]
            node["parent_bone"] = o.parent_bone or None
        elif o.type == "ARMATURE":
            node["bones"] = len(o.data.bones)
            node["bone_names"] = [b.name for b in o.data.bones]
        elif o.type == "EMPTY":
            node["empty_display"] = o.empty_display_type
        node["children"] = [walk(c, depth + 1) for c in
                            sorted(by_name.values(), key=lambda x: x.name)
                            if c.parent == o]
        return node

    for r in sorted(roots, key=lambda x: x.name):
        out.append(walk(r, 0))
    return out


def world_bbox(objs):
    lo = Vector((1e18, 1e18, 1e18))
    hi = Vector((-1e18, -1e18, -1e18))
    found = False
    for o in objs:
        if o.type != "MESH":
            continue
        found = True
        for corner in o.bound_box:
            w = o.matrix_world @ Vector(corner)
            for i in range(3):
                lo[i] = min(lo[i], w[i])
                hi[i] = max(hi[i], w[i])
    if not found:
        return None
    return {
        "min": [rnd(x) for x in lo],
        "max": [rnd(x) for x in hi],
        "size": [rnd(hi[i] - lo[i]) for i in range(3)],
    }


def inspect(path):
    rec = {"file": os.path.relpath(path, ROOT).replace("\\", "/"),
           "bytes": os.path.getsize(path), "ok": False, "error": None}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    try:
        bpy.ops.import_scene.gltf(filepath=path)
    except Exception as exc:
        rec["error"] = "import failed: %s" % exc
        rec["trace"] = traceback.format_exc()[-1500:]
        return rec

    objs = list(bpy.data.objects)
    meshes = [o for o in objs if o.type == "MESH"]
    arms = [o for o in objs if o.type == "ARMATURE"]

    tri = 0
    vert = 0
    uv_any = False
    vcol_any = False
    for o in meshes:
        me = o.data
        me.calc_loop_triangles()
        tri += len(me.loop_triangles)
        vert += len(me.vertices)
        if len(me.uv_layers):
            uv_any = True
        if len(me.color_attributes):
            vcol_any = True

    mats = [material_info(m) for m in bpy.data.materials]
    imgs = []
    for img in bpy.data.images:
        if img.name in ("Render Result", "Viewer Node"):
            continue
        w = h = None
        try:
            w, h = int(img.size[0]), int(img.size[1])
        except Exception:
            pass
        imgs.append({"image": img.name, "width": w, "height": h,
                     "colorspace": img.colorspace_settings.name,
                     "packed": bool(img.packed_file),
                     "filepath": img.filepath or ""})

    actions = [a.name for a in bpy.data.actions]
    rec.update({
        "ok": True,
        "object_count": len(objs),
        "mesh_count": len(meshes),
        "armature_count": len(arms),
        "objects": tree_of(objs),
        "triangles": tri,
        "vertices": vert,
        "bbox": world_bbox(objs),
        "root_origins": [
            {"name": o.name, "location": [rnd(x) for x in o.location],
             "world_matrix_translation":
                 [rnd(x) for x in o.matrix_world.translation]}
            for o in objs if o.parent is None
        ],
        "material_count": len(mats),
        "materials": mats,
        "images": imgs,
        "has_uv": uv_any,
        "has_vertex_colors": vcol_any,
        "has_armature": bool(arms),
        "has_animations": bool(actions),
        "actions": actions,
        "collections": [c.name for c in bpy.data.collections],
    })
    return rec


def main():
    files = []
    for dirpath, _dirs, names in os.walk(MODELS):
        for n in sorted(names):
            if n.lower().endswith(".glb"):
                files.append(os.path.join(dirpath, n))
    files.sort()
    out = []
    for i, f in enumerate(files, 1):
        rel = os.path.relpath(f, ROOT).replace("\\", "/")
        print("[%d/%d] %s" % (i, len(files), rel), flush=True)
        try:
            rec = inspect(f)
        except Exception as exc:
            rec = {"file": rel, "bytes": os.path.getsize(f), "ok": False,
                   "error": "%s" % exc, "trace": traceback.format_exc()[-1500:]}
        out.append(rec)
        print("    ok=%s tris=%s" % (rec.get("ok"),
                                     rec.get("triangles")), flush=True)
    payload = {"blender_version": bpy.app.version_string,
               "models_dir": "assets/models",
               "count": len(out),
               "models": out}
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(payload, fh, ensure_ascii=False, indent=1)
    print("WROTE %s (%d models)" % (OUT, len(out)), flush=True)


main()
