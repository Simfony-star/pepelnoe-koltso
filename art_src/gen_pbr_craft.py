"""Generate seamless 512x512 PBR Normal + Godot 4 ORM maps via MaterialCraft + TextureCraft.

Outputs:
  assets/textures/pbr_cobble_normal.png
  assets/textures/pbr_cobble_orm.png
  assets/textures/pbr_asphalt_normal.png
  assets/textures/pbr_asphalt_orm.png
  assets/textures/pbr_facade_normal.png
  assets/textures/pbr_facade_orm.png
"""
import json
import math
import os
import shutil
import subprocess
import tempfile
from PIL import Image

REPO = r"C:\Users\Simfony\Desktop\ms"
TEX_OUT = os.path.join(REPO, "assets", "textures")
MAT_DIR = os.path.join(REPO, "art_src", "materials")
MCRAFT_CLI = r"C:\Program Files\MaterialCraft\materialcraft-cli.exe"
TCRAFT_CLI = r"C:\Program Files\TextureCraft\texturecraft-cli.exe"
SIZE = 512


def _hash2(ix: int, iy: int, seed: int) -> float:
    n = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0x1000000)


def _tile_value_noise(size: int, freq: int, seed: int) -> list[float]:
    grid = [_hash2(x, y, seed) for y in range(freq) for x in range(freq)]
    out = [0.0] * (size * size)
    inv = freq / float(size)
    for y in range(size):
        gy = y * inv
        y0 = int(gy) % freq
        y1 = (y0 + 1) % freq
        ty = gy - math.floor(gy)
        sy = ty * ty * (3.0 - 2.0 * ty)
        row0 = y0 * freq
        row1 = y1 * freq
        base = y * size
        for x in range(size):
            gx = x * inv
            x0 = int(gx) % freq
            x1 = (x0 + 1) % freq
            tx = gx - math.floor(gx)
            sx = tx * tx * (3.0 - 2.0 * tx)
            a = grid[row0 + x0] * (1.0 - sx) + grid[row0 + x1] * sx
            b = grid[row1 + x0] * (1.0 - sx) + grid[row1 + x1] * sx
            out[base + x] = a * (1.0 - sy) + b * sy
    return out


def _fbm(size: int, octaves: list[tuple[int, float, int]]) -> list[float]:
    acc = [0.0] * (size * size)
    wsum = 0.0
    for freq, w, seed in octaves:
        layer = _tile_value_noise(size, freq, seed)
        for i in range(size * size):
            acc[i] += layer[i] * w
        wsum += w
    if wsum > 0.0:
        inv = 1.0 / wsum
        for i in range(size * size):
            acc[i] *= inv
    return acc


def _save_gray(vals: list[float], path: str) -> None:
    img = Image.new("L", (SIZE, SIZE))
    img.putdata([max(0, min(255, int(v * 255.0 + 0.5))) for v in vals])
    img.save(path)


def _make_cobble_height(path: str) -> None:
    """Sobyanin Moscow granite cobble courses (running bond, chamfered edges, granite grain)."""
    grain = _fbm(SIZE, [(8, 0.35, 11), (16, 0.30, 12), (32, 0.22, 13), (64, 0.13, 14)])
    rows = 8
    cols = 4
    vals = [0.0] * (SIZE * SIZE)
    for y in range(SIZE):
        v = y / float(SIZE) * rows
        ri = int(v) % rows
        fv = v - math.floor(v)
        offset = 0.5 if (ri % 2 == 1) else 0.0
        for x in range(SIZE):
            u = (x / float(SIZE) * cols + offset) % cols
            ci = int(u) % cols
            fu = u - math.floor(u)
            # Chamfered mortar groove
            du = min(fu, 1.0 - fu)
            dv = min(fv, 1.0 - fv)
            edge_u = min(1.0, max(0.0, (du - 0.045) / 0.085))
            edge_v = min(1.0, max(0.0, (dv - 0.055) / 0.095))
            bevel = (edge_u * edge_u * (3.0 - 2.0 * edge_u)) * (edge_v * edge_v * (3.0 - 2.0 * edge_v))
            tile_h = 0.72 + 0.18 * _hash2(ci, ri, 77)
            g = grain[y * SIZE + x]
            # Slight crown + granite micro-relief
            h = 0.12 * g + bevel * (tile_h + 0.14 * (g - 0.5))
            vals[y * SIZE + x] = max(0.0, min(1.0, h))
    _save_gray(vals, path)


def _make_asphalt_height(path: str) -> None:
    """Worn Moscow asphalt: multi-scale aggregate grit + subtle tar seams & wheel-rut wear."""
    macro = _fbm(SIZE, [(4, 0.45, 21), (8, 0.35, 22), (16, 0.20, 23)])
    grit = _fbm(SIZE, [(32, 0.45, 24), (64, 0.35, 25), (128, 0.20, 26)])
    cracks = _tile_value_noise(SIZE, 8, 29)
    vals = [0.0] * (SIZE * SIZE)
    for i in range(SIZE * SIZE):
        # Sharp narrow dark line where cracks crosses 0.5
        c_dist = abs(cracks[i] - 0.5)
        crack_dip = max(0.0, 1.0 - c_dist / 0.022) * 0.32
        h = 0.48 + (macro[i] - 0.5) * 0.28 + (grit[i] - 0.5) * 0.42 - crack_dip
        vals[i] = max(0.0, min(1.0, h))
    _save_gray(vals, path)


def _make_facade_height(path: str) -> None:
    """Weathered Moscow plaster & concrete panel facade: subtle joints + mineral stucco."""
    stucco = _fbm(SIZE, [(8, 0.30, 31), (16, 0.30, 32), (32, 0.25, 33), (64, 0.15, 34)])
    rows = 4
    cols = 2
    vals = [0.0] * (SIZE * SIZE)
    for y in range(SIZE):
        v = y / float(SIZE) * rows
        ri = int(v) % rows
        fv = v - math.floor(v)
        for x in range(SIZE):
            u = x / float(SIZE) * cols
            ci = int(u) % cols
            fu = u - math.floor(u)
            du = min(fu, 1.0 - fu)
            dv = min(fv, 1.0 - fv)
            seam_u = min(1.0, max(0.0, (du - 0.014) / 0.028))
            seam_v = min(1.0, max(0.0, (dv - 0.022) / 0.040))
            panel = seam_u * seam_v
            panel_bias = (_hash2(ci, ri, 91) - 0.5) * 0.08
            s = stucco[y * SIZE + x]
            h = 0.25 + panel * (0.48 + panel_bias) + (s - 0.5) * 0.34
            vals[y * SIZE + x] = max(0.0, min(1.0, h))
    _save_gray(vals, path)


def build_materialcraft_graph(
    name: str,
    height_png: str,
    sbs_path: str,
    mc_export_dir: str,
    normal_intensity: float,
    rough_out_low: float,
    rough_out_high: float,
    ao_out_low: float,
    base_color: list[float],
) -> dict[str, str]:
    """Create a procedural MaterialCraft .sbs graph, cook at 512x512, and export PNG PBR maps."""
    os.makedirs(mc_export_dir, exist_ok=True)
    subprocess.run(
        [MCRAFT_CLI, "new", "pbr", sbs_path, "--size", str(SIZE), "--name", name],
        check=True,
        stdout=subprocess.DEVNULL,
    )
    # Import height bitmap into package resources first so we get its resource name
    imp_res = json.loads(
        subprocess.check_output(
            [
                MCRAFT_CLI,
                "run",
                sbs_path,
                "file.importBitmap",
                json.dumps({"path": height_png, "name": f"{name}_height"}),
                "-o",
                sbs_path,
            ],
            text=True,
        )
    )
    res_name = imp_res.get("name", f"{name}_height")

    # Build node graph via batch JSON:
    # Existing PBR template output nodes:
    #   2=basecolor, 4=normal, 6=roughness, 8=metallic, 10=height, 12=ambientocclusion
    #   1=uniform basecolor, 7=uniform metallic (0.0)
    # New nodes added in order get sequential IDs starting at 13:
    #   13: bitmap (height source, linear, grayscale)
    #   14: blur (subtle smoothing for clean normal bevels)
    #   15: normal (OpenGL tangent normal from height)
    #   16: levels (inverted/remapped roughness from height)
    #   17: levels (crevice ambient occlusion from height)
    batch = {
        "open": sbs_path,
        "steps": [
            {
                "id": "graph.node.param",
                "params": {"id": 1, "param": "color", "value": base_color},
            },
            {
                "id": "graph.node.add",
                "params": {
                    "def": "bitmap",
                    "at": [-500, 0],
                    "params": {"resource": res_name, "colour_space": 1, "color_mode": False},
                    "label": "HeightSource",
                },
            },
            {
                "id": "graph.node.add",
                "params": {
                    "def": "blur",
                    "at": [-280, 0],
                    "params": {"intensity": 0.45},
                    "label": "BevelSmooth",
                },
            },
            {
                "id": "graph.node.add",
                "params": {
                    "def": "normal",
                    "at": [-40, -120],
                    "params": {"intensity": normal_intensity, "opengl": True},
                    "label": "OpenGLNormal",
                },
            },
            {
                "id": "graph.node.add",
                "params": {
                    "def": "levels",
                    "at": [-40, 80],
                    "params": {
                        "in_low": [0.0, 0.0, 0.0, 0.0],
                        "in_high": [1.0, 1.0, 1.0, 1.0],
                        "out_low": [rough_out_high, rough_out_high, rough_out_high, 1.0],
                        "out_high": [rough_out_low, rough_out_low, rough_out_low, 1.0],
                    },
                    "label": "RoughnessMap",
                },
            },
            {
                "id": "graph.node.add",
                "params": {
                    "def": "levels",
                    "at": [-40, 260],
                    "params": {
                        "in_low": [0.0, 0.0, 0.0, 0.0],
                        "in_high": [0.85, 0.85, 0.85, 1.0],
                        "out_low": [ao_out_low, ao_out_low, ao_out_low, 1.0],
                        "out_high": [1.0, 1.0, 1.0, 1.0],
                    },
                    "label": "CreviceAO",
                },
            },
            {"id": "graph.connect", "params": {"from": 13, "to": 14, "toPort": "input"}},
            {"id": "graph.connect", "params": {"from": 14, "to": 15, "toPort": "input"}},
            {"id": "graph.connect", "params": {"from": 15, "to": 4, "toPort": "input"}},
            {"id": "graph.connect", "params": {"from": 13, "to": 16, "toPort": "input"}},
            {"id": "graph.connect", "params": {"from": 16, "to": 6, "toPort": "input"}},
            {"id": "graph.connect", "params": {"from": 13, "to": 10, "toPort": "input"}},
            {"id": "graph.connect", "params": {"from": 14, "to": 17, "toPort": "input"}},
            {"id": "graph.connect", "params": {"from": 17, "to": 12, "toPort": "input"}},
            {"id": "graph.cook", "params": {"full": True}},
            {
                "id": "file.export",
                "params": {
                    "dir": mc_export_dir,
                    "format": "png",
                    "depth": 8,
                    "size": SIZE,
                    "outputs": ["normal", "roughness", "ambientocclusion"],
                },
            },
        ],
        "save": sbs_path,
    }
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as tf:
        json.dump(batch, tf)
        batch_path = tf.name
    try:
        res = subprocess.run([MCRAFT_CLI, "batch", batch_path], capture_output=True, text=True)
        if res.returncode != 0:
            raise RuntimeError(f"MaterialCraft batch failed for {name}:\n{res.stdout}\n{res.stderr}")
    finally:
        os.unlink(batch_path)

    out_files = os.listdir(mc_export_dir)
    maps = {}
    for k in ("normal", "roughness", "ambientocclusion"):
        match = next((f for f in out_files if k in f.lower() and f.endswith(".png")), None)
        if not match:
            raise RuntimeError(f"Missing MaterialCraft output '{k}' in {mc_export_dir}: {out_files}")
        maps[k] = os.path.join(mc_export_dir, match)
    return maps


def export_via_texturecraft(
    key: str,
    builtin_mat: str,
    tcraft_path: str,
    export_dir: str,
) -> tuple[str, str]:
    """Apply TextureCraft physical material on builtin:plane and export Godot 4 (ORM)."""
    os.makedirs(export_dir, exist_ok=True)
    subprocess.run(
        [TCRAFT_CLI, "new", "builtin:plane", tcraft_path, "--resolution", str(SIZE)],
        check=True,
        stdout=subprocess.DEVNULL,
    )
    batch = {
        "open": tcraft_path,
        "steps": [
            {"id": "material.apply", "params": {"material": builtin_mat}},
            {
                "id": "file.exportTextures",
                "params": {
                    "dir": export_dir,
                    "preset": "Godot 4 (ORM)",
                    "format": "png",
                    "bitDepth": 8,
                    "padding": "none",
                    "size": SIZE,
                    "normalFormat": "openGl",
                },
            },
        ],
        "save": tcraft_path,
    }
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as tf:
        json.dump(batch, tf)
        batch_path = tf.name
    try:
        res = subprocess.run([TCRAFT_CLI, "batch", batch_path], capture_output=True, text=True)
        if res.returncode != 0:
            raise RuntimeError(f"TextureCraft batch failed for {key}:\n{res.stdout}\n{res.stderr}")
    finally:
        os.unlink(batch_path)

    exported = os.listdir(export_dir)
    nrm_file = next((f for f in exported if "normal" in f.lower() and f.endswith(".png")), None)
    orm_file = next((f for f in exported if "orm" in f.lower() and f.endswith(".png")), None)
    if not nrm_file or not orm_file:
        raise RuntimeError(f"Expected Normal + ORM in {export_dir}, found: {exported}")
    return os.path.join(export_dir, nrm_file), os.path.join(export_dir, orm_file)


def combine_and_install(mc_maps: dict[str, str], tc_nrm: str, tc_orm: str, key: str, tc_detail_w: float) -> None:
    """Combine MaterialCraft macro relief + TextureCraft Godot 4 ORM micro-detail via RNM."""
    dst_nrm = os.path.join(TEX_OUT, f"pbr_{key}_normal.png")
    dst_orm = os.path.join(TEX_OUT, f"pbr_{key}_orm.png")

    mc_n = list(Image.open(mc_maps["normal"]).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS).getdata())
    mc_r = list(Image.open(mc_maps["roughness"]).convert("L").resize((SIZE, SIZE), Image.LANCZOS).getdata())
    mc_ao = list(Image.open(mc_maps["ambientocclusion"]).convert("L").resize((SIZE, SIZE), Image.LANCZOS).getdata())
    tc_n = list(Image.open(tc_nrm).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS).getdata())
    tc_o = list(Image.open(tc_orm).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS).getdata())

    out_n = []
    out_o = []
    for i in range(SIZE * SIZE):
        # Reoriented Normal Mapping (RNM) blending MaterialCraft macro + TextureCraft micro
        tx = (mc_n[i][0] / 255.0) * 2.0 - 1.0
        ty = (mc_n[i][1] / 255.0) * 2.0 - 1.0
        tz = (mc_n[i][2] / 255.0) * 2.0 - 1.0 + 1.0
        ux = ((tc_n[i][0] / 255.0) * 2.0 - 1.0) * (-tc_detail_w)
        uy = ((tc_n[i][1] / 255.0) * 2.0 - 1.0) * (-tc_detail_w)
        uz = (tc_n[i][2] / 255.0) * 2.0 - 1.0
        dot = tx * ux + ty * uy + tz * uz
        rx = tx * dot - tz * ux
        ry = ty * dot - tz * uy
        rz = tz * dot - tz * uz
        inv_l = 1.0 / max(1e-6, math.sqrt(rx * rx + ry * ry + rz * rz))
        nx = max(0, min(255, int((rx * inv_l * 0.5 + 0.5) * 255.0 + 0.5)))
        ny = max(0, min(255, int((ry * inv_l * 0.5 + 0.5) * 255.0 + 0.5)))
        nz = max(0, min(255, int((rz * inv_l * 0.5 + 0.5) * 255.0 + 0.5)))
        out_n.append((nx, ny, nz))

        # Godot 4 ORM: R = AO (multiply macro * micro), G = Roughness (blend), B = Metallic
        ao = int(max(0.0, min(1.0, (mc_ao[i] / 255.0) * (0.35 + 0.65 * (tc_o[i][0] / 255.0)))) * 255.0 + 0.5)
        rough = int(max(0.0, min(1.0, (mc_r[i] / 255.0) * 0.62 + (tc_o[i][1] / 255.0) * 0.38)) * 255.0 + 0.5)
        metal = min(26, int(tc_o[i][2] * 0.35))
        out_o.append((ao, rough, metal))

    img_n = Image.new("RGB", (SIZE, SIZE))
    img_n.putdata(out_n)
    img_n.save(dst_nrm, optimize=True)

    img_o = Image.new("RGB", (SIZE, SIZE))
    img_o.putdata(out_o)
    img_o.save(dst_orm, optimize=True)

    n_r_min, n_r_max = min(p[0] for p in out_n), max(p[0] for p in out_n)
    n_b_avg = sum(p[2] for p in out_n) / len(out_n)
    ao_min, ao_max = min(p[0] for p in out_o), max(p[0] for p in out_o)
    rg_min, rg_max = min(p[1] for p in out_o), max(p[1] for p in out_o)
    mt_max = max(p[2] for p in out_o)
    print(
        f"[{key}] installed: normal={os.path.getsize(dst_nrm)//1024}KB "
        f"(R:{n_r_min}..{n_r_max}, B_avg:{n_b_avg:.1f}), "
        f"orm={os.path.getsize(dst_orm)//1024}KB "
        f"(AO:{ao_min}..{ao_max}, Rough:{rg_min}..{rg_max}, MetMax:{mt_max})"
    )


def main() -> None:
    os.makedirs(MAT_DIR, exist_ok=True)
    probe = os.path.join(MAT_DIR, "_probe_pbr.sbs")
    if os.path.exists(probe):
        os.remove(probe)

    work_dir = tempfile.mkdtemp(prefix="artcraft_pbr_")
    try:
        specs = [
            {
                "key": "cobble",
                "name": "MoscowCobble",
                "height_fn": _make_cobble_height,
                "builtin_mat": "cobblestone",
                "normal_intensity": 3.4,
                "rough_low": 0.48,
                "rough_high": 0.88,
                "ao_low": 0.50,
                "base_color": [0.46, 0.45, 0.44, 1.0],
            },
            {
                "key": "asphalt",
                "name": "MoscowAsphalt",
                "height_fn": _make_asphalt_height,
                "builtin_mat": "asphalt",
                "normal_intensity": 2.4,
                "rough_low": 0.55,
                "rough_high": 0.92,
                "ao_low": 0.58,
                "base_color": [0.22, 0.23, 0.25, 1.0],
            },
            {
                "key": "facade",
                "name": "MoscowFacade",
                "height_fn": _make_facade_height,
                "builtin_mat": "plaster",
                "normal_intensity": 2.6,
                "rough_low": 0.62,
                "rough_high": 0.94,
                "ao_low": 0.56,
                "base_color": [0.64, 0.61, 0.57, 1.0],
            },
        ]

        for sp in specs:
            k = sp["key"]
            h_png = os.path.join(work_dir, f"{k}_height.png")
            sp["height_fn"](h_png)
            sbs_path = os.path.join(MAT_DIR, f"moscow_{k}.sbs")
            mc_exp_dir = os.path.join(work_dir, f"mc_{k}")
            tcraft_path = os.path.join(work_dir, f"moscow_{k}.tcraft")
            exp_dir = os.path.join(work_dir, f"export_{k}")

            mc_maps = build_materialcraft_graph(
                name=sp["name"],
                height_png=h_png,
                sbs_path=sbs_path,
                mc_export_dir=mc_exp_dir,
                normal_intensity=sp["normal_intensity"],
                rough_out_low=sp["rough_low"],
                rough_out_high=sp["rough_high"],
                ao_out_low=sp["ao_low"],
                base_color=sp["base_color"],
            )
            tc_nrm, tc_orm = export_via_texturecraft(
                key=k,
                builtin_mat=sp["builtin_mat"],
                tcraft_path=tcraft_path,
                export_dir=exp_dir,
            )
            combine_and_install(mc_maps, tc_nrm, tc_orm, k, tc_detail_w=0.42 if k == "cobble" else 0.55)

            # Render a 3D HQ beauty preview from MaterialCraft into scratch
            prev_dir = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\scratch"
            os.makedirs(prev_dir, exist_ok=True)
            subprocess.run(
                [
                    MCRAFT_CLI,
                    "render",
                    sbs_path,
                    os.path.join(prev_dir, f"preview_{k}.png"),
                    "--size",
                    "320x320",
                    "--scene",
                    "rounded_cube",
                    "--hq",
                ],
                check=True,
                stdout=subprocess.DEVNULL,
            )
    finally:
        shutil.rmtree(work_dir, ignore_errors=True)
    print("PBR_CRAFT_DONE")


if __name__ == "__main__":
    main()
