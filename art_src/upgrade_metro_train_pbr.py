"""Upgrade metro_train_car.glb with 256x256 PBR Albedo + Normal PNG textures.

Preserves exact node hierarchy (Underframe), Cube mesh, all 7 materials, and
leaves emissives (TrainWindow, TrainHeadlight, TrainTail) untextured.
Projects upright world-space box UVs (TEXCOORD_0) onto TrainBlue, TrainWhite,
TrainRoof, and TrainChassis so metro_train_clip.gdshader renders fluted ribbed
Moscow 81-717 carriage plating + tangent-space normal depth.

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python-exit-code 1 --python "C:/Users/Simfony/Desktop/ms/art_src/upgrade_metro_train_pbr.py"
"""
import json
import math
import os
import struct
import tempfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector

GLB_PATH = "C:/Users/Simfony/Desktop/ms/assets/models/metro_train_car.glb"
PREVIEW_PNG = "C:/Users/Simfony/.gemini/antigravity/brain/5b0d9c6e-7598-47c6-8093-6e9486cbdd17/scratch/metro_train_pbr_preview.png"

KEEP_UNTEXTURED = {"TrainWindow", "TrainHeadlight", "TrainTail"}

# material_name -> (pattern_kind, uv_scale, normal_strength)
MAT_CONFIG = {
    "TrainBlue": ("metro_fluted", 0.70, 2.0),
    "TrainWhite": ("metro_livery", 0.75, 1.6),
    "TrainRoof": ("roof_corrugated", 0.85, 2.1),
    "TrainChassis": ("armor_riveted", 1.00, 2.2),
}


def _hash2(ix: np.ndarray, iy: np.ndarray, seed: int = 17) -> np.ndarray:
    n = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 1442695041) & 0x7FFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0x7FFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF).astype(np.float32) / 65535.0


def _value_noise(res: int, freq: int, seed: int = 1) -> np.ndarray:
    lin = np.linspace(0.0, float(freq), res, endpoint=False, dtype=np.float32)
    gx, gy = np.meshgrid(lin, lin)
    x0 = np.floor(gx).astype(np.int32)
    y0 = np.floor(gy).astype(np.int32)
    fx = gx - x0
    fy = gy - y0
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    c00 = _hash2(x0 % freq, y0 % freq, seed)
    c10 = _hash2((x0 + 1) % freq, y0 % freq, seed)
    c01 = _hash2(x0 % freq, (y0 + 1) % freq, seed)
    c11 = _hash2((x0 + 1) % freq, (y0 + 1) % freq, seed)
    return (c00 * (1 - ux) + c10 * ux) * (1 - uy) + (c01 * (1 - ux) + c11 * ux) * uy


def _fbm(res: int, base_freq: int = 8, octaves: int = 3, seed: int = 1) -> np.ndarray:
    acc = np.zeros((res, res), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    for o in range(octaves):
        acc += _value_noise(res, base_freq * (1 << o), seed + o * 31) * amp
        norm += amp
        amp *= 0.5
    return acc / max(1e-6, norm)


def _coords(res: int):
    t = np.linspace(0.0, 1.0, res, endpoint=False, dtype=np.float32)
    return np.meshgrid(t, t)


def _height_to_normal(height: np.ndarray, strength: float = 2.0) -> np.ndarray:
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -gx
    ny = gy
    nz = np.ones_like(height)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    out = np.empty((height.shape[0], height.shape[1], 4), dtype=np.float32)
    out[:, :, 0] = np.clip(nx * inv * 0.5 + 0.5, 0.0, 1.0)
    out[:, :, 1] = np.clip(ny * inv * 0.5 + 0.5, 0.0, 1.0)
    out[:, :, 2] = np.clip(nz * inv * 0.5 + 0.5, 0.0, 1.0)
    out[:, :, 3] = 1.0
    return out


def generate_train_pattern(kind: str, res: int = 256) -> tuple[np.ndarray, np.ndarray]:
    """Return neutral high-value albedo detail (multiplied by albedo_col in shader) + height map.

    Note: GLTF Base Color stays white (or preserves original baseColorFactor when exported with
    albedo_tex?), wait: in Godot StandardMaterial3D, vertex_color=false so Base Color * albedo_tex =
    albedo_col * tex.rgb in CLIP_SHADER! Keeping tex mean ~0.95 prevents double-darkening when
    multiplied with albedo_col in CLIP_SHADER while retaining crisp panel & corrugation relief.
    """
    u, v = _coords(res)
    fine = _fbm(res, 24, 3, seed=73)
    mid = _fbm(res, 8, 3, seed=149)

    if kind == "metro_fluted":
        # Classic Moscow Metro 81-717 horizontal fluted lower side body ribs + vertical panel seams & rivets
        flute = 0.5 + 0.5 * np.sin(v * math.tau * 8.0)
        flute_band = (v > 0.14) & (v < 0.86)
        flute_effect = np.where(flute_band, flute, 0.5)
        seam_u = ((u * 2.0) % 1.0) < 0.025
        seam_v = (v < 0.03) | (v > 0.97)
        seam = seam_u | seam_v
        rivet = (np.abs(((u * 2.0) % 1.0) - 0.06) < 0.015) & (np.abs(((v * 8.0) % 1.0) - 0.5) < 0.14)
        val = 0.93 + (flute_effect - 0.5) * 0.16 + (mid - 0.5) * 0.05 + (fine - 0.5) * 0.04
        val = np.where(rivet, 1.0, val)
        val = np.where(seam, val * 0.55, val)
        h = 0.52 + 0.30 * flute_effect + 0.05 * fine
        h = np.where(rivet, 0.88, h)
        h = np.where(seam, 0.18, h)

    elif kind == "metro_livery":
        # White enameled stripe with clean riveted carriage panel seams
        ur, vr = u * 3.0, v * 2.0
        fx, fy = ur - np.floor(ur), vr - np.floor(vr)
        seam = (fx < 0.028) | (fy < 0.032)
        bevel = (((fx >= 0.028) & (fx < 0.055)) | ((fy >= 0.032) & (fy < 0.060))) & (~seam)
        val = 0.96 + (mid - 0.5) * 0.035 + (fine - 0.5) * 0.03
        val = np.where(bevel, 1.0, val)
        val = np.where(seam, val * 0.65, val)
        h = 0.58 + 0.06 * fine
        h = np.where(bevel, 0.68, h)
        h = np.where(seam, 0.22, h)

    elif kind == "roof_corrugated":
        # Brushed steel corrugated roof ribs + access hatch seams
        rib = 0.5 + 0.5 * np.sin(u * math.tau * 10.0)
        hatch = ((u * 2.0) % 1.0 < 0.03) | ((v * 2.0) % 1.0 < 0.03)
        val = 0.93 + (rib - 0.5) * 0.16 + (fine - 0.5) * 0.05 + (mid - 0.5) * 0.04
        val = np.where(hatch, val * 0.58, val)
        h = 0.52 + 0.32 * rib + 0.06 * fine
        h = np.where(hatch, 0.20, h)

    else:  # armor_riveted
        ur, vr = u * 3.0, v * 3.0
        ci, ri = np.floor(ur).astype(np.int32), np.floor(vr).astype(np.int32)
        fx, fy = ur - ci, vr - ri
        seam = (fx < 0.045) | (fy < 0.045)
        bevel = (((fx >= 0.045) & (fx < 0.085)) | ((fy >= 0.045) & (fy < 0.085))) & (~seam)
        rivet = (
            ((np.abs(fx - 0.13) < 0.030) | (np.abs(fx - 0.91) < 0.030))
            & ((np.abs(fy - 0.13) < 0.030) | (np.abs(fy - 0.91) < 0.030))
        )
        pvar = (_hash2(ci % 3, ri % 3, 61) - 0.5) * 0.08
        val = 0.95 + pvar + (fine - 0.5) * 0.08
        val = np.where(bevel, 1.0, val)
        val = np.where(rivet, 1.0, val)
        val = np.where(seam, val * 0.52, val)
        h = np.where(seam, 0.18, np.where(rivet, 0.90, 0.58 + 0.10 * fine))

    out = np.ones((res, res, 4), dtype=np.float32)
    out[:, :, :3] = np.clip(val, 0.0, 1.0)[:, :, None]
    return out, h


def _save_and_load_png(arr_srgb: np.ndarray, name: str, tmp_dir: str, is_normal: bool):
    h, w, _ = arr_srgb.shape
    flipped = arr_srgb[::-1].copy()
    if is_normal:
        lin = np.clip(flipped, 0.0, 1.0)
    else:
        lin = np.empty_like(flipped)
        lin[:, :, :3] = np.power(np.clip(flipped[:, :, :3], 0.0, 1.0), 2.2)
        lin[:, :, 3] = np.clip(flipped[:, :, 3], 0.0, 1.0)

    tmp_path = os.path.join(tmp_dir, f"{name}.png")
    scene = bpy.context.scene
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 95

    img = bpy.data.images.new(name + "_tmp", width=w, height=h, alpha=False)
    img.colorspace_settings.name = "Non-Color" if is_normal else "sRGB"
    img.pixels.foreach_set(lin.ravel().tolist())
    img.filepath_raw = tmp_path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)

    loaded = bpy.data.images.load(tmp_path, check_existing=False)
    loaded.name = name
    if is_normal:
        loaded.colorspace_settings.name = "Non-Color"
    loaded.pack()
    return loaded


def _wire_multiply_pbr(mat, img_alb, img_nrm, normal_strength: float) -> None:
    """Multiply authored baseColorFactor by detail texture so glTF preserves BOTH baseColorFactor & baseColorTexture."""
    nt = mat.node_tree
    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        return
    bc_lin = tuple(float(bsdf.inputs["Base Color"].default_value[i]) for i in range(4))
    for link in list(bsdf.inputs["Base Color"].links):
        nt.links.remove(link)

    tex_c = nt.nodes.new("ShaderNodeTexImage")
    tex_c.image = img_alb
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    mix.inputs[6].default_value = bc_lin
    nt.links.new(tex_c.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])

    if "Normal" in bsdf.inputs:
        for link in list(bsdf.inputs["Normal"].links):
            nt.links.remove(link)
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = img_nrm
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = float(normal_strength)
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])


def _project_box_uvs(mesh_obj, slot_scales: dict[int, float]) -> None:
    mesh = mesh_obj.data
    mw = mesh_obj.matrix_world
    rot_m = mw.to_3x3()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        scale = slot_scales.get(face.material_index)
        if scale is None:
            continue
        wn = (rot_m @ face.normal).normalized()
        ax, ay, az = abs(wn.x), abs(wn.y), abs(wn.z)
        for loop in face.loops:
            wco = mw @ loop.vert.co
            if ax >= ay and ax >= az:
                uv = (wco.y * scale, wco.z * scale)
            elif ay >= ax and ay >= az:
                uv = (wco.x * scale, wco.z * scale)
            else:
                uv = (wco.x * scale, wco.y * scale)
            loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def _render_preview(out_png: str) -> None:
    scene = bpy.context.scene
    mesh_objs = [o for o in scene.objects if o.type == "MESH"]
    xs, ys, zs = [], [], []
    for o in mesh_objs:
        mw = o.matrix_world
        for c in o.bound_box:
            wc = mw @ Vector(c)
            xs.append(wc.x)
            ys.append(wc.y)
            zs.append(wc.z)
    cx, cy, cz = (min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5, (min(zs) + max(zs)) * 0.5
    dx, dy, dz = max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)
    span = max(dx, dy, dz, 1.0)
    target = Vector((cx, cy, cz))

    cam_d = bpy.data.cameras.new("TrainCam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = max(dx * 0.9 + dy * 0.75, dz * 1.4) * 1.15
    cam_d.clip_end = 500.0
    cam = bpy.data.objects.new("TrainCam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam
    view_dir = Vector((-0.72, -0.66, 0.42)).normalized()
    cam.location = target + view_dir * (span * 3.5 + 10.0)
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()

    for name, off, e, col in [
        ("Key", (-16.0, -14.0, 20.0), 3.2, (1.0, 0.96, 0.90)),
        ("Fill", (14.0, 12.0, 10.0), 1.4, (0.68, 0.82, 1.0)),
    ]:
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = e
        ld.color = col
        lo = bpy.data.objects.new(name, ld)
        scene.collection.objects.link(lo)
        lo.location = target + Vector(off)
        lo.rotation_euler = (target - lo.location).to_track_quat("-Z", "Y").to_euler()

    if scene.world is None:
        scene.world = bpy.data.worlds.new("TrainWorld")
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.09, 0.13, 0.17, 1.0)
        bg.inputs["Strength"].default_value = 0.9

    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 384
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def main() -> None:
    os.makedirs(os.path.dirname(PREVIEW_PNG), exist_ok=True)
    with open(GLB_PATH, "rb") as f:
        orig_data = f.read()
    jlen = struct.unpack("<I", orig_data[12:16])[0]
    orig_json = json.loads(orig_data[20:20 + jlen])
    assert not orig_json.get("images"), "metro_train_car.glb already has embedded images (restore from git first)"
    orig_mats = {m.get("name", "") for m in orig_json.get("materials", [])}
    orig_nodes = {n.get("name", "") for n in orig_json.get("nodes", [])}

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=GLB_PATH)
    bpy.context.view_layer.update()

    with tempfile.TemporaryDirectory(prefix="metro_train_pbr_") as tmp_dir:
        tex_count = 0
        for mat in bpy.data.materials:
            if mat.name in KEEP_UNTEXTURED or not mat.use_nodes:
                continue
            cfg = MAT_CONFIG.get(mat.name)
            assert cfg is not None, f"Unmapped material '{mat.name}'"
            pat_kind, _, nrm_strength = cfg
            alb_arr, h_arr = generate_train_pattern(pat_kind, res=256)
            nrm_arr = _height_to_normal(h_arr, strength=nrm_strength)
            img_alb = _save_and_load_png(alb_arr, f"train_{mat.name}_a", tmp_dir, is_normal=False)
            img_nrm = _save_and_load_png(nrm_arr, f"train_{mat.name}_n", tmp_dir, is_normal=True)
            _wire_multiply_pbr(mat, img_alb, img_nrm, nrm_strength)
            tex_count += 1
        assert tex_count == 4, f"Expected 4 textured materials, got {tex_count}"

        for mo in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
            slot_scales: dict[int, float] = {}
            for si, mslot in enumerate(mo.material_slots):
                if mslot.material is not None and mslot.material.name in MAT_CONFIG:
                    slot_scales[si] = MAT_CONFIG[mslot.material.name][1]
            _project_box_uvs(mo, slot_scales)

        bpy.ops.export_scene.gltf(
            filepath=GLB_PATH,
            export_format="GLB",
            export_texcoords=True,
            export_normals=True,
            export_tangents=False,
            export_materials="EXPORT",
            export_image_format="AUTO",
            export_yup=True,
            export_apply=False,
        )

    with open(GLB_PATH, "rb") as f:
        new_data = f.read()
    njlen = struct.unpack("<I", new_data[12:16])[0]
    new_json = json.loads(new_data[20:20 + njlen])
    imgs = new_json.get("images", [])
    assert len(imgs) >= 4, f"Expected >=4 images, got {len(imgs)}"
    assert all(im.get("mimeType") == "image/png" for im in imgs), "Non-PNG image detected"
    assert {m.get("name", "") for m in new_json.get("materials", [])} == orig_mats, "Material names changed"
    assert {n.get("name", "") for n in new_json.get("nodes", [])} == orig_nodes, "Node names changed"

    _render_preview(PREVIEW_PNG)
    print(f"METRO_TRAIN_PBR_OK size={len(orig_data)/1024:.1f}KB->{len(new_data)/1024:.1f}KB imgs={len(imgs)} preview={PREVIEW_PNG}")


if __name__ == "__main__":
    main()
