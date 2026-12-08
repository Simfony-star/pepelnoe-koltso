"""Repair double-gamma (^2.2) darkening across 68 GLB models and 3 pk_*_detail.png textures.

Reads each target GLB directly (JSON + BIN chunks), preserves 100% of geometry, UVs,
nodes, animations, transforms, normal maps, metallic/roughness, emissive maps, and
baseColorFactor, and replaces only embedded PNG bytes of affected baseColorTexture images
with exact sRGB-corrected inverse pow(x, 1/2.2) RGB pixels (alpha preserved untouched).
"""

import io
import json
import pathlib
import struct

import numpy as np
from PIL import Image

MODELS_DIR = pathlib.Path(r"C:\Users\Simfony\Desktop\ms\assets\models")
TEXTURES_DIR = pathlib.Path(r"C:\Users\Simfony\Desktop\ms\assets\textures")

ALREADY_CLEAN = {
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
    "mammoth_zhek.glb",
    "eva_mech.glb",
    "rkn_boss.glb",
}

IMG_PREFIXES = ("f_", "t_", "p_", "vc_", "a_", "train_", "tex_")
IMG_SUFFIXES = ("_a", "_d", "_alb")

DETAIL_TEXTURES = (
    "pk_paint_detail.png",
    "pk_metal_detail.png",
    "pk_glass_detail.png",
)


def _is_affected_image_name(name: str) -> bool:
    return name.startswith(IMG_PREFIXES) and name.endswith(IMG_SUFFIXES)


def _fix_png_bytes(chunk: bytes) -> tuple[bytes, float, float]:
    im = Image.open(io.BytesIO(chunk))
    mode = im.mode
    if mode not in ("RGB", "RGBA"):
        im = im.convert("RGBA" if "A" in mode else "RGB")
        mode = im.mode
    arr = np.asarray(im, dtype=np.float32) / 255.0
    rgb_in = arr[:, :, :3]
    mean_before = float(rgb_in.mean())
    rgb_fixed = np.power(np.clip(rgb_in, 0.0, 1.0), 1.0 / 2.2)
    mean_after = float(rgb_fixed.mean())

    out_arr = np.empty_like(arr)
    out_arr[:, :, :3] = rgb_fixed
    if mode == "RGBA":
        out_arr[:, :, 3] = arr[:, :, 3]
    u8 = np.round(np.clip(out_arr, 0.0, 1.0) * 255.0).astype(np.uint8)
    buf = io.BytesIO()
    Image.fromarray(u8, mode=mode).save(buf, format="PNG", optimize=True)
    return buf.getvalue(), mean_before, mean_after


def patch_glb(path: pathlib.Path) -> bool:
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
    orig_anims = len(g.get("animations", []))

    textures = g.get("textures", [])
    images = g.get("images", [])
    buffer_views = g.get("bufferViews", [])

    def _tex_bv(tex_ref) -> int | None:
        if not isinstance(tex_ref, dict) or "index" not in tex_ref:
            return None
        tidx = tex_ref["index"]
        if tidx < 0 or tidx >= len(textures):
            return None
        sidx = textures[tidx].get("source")
        if sidx is None or sidx < 0 or sidx >= len(images):
            return None
        return images[sidx].get("bufferView")

    non_albedo_bvs: set[int] = set()
    target_bvs: dict[int, str] = {}

    for m in g.get("materials", []):
        for key in ("normalTexture", "occlusionTexture"):
            bv = _tex_bv(m.get(key))
            if bv is not None:
                non_albedo_bvs.add(bv)
        pbr = m.get("pbrMetallicRoughness", {})
        bv_mr = _tex_bv(pbr.get("metallicRoughnessTexture"))
        if bv_mr is not None:
            non_albedo_bvs.add(bv_mr)

        bc_tex = pbr.get("baseColorTexture")
        bv_bc = _tex_bv(bc_tex)
        if bv_bc is not None:
            sidx = textures[bc_tex["index"]]["source"]
            im_name = images[sidx].get("name", "")
            if _is_affected_image_name(im_name):
                target_bvs[bv_bc] = im_name

    if not target_bvs:
        return False

    assert set(target_bvs.keys()).isdisjoint(non_albedo_bvs), (
        f"{path.name}: target albedo bufferView shared with non-albedo map: "
        f"{set(target_bvs.keys()) & non_albedo_bvs}"
    )

    new_bin = bytearray()
    stats = []
    for bi, bv in enumerate(buffer_views):
        old_off = bv.get("byteOffset", 0)
        old_len = bv["byteLength"]
        chunk = bin_data[old_off:old_off + old_len]

        if bi in target_bvs:
            chunk, m_before, m_after = _fix_png_bytes(chunk)
            for im_meta in images:
                if im_meta.get("bufferView") == bi:
                    im_meta["mimeType"] = "image/png"
            stats.append(f"{target_bvs[bi]}:{m_before:.3f}->{m_after:.3f}")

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

    tmp_path = path.with_suffix(".glb.tmp")
    tmp_path.write_bytes(bytes(out))
    tmp_path.replace(path)

    # Validate output GLB integrity
    chk = path.read_bytes()
    cmagic, cver, ctot = struct.unpack_from("<III", chk, 0)
    assert cmagic == 0x46546C67 and cver == 2 and ctot == len(chk)
    cjlen, _ = struct.unpack_from("<II", chk, 12)
    cg = json.loads(chk[20:20 + cjlen].decode("utf-8"))
    cblen, _ = struct.unpack_from("<II", chk, 20 + cjlen)
    cbin = chk[28 + cjlen:28 + cjlen + cblen]
    assert len(cg.get("meshes", [])) == orig_meshes
    assert len(cg.get("materials", [])) == orig_mats
    assert len(cg.get("nodes", [])) == orig_nodes
    assert len(cg.get("animations", [])) == orig_anims

    for im_meta in cg.get("images", []):
        if im_meta.get("bufferView") in target_bvs:
            assert im_meta.get("mimeType") == "image/png"
            cbv = cg["bufferViews"][im_meta["bufferView"]]
            im_bytes = cbin[cbv.get("byteOffset", 0):cbv.get("byteOffset", 0) + cbv["byteLength"]]
            Image.open(io.BytesIO(im_bytes)).verify()

    print(f"PATCHED {path.name:28s} ({len(target_bvs):2d} tex): {', '.join(stats[:3])}")
    return True


def patch_detail_textures() -> None:
    for fn in DETAIL_TEXTURES:
        tp = TEXTURES_DIR / fn
        im = Image.open(tp).convert("RGB")
        assert im.size == (256, 256), f"{fn}: unexpected size {im.size}"
        raw = tp.read_bytes()
        fixed_bytes, m_before, m_after = _fix_png_bytes(raw)
        im_chk = Image.open(io.BytesIO(fixed_bytes))
        assert im_chk.size == (256, 256)
        tmp_tp = tp.with_suffix(".png.tmp")
        tmp_tp.write_bytes(fixed_bytes)
        tmp_tp.replace(tp)
        print(f"PATCHED TEX {fn:24s}: {m_before:.4f} -> {m_after:.4f} (256x256)")


def main() -> None:
    patched = []
    for path in sorted(MODELS_DIR.glob("*.glb")):
        if path.name in ALREADY_CLEAN:
            continue
        if patch_glb(path):
            patched.append(path.name)
    assert len(patched) == 68, f"Expected 68 patched GLBs, got {len(patched)}: {patched}"
    print(f"TOTAL_PATCHED_GLBS: {len(patched)}")
    patch_detail_textures()


if __name__ == "__main__":
    main()
