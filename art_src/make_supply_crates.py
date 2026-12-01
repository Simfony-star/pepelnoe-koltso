import os
import bpy

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hex_to_rgba(h: str):
    h = h.lstrip("#")
    return (
        (int(h[0:2], 16) / 255.0) ** 2.2,
        (int(h[2:4], 16) / 255.0) ** 2.2,
        (int(h[4:6], 16) / 255.0) ** 2.2,
        1.0,
    )


def make_mat(name: str, hex_col: str, roughness: float = 0.42, metallic: float = 0.25, emit_hex: str | None = None, emit_str: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_col)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emit_hex and emit_str > 0.0 and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = hex_to_rgba(emit_hex)
        bsdf.inputs["Emission Strength"].default_value = emit_str
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_box(parts: list, name: str, loc, scale, mat, rot=(0.0, 0.0, 0.0), bevel: float = 0.015):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    if bevel > 0.0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel
        mod.segments = 1
    assign_mat(obj, mat)
    parts.append(obj)
    return obj


def export_crate(filename: str, parts: list):
    for obj in parts:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = "SupplyCrate"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if not joined.data.uv_layers:
        joined.data.uv_layers.new(name="UVMap")
    min_z = min(v.co.z for v in joined.data.vertices)
    if abs(min_z) > 1e-4:
        for v in joined.data.vertices:
            v.co.z -= min_z
        joined.data.update()
    for poly in joined.data.polygons:
        poly.use_smooth = False
    dims = joined.dimensions
    print(f"CRATE_{filename}: dims={(round(dims.x, 3), round(dims.y, 3), round(dims.z, 3))}")
    os.makedirs(OUT_DIR, exist_ok=True)
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_materials="EXPORT",
        export_apply=True,
    )


def add_cross_emblem(parts: list, center, normal_axis: str, mat_em, w: float = 0.28, thick: float = 0.095, depth: float = 0.04):
    cx, cy, cz = center
    if normal_axis == "Z":
        add_box(parts, "CrossH", (cx, cy, cz), (w, thick, depth), mat_em, bevel=0.006)
        add_box(parts, "CrossV", (cx, cy, cz), (thick, w, depth), mat_em, bevel=0.006)
    elif normal_axis == "Y":
        add_box(parts, "CrossH", (cx, cy, cz), (w, depth, thick), mat_em, bevel=0.006)
        add_box(parts, "CrossV", (cx, cy, cz), (thick, depth, w), mat_em, bevel=0.006)
    else:
        add_box(parts, "CrossH", (cx, cy, cz), (depth, w, thick), mat_em, bevel=0.006)
        add_box(parts, "CrossV", (cx, cy, cz), (depth, thick, w), mat_em, bevel=0.006)


def add_chevron_emblem(parts: list, center, normal_axis: str, mat_em):
    cx, cy, cz = center
    for idx, off in enumerate((-0.07, 0.07)):
        if normal_axis == "Z":
            add_box(parts, f"ChevL_{idx}", (cx - 0.055, cy + off, cz), (0.14, 0.048, 0.04), mat_em, rot=(0.0, 0.0, 0.55), bevel=0.004)
            add_box(parts, f"ChevR_{idx}", (cx + 0.055, cy + off, cz), (0.14, 0.048, 0.04), mat_em, rot=(0.0, 0.0, -0.55), bevel=0.004)
        elif normal_axis == "Y":
            add_box(parts, f"ChevL_{idx}", (cx - 0.055, cy, cz + off), (0.14, 0.04, 0.048), mat_em, rot=(0.0, -0.55, 0.0), bevel=0.004)
            add_box(parts, f"ChevR_{idx}", (cx + 0.055, cy, cz + off), (0.14, 0.04, 0.048), mat_em, rot=(0.0, 0.55, 0.0), bevel=0.004)
        else:
            add_box(parts, f"ChevL_{idx}", (cx, cy - 0.055, cz + off), (0.04, 0.14, 0.048), mat_em, rot=(0.55, 0.0, 0.0), bevel=0.004)
            add_box(parts, f"ChevR_{idx}", (cx, cy + 0.055, cz + off), (0.04, 0.14, 0.048), mat_em, rot=(-0.55, 0.0, 0.0), bevel=0.004)


def build_credits_crate():
    clear_scene()
    m_dark = make_mat("CrateDark", "#252b30", roughness=0.45, metallic=0.65)
    m_body = make_mat("CrateGoldBody", "#3b3428", roughness=0.42, metallic=0.45)
    m_gold = make_mat("CrateGoldTrim", "#ffd152", roughness=0.22, metallic=0.82, emit_hex="#ffbe2e", emit_str=1.2)
    parts = []
    add_box(parts, "Core", (0.0, 0.0, 0.34), (0.74, 0.74, 0.64), m_body, bevel=0.025)
    add_box(parts, "BaseRim", (0.0, 0.0, 0.06), (0.82, 0.82, 0.12), m_dark, bevel=0.015)
    add_box(parts, "TopRim", (0.0, 0.0, 0.65), (0.80, 0.80, 0.10), m_dark, bevel=0.015)
    for sx in (-0.36, 0.36):
        for sy in (-0.36, 0.36):
            add_box(parts, f"Corner_{sx}_{sy}", (sx, sy, 0.35), (0.10, 0.10, 0.66), m_gold, bevel=0.01)
    # Stacked gold ingots on top + glowing gold coin emblem bands on all 4 sides
    for bx in (-0.14, 0.14):
        add_box(parts, f"Ingot_{bx}", (bx, 0.0, 0.74), (0.20, 0.42, 0.10), m_gold, bevel=0.012)
    add_box(parts, "BandX", (0.0, 0.0, 0.35), (0.80, 0.24, 0.24), m_gold, bevel=0.01)
    add_box(parts, "BandY", (0.0, 0.0, 0.35), (0.24, 0.80, 0.24), m_gold, bevel=0.01)
    export_crate("supply_crate_credits.glb", parts)


def build_heal_crate():
    clear_scene()
    m_white = make_mat("MedWhite", "#eef4f0", roughness=0.35, metallic=0.12)
    m_frame = make_mat("MedSlate", "#2c3d36", roughness=0.45, metallic=0.55)
    m_cross = make_mat("MedEmerald", "#3ce882", roughness=0.22, metallic=0.15, emit_hex="#2be075", emit_str=1.5)
    parts = []
    add_box(parts, "MedBody", (0.0, 0.0, 0.34), (0.76, 0.76, 0.62), m_white, bevel=0.03)
    add_box(parts, "MedBase", (0.0, 0.0, 0.06), (0.82, 0.82, 0.10), m_frame, bevel=0.015)
    add_box(parts, "MedLid", (0.0, 0.0, 0.65), (0.80, 0.80, 0.10), m_white, bevel=0.025)
    for sx in (-0.37, 0.37):
        for sy in (-0.37, 0.37):
            add_box(parts, f"Trim_{sx}_{sy}", (sx, sy, 0.35), (0.08, 0.08, 0.64), m_frame, bevel=0.008)
    add_cross_emblem(parts, (0.0, 0.0, 0.71), "Z", m_cross, w=0.36, thick=0.12, depth=0.045)
    for sgn in (-1.0, 1.0):
        add_cross_emblem(parts, (0.0, sgn * 0.39, 0.34), "Y", m_cross, w=0.30, thick=0.10, depth=0.04)
        add_cross_emblem(parts, (sgn * 0.39, 0.0, 0.34), "X", m_cross, w=0.30, thick=0.10, depth=0.04)
    export_crate("supply_crate_heal.glb", parts)


def build_rank_crate():
    clear_scene()
    m_steel = make_mat("RankSteel", "#1e2e47", roughness=0.34, metallic=0.72)
    m_blue = make_mat("RankCobalt", "#2558a8", roughness=0.32, metallic=0.45)
    m_cyan = make_mat("RankCyan", "#4dd2ff", roughness=0.20, metallic=0.25, emit_hex="#33c5ff", emit_str=1.6)
    parts = []
    add_box(parts, "RankBody", (0.0, 0.0, 0.34), (0.74, 0.74, 0.62), m_blue, bevel=0.025)
    add_box(parts, "RankBase", (0.0, 0.0, 0.06), (0.82, 0.82, 0.10), m_steel, bevel=0.015)
    add_box(parts, "RankCap", (0.0, 0.0, 0.65), (0.80, 0.80, 0.10), m_steel, bevel=0.018)
    for sx in (-0.36, 0.36):
        for sy in (-0.36, 0.36):
            add_box(parts, f"Rail_{sx}_{sy}", (sx, sy, 0.35), (0.09, 0.09, 0.64), m_cyan, bevel=0.008)
    add_chevron_emblem(parts, (0.0, 0.0, 0.715), "Z", m_cyan)
    for sgn in (-1.0, 1.0):
        add_chevron_emblem(parts, (0.0, sgn * 0.385, 0.35), "Y", m_cyan)
        add_chevron_emblem(parts, (sgn * 0.385, 0.0, 0.35), "X", m_cyan)
    export_crate("supply_crate_rank.glb", parts)


if __name__ == "__main__":
    build_credits_crate()
    build_heal_crate()
    build_rank_crate()
