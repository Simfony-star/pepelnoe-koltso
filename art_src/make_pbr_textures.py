"""Generate tileable 512x512 procedural PBR Normal + ORM texture maps for Pepelnoe Koltso."""

import os
import struct
import zlib
import numpy as np

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\textures"
SIZE = 512


def write_png_rgb(path: str, rgb: np.ndarray):
    """Write an uncompressed RGB uint8 numpy array (H,W,3) to a PNG file cleanly."""
    h, w, c = rgb.shape
    assert c == 3 and rgb.dtype == np.uint8
    raw_rows = b"".join(b"\x00" + rgb[y].tobytes() for y in range(h))
    compressed = zlib.compress(raw_rows, level=9)

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as fh:
        fh.write(png)


def tileable_noise(freq: int, seed: int) -> np.ndarray:
    """Periodic value noise sampled over a 512x512 seamless grid."""
    rng = np.random.default_rng(seed)
    grid = rng.random((freq, freq), dtype=np.float32)
    coords = np.linspace(0.0, float(freq), SIZE, endpoint=False, dtype=np.float32)
    ix0 = np.floor(coords).astype(np.int32) % freq
    fx = coords - np.floor(coords)
    u = fx * fx * (3.0 - 2.0 * fx)
    ix1 = (ix0 + 1) % freq

    v00 = grid[ix0[:, None], ix0[None, :]]
    v10 = grid[ix0[:, None], ix1[None, :]]
    v01 = grid[ix1[:, None], ix0[None, :]]
    v11 = grid[ix1[:, None], ix1[None, :]]
    vx0 = v00 * (1.0 - u[None, :]) + v10 * u[None, :]
    vx1 = v01 * (1.0 - u[None, :]) + v11 * u[None, :]
    return vx0 * (1.0 - u[:, None]) + vx1 * u[:, None]


def tileable_fbm(base_freq: int, octaves: int, seed: int) -> np.ndarray:
    acc = np.zeros((SIZE, SIZE), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    for o in range(octaves):
        acc += tileable_noise(base_freq * (1 << o), seed + o * 97) * amp
        norm += amp
        amp *= 0.5
    return acc / norm


def brick_field(cols: int, rows: int, mortar_x: float, mortar_y: float, bevel: float, seed: int):
    """Returns (height [0..1], mortar_mask [0..1], per_tile_hash [0..1])."""
    y = np.linspace(0.0, float(rows), SIZE, endpoint=False, dtype=np.float32)[:, None]
    x = np.linspace(0.0, float(cols), SIZE, endpoint=False, dtype=np.float32)[None, :]
    row_idx = np.floor(y).astype(np.int32)
    x_stagger = x + (row_idx % 2) * 0.5
    col_idx = np.floor(x_stagger).astype(np.int32) % cols

    fy = y - np.floor(y)
    fx = x_stagger - np.floor(x_stagger)
    dy = np.minimum(fy, 1.0 - fy)
    dx = np.minimum(fx, 1.0 - fx)

    edge_x = np.clip((dx - mortar_x) / bevel, 0.0, 1.0)
    edge_y = np.clip((dy - mortar_y) / bevel, 0.0, 1.0)
    chamfer = np.minimum(edge_x, edge_y)
    chamfer = chamfer * chamfer * (3.0 - 2.0 * chamfer)

    rng = np.random.default_rng(seed)
    tile_lut = rng.random((rows, cols), dtype=np.float32)
    tile_var = tile_lut[row_idx % rows, col_idx]
    height = chamfer * (0.86 + 0.14 * tile_var)
    mortar = 1.0 - np.clip(np.minimum(edge_x, edge_y) * 2.2, 0.0, 1.0)
    return height, mortar, tile_var


def height_to_normal_rgb(h: np.ndarray, strength: float) -> np.ndarray:
    """Periodic central-difference height -> tangent-space Normal PNG (uint8)."""
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5 * strength
    nz = np.ones_like(h, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(dx * dx + dy * dy + nz * nz + 1e-8)
    nx = (-dx * inv_len) * 0.5 + 0.5
    ny = (-dy * inv_len) * 0.5 + 0.5
    nz_u = (nz * inv_len) * 0.5 + 0.5
    rgb = np.stack([nx, ny, nz_u], axis=-1)
    return np.clip(rgb * 255.0, 0.0, 255.0).astype(np.uint8)


def pack_orm(ao: np.ndarray, rough: np.ndarray, detail: np.ndarray) -> np.ndarray:
    rgb = np.stack([np.clip(ao, 0.0, 1.0), np.clip(rough, 0.0, 1.0), np.clip(detail, 0.0, 1.0)], axis=-1)
    return np.clip(rgb * 255.0, 0.0, 255.0).astype(np.uint8)


def make_cobble():
    h_stone, mortar, t_var = brick_field(cols=8, rows=12, mortar_x=0.05, mortar_y=0.075, bevel=0.12, seed=101)
    grain = tileable_fbm(16, 4, seed=107)
    fine = tileable_noise(64, seed=113)
    h = h_stone * 0.80 + grain * 0.14 + fine * 0.06
    nrm = height_to_normal_rgb(h, strength=3.4)
    ao = 1.0 - mortar * 0.42 - (1.0 - grain) * 0.12
    rough = np.clip(0.56 + mortar * 0.28 + (fine - 0.5) * 0.16 + (t_var - 0.5) * 0.08, 0.25, 0.95)
    orm = pack_orm(ao, rough, h)
    write_png_rgb(os.path.join(OUT_DIR, "pbr_cobble_normal.png"), nrm)
    write_png_rgb(os.path.join(OUT_DIR, "pbr_cobble_orm.png"), orm)


def make_asphalt():
    coarse = tileable_fbm(8, 4, seed=201)
    med = tileable_fbm(32, 3, seed=211)
    pebble = tileable_noise(96, seed=223)
    h = coarse * 0.28 + med * 0.34 + pebble * 0.38
    nrm = height_to_normal_rgb(h, strength=2.3)
    ao = 0.84 + 0.16 * coarse - (1.0 - pebble) * 0.08
    rough = np.clip(0.46 + (coarse - 0.5) * 0.18 + (1.0 - pebble) * 0.20, 0.26, 0.88)
    orm = pack_orm(ao, rough, h)
    write_png_rgb(os.path.join(OUT_DIR, "pbr_asphalt_normal.png"), nrm)
    write_png_rgb(os.path.join(OUT_DIR, "pbr_asphalt_orm.png"), orm)


def make_facade():
    h_brick, mortar, t_var = brick_field(cols=6, rows=12, mortar_x=0.04, mortar_y=0.06, bevel=0.08, seed=307)
    stucco = tileable_fbm(16, 4, seed=313)
    micro = tileable_noise(64, seed=331)
    h = h_brick * 0.65 + stucco * 0.25 + micro * 0.10
    nrm = height_to_normal_rgb(h, strength=2.8)
    ao = 1.0 - mortar * 0.34 - (1.0 - stucco) * 0.14
    rough = np.clip(0.58 + mortar * 0.24 + (stucco - 0.5) * 0.16 + (t_var - 0.5) * 0.08, 0.30, 0.94)
    orm = pack_orm(ao, rough, h)
    write_png_rgb(os.path.join(OUT_DIR, "pbr_facade_normal.png"), nrm)
    write_png_rgb(os.path.join(OUT_DIR, "pbr_facade_orm.png"), orm)


if __name__ == "__main__":
    make_cobble()
    make_asphalt()
    make_facade()
    for fn in sorted(os.listdir(OUT_DIR)):
        if fn.startswith("pbr_"):
            print("GENERATED_PBR:", fn, f"{os.path.getsize(os.path.join(OUT_DIR, fn)) / 1024.0:.1f} KB")
