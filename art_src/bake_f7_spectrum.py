import math
import os
import struct
import subprocess
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MP3_PATH = os.path.join(ROOT, "assets", "music", "f7_boss_theme.mp3")
OUT_PATH = os.path.join(ROOT, "assets", "music", "f7_boss_spectrum.bin")

SR = 22050
FPS = 20
HOP = SR // FPS
FFT_N = 1024

cmd = [
    "ffmpeg", "-v", "error", "-i", MP3_PATH,
    "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"
]
raw = subprocess.check_output(cmd)
samples = np.frombuffer(raw, dtype=np.float32)
n_frames = max(1, (len(samples) - FFT_N) // HOP + 1)

window = np.hanning(FFT_N).astype(np.float32)
freqs = np.fft.rfftfreq(FFT_N, 1.0 / SR)
bass_mask = (freqs >= 40.0) & (freqs <= 145.0)
mid_mask = (freqs >= 300.0) & (freqs <= 2100.0)
high_mask = (freqs >= 2600.0) & (freqs <= 7600.0)

raw_b = np.zeros(n_frames, dtype=np.float32)
raw_m = np.zeros(n_frames, dtype=np.float32)
raw_h = np.zeros(n_frames, dtype=np.float32)

for i in range(n_frames):
    start = i * HOP
    chunk = samples[start:start + FFT_N]
    if len(chunk) < FFT_N:
        chunk = np.pad(chunk, (0, FFT_N - len(chunk)))
    mag = np.abs(np.fft.rfft(chunk * window)) / (FFT_N * 0.5)
    raw_b[i] = float(np.sqrt(np.mean(mag[bass_mask] ** 2)))
    raw_m[i] = float(np.sqrt(np.mean(mag[mid_mask] ** 2)))
    raw_h[i] = float(np.sqrt(np.mean(mag[high_mask] ** 2)))

# Smooth AGC + percentile normalization so quiet and loud sections both pop cleanly
b_scale = max(1e-5, float(np.percentile(raw_b, 97)))
m_scale = max(1e-5, float(np.percentile(raw_m, 97)))
h_scale = max(1e-5, float(np.percentile(raw_h, 97)))

b_norm = np.clip(raw_b / b_scale, 0.0, 1.0)
m_norm = np.clip(raw_m / m_scale, 0.0, 1.0)
h_norm = np.clip(raw_h / h_scale, 0.0, 1.0)

beat = np.zeros(n_frames, dtype=np.float32)
prev = 0.0
b_env = 0.0
for i in range(n_frames):
    cur = float(b_norm[i])
    b_env = max(0.0, b_env - 0.19)
    if cur - prev > 0.18 and cur > 0.42:
        b_env = 1.0
    beat[i] = b_env
    prev = prev * 0.55 + cur * 0.45

out = bytearray()
# Header: 4-byte magic "SPEC", uint16 fps, uint32 n_frames
out.extend(b"SPEC")
out.extend(struct.pack("<HI", FPS, n_frames))
for i in range(n_frames):
    out.append(int(round(float(b_norm[i]) * 255.0)))
    out.append(int(round(float(m_norm[i]) * 255.0)))
    out.append(int(round(float(h_norm[i]) * 255.0)))
    out.append(int(round(float(beat[i]) * 255.0)))

with open(OUT_PATH, "wb") as f:
    f.write(out)

print(f"BAKED {OUT_PATH}: frames={n_frames} ({n_frames/FPS:.1f}s), bytes={len(out)}, beats={int(np.sum(beat > 0.9))}")
