"""Render two seamless 1024x512 Radiance .hdr spherical Moscow sky panoramas via Blender 5.3 Cycles.

Outputs:
  assets/textures/moscow_sky_day.hdr    (Golden Moscow afternoon/sunset sky + cumulus clouds + sun corona)
  assets/textures/moscow_sky_storm.hdr  (Indigo-crimson Kremlin night/storm sky + moonlight + city glow)
  <scratch>/preview_hdri_day.png        (AgX tonemapped preview)
  <scratch>/preview_hdri_storm.png      (AgX tonemapped preview)
"""
import math
import os
import random
import bpy
from mathutils import Vector

REPO = r"C:\Users\Simfony\Desktop\ms"
TEX_OUT = os.path.join(REPO, "assets", "textures")
PREV_OUT = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_panorama_camera():
    cam_data = bpy.data.cameras.new("PanoCam")
    cam_data.type = "PANO"
    cam_data.panorama_type = "EQUIRECTANGULAR"
    cam_data.clip_start = 0.1
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("PanoCam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = (0.0, 0.0, 2.0)
    cam_obj.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
    bpy.context.scene.camera = cam_obj
    return cam_obj


def add_distant_moscow_skyline(is_storm: bool):
    """Add a subtle 360-degree distant Moscow silhouette ring around the horizon for realistic IBL reflections."""
    mat = bpy.data.materials.new("SkylineMat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    if is_storm:
        em.inputs["Color"].default_value = (0.08, 0.09, 0.16, 1.0)
        em.inputs["Strength"].default_value = 0.85
    else:
        em.inputs["Color"].default_value = (0.42, 0.44, 0.49, 1.0)
        em.inputs["Strength"].default_value = 0.90
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])

    rng = random.Random(2026)
    radius = 95.0
    for i in range(72):
        ang = (i / 72.0) * math.tau
        w = rng.uniform(4.5, 11.0)
        h = rng.uniform(3.2, 8.5)
        # Signature landmark spikes: Moscow-City cluster, Stalinist spires, Ostankino needle
        if i in (6, 7, 8):
            h = rng.uniform(13.0, 21.0)
            w = rng.uniform(3.0, 5.0)
        elif i == 24:
            # Ostankino Tower needle
            h = 26.0
            w = 1.4
        elif i in (42, 58):
            # Stalinist Seven Sisters silhouette
            h = 15.5
            w = 5.2
        x = math.cos(ang) * radius
        y = math.sin(ang) * radius
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y, h * 0.5 - 1.5))
        obj = bpy.context.active_object
        obj.scale = (w, 4.0, h)
        obj.rotation_euler = (0.0, 0.0, ang + math.pi * 0.5)
        obj.data.materials.append(mat)


def build_sky_world(is_storm: bool):
    world = bpy.data.worlds.new("MoscowHDRIWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    nodes = nt.nodes
    links = nt.links

    tex_coord = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tex_coord.outputs["Generated"], sep.inputs["Vector"])

    # Normalize z (-1..1) -> sky gradient factor (0 at horizon, 1 at zenith)
    sky_z = nodes.new("ShaderNodeMapRange")
    sky_z.inputs["From Min"].default_value = 0.0
    sky_z.inputs["From Max"].default_value = 0.72
    sky_z.clamp = True
    links.new(sep.outputs["Z"], sky_z.inputs["Value"])

    # Base sky zenith-to-horizon ramp
    sky_ramp = nodes.new("ShaderNodeValToRGB")
    cr = sky_ramp.color_ramp
    cr.interpolation = "EASE"
    if is_storm:
        cr.elements[0].position = 0.0
        cr.elements[0].color = (0.36, 0.22, 0.34, 1.0)  # City sodium/crimson horizon glow
        cr.elements[1].position = 1.0
        cr.elements[1].color = (0.04, 0.08, 0.20, 1.0)  # Deep indigo storm zenith
        e1 = cr.elements.new(0.24)
        e1.color = (0.14, 0.17, 0.32, 1.0)
    else:
        cr.elements[0].position = 0.0
        cr.elements[0].color = (0.98, 0.80, 0.64, 1.0)  # Warm golden-apricot Moscow horizon
        cr.elements[1].position = 1.0
        cr.elements[1].color = (0.15, 0.38, 0.78, 1.0)  # Crisp azure zenith
        e1 = cr.elements.new(0.26)
        e1.color = (0.50, 0.72, 0.94, 1.0)
    links.new(sky_z.outputs["Result"], sky_ramp.inputs["Fac"])

    # Ground hemisphere gradient (below horizon z < 0)
    gnd_z = nodes.new("ShaderNodeMapRange")
    gnd_z.inputs["From Min"].default_value = -0.55
    gnd_z.inputs["From Max"].default_value = 0.0
    gnd_z.clamp = True
    links.new(sep.outputs["Z"], gnd_z.inputs["Value"])

    gnd_mix = nodes.new("ShaderNodeMix")
    gnd_mix.data_type = "RGBA"
    if is_storm:
        gnd_mix.inputs["A"].default_value = (0.06, 0.08, 0.13, 1.0)
        gnd_mix.inputs["B"].default_value = (0.20, 0.16, 0.24, 1.0)
    else:
        gnd_mix.inputs["A"].default_value = (0.24, 0.23, 0.21, 1.0)
        gnd_mix.inputs["B"].default_value = (0.56, 0.50, 0.44, 1.0)
    links.new(gnd_z.outputs["Result"], gnd_mix.inputs["Factor"])

    # 3D seamless spherical cloud deck (macro cumulus + wispy detail)
    # Stretch Z slightly so clouds flatten realistically toward the horizon
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (1.6, 1.6, 3.8)
    links.new(tex_coord.outputs["Generated"], mapping.inputs["Vector"])

    noise_macro = nodes.new("ShaderNodeTexNoise")
    noise_macro.inputs["Scale"].default_value = 2.4 if not is_storm else 3.1
    noise_macro.inputs["Detail"].default_value = 8.0
    noise_macro.inputs["Roughness"].default_value = 0.58 if not is_storm else 0.66
    noise_macro.inputs["Distortion"].default_value = 0.35 if not is_storm else 0.65
    links.new(mapping.outputs["Vector"], noise_macro.inputs["Vector"])

    cloud_ramp = nodes.new("ShaderNodeValToRGB")
    ccr = cloud_ramp.color_ramp
    ccr.interpolation = "EASE"
    if is_storm:
        ccr.elements[0].position = 0.34
        ccr.elements[0].color = (0.0, 0.0, 0.0, 1.0)
        ccr.elements[1].position = 0.72
        ccr.elements[1].color = (0.92, 0.92, 0.92, 1.0)
    else:
        ccr.elements[0].position = 0.45
        ccr.elements[0].color = (0.0, 0.0, 0.0, 1.0)
        ccr.elements[1].position = 0.76
        ccr.elements[1].color = (0.88, 0.88, 0.88, 1.0)
    links.new(noise_macro.outputs["Fac"], cloud_ramp.inputs["Fac"])

    # Fade clouds out right at horizon (z < 0.03) and keep above horizon
    cloud_elev = nodes.new("ShaderNodeMapRange")
    cloud_elev.inputs["From Min"].default_value = 0.02
    cloud_elev.inputs["From Max"].default_value = 0.16
    cloud_elev.clamp = True
    links.new(sep.outputs["Z"], cloud_elev.inputs["Value"])

    cloud_mask = nodes.new("ShaderNodeMath")
    cloud_mask.operation = "MULTIPLY"
    links.new(cloud_ramp.outputs["Color"], cloud_mask.inputs[0])
    links.new(cloud_elev.outputs["Result"], cloud_mask.inputs[1])

    # Cloud color: sunlit warm bright clouds (day) vs moody crimson-lit storm bellies (storm)
    cloud_col_mix = nodes.new("ShaderNodeMix")
    cloud_col_mix.data_type = "RGBA"
    if is_storm:
        cloud_col_mix.inputs["A"].default_value = (0.48, 0.24, 0.36, 1.0)  # Crimson/city underlit storm
        cloud_col_mix.inputs["B"].default_value = (0.15, 0.20, 0.34, 1.0)  # Dark slate upper deck
    else:
        cloud_col_mix.inputs["A"].default_value = (1.55, 1.38, 1.18, 1.0)  # HDR sunlit warm rim
        cloud_col_mix.inputs["B"].default_value = (1.15, 1.22, 1.32, 1.0)  # Bright cumulus body
    links.new(sky_z.outputs["Result"], cloud_col_mix.inputs["Factor"])

    sky_with_clouds = nodes.new("ShaderNodeMix")
    sky_with_clouds.data_type = "RGBA"
    links.new(cloud_mask.outputs["Value"], sky_with_clouds.inputs["Factor"])
    links.new(sky_ramp.outputs["Color"], sky_with_clouds.inputs["A"])
    links.new(cloud_col_mix.outputs["Result"], sky_with_clouds.inputs["B"])

    # Sun (day) or Moon (storm) HDR directional lobe via dot product with unit light direction
    sun_dir = Vector((-0.62, 0.56, 0.55) if not is_storm else (0.48, -0.58, 0.65)).normalized()
    dot_node = nodes.new("ShaderNodeVectorMath")
    dot_node.operation = "DOT_PRODUCT"
    dot_node.inputs[1].default_value = (sun_dir.x, sun_dir.y, sun_dir.z)
    links.new(tex_coord.outputs["Generated"], dot_node.inputs[0])

    # Wide atmospheric glow around sun/moon
    glow_clamp = nodes.new("ShaderNodeMapRange")
    glow_clamp.inputs["From Min"].default_value = 0.65
    glow_clamp.inputs["From Max"].default_value = 1.0
    glow_clamp.clamp = True
    links.new(dot_node.outputs["Value"], glow_clamp.inputs["Value"])

    glow_pow = nodes.new("ShaderNodeMath")
    glow_pow.operation = "POWER"
    glow_pow.inputs[1].default_value = 5.0 if not is_storm else 7.0
    links.new(glow_clamp.outputs["Result"], glow_pow.inputs[0])

    # Tight bright solar/lunar disc core (gives crisp HDR metallic highlights!)
    core_clamp = nodes.new("ShaderNodeMapRange")
    core_clamp.inputs["From Min"].default_value = 0.965
    core_clamp.inputs["From Max"].default_value = 0.998
    core_clamp.clamp = True
    links.new(dot_node.outputs["Value"], core_clamp.inputs["Value"])

    core_pow = nodes.new("ShaderNodeMath")
    core_pow.operation = "POWER"
    core_pow.inputs[1].default_value = 3.0
    links.new(core_clamp.outputs["Result"], core_pow.inputs[0])

    # Scale halo + core into HDR RGB
    halo_scale = nodes.new("ShaderNodeVectorMath")
    halo_scale.operation = "SCALE"
    halo_scale.inputs[0].default_value = (1.65, 1.28, 0.85) if not is_storm else (0.55, 0.72, 1.15)
    links.new(glow_pow.outputs["Value"], halo_scale.inputs["Scale"])

    core_scale = nodes.new("ShaderNodeVectorMath")
    core_scale.operation = "SCALE"
    core_scale.inputs[0].default_value = (6.2, 5.2, 3.8) if not is_storm else (2.6, 3.1, 4.4)
    links.new(core_pow.outputs["Value"], core_scale.inputs["Scale"])

    add_halo = nodes.new("ShaderNodeVectorMath")
    add_halo.operation = "ADD"
    links.new(sky_with_clouds.outputs["Result"], add_halo.inputs[0])
    links.new(halo_scale.outputs["Vector"], add_halo.inputs[1])

    add_core = nodes.new("ShaderNodeVectorMath")
    add_core.operation = "ADD"
    links.new(add_halo.outputs["Vector"], add_core.inputs[0])
    links.new(core_scale.outputs["Vector"], add_core.inputs[1])

    # Blend ground hemisphere vs upper sky across horizon (-0.02..+0.02)
    hemi_mask = nodes.new("ShaderNodeMapRange")
    hemi_mask.inputs["From Min"].default_value = -0.02
    hemi_mask.inputs["From Max"].default_value = 0.02
    hemi_mask.clamp = True
    links.new(sep.outputs["Z"], hemi_mask.inputs["Value"])

    final_mix = nodes.new("ShaderNodeMix")
    final_mix.data_type = "RGBA"
    links.new(hemi_mask.outputs["Result"], final_mix.inputs["Factor"])
    links.new(gnd_mix.outputs["Result"], final_mix.inputs["A"])
    links.new(add_core.outputs["Vector"], final_mix.inputs["B"])

    bg = nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 1.0
    links.new(final_mix.outputs["Result"], bg.inputs["Color"])

    out = nodes.new("ShaderNodeOutputWorld")
    links.new(bg.outputs["Background"], out.inputs["Surface"])


def render_variant(key: str, is_storm: bool):
    clear_scene()
    setup_panorama_camera()
    add_distant_moscow_skyline(is_storm)
    build_sky_world(is_storm)

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100

    # 1. Save true 32-bit Radiance .hdr
    hdr_path = os.path.join(TEX_OUT, f"moscow_sky_{key}.hdr")
    scene.view_settings.view_transform = "Raw"
    scene.render.image_settings.file_format = "HDR"
    scene.render.filepath = hdr_path
    bpy.ops.render.render(write_still=True)

    # 2. Save tonemapped AgX PNG preview for visual inspection
    os.makedirs(PREV_OUT, exist_ok=True)
    prev_path = os.path.join(PREV_OUT, f"preview_hdri_{key}.png")
    scene.view_settings.view_transform = "AgX"
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = prev_path
    bpy.ops.render.render(write_still=True)

    sz_kb = os.path.getsize(hdr_path) // 1024
    print(f"[Blender Cycles HDRI] {hdr_path}: {sz_kb} KB (preview -> {prev_path})")


def main():
    os.makedirs(TEX_OUT, exist_ok=True)
    render_variant("day", is_storm=False)
    render_variant("storm", is_storm=True)
    print("MOSCOW_HDRI_DONE")


if __name__ == "__main__":
    main()
