"""Build bespoke Blender 5.3 GLB assets for Mission Z3 (Moscow-City & Bagration Bridge):
1. city_evolution_tower.glb  - Iconic DNA-twisted Evolution Tower (sapphire glass + spiraling white ribs)
2. city_federation_tower.glb - Iconic Twin-Sail Federation Towers (East + West curved glass towers on podium)
3. city_mercury_tower.glb    - Stepped copper-gold Mercury City Tower (warm metallic contrast + media crown)
4. city_bagration_bridge.glb - Glazed arched steel Bagration Sky-Bridge w/ open skylight for RTS visibility
5. city_datacenter_node.glb  - High-tech modular Data Center capture node w/ glowing cyan blade racks

Each GLB merges all sub-meshes into ONE single multi-material Mesh object (required by DistrictArt.place_glb).
Origin sits at world floor Z=0 (Bagration piers dip to Z=-1.20 below its deck surface at Z=+0.04).
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"
PREVIEW_PNG = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch\moscow_city_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba, metallic: float = 0.35, roughness: float = 0.42, emission=None, em_strength: float = 2.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = em_strength
    return mat


def link_mesh(name: str, bm: bmesh.types.BMesh, mat, smooth: bool = False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = smooth
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    return obj


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0), smooth: bool = False):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = smooth
    parts.append(obj)
    return obj


def add_cyl(parts: list, name: str, loc, r1: float, r2: float, depth: float, mat, rot=(0.0, 0.0, 0.0), segs: int = 16, smooth: bool = True):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = smooth
    parts.append(obj)
    return obj


def add_beam(parts: list, name: str, p0, p1, w: float, d: float, mat):
    v0 = Vector(p0)
    v1 = Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-4:
        return None
    mid = (v0 + v1) * 0.5
    q = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=mid)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (w, d, length)
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = q
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    parts.append(obj)
    return obj


def add_lofted_rings(parts: list, name: str, rings_pts: list, mat, smooth: bool = False):
    """Loft a closed tube with bottom & top caps from a list of 2D+z rings."""
    bm = bmesh.new()
    bm_rings = []
    for ring in rings_pts:
        bm_rings.append([bm.verts.new(p) for p in ring])
    n = len(bm_rings[0])
    for ri in range(len(bm_rings) - 1):
        r0 = bm_rings[ri]
        r1 = bm_rings[ri + 1]
        for vi in range(n):
            vj = (vi + 1) % n
            bm.faces.new([r0[vi], r0[vj], r1[vj], r1[vi]])
    bm.faces.new(bm_rings[0][::-1])
    bm.faces.new(bm_rings[-1])
    obj = link_mesh(name, bm, mat, smooth=smooth)
    parts.append(obj)
    return obj


def export_single_mesh(parts: list, filename: str, anchor_min_z: bool = True):
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    zs = [v.co.z for v in obj.data.vertices]
    if anchor_min_z:
        min_z = min(zs)
        if abs(min_z) > 1e-4:
            for v in obj.data.vertices:
                v.co.z -= min_z
            obj.data.update()
    zs2 = [v.co.z for v in obj.data.vertices]
    xs2 = [v.co.x for v in obj.data.vertices]
    ys2 = [v.co.y for v in obj.data.vertices]
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
    )
    print(
        f"CITY_GLB_OK {filename} verts={len(obj.data.vertices)} "
        f"x=[{min(xs2):.2f},{max(xs2):.2f}] y=[{min(ys2):.2f},{max(ys2):.2f}] z=[{min(zs2):.2f},{max(zs2):.2f}] "
        f"size={os.path.getsize(path)}"
    )
    return obj


# ==============================================================================
# 1. EVOLUTION TOWER (DNA-twisted skyscraper)
# ==============================================================================
def build_evolution_tower():
    clear_scene()
    parts = []
    granite = make_mat("EvoGranite", (0.14, 0.17, 0.22, 1.0), metallic=0.25, roughness=0.52)
    steel_white = make_mat("EvoRibWhite", (0.86, 0.90, 0.95, 1.0), metallic=0.65, roughness=0.24)
    glass_blue = make_mat("EvoGlassBlue", (0.12, 0.36, 0.62, 1.0), metallic=0.82, roughness=0.10)
    glow_cyan = make_mat("EvoGlowCyan", (0.28, 0.92, 1.00, 1.0), metallic=0.10, roughness=0.18, emission=(0.28, 0.92, 1.00), em_strength=2.2)
    glow_warm = make_mat("EvoGlowWarm", (1.00, 0.88, 0.64, 1.0), metallic=0.05, roughness=0.22, emission=(1.00, 0.86, 0.58), em_strength=1.5)

    # Stepped plaza podium (6.4 x 6.4 x 1.05 m)
    add_box(parts, "EvoPlinth", (0.0, 0.0, 0.25), (6.40, 6.40, 0.50), granite)
    add_box(parts, "EvoPodium", (0.0, 0.0, 0.78), (5.50, 5.50, 0.56), granite)
    add_box(parts, "EvoPodGlow", (0.0, 0.0, 1.07), (5.58, 5.58, 0.08), glow_cyan)

    # 22-slice twistingchamfered square core (Z = 1.08 .. 14.30 m, total 140 deg twist)
    def chamfer_sq(hw: float, ch: float, ang: float, z: float):
        base_pts = [
            (hw, -hw + ch), (hw, hw - ch),
            (hw - ch, hw), (-hw + ch, hw),
            (-hw, hw - ch), (-hw, -hw + ch),
            (-hw + ch, -hw), (hw - ch, -hw),
        ]
        c, s = math.cos(ang), math.sin(ang)
        return [(x * c - y * s, x * s + y * c, z) for (x, y) in base_pts]

    slices = 22
    z0, z1 = 1.08, 14.20
    rings = []
    for si in range(slices + 1):
        t = si / slices
        ang = math.radians(142.0) * t
        hw = 2.02 - 0.14 * t
        rings.append(chamfer_sq(hw, 0.34, ang, z0 + (z1 - z0) * t))
    add_lofted_rings(parts, "EvoGlassCore", rings, glass_blue, smooth=False)

    # Horizontal illuminated floor bands twisting with the facade
    for fi in range(1, 20):
        t = fi / 20.0
        ang = math.radians(142.0) * t
        hw = (2.02 - 0.14 * t) + 0.055
        zf = z0 + (z1 - z0) * t
        ring_mat = glow_cyan if (fi % 3 == 0) else glow_warm
        band_rings = [chamfer_sq(hw, 0.33, ang, zf - 0.05), chamfer_sq(hw, 0.33, ang, zf + 0.05)]
        add_lofted_rings(parts, f"EvoBand_{fi}", band_rings, ring_mat)

    # 4 iconic white helical corner ribbons wrapping outside the glass
    corner_angles = [math.radians(45 + 90 * ci) for ci in range(4)]
    for ci, ca0 in enumerate(corner_angles):
        prev_pt = None
        for si in range(slices + 1):
            t = si / slices
            ang = ca0 + math.radians(142.0) * t
            r = (2.02 - 0.14 * t) * 1.30
            pt = (r * math.cos(ang), r * math.sin(ang), z0 + (z1 - z0) * t)
            if prev_pt is not None:
                add_beam(parts, f"EvoRib_{ci}_{si}", prev_pt, pt, 0.24, 0.24, steel_white)
            prev_pt = pt

    # Twisted crown arches + spire beacon
    crown_ang = math.radians(142.0)
    top_hw = 1.88
    add_box(parts, "EvoCrownCap", (0.0, 0.0, z1 + 0.24), (3.8, 3.8, 0.44), granite, rot=(0.0, 0.0, crown_ang))
    for ai in range(2):
        rot_z = crown_ang + ai * (math.pi * 0.5)
        cx = math.cos(rot_z)
        cy = math.sin(rot_z)
        p_a = (-top_hw * cx * 1.1, -top_hw * cy * 1.1, z1 + 0.3)
        p_top = (0.0, 0.0, z1 + 1.35)
        p_b = (top_hw * cx * 1.1, top_hw * cy * 1.1, z1 + 0.3)
        add_beam(parts, f"EvoArchL_{ai}", p_a, p_top, 0.26, 0.26, steel_white)
        add_beam(parts, f"EvoArchR_{ai}", p_top, p_b, 0.26, 0.26, steel_white)
    add_cyl(parts, "EvoBeacon", (0.0, 0.0, z1 + 1.48), 0.16, 0.04, 0.72, glow_cyan, segs=12)

    return export_single_mesh(parts, "city_evolution_tower.glb", anchor_min_z=True)


# ==============================================================================
# 2. FEDERATION TOWER (Twin curved-sail towers East & West on podium)
# ==============================================================================
def build_federation_tower():
    clear_scene()
    parts = []
    granite = make_mat("FedGranite", (0.14, 0.17, 0.21, 1.0), metallic=0.30, roughness=0.46)
    steel = make_mat("FedSteel", (0.54, 0.62, 0.72, 1.0), metallic=0.78, roughness=0.28)
    glass_sky = make_mat("FedGlass", (0.16, 0.46, 0.72, 1.0), metallic=0.84, roughness=0.09)
    glow_cyan = make_mat("FedCyan", (0.28, 0.94, 1.00, 1.0), metallic=0.10, roughness=0.18, emission=(0.28, 0.94, 1.00), em_strength=2.3)
    glow_warm = make_mat("FedWarm", (1.00, 0.90, 0.70, 1.0), metallic=0.05, roughness=0.22, emission=(1.00, 0.88, 0.65), em_strength=1.5)

    # Grand shared podium (6.6 x 6.0 x 1.35 m)
    add_box(parts, "FedBase", (0.0, 0.0, 0.36), (6.60, 6.00, 0.72), granite)
    add_box(parts, "FedUpperPod", (0.0, 0.0, 1.02), (6.00, 5.40, 0.62), granite)
    add_box(parts, "FedAtriumGlow", (0.0, -2.74, 0.72), (3.80, 0.10, 0.65), glow_cyan)
    add_box(parts, "FedPodTrim", (0.0, 0.0, 1.34), (6.08, 5.48, 0.07), glow_cyan)

    def make_sail_ring(cx: float, cy: float, rx: float, ry: float, z: float, flip_x: float, n_pts: int = 12):
        # Asymmetric lens/sail cross-section facing across the central gap
        pts = []
        for i in range(n_pts):
            th = (i / n_pts) * math.tau
            lx = math.cos(th) * rx
            ly = math.sin(th) * ry
            # Flatten inner face near x=0 so twin towers form dramatic opposing sails
            if lx * flip_x < 0.0:
                lx *= 0.45
            pts.append((cx + lx, cy + ly, z))
        return pts

    def add_sail_tower(tag: str, cx: float, flip_x: float, z_top: float, n_floors: int):
        z0 = 1.32
        r0 = make_sail_ring(cx, 0.0, 1.36, 2.15, z0, flip_x)
        r1 = make_sail_ring(cx * 0.95, 0.0, 1.12, 1.78, z_top, flip_x)
        add_lofted_rings(parts, f"{tag}_Body", [r0, r1], glass_sky, smooth=True)

        # Horizontal structural & glowing office rings
        for fi in range(1, n_floors):
            t = fi / n_floors
            zf = z0 + (z_top - z0) * t
            sc = 1.0 - 0.175 * t
            band_mat = glow_cyan if (fi % 4 == 0) else (glow_warm if (fi % 2 == 0) else steel)
            br0 = make_sail_ring(cx * (1.0 - 0.05 * t), 0.0, 1.39 * sc, 2.18 * sc, zf - 0.045, flip_x)
            br1 = make_sail_ring(cx * (1.0 - 0.05 * t), 0.0, 1.39 * sc, 2.18 * sc, zf + 0.045, flip_x)
            add_lofted_rings(parts, f"{tag}_Band_{fi}", [br0, br1], band_mat, smooth=True)

        # Sloped roof cap + luminous crown + spire
        c0 = make_sail_ring(cx * 0.95, 0.0, 1.15, 1.82, z_top, flip_x)
        c1 = make_sail_ring(cx * 0.94, 0.0, 1.06, 1.66, z_top + 0.36, flip_x)
        add_lofted_rings(parts, f"{tag}_Crown", [c0, c1], steel)
        g0 = make_sail_ring(cx * 0.95, 0.0, 1.17, 1.84, z_top + 0.12, flip_x)
        g1 = make_sail_ring(cx * 0.95, 0.0, 1.17, 1.84, z_top + 0.24, flip_x)
        add_lofted_rings(parts, f"{tag}_CrownGlow", [g0, g1], glow_cyan)
        add_cyl(parts, f"{tag}_Spire", (cx * 0.94, 0.0, z_top + 1.05), 0.10, 0.025, 1.40, steel, segs=10)
        add_cyl(parts, f"{tag}_Beacon", (cx * 0.94, 0.0, z_top + 1.80), 0.11, 0.04, 0.24, glow_cyan, segs=10)

    # East (Vostok) taller 16.4m + West (Zapad) 12.8m
    add_sail_tower("FedEast", 1.48, 1.0, 15.2, 22)
    add_sail_tower("FedWest", -1.48, -1.0, 12.0, 17)
    # Sky-bridge linking twin towers at mid-height
    add_box(parts, "FedSkyLink", (0.0, 0.0, 7.20), (2.20, 1.10, 0.65), steel)
    add_box(parts, "FedSkyLinkGlow", (0.0, 0.0, 7.20), (2.22, 1.14, 0.14), glow_cyan)

    return export_single_mesh(parts, "city_federation_tower.glb", anchor_min_z=True)


# ==============================================================================
# 3. MERCURY CITY TOWER (Stepped copper-gold skyscraper)
# ==============================================================================
def build_mercury_tower():
    clear_scene()
    parts = []
    basalt = make_mat("MercBasalt", (0.14, 0.12, 0.13, 1.0), metallic=0.28, roughness=0.48)
    bronze = make_mat("MercBronze", (0.36, 0.24, 0.16, 1.0), metallic=0.78, roughness=0.30)
    copper_glass = make_mat("MercCopperGlass", (0.78, 0.44, 0.20, 1.0), metallic=0.84, roughness=0.14)
    glow_gold = make_mat("MercGlowGold", (1.00, 0.74, 0.26, 1.0), metallic=0.15, roughness=0.20, emission=(1.00, 0.72, 0.22), em_strength=2.3)

    # Dark basalt base podium (6.4 x 6.4 x 1.1 m)
    add_box(parts, "MercPlinth", (0.0, 0.0, 0.30), (6.40, 6.40, 0.60), basalt)
    add_box(parts, "MercPodium", (0.0, 0.0, 0.85), (5.40, 5.40, 0.52), basalt)
    add_box(parts, "MercPodRim", (0.0, 0.0, 1.13), (5.48, 5.48, 0.08), glow_gold)

    # 3 stepped sculptural copper tiers (classic Mercury setback silhouette)
    tiers = [
        (1.15, 6.40, (0.0, 0.0), (4.60, 4.40)),
        (6.40, 10.60, (0.22, -0.10), (3.85, 3.70)),
        (10.60, 14.50, (0.45, -0.22), (2.95, 2.85)),
    ]
    for ti, (z0, z1, (cx, cy), (wx, wy)) in enumerate(tiers):
        h = z1 - z0
        zc = (z0 + z1) * 0.5
        add_box(parts, f"MercTier_{ti}", (cx, cy, zc), (wx, wy, h), copper_glass)
        # Vertical bronze structural corner ribs & center mullions
        for sx in (-1.0, 0.0, 1.0):
            for sy in (-1.0, 1.0):
                if abs(sx) + abs(sy) < 0.5:
                    continue
                add_box(parts, f"MercRib_{ti}_{sx}_{sy}", (cx + sx * wx * 0.49, cy + sy * wy * 0.49, zc), (0.20, 0.20, h + 0.04), bronze)
        # Stepped horizontal light bands
        n_bands = max(2, int(h // 1.3))
        for bi in range(1, n_bands + 1):
            zb = z0 + (h * bi) / (n_bands + 1)
            add_box(parts, f"MercBand_{ti}_{bi}", (cx, cy, zb), (wx + 0.08, wy + 0.08, 0.11), glow_gold if bi % 2 == 0 else bronze)
        # Setback roof ledge
        add_box(parts, f"MercCap_{ti}", (cx, cy, z1 + 0.06), (wx + 0.16, wy + 0.16, 0.14), bronze)

    # Signature luminous golden media crown + dual masts
    add_box(parts, "MercMediaBand", (0.45, -0.22, 13.65), (3.08, 2.98, 0.85), glow_gold)
    add_cyl(parts, "MercMast1", (0.65, -0.35, 15.20), 0.10, 0.03, 1.35, bronze, segs=10)
    add_cyl(parts, "MercBeacon1", (0.65, -0.35, 15.95), 0.11, 0.04, 0.22, glow_gold, segs=10)

    return export_single_mesh(parts, "city_mercury_tower.glb", anchor_min_z=True)


# ==============================================================================
# 4. BAGRATION BRIDGE (Glazed arched steel bridge w/ clear top skylight)
#    Deck top at Z = +0.04, piers dip to Z = -1.20. Spans X=+-5.8, Y=+-6.8.
# ==============================================================================
def build_bagration_bridge():
    clear_scene()
    parts = []
    asphalt = make_mat("BagAsphalt", (0.17, 0.20, 0.25, 1.0), metallic=0.10, roughness=0.76)
    concrete = make_mat("BagConcrete", (0.44, 0.48, 0.54, 1.0), metallic=0.12, roughness=0.68)
    steel = make_mat("BagSteel", (0.58, 0.65, 0.74, 1.0), metallic=0.80, roughness=0.28)
    dark_steel = make_mat("BagDarkSteel", (0.20, 0.24, 0.29, 1.0), metallic=0.68, roughness=0.40)
    glass_canopy = make_mat("BagGlass", (0.36, 0.78, 0.96, 1.0), metallic=0.65, roughness=0.12)
    glow_cyan = make_mat("BagCyan", (0.28, 0.92, 1.00, 1.0), metallic=0.05, roughness=0.20, emission=(0.28, 0.92, 1.00), em_strength=2.2)
    glow_warm = make_mat("BagWarm", (1.00, 0.86, 0.56, 1.0), metallic=0.05, roughness=0.22, emission=(1.00, 0.84, 0.50), em_strength=1.9)

    # 1. Main bridge deck & structural underside (top roadway at Z = 0.04)
    add_box(parts, "BagDeckUnder", (0.0, 0.0, -0.22), (11.60, 13.60, 0.44), dark_steel)
    add_box(parts, "BagRoadway", (0.0, 0.0, -0.02), (9.20, 13.60, 0.12), asphalt)
    # Raised pedestrian curbs/walkways flanking roadway
    for sx in (-1.0, 1.0):
        add_box(parts, f"BagWalk_{sx}", (sx * 5.05, 0.0, 0.06), (1.45, 13.60, 0.20), concrete)
        add_box(parts, f"BagCurbGlow_{sx}", (sx * 4.38, 0.0, 0.17), (0.10, 13.40, 0.05), glow_cyan)

    # 2. River piers dipping below canal water plane (-0.78) to riverbed (-1.20)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_box(parts, f"BagPier_{sx}_{sy}", (sx * 5.45, sy * 2.85, -0.58), (0.95, 1.75, 1.24), concrete)
            add_box(parts, f"BagPierCap_{sx}_{sy}", (sx * 5.45, sy * 2.85, -0.04), (1.10, 1.95, 0.22), dark_steel)

    # 3. Glazed lateral gallery walls + lower steel waist rails
    for sx in (-1.0, 1.0):
        wx = sx * 5.65
        add_box(parts, f"BagWaist_{sx}", (wx, 0.0, 0.55), (0.36, 13.20, 0.86), concrete)
        add_box(parts, f"BagSideGlass_{sx}", (wx, 0.0, 2.38), (0.12, 12.80, 2.80), glass_canopy)
        add_box(parts, f"BagEaveBeam_{sx}", (wx, 0.0, 3.85), (0.38, 13.40, 0.30), steel)
        add_box(parts, f"BagOuterGlow_{sx}", (sx * 5.86, 0.0, 0.92), (0.08, 13.20, 0.10), glow_cyan)
        add_box(parts, f"BagInnerWarm_{sx}", (sx * 5.38, 0.0, 3.68), (0.10, 12.60, 0.12), glow_warm)

    # 4. 7 sweeping overhead arched ribs + open central skylight (-2.75 .. +2.75 open so RTS units show!)
    arch_ys = [-5.8, -3.86, -1.93, 0.0, 1.93, 3.86, 5.8]
    # Parabolic arch profile: at x = +-5.65 -> z = 3.85; at x = 0 -> z = 5.35
    def arch_z(x: float) -> float:
        t = abs(x) / 5.65
        return 5.35 - 1.50 * (t * t)

    xs_arch = [-5.65, -4.30, -2.95, -1.50, 0.0, 1.50, 2.95, 4.30, 5.65]
    for ai, ay in enumerate(arch_ys):
        is_portal = ai in (0, len(arch_ys) - 1)
        thick_y = 0.42 if is_portal else 0.24
        thick_z = 0.36 if is_portal else 0.24
        # Vertical side posts supporting each arch
        for sx in (-1.0, 1.0):
            add_box(parts, f"BagPost_{ai}_{sx}", (sx * 5.65, ay, 2.02), (0.36, thick_y, 3.72), steel if is_portal else dark_steel)
        # Curved segmented arch rib
        for xi in range(len(xs_arch) - 1):
            x0, x1 = xs_arch[xi], xs_arch[xi + 1]
            add_beam(parts, f"BagArch_{ai}_{xi}", (x0, ay, arch_z(x0)), (x1, ay, arch_z(x1)), thick_z, thick_y, steel)
        if is_portal:
            # Portal crown beacon sign beam
            add_box(parts, f"BagPortalGlow_{ai}", (0.0, ay, 5.48), (4.60, 0.22, 0.14), glow_cyan)

    # Side glass canopy wings over pedestrian walkways ONLY (leaves X=-2.95..+2.95 central skylight open!)
    for sx in (-1.0, 1.0):
        x_in = sx * 2.95
        x_out = sx * 5.65
        xm = (x_in + x_out) * 0.5
        zm = (arch_z(x_in) + arch_z(x_out)) * 0.5
        span_w = math.hypot(x_out - x_in, arch_z(x_out) - arch_z(x_in))
        tilt = math.atan2(arch_z(x_out) - arch_z(x_in), x_out - x_in)
        add_box(parts, f"BagWingGlass_{sx}", (xm, 0.0, zm - 0.06), (span_w, 12.60, 0.08), glass_canopy, rot=(0.0, -tilt, 0.0))
        # Longitudinal roof purlins framing skylight opening
        add_box(parts, f"BagSkylightTrim_{sx}", (x_in, 0.0, arch_z(x_in) + 0.04), (0.24, 12.40, 0.22), steel)
        add_box(parts, f"BagSkylightGlow_{sx}", (x_in, 0.0, arch_z(x_in) + 0.18), (0.10, 12.20, 0.08), glow_cyan)

    return export_single_mesh(parts, "city_bagration_bridge.glb", anchor_min_z=False)


# ==============================================================================
# 5. DATA CENTER CAPTURE NODE (Fits 1x1 cell 2.4 x 2.4 m)
# ==============================================================================
def build_datacenter_node():
    clear_scene()
    parts = []
    titanium = make_mat("DC_Titanium", (0.13, 0.17, 0.22, 1.0), metallic=0.68, roughness=0.36)
    rack_dark = make_mat("DC_Rack", (0.07, 0.09, 0.12, 1.0), metallic=0.55, roughness=0.45)
    steel_fin = make_mat("DC_Fin", (0.50, 0.58, 0.68, 1.0), metallic=0.82, roughness=0.25)
    glass_tint = make_mat("DC_Glass", (0.18, 0.55, 0.78, 1.0), metallic=0.75, roughness=0.14)
    glow_cyan = make_mat("DC_CyanLED", (0.22, 0.94, 1.00, 1.0), metallic=0.05, roughness=0.18, emission=(0.22, 0.94, 1.00), em_strength=2.8)
    glow_blue = make_mat("DC_IceLED", (0.45, 0.76, 1.00, 1.0), metallic=0.05, roughness=0.20, emission=(0.45, 0.76, 1.00), em_strength=2.2)

    # Stepped base plinth (2.06 x 2.06 x 0.28 m)
    add_box(parts, "DC_BasePlinth", (0.0, 0.0, 0.14), (2.06, 2.06, 0.28), titanium)
    add_box(parts, "DC_BaseGlow", (0.0, 0.0, 0.29), (2.00, 2.00, 0.06), glow_cyan)

    # Central server core cube + 4 recessed LED server racks
    add_box(parts, "DC_Core", (0.0, 0.0, 1.28), (1.36, 1.36, 1.94), rack_dark)
    add_box(parts, "DC_Shell", (0.0, 0.0, 1.28), (1.56, 1.56, 1.84), glass_tint)

    # Glowing vertical LED blade strips on all 4 faces
    for side_ang in (0.0, math.pi * 0.5, math.pi, 1.5 * math.pi):
        ca, sa = math.cos(side_ang), math.sin(side_ang)
        for bx in (-0.38, 0.0, 0.38):
            lx = bx * ca - 0.80 * sa
            ly = bx * sa + 0.80 * ca
            for bi, bz in enumerate((0.68, 1.05, 1.42, 1.79)):
                bmat = glow_cyan if ((bi + int(round(bx * 3))) % 2 == 0) else glow_blue
                add_box(parts, f"DC_Blade_{side_ang:.1f}_{bx:.1f}_{bi}", (lx, ly, bz), (0.24, 0.07, 0.20), bmat, rot=(0.0, 0.0, side_ang))

    # 4 Corner cooling fin pillars
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_box(parts, f"DC_Pillar_{sx}_{sy}", (sx * 0.78, sy * 0.78, 1.28), (0.24, 0.24, 2.02), titanium)
            add_box(parts, f"DC_FinStrip_{sx}_{sy}", (sx * 0.89, sy * 0.89, 1.28), (0.06, 0.06, 1.85), glow_cyan)

    # Rooftop HVAC cooling shroud & high-gain telemetry mast (top ~3.85m)
    add_box(parts, "DC_RoofDeck", (0.0, 0.0, 2.34), (1.76, 1.76, 0.20), titanium)
    add_box(parts, "DC_HVAC", (0.0, 0.0, 2.54), (1.16, 1.16, 0.22), steel_fin)
    add_cyl(parts, "DC_Mast", (0.0, 0.0, 3.16), 0.14, 0.05, 1.15, steel_fin, segs=12)
    add_cyl(parts, "DC_HoloRingLo", (0.0, 0.0, 2.95), 0.54, 0.54, 0.06, glow_cyan, segs=18)
    add_cyl(parts, "DC_HoloRingHi", (0.0, 0.0, 3.30), 0.36, 0.36, 0.06, glow_blue, segs=18)
    add_cyl(parts, "DC_ApexCrystal", (0.0, 0.0, 3.80), 0.14, 0.03, 0.28, glow_cyan, segs=8)

    return export_single_mesh(parts, "city_datacenter_node.glb", anchor_min_z=True)


# ==============================================================================
# 6. EEVEE RENDER PREVIEW DIORAMA (for visual inspection via read_file)
# ==============================================================================
def render_preview():
    clear_scene()
    glbs = [
        ("city_federation_tower.glb", (-13.5, 1.5, 0.0), 0.35),
        ("city_evolution_tower.glb", (-5.0, 2.5, 0.0), 0.15),
        ("city_mercury_tower.glb", (3.5, 2.5, 0.0), -0.25),
        ("city_datacenter_node.glb", (-9.0, -7.2, 0.0), 0.45),
        ("city_bagration_bridge.glb", (7.0, -8.5, 0.0), 0.55),
    ]
    for fn, loc, rot_z in glbs:
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, fn))
        root = bpy.context.selected_objects[0]
        root.location = loc
        root.rotation_euler = (0.0, 0.0, rot_z)

    # Dark ground pad so glowing edges pop nicely
    ground_mat = make_mat("PrevGround", (0.08, 0.10, 0.14, 1.0), metallic=0.2, roughness=0.75)
    bpy.ops.mesh.primitive_plane_add(size=80.0, location=(0.0, 0.0, -0.02))
    g = bpy.context.active_object
    g.data.materials.append(ground_mat)

    world = bpy.data.worlds.new("NightCity")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.06, 0.09, 0.16, 1.0)
        bg.inputs["Strength"].default_value = 0.8

    bpy.ops.object.light_add(type="SUN", location=(15.0, -18.0, 26.0))
    sun = bpy.context.active_object
    sun.data.energy = 2.8
    sun.data.color = (0.85, 0.92, 1.0)
    sun.rotation_euler = (math.radians(48.0), math.radians(-18.0), math.radians(24.0))

    bpy.ops.object.light_add(type="AREA", location=(-14.0, -16.0, 12.0))
    fill = bpy.context.active_object
    fill.data.energy = 380.0
    fill.data.size = 12.0
    fill.data.color = (0.45, 0.85, 1.0)

    bpy.ops.object.camera_add(location=(0.5, -34.0, 19.5))
    cam = bpy.context.active_object
    direction = Vector((-1.5, -1.5, 5.2)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 30.0
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1440
    scene.render.resolution_y = 900
    scene.render.filepath = PREVIEW_PNG
    bpy.ops.render.render(write_still=True)
    print(f"PREVIEW_RENDERED {PREVIEW_PNG}")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(os.path.dirname(PREVIEW_PNG), exist_ok=True)
    build_evolution_tower()
    build_federation_tower()
    build_mercury_tower()
    build_bagration_bridge()
    build_datacenter_node()
    render_preview()


if __name__ == "__main__":
    main()
