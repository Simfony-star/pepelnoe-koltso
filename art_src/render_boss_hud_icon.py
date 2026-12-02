import math
import os
import tempfile
import bpy
import numpy as np
from mathutils import Vector

BLEND_PATH = r"C:\Users\Simfony\.gemini\antigravity\scratch\roskomnadzor_chan_3d\exports\roskomnadzor_chan.blend"
OUT_PATH = r"C:\Users\Simfony\Desktop\ms\assets\textures\ui_rkn_boss_anim.png"

FRAME_COUNT = 8
FRAME_RES = 128
OUT_TILE = 64


def look_at(cam_obj, target):
    direction = Vector(target) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def add_light(name, kind, loc, target, energy, color, size=24.0):
    ld = bpy.data.lights.new(name=name, type=kind)
    ld.energy = energy
    ld.color = color
    if kind == "AREA":
        ld.size = size
    lo = bpy.data.objects.new(name, ld)
    bpy.context.scene.collection.objects.link(lo)
    lo.location = Vector(loc)
    look_at(lo, target)
    return lo


def main():
    bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
    scene = bpy.context.scene

    for obj in list(bpy.data.objects):
        if obj.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(obj, do_unlink=True)

    # Hide BanHammer & coat tails if noisy at close headshot range, keep torso collar + headgear + hair + face + eyes
    bh = bpy.data.objects.get("BanHammer")
    if bh is not None:
        bh.hide_render = True

    cam_data = bpy.data.cameras.new("PortraitCam")
    cam_data.lens = 52.0
    cam_data.clip_start = 0.5
    cam_data.clip_end = 1000.0
    cam = bpy.data.objects.new("PortraitCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam

    # Exact target centered on face/eyes + crown + high armor collar
    target = Vector((0.0, -2.0, 147.8))
    dist = 66.0

    # Clean 3-point key + animated crimson/cyan cyber rim lights
    add_light("KeyLight", "AREA", (28.0, -64.0, 168.0), target, 420000.0, (0.98, 0.97, 1.0), size=36.0)
    add_light("FrontFill", "AREA", (-32.0, -56.0, 146.0), target, 175000.0, (0.72, 0.85, 1.0), size=44.0)
    rim_crimson = add_light("RimCrimson", "AREA", (-46.0, 26.0, 162.0), target, 550000.0, (1.0, 0.14, 0.34), size=28.0)
    rim_cyan = add_light("RimCyan", "AREA", (46.0, 24.0, 158.0), target, 460000.0, (0.14, 0.92, 1.0), size=28.0)

    if scene.world is None:
        scene.world = bpy.data.worlds.new("PortraitWorld")
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.04, 0.045, 0.085, 1.0)
        bg.inputs["Strength"].default_value = 0.45

    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = FRAME_RES
    scene.render.resolution_y = FRAME_RES
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = 24

    strip = np.zeros((OUT_TILE, OUT_TILE * FRAME_COUNT, 4), dtype=np.float32)

    with tempfile.TemporaryDirectory() as tmpdir:
        for i in range(FRAME_COUNT):
            phase = i * (2.0 * math.pi / FRAME_COUNT)
            pulse = 0.5 + 0.5 * math.sin(phase)

            yaw = math.radians(11.0 + math.sin(phase) * 4.5)
            pitch_z = math.sin(phase) * 1.15
            cam.location = target + Vector((math.sin(yaw) * dist, -math.cos(yaw) * dist, -1.8 + pitch_z))
            look_at(cam, target + Vector((0.0, 0.0, math.cos(phase) * 0.45)))

            rim_crimson.data.energy = 380000.0 + 440000.0 * pulse
            rim_cyan.data.energy = 280000.0 + 360000.0 * (1.0 - pulse)

            fpath = os.path.join(tmpdir, f"f_{i}.png")
            scene.render.filepath = fpath
            bpy.ops.render.render(write_still=True)

            img = bpy.data.images.load(fpath, check_existing=False)
            raw = np.array(img.pixels[:], dtype=np.float32).reshape((FRAME_RES, FRAME_RES, 4))
            bpy.data.images.remove(img)

            # 2x2 box downsample -> crisp 64x64 RGBA
            tile_fg = raw.reshape((OUT_TILE, 2, OUT_TILE, 2, 4)).mean(axis=(1, 3))

            yy, xx = np.mgrid[0:OUT_TILE, 0:OUT_TILE].astype(np.float32)
            nx = (xx - 31.5) / 31.5
            ny = (yy - 31.5) / 31.5
            rad = np.sqrt(nx * nx + ny * ny)

            bg_r = np.clip(0.065 + 0.10 * pulse * np.exp(-rad * 2.0), 0.0, 1.0)
            bg_g = np.clip(0.065 + 0.055 * (1.0 - pulse) * np.exp(-rad * 2.3), 0.0, 1.0)
            bg_b = np.clip(0.155 + 0.11 * np.exp(-rad * 1.8), 0.0, 1.0)

            scan_y = (i / float(FRAME_COUNT)) * OUT_TILE
            dy_scan = np.abs(((yy - scan_y + 32.0) % OUT_TILE) - 32.0)
            scan_band = np.exp(-(dy_scan ** 2) / 14.0) * 0.22
            scanline = np.where((yy.astype(np.int32) % 3) == 0, 0.88, 1.0)

            bg_r = np.clip((bg_r + scan_band * 0.95) * scanline, 0.0, 1.0)
            bg_g = np.clip((bg_g + scan_band * 0.22) * scanline, 0.0, 1.0)
            bg_b = np.clip((bg_b + scan_band * 0.55) * scanline, 0.0, 1.0)
            bg_tile = np.stack([bg_r, bg_g, bg_b, np.ones_like(bg_r)], axis=-1)

            alpha = tile_fg[:, :, 3:4]
            comp = tile_fg[:, :, :3] * alpha + bg_tile[:, :, :3] * (1.0 - alpha)
            tile_rgba = np.concatenate([comp, np.ones_like(alpha)], axis=-1)

            border = (xx < 1.5) | (xx > OUT_TILE - 2.5) | (yy < 1.5) | (yy > OUT_TILE - 2.5)
            frame_col = np.array([0.96, 0.20 + 0.16 * (1.0 - pulse), 0.36 + 0.38 * (1.0 - pulse), 1.0], dtype=np.float32)
            tile_rgba[border] = frame_col

            strip[:, i * OUT_TILE:(i + 1) * OUT_TILE, :] = np.clip(tile_rgba, 0.0, 1.0)

    out_img = bpy.data.images.new("RknBossHudStrip", width=OUT_TILE * FRAME_COUNT, height=OUT_TILE, alpha=True)
    out_img.pixels.foreach_set(strip.ravel().tolist())
    out_img.filepath_raw = OUT_PATH
    out_img.file_format = "PNG"
    out_img.save()
    bpy.data.images.remove(out_img)
    print(f"SAVED_BOSS_HUD_STRIP={OUT_PATH} size={OUT_TILE * FRAME_COUNT}x{OUT_TILE}")


if __name__ == "__main__":
    main()
