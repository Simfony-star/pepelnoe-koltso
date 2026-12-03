"""Generate seamless 256x256 tileable micro-PBR normal and roughness-detail maps
for unit & building GLB StandardMaterial3D surfaces in Ashen Ring (v1.5.0).
"""
import os
import numpy as np
from PIL import Image

OUT_DIR = r"C:\Users\Simfony\Desktop\ms\assets\textures"
SIZE = 256


def periodic_noise(rng: np.random.Generator, size: int, freq_x: float, freq_y: float, power: float = 1.5) -> np.ndarray:
    """Generate a strictly periodic 2D noise field via frequency-domain filtering."""
    white = rng.standard_normal((size, size))
    spec = np.fft.rfft2(white)
    ky = np.fft.fftfreq(size)[:, None] * size
    kx = np.fft.rfftfreq(size)[None, :] * size
    r2 = (kx / max(freq_x, 0.5)) ** 2 + (ky / max(freq_y, 0.5)) ** 2
    filt = np.exp(-0.5 * (r2 ** (power * 0.5)))
    filt[0, 0] = 0.0
    field = np.fft.irfft2(spec * filt, s=(size, size))
    std = float(np.std(field))
    if std > 1e-8:
        field /= std
    return field


def height_to_normal(height: np.ndarray, strength: float, max_xy: float = 0.42) -> np.ndarray:
    """Convert periodic heightmap to tangent-space RGB normal map (uint8)."""
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    # Normalize peak to predictable pleasant range without clipping
    p995 = float(np.percentile(np.maximum(np.abs(dx), np.abs(dy)), 99.6))
    if p995 > 1e-6:
        scale = min(1.0, max_xy / p995)
        if p995 < max_xy * 0.65:
            scale = (max_xy * 0.88) / p995
        dx *= scale
        dy *= scale
    nx = np.clip(-dx, -0.65, 0.65)
    ny = np.clip(-dy, -0.65, 0.65)
    nz = np.sqrt(np.clip(1.0 - nx * nx - ny * ny, 0.05, 1.0))
    rgb = np.stack([
        np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255),
        np.clip(np.round((ny * 0.5 + 0.5) * 255.0), 0, 255),
        np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 128, 255),
    ], axis=-1).astype(np.uint8)
    return rgb


def to_detail_rgb(field: np.ndarray, lo: int, hi: int) -> np.ndarray:
    """Map zero-mean field smoothly into [lo, hi] grayscale RGB uint8."""
    norm = np.clip(0.5 + field * 0.19, 0.0, 1.0)
    val = np.clip(np.round(lo + norm * (hi - lo)), lo, hi).astype(np.uint8)
    return np.stack([val, val, val], axis=-1)


def save_rgb(name: str, arr: np.ndarray) -> None:
    path = os.path.join(OUT_DIR, name)
    Image.fromarray(arr, mode="RGB").save(path, optimize=True)


def main() -> None:
    rng = np.random.default_rng(1502026)
    y_idx, x_idx = np.mgrid[0:SIZE, 0:SIZE]
    u = x_idx / float(SIZE)
    v = y_idx / float(SIZE)

    # 1. Brushed Steel / Machined Armor Metal
    brush_fine = periodic_noise(rng, SIZE, freq_x=6.0, freq_y=64.0, power=1.4)
    brush_med = periodic_noise(rng, SIZE, freq_x=10.0, freq_y=28.0, power=1.6)
    micro_pit = periodic_noise(rng, SIZE, freq_x=42.0, freq_y=42.0, power=1.8)
    # Subtle 2x2 machined plate seam grooves
    sx = np.abs(np.sin(u * np.pi * 2.0))
    sy = np.abs(np.sin(v * np.pi * 2.0))
    seam = -0.85 * np.exp(-((np.minimum(sx, sy) / 0.022) ** 2))
    metal_h = brush_fine * 0.52 + brush_med * 0.30 + micro_pit * 0.24 + seam * 0.42
    metal_nrm = height_to_normal(metal_h, strength=1.0, max_xy=0.35)
    metal_det = to_detail_rgb(brush_fine * 0.45 - brush_med * 0.35 + micro_pit * 0.35 - seam * 0.7, 210, 252)
    save_rgb("pk_metal_normal.png", metal_nrm)
    save_rgb("pk_metal_detail.png", metal_det)

    # 2. Industrial Matte Powder-Coat Paint & Micro-Scratches
    peel_hi = periodic_noise(rng, SIZE, freq_x=54.0, freq_y=54.0, power=1.6)
    peel_lo = periodic_noise(rng, SIZE, freq_x=18.0, freq_y=18.0, power=1.7)
    scratches_a = periodic_noise(rng, SIZE, freq_x=48.0, freq_y=7.0, power=1.5)
    scratches_b = periodic_noise(rng, SIZE, freq_x=8.0, freq_y=44.0, power=1.5)
    scratch_mask = (np.maximum(0.0, scratches_a - 1.9) + np.maximum(0.0, scratches_b - 1.9)) * 0.55
    paint_h = peel_hi * 0.55 + peel_lo * 0.35 - scratch_mask * 0.65
    paint_nrm = height_to_normal(paint_h, strength=1.0, max_xy=0.28)
    paint_det = to_detail_rgb(peel_lo * 0.50 + peel_hi * 0.30 - scratch_mask * 0.85, 216, 253)
    save_rgb("pk_paint_normal.png", paint_nrm)
    save_rgb("pk_paint_detail.png", paint_det)

    # 3. Clean Optical Visor / Tactical Cyber-Glass
    # Periodic subtle hex grid + ultra-fine polish sheen
    hx = np.cos(u * np.pi * 16.0)
    hy = np.cos((u * 8.0 + v * 14.0) * np.pi)
    hz = np.cos((u * 8.0 - v * 14.0) * np.pi)
    hex_pat = (hx * hy * hz) * 0.25
    sheen = periodic_noise(rng, SIZE, freq_x=12.0, freq_y=12.0, power=1.8) * 0.35
    glass_h = hex_pat * 0.55 + sheen * 0.45
    glass_nrm = height_to_normal(glass_h, strength=1.0, max_xy=0.12)
    glass_det = to_detail_rgb(sheen * 0.7 - np.abs(hex_pat) * 0.4, 224, 255)
    save_rgb("pk_glass_normal.png", glass_nrm)
    save_rgb("pk_glass_detail.png", glass_det)

    # Verify outputs
    for fn in [
        "pk_metal_normal.png", "pk_metal_detail.png",
        "pk_paint_normal.png", "pk_paint_detail.png",
        "pk_glass_normal.png", "pk_glass_detail.png",
    ]:
        im = Image.open(os.path.join(OUT_DIR, fn))
        print(f"OK {fn}: {im.size} {im.mode} extrema={im.getextrema()}")


if __name__ == "__main__":
    main()
