"""Generate 8 lightweight PBR Moscow Metro interior GLB models in Blender 5.3:
1. metro_escalator.glb        - 3-lane Komsomolskaya-style escalator w/ mahogany balustrades & glowing globe lamps
2. metro_controller_booth.glb - Iconic octagonal glass & brass escalator controller booth ("stakan")
3. metro_turnstile_gate.glb   - Stainless steel Moscow Metro turnstile w/ Troika reader, glass wings & LED arrows
4. metro_stained_glass.glb    - Novoslobodskaya-inspired backlit jewel-tone stained-glass lancet panel
5. metro_sculpture_art.glb    - Ploshchad Revolyutsii bronze scout & dog on red-granite plinth + mosaic arch
6. metro_column_koms.glb      - Komsomolskaya octagonal white-marble column w/ gilded Baroque capital & sconce
7. metro_vent_grille.glb      - Cast-iron diamond starburst ventilation shaft grille w/ recessed turbine fan
8. metro_train_car.glb        - Moscow Metro 81-717/714 "Nomeroy" blue carriage w/ chevron, headlights & cabin glow

Front of directional models faces -Y in Blender -> +Z (South, facing camera) in Godot (export_yup=True).
Each GLB merges all sub-meshes into ONE multi-material Mesh object resting cleanly at Z=0.
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\models"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba, metallic: float = 0.25, roughness: float = 0.48, emission=None, em_strength: float = 2.0):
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


def add_box(parts: list, name: str, loc, size, mat, rot=(0.0, 0.0, 0.0)):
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
    parts.append(obj)
    return obj


def add_cyl(parts: list, name: str, loc, r1: float, r2: float, depth: float, mat, rot=(0.0, 0.0, 0.0), segs: int = 12):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = True
    parts.append(obj)
    return obj


def add_sphere(parts: list, name: str, loc, radius: float, mat, scale=(1.0, 1.0, 1.0), segs: int = 12, rings: int = 8):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = True
    parts.append(obj)
    return obj


def export_parts(parts: list, filename: str):
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    zs = [v.co.z for v in obj.data.vertices]
    min_z = min(zs)
    if abs(min_z) > 1e-4:
        for v in obj.data.vertices:
            v.co.z -= min_z
    zs2 = [v.co.z for v in obj.data.vertices]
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
    print(f"METRO_ARCH_OK {filename} verts={len(obj.data.vertices)} z=[{min(zs2):.3f}, {max(zs2):.3f}] size={os.path.getsize(path)}")


def add_extruded_yz_profile(parts: list, name: str, x_center: float, width_x: float, yz_pts: list, mat):
    bm = bmesh.new()
    x0 = x_center - width_x * 0.5
    x1 = x_center + width_x * 0.5
    verts_l = [bm.verts.new((x0, y, z)) for (y, z) in yz_pts]
    verts_r = [bm.verts.new((x1, y, z)) for (y, z) in yz_pts]
    bm.faces.new(verts_l[::-1])
    bm.faces.new(verts_r)
    n = len(yz_pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([verts_l[i], verts_l[j], verts_r[j], verts_r[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    parts.append(obj)
    return obj


def add_extruded_xz_profile(parts: list, name: str, y_center: float, depth_y: float, xz_pts: list, mat):
    bm = bmesh.new()
    y0 = y_center - depth_y * 0.5
    y1 = y_center + depth_y * 0.5
    verts_f = [bm.verts.new((x, y0, z)) for (x, z) in xz_pts]
    verts_b = [bm.verts.new((x, y1, z)) for (x, z) in xz_pts]
    bm.faces.new(verts_f)
    bm.faces.new(verts_b[::-1])
    n = len(xz_pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([verts_f[i], verts_f[j], verts_b[j], verts_b[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    parts.append(obj)
    return obj


def build_escalator():
    clear_scene()
    parts = []
    steel = make_mat("EscSteel", (0.64, 0.68, 0.72, 1.0), metallic=0.82, roughness=0.28)
    step_metal = make_mat("EscStepMetal", (0.50, 0.54, 0.58, 1.0), metallic=0.78, roughness=0.34)
    dark_steel = make_mat("EscDark", (0.14, 0.16, 0.19, 1.0), metallic=0.58, roughness=0.48)
    safety_yellow = make_mat("EscSafetyYellow", (0.92, 0.72, 0.14, 1.0), metallic=0.08, roughness=0.42)
    marble = make_mat("EscMarble", (0.85, 0.81, 0.74, 1.0), metallic=0.04, roughness=0.30)
    granite = make_mat("EscGranite", (0.40, 0.22, 0.20, 1.0), metallic=0.06, roughness=0.34)
    mahogany = make_mat("EscWood", (0.36, 0.17, 0.11, 1.0), metallic=0.08, roughness=0.34)
    rubber = make_mat("EscRubber", (0.06, 0.07, 0.08, 1.0), metallic=0.04, roughness=0.62)
    brass = make_mat("EscBrass", (0.82, 0.63, 0.25, 1.0), metallic=0.85, roughness=0.26)
    globe = make_mat("EscGlobe", (1.0, 0.93, 0.76, 1.0), metallic=0.0, roughness=0.18, emission=(1.0, 0.88, 0.62), em_strength=2.4)
    tunnel_void = make_mat("EscVoid", (0.03, 0.04, 0.06, 1.0), metallic=0.0, roughness=0.92)
    led_green = make_mat("EscLedGreen", (0.18, 0.94, 0.52, 1.0), metallic=0.0, roughness=0.2, emission=(0.18, 0.94, 0.52), em_strength=2.2)
    led_red = make_mat("EscLedRed", (0.96, 0.22, 0.18, 1.0), metallic=0.0, roughness=0.2, emission=(0.96, 0.22, 0.18), em_strength=2.2)
    concrete = make_mat("EscRubbleConcrete", (0.42, 0.43, 0.44, 1.0), metallic=0.08, roughness=0.82)
    rebar = make_mat("EscRebar", (0.28, 0.19, 0.15, 1.0), metallic=0.72, roughness=0.55)

    theta = math.radians(30.0)
    tan30 = math.tan(theta)
    sin30 = math.sin(theta)
    cos30 = math.cos(theta)

    # 1. Brushed stainless-steel access floor landing & lane comb plates (front at -Y)
    add_box(parts, "LandingPlate", (0.0, -1.80, 0.025), (5.24, 0.90, 0.05), steel)
    lane_xs = [-1.62, 0.0, 1.62]
    for li, lx in enumerate(lane_xs):
        add_box(parts, f"CombPlate_{li}", (lx, -1.38, 0.04), (1.06, 0.22, 0.06), dark_steel)

    # 2. Solid sloped structural escalator ramp wedge underneath steps (zero hollow gaps)
    add_extruded_yz_profile(
        parts, "UnderRampBed", 0.0, 5.10,
        [(-1.35, 0.0), (2.10, 0.0), (2.10, 2.00), (-1.35, 0.04)],
        dark_steel,
    )

    # 3. 3 lanes x 16 interlocking aluminum steps with solid vertical risers & yellow safety borders
    num_steps = 16
    y_start = -1.35
    y_end = 1.95
    dy = (y_end - y_start) / num_steps
    dz = dy * tan30
    for li, lx in enumerate(lane_xs):
        for si in range(num_steps):
            sy = y_start + (si + 0.5) * dy
            sz = 0.06 + (si + 0.5) * dz
            add_box(parts, f"StepTread_{li}_{si}", (lx, sy, sz), (1.04, dy + 0.03, 0.045), step_metal)
            add_box(parts, f"StepRiser_{li}_{si}", (lx, sy - dy * 0.5, sz - dz * 0.5), (1.04, 0.04, dz + 0.035), dark_steel)
            # Signature Moscow Metro yellow safety border on front & side step edges
            add_box(parts, f"StepLipY_{li}_{si}", (lx, sy - dy * 0.5 + 0.015, sz + 0.024), (1.04, 0.036, 0.012), safety_yellow)
            for sx in (-0.495, 0.495):
                add_box(parts, f"StepSideY_{li}_{si}_{sx:.2f}", (lx + sx, sy, sz + 0.024), (0.045, dy + 0.01, 0.012), safety_yellow)

    # 4. 4 solid grounded balustrades (outer marble w/ granite plinth; inner mahogany w/ steel skirt) + sloped black handrails
    bal_xs = [-2.42, -0.81, 0.81, 2.42]
    slope_dy = 2.08 - (-1.35)
    z_top_back = 0.90 + slope_dy * tan30
    slope_len = math.hypot(slope_dy, z_top_back - 0.90)
    y_mid = (-1.35 + 2.08) * 0.5
    z_mid = (0.90 + z_top_back) * 0.5

    for bi, bx in enumerate(bal_xs):
        is_outer = bi in (0, 3)
        bw = 0.36 if is_outer else 0.34
        body_mat = marble if is_outer else mahogany
        skirt_mat = granite if is_outer else steel

        add_extruded_yz_profile(
            parts, f"Balustrade_{bi}", bx, bw,
            [(-2.05, 0.0), (2.08, 0.0), (2.08, z_top_back), (-1.35, 0.90), (-2.05, 0.90)],
            body_mat,
        )
        add_box(parts, f"BalSkirtFront_{bi}", (bx, -1.70, 0.09), (bw + 0.02, 0.72, 0.18), skirt_mat)
        # Stainless deck molding & continuous rubber handrail: horizontal front apron + +30 deg upward ramp
        add_box(parts, f"CapFlat_{bi}", (bx, -1.70, 0.915), (bw + 0.03, 0.72, 0.04), steel)
        add_box(parts, f"RailFlat_{bi}", (bx, -1.70, 0.960), (bw - 0.06, 0.72, 0.07), rubber)
        add_box(
            parts, f"CapSlope_{bi}",
            (bx, y_mid - 0.015 * sin30, z_mid + 0.015 * cos30),
            (bw + 0.03, slope_len, 0.04), steel, rot=(theta, 0.0, 0.0),
        )
        add_box(
            parts, f"RailSlope_{bi}",
            (bx, y_mid - 0.060 * sin30, z_mid + 0.060 * cos30),
            (bw - 0.06, slope_len, 0.07), rubber, rot=(theta, 0.0, 0.0),
        )
        # Rounded front C-loop handrail return nose + brushed kickplate
        add_cyl(parts, f"RailNose_{bi}", (bx, -2.06, 0.915), 0.08, 0.08, bw - 0.05, rubber, rot=(0.0, math.pi * 0.5, 0.0), segs=12)
        add_box(parts, f"RailReturn_{bi}", (bx, -2.01, 0.79), (bw - 0.07, 0.14, 0.16), rubber)
        add_box(parts, f"NewelThroat_{bi}", (bx, -2.05, 0.36), (bw - 0.08, 0.05, 0.62), steel)
        # Front lane indicator light (green open / red stop)
        led_mat = led_red if bi == 1 else led_green
        add_box(parts, f"EntryLed_{bi}", (bx, -2.08, 0.64), (0.09, 0.03, 0.09), led_mat)

    # 5. Classic Komsomolskaya cast-bronze pedestal globe lamps ("торшеры") on inner balustrades
    for bx in (-0.81, 0.81):
        for lj, ly in enumerate((-0.90, 0.30, 1.45)):
            lz = 0.96 + (ly + 1.35) * tan30
            add_cyl(parts, f"LampBase_{bx:.2f}_{lj}", (bx, ly, lz + 0.04), 0.11, 0.08, 0.12, brass, segs=10)
            add_cyl(parts, f"LampStem_{bx:.2f}_{lj}", (bx, ly, lz + 0.23), 0.062, 0.042, 0.28, brass, segs=10)
            add_cyl(parts, f"LampCollar_{bx:.2f}_{lj}", (bx, ly, lz + 0.38), 0.048, 0.115, 0.05, brass, segs=12)
            add_sphere(parts, f"LampGlobe_{bx:.2f}_{lj}", (bx, ly, lz + 0.51), 0.14, globe, scale=(1.05, 1.05, 0.95), segs=14, rings=10)

    # 6. Classical semicircular arched Moscow Metro portal wall + dark tunnel mouth
    arch_r = 2.24
    arch_cz = 0.78
    arch_pts = [(-2.70, 0.0), (-arch_r, 0.0), (-arch_r, arch_cz)]
    n_arc = 16
    for ai in range(1, n_arc):
        ang = math.pi * (1.0 - ai / n_arc)
        arch_pts.append((math.cos(ang) * arch_r, arch_cz + math.sin(ang) * arch_r))
    arch_pts.extend([(arch_r, arch_cz), (arch_r, 0.0), (2.70, 0.0), (2.70, 3.24), (-2.70, 3.24)])
    add_extruded_xz_profile(parts, "PortalArchWall", 2.08, 0.34, arch_pts, marble)
    add_box(parts, "PortalCornice", (0.0, 2.04, 3.23), (5.52, 0.44, 0.14), granite)
    add_box(parts, "PortalKeystone", (0.0, 1.91, 3.07), (0.38, 0.16, 0.34), granite)
    add_box(parts, "PortalBackVoid", (0.0, 2.22, 1.60), (4.54, 0.06, 3.10), tunnel_void)

    # 7. Grounded upper tunnel cave-in slabs wedged inside the arch mouth on top of steps
    add_box(parts, "CollapsedSlabL", (-0.84, 1.72, 2.38), (1.88, 0.88, 0.32), concrete, rot=(0.34, -0.20, 0.18))
    add_box(parts, "CollapsedSlabR", (0.86, 1.78, 2.34), (1.82, 0.84, 0.30), concrete, rot=(-0.26, 0.22, -0.15))
    add_box(parts, "RubbleChunkA", (-1.45, 1.56, 2.06), (0.76, 0.62, 0.42), granite, rot=(0.24, 0.12, -0.22))
    add_box(parts, "RubbleChunkB", (0.04, 1.62, 2.12), (0.94, 0.68, 0.44), concrete, rot=(-0.18, -0.14, 0.24))
    add_box(parts, "RubbleChunkC", (1.44, 1.54, 2.02), (0.74, 0.58, 0.40), granite, rot=(0.22, -0.16, 0.16))
    for ri, (rx, ry, rz, rrot) in enumerate([
        (-0.98, 1.48, 2.48, (0.62, 0.22, 0.18)),
        (0.28, 1.52, 2.54, (0.52, -0.24, -0.14)),
        (1.12, 1.46, 2.42, (0.58, 0.16, -0.22)),
    ]):
        add_cyl(parts, f"Rebar_{ri}", (rx, ry, rz), 0.028, 0.024, 0.72, rebar, rot=rrot, segs=8)

    export_parts(parts, "metro_escalator.glb")


def build_controller_booth():
    clear_scene()
    parts = []
    marble = make_mat("BoothMarble", (0.76, 0.72, 0.65, 1.0), metallic=0.05, roughness=0.35)
    slate = make_mat("BoothSlate", (0.22, 0.30, 0.36, 1.0), metallic=0.55, roughness=0.40)
    brass = make_mat("BoothBrass", (0.82, 0.64, 0.28, 1.0), metallic=0.82, roughness=0.28)
    glass = make_mat("BoothGlass", (0.44, 0.72, 0.84, 1.0), metallic=0.20, roughness=0.14, emission=(0.24, 0.54, 0.68), em_strength=0.65)
    lamp = make_mat("BoothLamp", (1.0, 0.90, 0.66, 1.0), metallic=0.0, roughness=0.20, emission=(1.0, 0.86, 0.54), em_strength=2.3)
    red_btn = make_mat("BoothStop", (0.95, 0.18, 0.14, 1.0), metallic=0.1, roughness=0.3, emission=(0.95, 0.18, 0.14), em_strength=1.8)

    # Octagonal stepped plinth + steel waist cabin ("stakan")
    add_cyl(parts, "Plinth", (0.0, 0.0, 0.10), 0.78, 0.74, 0.20, marble, segs=8)
    add_cyl(parts, "LowerBody", (0.0, 0.0, 0.62), 0.68, 0.68, 0.88, slate, segs=8)
    add_cyl(parts, "WaistRing", (0.0, 0.0, 1.08), 0.72, 0.72, 0.08, brass, segs=8)
    # Interior control desk + warm cabin lamp + emergency stop button facing -Y
    add_box(parts, "Desk", (0.0, -0.25, 1.02), (0.85, 0.34, 0.10), marble)
    add_cyl(parts, "DeskLamp", (0.18, -0.22, 1.24), 0.10, 0.05, 0.16, lamp, segs=10)
    add_cyl(parts, "EmergencyBtn", (-0.20, -0.32, 1.11), 0.05, 0.05, 0.06, red_btn, segs=8)
    # Glass cylinder & 8 brass window mullions
    add_cyl(parts, "GlassDrum", (0.0, 0.0, 1.54), 0.62, 0.62, 0.84, glass, segs=8)
    for mi in range(8):
        ang = mi * (math.pi * 0.25) + math.pi / 8.0
        mx = math.cos(ang) * 0.64
        my = math.sin(ang) * 0.64
        add_box(parts, f"Mullion_{mi}", (mx, my, 1.54), (0.05, 0.05, 0.86), brass)
    # Ornamental cornice & domed roof cap + finial
    add_cyl(parts, "EaveRing", (0.0, 0.0, 2.00), 0.76, 0.74, 0.10, brass, segs=8)
    add_cyl(parts, "DomeCap", (0.0, 0.0, 2.22), 0.70, 0.18, 0.34, slate, segs=8)
    add_sphere(parts, "Finial", (0.0, 0.0, 2.43), 0.09, brass, segs=10, rings=6)

    export_parts(parts, "metro_controller_booth.glb")


def build_turnstile_gate():
    clear_scene()
    parts = []
    steel = make_mat("TurnSteel", (0.72, 0.76, 0.80, 1.0), metallic=0.85, roughness=0.25)
    dark = make_mat("TurnDark", (0.14, 0.17, 0.20, 1.0), metallic=0.45, roughness=0.50)
    troika_yellow = make_mat("TurnTroika", (0.95, 0.76, 0.18, 1.0), metallic=0.1, roughness=0.35, emission=(0.95, 0.74, 0.16), em_strength=1.4)
    green_led = make_mat("TurnGreen", (0.20, 0.96, 0.56, 1.0), metallic=0.0, roughness=0.2, emission=(0.20, 0.96, 0.56), em_strength=2.5)
    wing_glass = make_mat("TurnWing", (0.38, 0.86, 0.95, 1.0), metallic=0.1, roughness=0.12, emission=(0.22, 0.68, 0.82), em_strength=0.9)

    add_box(parts, "BasePlate", (0.0, 0.0, 0.03), (0.36, 1.12, 0.06), dark)
    add_box(parts, "Body", (0.0, 0.0, 0.44), (0.26, 0.96, 0.76), steel)
    add_box(parts, "TopBevel", (0.0, 0.0, 0.85), (0.30, 1.02, 0.06), dark)
    # Troika reader pad on -Y front slope & green arrow indicator
    add_box(parts, "ReaderPad", (0.0, -0.34, 0.895), (0.18, 0.20, 0.03), troika_yellow)
    add_box(parts, "StatusFront", (0.0, -0.49, 0.72), (0.16, 0.04, 0.10), green_led)
    add_box(parts, "StatusBack", (0.0, 0.49, 0.72), (0.16, 0.04, 0.10), green_led)
    # Swinging glass barrier wing protruding right (+X)
    add_box(parts, "WingBracket", (0.16, 0.0, 0.48), (0.08, 0.14, 0.48), steel)
    add_box(parts, "GlassWing", (0.42, 0.0, 0.48), (0.44, 0.04, 0.44), wing_glass)

    export_parts(parts, "metro_turnstile_gate.glb")


def build_stained_glass():
    clear_scene()
    parts = []
    brass = make_mat("SGBrass", (0.74, 0.56, 0.22, 1.0), metallic=0.80, roughness=0.32)
    steel = make_mat("SGSteel", (0.22, 0.27, 0.31, 1.0), metallic=0.65, roughness=0.45)
    ruby = make_mat("SGRuby", (0.94, 0.18, 0.28, 1.0), metallic=0.05, roughness=0.20, emission=(0.94, 0.16, 0.24), em_strength=2.2)
    cobalt = make_mat("SGCobalt", (0.16, 0.48, 0.98, 1.0), metallic=0.05, roughness=0.20, emission=(0.14, 0.46, 0.98), em_strength=2.2)
    emerald = make_mat("SGEmerald", (0.16, 0.88, 0.54, 1.0), metallic=0.05, roughness=0.20, emission=(0.14, 0.86, 0.52), em_strength=2.2)
    amber = make_mat("SGAmber", (1.0, 0.78, 0.22, 1.0), metallic=0.05, roughness=0.20, emission=(1.0, 0.76, 0.18), em_strength=2.4)

    # Outer ornate gilded frame + inner lead lattice (faces -Y)
    add_box(parts, "BackPlate", (0.0, 0.08, 1.20), (1.66, 0.12, 2.40), steel)
    add_box(parts, "FrameL", (-0.77, -0.02, 1.20), (0.12, 0.20, 2.40), brass)
    add_box(parts, "FrameR", (0.77, -0.02, 1.20), (0.12, 0.20, 2.40), brass)
    add_box(parts, "FrameTop", (0.0, -0.02, 2.34), (1.66, 0.22, 0.14), brass)
    add_box(parts, "FrameBot", (0.0, -0.02, 0.06), (1.66, 0.22, 0.14), brass)
    add_box(parts, "ArchCrest", (0.0, -0.04, 2.44), (1.10, 0.16, 0.14), brass)

    # Jewel-tone stained glass mosaic grid (3 cols x 4 rows) + lead mullions
    pane_mats = [cobalt, ruby, amber, emerald]
    for r in range(4):
        for c in range(3):
            px = (c - 1) * 0.45
            pz = 0.36 + r * 0.52
            pm = pane_mats[(r * 2 + c) % len(pane_mats)]
            add_box(parts, f"Pane_{r}_{c}", (px, -0.02, pz), (0.40, 0.06, 0.46), pm)
    for mx in [-0.225, 0.225]:
        add_box(parts, f"LeadV_{mx:.2f}", (mx, -0.05, 1.20), (0.05, 0.08, 2.16), steel)
    for mz in [0.62, 1.14, 1.66]:
        add_box(parts, f"LeadH_{mz:.2f}", (0.0, -0.05, mz), (1.42, 0.08, 0.05), steel)
    # Central bright medallion star
    add_cyl(parts, "MedallionRing", (0.0, -0.06, 1.40), 0.34, 0.34, 0.06, brass, rot=(math.pi * 0.5, 0.0, 0.0), segs=16)
    add_cyl(parts, "MedallionCore", (0.0, -0.075, 1.40), 0.24, 0.24, 0.05, amber, rot=(math.pi * 0.5, 0.0, 0.0), segs=12)

    export_parts(parts, "metro_stained_glass.glb")


def build_sculpture_art():
    clear_scene()
    parts = []
    granite = make_mat("ArtGranite", (0.42, 0.16, 0.14, 1.0), metallic=0.05, roughness=0.32)
    bronze = make_mat("ArtBronze", (0.34, 0.27, 0.19, 1.0), metallic=0.78, roughness=0.38)
    gold_nose = make_mat("ArtPolishedGold", (0.98, 0.80, 0.30, 1.0), metallic=0.92, roughness=0.14)
    gilt = make_mat("ArtGilt", (0.86, 0.68, 0.26, 1.0), metallic=0.84, roughness=0.28)
    smalt = make_mat("ArtSmalt", (0.94, 0.62, 0.20, 1.0), metallic=0.15, roughness=0.25, emission=(0.88, 0.52, 0.14), em_strength=1.1)

    # Dark red-granite stepped pedestal
    add_box(parts, "PedStep", (0.0, 0.0, 0.10), (1.48, 0.96, 0.20), granite)
    add_box(parts, "PedShaft", (0.0, 0.0, 0.48), (1.24, 0.78, 0.56), granite)
    add_box(parts, "PedCap", (0.0, 0.0, 0.80), (1.36, 0.86, 0.10), gilt)

    # Ornate Komsomolskaya Baroque mosaic cartouche backdrop behind sculpture
    add_box(parts, "CartoucheBack", (0.0, 0.36, 1.65), (1.28, 0.16, 1.68), gilt)
    add_box(parts, "CartoucheSmalt", (0.0, 0.27, 1.68), (1.06, 0.08, 1.40), smalt)

    # Ploshchad Revolyutsii kneeling bronze border scout + rifle + bronze dog w/ rubbed gold nose
    add_cyl(parts, "ScoutKnee", (-0.22, -0.05, 1.06), 0.16, 0.15, 0.42, bronze, segs=10)
    add_cyl(parts, "ScoutTorso", (-0.24, -0.06, 1.46), 0.19, 0.21, 0.48, bronze, segs=10)
    add_sphere(parts, "ScoutHead", (-0.24, -0.08, 1.82), 0.13, bronze, segs=10, rings=8)
    add_cyl(parts, "ScoutCap", (-0.24, -0.09, 1.91), 0.15, 0.12, 0.09, bronze, segs=10)
    add_box(parts, "ScoutRifle", (-0.42, -0.14, 1.38), (0.06, 0.08, 0.88), bronze, rot=(0.25, 0.0, 0.0))

    # Bronze dog sitting beside scout, facing -Y
    add_cyl(parts, "DogBody", (0.26, -0.04, 1.12), 0.15, 0.12, 0.52, bronze, rot=(math.radians(-30.0), 0.0, 0.0), segs=10)
    add_sphere(parts, "DogHead", (0.26, -0.22, 1.40), 0.11, bronze, segs=10, rings=8)
    add_sphere(parts, "DogSnoutGold", (0.26, -0.34, 1.38), 0.065, gold_nose, scale=(0.85, 1.15, 0.80), segs=10, rings=6)

    export_parts(parts, "metro_sculpture_art.glb")


def build_column_koms():
    clear_scene()
    parts = []
    granite = make_mat("ColGranite", (0.34, 0.22, 0.19, 1.0), metallic=0.05, roughness=0.35)
    marble = make_mat("ColMarble", (0.90, 0.85, 0.76, 1.0), metallic=0.04, roughness=0.28)
    gilt = make_mat("ColGilt", (0.86, 0.68, 0.26, 1.0), metallic=0.82, roughness=0.28)
    sconce = make_mat("ColSconce", (1.0, 0.90, 0.65, 1.0), metallic=0.0, roughness=0.20, emission=(1.0, 0.85, 0.52), em_strength=2.2)

    add_box(parts, "PlinthBase", (0.0, 0.0, 0.24), (1.36, 1.36, 0.48), granite)
    add_cyl(parts, "TorusBase", (0.0, 0.0, 0.56), 0.64, 0.56, 0.18, marble, segs=8)
    add_cyl(parts, "OctShaft", (0.0, 0.0, 1.66), 0.54, 0.50, 2.02, marble, segs=8)
    # Gold neck ring & Corinthian Baroque capital + white abacus cap
    add_cyl(parts, "NeckGold", (0.0, 0.0, 2.70), 0.55, 0.57, 0.10, gilt, segs=8)
    add_cyl(parts, "Capital", (0.0, 0.0, 2.86), 0.52, 0.68, 0.24, gilt, segs=8)
    add_box(parts, "Abacus", (0.0, 0.0, 3.04), (1.38, 1.38, 0.18), marble)
    # Warm bronze sconces on South & East faces
    add_sphere(parts, "SconceS", (0.0, -0.58, 2.15), 0.11, sconce, segs=10, rings=6)
    add_sphere(parts, "SconceE", (0.58, 0.0, 2.15), 0.11, sconce, segs=10, rings=6)

    export_parts(parts, "metro_column_koms.glb")


def build_vent_grille():
    clear_scene()
    parts = []
    iron = make_mat("VentIron", (0.17, 0.20, 0.23, 1.0), metallic=0.72, roughness=0.45)
    dark = make_mat("VentVoid", (0.05, 0.06, 0.08, 1.0), metallic=0.20, roughness=0.75)
    brass = make_mat("VentBrass", (0.72, 0.58, 0.26, 1.0), metallic=0.78, roughness=0.35)
    led = make_mat("VentLed", (0.30, 0.95, 0.72, 1.0), metallic=0.0, roughness=0.2, emission=(0.30, 0.95, 0.72), em_strength=2.1)

    add_box(parts, "Frame", (0.0, 0.02, 0.78), (1.60, 0.22, 1.56), iron)
    add_box(parts, "Void", (0.0, -0.05, 0.78), (1.36, 0.08, 1.32), dark)
    # 6 turbine fan blades inside recessed dark shaft
    add_cyl(parts, "FanHub", (0.0, -0.06, 0.78), 0.16, 0.16, 0.08, brass, rot=(math.pi * 0.5, 0.0, 0.0), segs=10)
    for fi in range(6):
        ang = fi * math.pi / 3.0
        bx = math.cos(ang) * 0.34
        bz = 0.78 + math.sin(ang) * 0.34
        add_box(parts, f"Blade_{fi}", (bx, -0.06, bz), (0.42, 0.04, 0.12), iron, rot=(0.35, ang, 0.0))
    # Protective Stalinist diamond lattice & louver bars on -Y face
    for gx in [-0.46, -0.23, 0.0, 0.23, 0.46]:
        add_box(parts, f"BarV_{gx:.2f}", (gx, -0.10, 0.78), (0.045, 0.05, 1.32), iron)
    for gz in [0.34, 0.56, 0.78, 1.00, 1.22]:
        add_box(parts, f"BarH_{gz:.2f}", (0.0, -0.10, gz), (1.36, 0.05, 0.045), iron)
    add_box(parts, "StatusLamp", (0.64, -0.11, 1.40), (0.10, 0.05, 0.10), led)

    export_parts(parts, "metro_vent_grille.glb")


def build_train_car():
    clear_scene()
    parts = []
    body_blue = make_mat("TrainBlue", (0.11, 0.39, 0.68, 1.0), metallic=0.45, roughness=0.35)
    roof_grey = make_mat("TrainRoof", (0.44, 0.49, 0.54, 1.0), metallic=0.45, roughness=0.48)
    chassis = make_mat("TrainChassis", (0.11, 0.13, 0.15, 1.0), metallic=0.55, roughness=0.55)
    stripe_w = make_mat("TrainWhite", (0.90, 0.93, 0.96, 1.0), metallic=0.10, roughness=0.32)
    win_glow = make_mat("TrainWindow", (0.64, 0.90, 1.0, 1.0), metallic=0.05, roughness=0.15, emission=(0.55, 0.85, 1.0), em_strength=1.55)
    headlight = make_mat("TrainHeadlight", (1.0, 0.94, 0.74, 1.0), metallic=0.0, roughness=0.12, emission=(1.0, 0.92, 0.68), em_strength=2.8)
    taillight = make_mat("TrainTail", (1.0, 0.18, 0.16, 1.0), metallic=0.0, roughness=0.20, emission=(1.0, 0.18, 0.16), em_strength=2.2)

    # Full-length ~9.20m carriage underframe & 2 dual-axle rail bogies touching Z=0
    add_box(parts, "Underframe", (0.0, 0.0, 0.30), (2.40, 8.85, 0.24), chassis)
    for by in [-2.85, 2.85]:
        add_box(parts, f"Bogie_{by}", (0.0, by, 0.19), (2.14, 1.35, 0.26), chassis)
        for wx in [-0.76, 0.76]:
            for wy in [by - 0.45, by + 0.45]:
                add_cyl(parts, f"Wheel_{wx:.1f}_{wy:.1f}", (wx, wy, 0.18), 0.18, 0.18, 0.11, roof_grey, rot=(0.0, math.pi * 0.5, 0.0), segs=12)

    # Main carriage shell (2.64m W x 8.95m L x 3.08m total height) + Nomeroy belt & roof vents
    add_box(parts, "Shell", (0.0, 0.0, 1.56), (2.64, 8.95, 2.28), body_blue)
    add_box(parts, "WaistStripe", (0.0, 0.0, 1.38), (2.68, 8.99, 0.14), stripe_w)
    add_box(parts, "Roof", (0.0, 0.0, 2.78), (2.42, 8.85, 0.22), roof_grey)
    add_cyl(parts, "RoofDome", (0.0, 0.0, 2.92), 1.02, 0.90, 0.18, roof_grey, segs=12)
    for vy in [-3.4, -2.0, -0.7, 0.7, 2.0, 3.4]:
        add_box(parts, f"Vent_{vy}", (0.0, vy, 3.00), (0.76, 0.42, 0.11), chassis)

    # 4 wide lit passenger windows & 3 recessed sliding door pairs per side
    for wy in [-3.65, -1.30, 1.30, 3.65]:
        add_box(parts, f"SideWin_{wy}", (0.0, wy, 1.94), (2.68, 1.12, 0.72), win_glow)
    for dy in [-2.48, 0.0, 2.48]:
        add_box(parts, f"DoorLeaf_{dy}", (0.0, dy, 1.48), (2.66, 0.96, 1.96), roof_grey)
        add_box(parts, f"DoorSeam_{dy}", (0.0, dy, 1.48), (2.68, 0.04, 1.92), chassis)
        add_box(parts, f"DoorWin_{dy}", (0.0, dy, 1.96), (2.68, 0.68, 0.62), win_glow)

    # Classic "Nomeroy" front nose (-Y face): white V-chevron, cab windshields, 4 headlights + red tail marker
    add_box(parts, "NoseWinL", (-0.56, -4.49, 2.02), (0.68, 0.06, 0.62), win_glow)
    add_box(parts, "NoseWinR", (0.56, -4.49, 2.02), (0.68, 0.06, 0.62), win_glow)
    add_box(parts, "ChevronL", (-0.54, -4.50, 1.24), (0.94, 0.05, 0.13), stripe_w, rot=(0.0, 0.36, 0.0))
    add_box(parts, "ChevronR", (0.54, -4.50, 1.24), (0.94, 0.05, 0.13), stripe_w, rot=(0.0, -0.36, 0.0))
    for hx in [-0.84, -0.58, 0.58, 0.84]:
        add_cyl(parts, f"Headlight_{hx}", (hx, -4.50, 0.94), 0.10, 0.10, 0.06, headlight, rot=(math.pi * 0.5, 0.0, 0.0), segs=10)
    add_cyl(parts, "TailCenter", (0.0, -4.50, 2.58), 0.09, 0.09, 0.06, taillight, rot=(math.pi * 0.5, 0.0, 0.0), segs=8)
    add_box(parts, "CouplerFront", (0.0, -4.64, 0.44), (0.36, 0.34, 0.18), chassis)
    add_box(parts, "CouplerBack", (0.0, 4.64, 0.44), (0.36, 0.34, 0.18), chassis)

    export_parts(parts, "metro_train_car.glb")


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    build_escalator()
    build_controller_booth()
    build_turnstile_gate()
    build_stained_glass()
    build_sculpture_art()
    build_column_koms()
    build_vent_grille()
    build_train_car()
