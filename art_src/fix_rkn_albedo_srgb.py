"""Repair double-gamma sRGB albedo PNGs embedded in the 13 RKN GLB models.

Reads each target GLB directly (JSON + BIN chunks), preserves 100% of geometry,
UVs, nodes, transforms, normal maps, and material factors, and replaces only the
PNG bytes of baseColorTexture images for specified RKN materials with clean 8-bit
sRGB-encoded seamless procedural patterns (no erroneous ^2.2 darkening).
"""
import io
import json
import math
import pathlib
import struct
import numpy as np
from PIL import Image

MODELS_DIR = pathlib.Path(r"C:\Users\Simfony\Desktop\ms\assets\models")

TARGETS = [
    "yard_2.glb",
    "generator_2.glb",
    "refinery_2.glb",
    "barracks_2.glb",
    "factory_2.glb",
    "harvester_2.glb",
    "turret_base_2.glb",
    "turret_head_2.glb",
    "rkn_rover.glb",
    "rkn_censor.glb",
    "rkn_enforcer.glb",
    "rkn_firewall.glb",
    "rkn_obelisk.glb",
]

# (pattern_kind, base_srgb)
RKN_SPECS: dict[str, tuple[str, tuple[float, float, float]]] = {
    "RKN_Obsidian": ("armor_panel", (0.204, 0.235, 0.322)),
    "RKN_Armor": ("armor_panel", (0.306, 0.349, 0.451)),
    "RKN_Steel": ("brushed_metal", (0.486, 0.533, 0.627)),
    "RKN_Crimson": ("armor_panel", (0.784, 0.118, 0.251)),
    "RKN_Glass": ("curtain_glass", (0.169, 0.302, 0.431)),
    "RKN_Tire": ("tread_plate", (0.169, 0.180, 0.212)),
    "RKN_Haz": ("hazard_stripe", (0.922, 0.663, 0.165)),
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
    x0m = x0 % freq
    y0m = y0 % freq
    x1m = (x0 + 1) % freq
    y1m = (y0 + 1) % freq
    c00 = _hash2(x0m, y0m, seed)
    c10 = _hash2(x1m, y0m, seed)
    c01 = _hash2(x0m, y1m, seed)
    c11 = _hash2(x1m, y1m, seed)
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


def generate_albedo_srgb(kind: str, base_srgb: tuple[float, float, float], res: int) -> np.ndarray:
    """Generate tileable [H,W,3] sRGB float32 albedo without grid seams."""
    u, v = _coords(res)
    noise_fine = _fbm(res, 16, 3, seed=101)
    noise_coarse = _fbm(res, 6, 3, seed=211)
    bc = np.array(base_srgb, dtype=np.float32).reshape((1, 1, 3))

    if kind == "armor_panel":
        streak = _fbm(res, 20, 3, seed=71)
        alb = np.maximum(bc, 0.045) * (0.98 + (streak - 0.5) * 0.11 + (noise_coarse - 0.5) * 0.07)[:, :, None]
    elif kind == "brushed_metal":
        row_noise = _hash2(np.zeros_like(u, dtype=np.int32), np.floor(v * res).astype(np.int32), 233)
        brush = 0.5 * row_noise + 0.5 * _value_noise(res, 16, seed=241)
        alb = np.maximum(bc, 0.055) * (0.96 + (brush - 0.5) * 0.12 + (noise_coarse - 0.5) * 0.05)[:, :, None]
    elif kind == "tread_plate":
        phase = (v * 14.0) % 1.0
        groove = phase < 0.40
        alb = np.maximum(bc, 0.05) * (0.96 + (noise_fine - 0.5) * 0.08)[:, :, None]
        alb = np.where(groove[:, :, None], alb * 0.72, alb * 1.06)
    elif kind == "curtain_glass":
        pane_grad = 0.88 + 0.18 * (1.0 - v) + 0.08 * np.sin(u * math.tau + v * math.pi)
        alb = np.maximum(bc, 0.04) * pane_grad[:, :, None]
    elif kind == "hazard_stripe":
        diag = ((u + v) * 4.0) % 1.0
        stripe_dark = diag < 0.46
        wear = noise_fine > 0.72
        yellow_col = np.clip(bc, 0.15, 1.0)
        dark_col = np.array([0.157, 0.169, 0.196], dtype=np.float32).reshape((1, 1, 3))
        alb = np.where(stripe_dark[:, :, None], dark_col, yellow_col)
        alb = alb * (0.90 + 0.20 * noise_coarse)[:, :, None]
        alb = np.where(wear[:, :, None], alb * 0.82, alb)
    else:
        alb = np.broadcast_to(bc, (res, res, 3)).copy()

    return np.clip(alb, 0.0, 1.0)


def encode_png_srgb(alb_srgb: np.ndarray) -> bytes:
    u8 = np.round(np.clip(alb_srgb, 0.0, 1.0) * 255.0).astype(np.uint8)
    buf = io.BytesIO()
    Image.fromarray(u8, mode="RGB").save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def patch_glb(path: pathlib.Path) -> None:
    raw = path.read_bytes()
    magic, version, total_len = struct.unpack_from("<III", raw, 0)
    assert magic == 0x46546C67 and version == 2 and total_len == len(raw), f"{path.name}: invalid GLB header"
    jlen, jtype = struct.unpack_from("<II", raw, 12)
    assert jtype == 0x4E4F534A, f"{path.name}: missing JSON chunk"
    g = json.loads(raw[20:20 + jlen].decode("utf-8"))
    blen, btype = struct.unpack_from("<II", raw, 20 + jlen)
    assert btype == 0x004E4942, f"{path.name}: missing BIN chunk"
    bin_data = raw[28 + jlen:28 + jlen + blen]

    orig_meshes = len(g.get("meshes", []))
    orig_mats = len(g.get("materials", []))
    orig_nodes = len(g.get("nodes", []))

    bv_to_spec: dict[int, tuple[str, str]] = {}
    textures = g.get("textures", [])
    images = g.get("images", [])
    buffer_views = g.get("bufferViews", [])

    for m in g.get("materials", []):
        mname = m.get("name", "")
        if mname not in RKN_SPECS:
            continue
        bc_tex = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if not bc_tex:
            continue
        img_idx = textures[bc_tex["index"]]["source"]
        im_meta = images[img_idx]
        if "bufferView" not in im_meta:
            continue
        bv_idx = im_meta["bufferView"]
        if bv_idx in bv_to_spec:
            assert bv_to_spec[bv_idx][0] == mname, f"{path.name}: shared bufferView {bv_idx} across materials"
        bv_to_spec[bv_idx] = (mname, im_meta.get("name", ""))

    assert bv_to_spec, f"{path.name}: found no RKN baseColorTexture bufferViews to patch"

    new_bin = bytearray()
    for bi, bv in enumerate(buffer_views):
        old_off = bv.get("byteOffset", 0)
        old_len = bv["byteLength"]
        chunk = bin_data[old_off:old_off + old_len]

        if bi in bv_to_spec:
            mname, imname = bv_to_spec[bi]
            im_orig = Image.open(io.BytesIO(chunk))
            res = im_orig.size[0]
            assert im_orig.size[0] == im_orig.size[1], f"{path.name}: non-square texture {im_orig.size} for {mname}"
            kind, base_srgb = RKN_SPECS[mname]
            alb = generate_albedo_srgb(kind, base_srgb, res)
            chunk = encode_png_srgb(alb)
            # Ensure mimeType is explicit image/png
            for im_meta in images:
                if im_meta.get("bufferView") == bi:
                    im_meta["mimeType"] = "image/png"

        bv["byteOffset"] = len(new_bin)
        bv["byteLength"] = len(chunk)
        new_bin.extend(chunk)
        while len(new_bin) % 4 != 0:
            new_bin.append(0)

    g["buffers"][0]["byteLength"] = len(new_bin)
    json_bytes = bytearray(json.dumps(g, separators=(",", ":"), ensure_ascii=False).encode("utf-8"))
    while len(json_bytes) % 4 != 0:
        json_bytes.append(0x20)

    out_total = 12 + 8 + len(json_bytes) + 8 + len(new_bin)
    out = bytearray()
    out.extend(struct.pack("<III", 0x46546C67, 2, out_total))
    out.extend(struct.pack("<II", len(json_bytes), 0x4E4F534A))
    out.extend(json_bytes)
    out.extend(struct.pack("<II", len(new_bin), 0x004E4942))
    out.extend(new_bin)
    path.write_bytes(bytes(out))

    # Validate written GLB thoroughly
    chk = path.read_bytes()
    cmagic, cver, ctot = struct.unpack_from("<III", chk, 0)
    assert cmagic == 0x46546C67 and cver == 2 and ctot == len(chk)
    cjlen, _ = struct.unpack_from("<II", chk, 12)
    cg = json.loads(chk[20:20 + cjlen].decode("utf-8"))
    cblen, _ = struct.unpack_from("<II", chk, 20 + cjlen)
    cbin = chk[28 + cjlen:28 + cjlen + cblen]
    assert len(cg["meshes"]) == orig_meshes and len(cg["materials"]) == orig_mats and len(cg["nodes"]) == orig_nodes

    summary = []
    for m in cg["materials"]:
        mn = m.get("name", "")
        if mn not in RKN_SPECS:
            continue
        bc_tex = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if not bc_tex:
            continue
        im_meta = cg["images"][cg["textures"][bc_tex["index"]]["source"]]
        assert im_meta.get("mimeType") == "image/png", f"{path.name}: {mn} bad mimeType"
        cbv = cg["bufferViews"][im_meta["bufferView"]]
        im_bytes = cbin[cbv.get("byteOffset", 0):cbv.get("byteOffset", 0) + cbv["byteLength"]]
        im_dec = Image.open(io.BytesIO(im_bytes)).convert("RGB")
        mean = (np.asarray(im_dec, dtype=np.float32) / 255.0).mean(axis=(0, 1))
        if mn in ("RKN_Obsidian", "RKN_Armor", "RKN_Steel"):
            assert float(mean.max()) >= 0.18, f"{path.name}: {mn} still too dark ({mean})"
        summary.append(f"{mn}:{im_dec.size[0]}={[round(float(x), 3) for x in mean]}")
    print(f"OK {path.name:18s} -> {', '.join(summary)}")


def main() -> None:
    for fn in TARGETS:
        patch_glb(MODELS_DIR / fn)


if __name__ == "__main__":
    main()
