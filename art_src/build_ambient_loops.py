"""Synthesize and encode 5 seamless DSP-mastered Ogg Vorbis ambient loops for sound_bank.gd.

Outputs (32 kHz mono Ogg Vorbis -q:a 4, peak normalized -3.0 dBFS):
  assets/audio/amb_wind.ogg           (8.0s — warm Moscow courtyard breeze)
  assets/audio/amb_rain.ogg           (8.0s — layered rainfall + soft low bed)
  assets/audio/amb_metro_bed.ogg      (8.0s — underground subway hall vent + 50/100Hz hum)
  assets/audio/amb_combat_bed.ogg     (6.4s — 10-beat @ 93.75 BPM tactical pulse & sub drone)
  assets/audio/amb_battle_rhythm.ogg  (6.4s — 40-step industrial battle bass & percussion groove)

Run:
  python "C:/Users/Simfony/Desktop/ms/art_src/build_ambient_loops.py"
"""
import json
import math
import os
import subprocess
import tempfile
import wave
import numpy as np

REPO = "C:/Users/Simfony/Desktop/ms"
AUDIO_DIR = f"{REPO}/assets/audio"
FFMPEG = "C:/ffmpeg/bin/ffmpeg.exe"
FFPROBE = "C:/ffmpeg/bin/ffprobe.exe"
DSP_RATE = 48000
OUT_RATE = 32000


def _one_pole_lp(x: np.ndarray, cutoff_hz: float, rate: int = DSP_RATE) -> np.ndarray:
    a = 1.0 - math.exp(-math.tau * cutoff_hz / rate)
    y = np.empty_like(x)
    prev = 0.0
    for i in range(len(x)):
        prev += a * (float(x[i]) - prev)
        y[i] = prev
    return y


def _pinkish_noise(rng: np.random.Generator, n: int) -> np.ndarray:
    """Smooth shaped pink/brown noise blend using FFT spectral tilt (-4.5 dB/oct)."""
    w = rng.standard_normal(n).astype(np.float64)
    spec = np.fft.rfft(w)
    freqs = np.fft.rfftfreq(n, 1.0 / DSP_RATE)
    tilt = 1.0 / np.maximum(freqs, 22.0) ** 0.72
    tilt[0] = 0.0
    out = np.fft.irfft(spec * tilt, n=n)
    out /= max(1e-8, float(np.std(out)))
    return out


def _crossfade_loop(raw: np.ndarray, target_samples: int, xfade_samples: int) -> np.ndarray:
    """Equal-power head/tail crossfade from a buffer of length (target_samples + xfade_samples)."""
    out = raw[:target_samples].copy()
    alpha = np.linspace(0.0, 1.0, xfade_samples, endpoint=False)
    w_head = np.sin(alpha * math.pi * 0.5)
    w_tail = np.cos(alpha * math.pi * 0.5)
    out[:xfade_samples] = raw[:xfade_samples] * w_head + raw[target_samples:target_samples + xfade_samples] * w_tail
    return out


def _normalize_dbfs(sig: np.ndarray, target_dbfs: float = -3.0) -> np.ndarray:
    assert np.all(np.isfinite(sig)), "Audio buffer contains NaN or Inf"
    peak = max(1e-8, float(np.max(np.abs(sig))))
    lin_target = 10.0 ** (target_dbfs / 20.0)
    return np.clip(sig * (lin_target / peak), -0.98, 0.98)


def _encode_ogg(sig: np.ndarray, out_ogg: str) -> None:
    os.makedirs(os.path.dirname(out_ogg), exist_ok=True)
    pcm = (np.clip(sig, -1.0, 1.0) * 32767.0).astype("<i2").tobytes()
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        wav_path = tf.name
    try:
        with wave.open(wav_path, "wb") as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(DSP_RATE)
            wf.writeframes(pcm)
        cmd = [
            FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
            "-i", wav_path,
            "-af", "highpass=f=24",
            "-ar", str(OUT_RATE),
            "-ac", "1",
            "-c:a", "libvorbis",
            "-q:a", "4",
            out_ogg,
        ]
        subprocess.run(cmd, check=True)
    finally:
        if os.path.exists(wav_path):
            os.remove(wav_path)


def build_wind(rng: np.random.Generator) -> np.ndarray:
    dur = 8.0
    n = int(dur * DSP_RATE)
    xf = int(0.8 * DSP_RATE)
    pink = _pinkish_noise(rng, n + xf)
    low = _one_pole_lp(_one_pole_lp(pink, 340.0), 340.0)
    air = _one_pole_lp(pink - low, 1400.0)
    loop_low = _crossfade_loop(low, n, xf)
    loop_air = _crossfade_loop(air, n, xf)
    t = np.arange(n, dtype=np.float64) / DSP_RATE
    # Integer cycles over 8.0s so boundaries align cleanly
    gust = 0.68 + 0.22 * np.sin(math.tau * 1.0 * t / dur) + 0.10 * np.sin(math.tau * 2.0 * t / dur + 1.1)
    shimmer = 0.5 + 0.5 * np.sin(math.tau * 3.0 * t / dur + 0.4)
    city_hum = 0.03 * np.sin(math.tau * 55.0 * t)
    sig = (loop_low * 1.15 + loop_air * 0.26 * shimmer) * gust + city_hum
    return _normalize_dbfs(sig, -3.5)


def build_rain(rng: np.random.Generator) -> np.ndarray:
    dur = 8.0
    n = int(dur * DSP_RATE)
    xf = int(0.75 * DSP_RATE)
    pink = _pinkish_noise(rng, n + xf)
    body = _one_pole_lp(pink, 4200.0)
    low_wash = _one_pole_lp(pink, 320.0)
    # Soft water droplet accents wrapped cleanly inside (n + xf)
    drops = np.zeros(n + xf, dtype=np.float64)
    for _ in range(44):
        pos = int(rng.integers(0, n))
        f = float(rng.uniform(900.0, 2400.0))
        d_len = int(0.035 * DSP_RATE)
        dt = np.arange(d_len, dtype=np.float64) / DSP_RATE
        drop = np.sin(math.tau * f * dt) * np.exp(-dt * 110.0) * float(rng.uniform(0.10, 0.24))
        end = min(pos + d_len, len(drops))
        drops[pos:end] += drop[:end - pos]
    raw = body * 0.72 + low_wash * 0.42 + _one_pole_lp(drops, 2800.0)
    looped = _crossfade_loop(raw, n, xf)
    t = np.arange(n, dtype=np.float64) / DSP_RATE
    swell = 0.88 + 0.12 * np.sin(math.tau * 2.0 * t / dur)
    return _normalize_dbfs(looped * swell, -3.2)


def build_metro_bed(rng: np.random.Generator) -> np.ndarray:
    dur = 8.0
    n = int(dur * DSP_RATE)
    xf = int(0.8 * DSP_RATE)
    pink = _pinkish_noise(rng, n + xf)
    draft = _crossfade_loop(_one_pole_lp(_one_pole_lp(pink, 190.0), 190.0), n, xf)
    t = np.arange(n, dtype=np.float64) / DSP_RATE
    # 50 Hz * 8.0s = 400 exact cycles; 100 Hz * 8.0s = 800 exact cycles
    hum = 0.16 * np.sin(math.tau * 50.0 * t) + 0.065 * np.sin(math.tau * 100.0 * t) + 0.03 * np.sin(math.tau * 150.0 * t)
    swell = 0.74 + 0.26 * np.sin(math.tau * 1.0 * t / dur)
    return _normalize_dbfs((draft * 0.95 + hum) * swell, -3.5)


def build_combat_bed(rng: np.random.Generator) -> np.ndarray:
    dur = 6.4  # Exact 10 beats @ 0.64s (93.75 BPM)
    beat_s = 0.64
    n = int(round(dur * DSP_RATE))
    xf = int(0.64 * DSP_RATE)
    pink = _pinkish_noise(rng, n + xf)
    rumble = _crossfade_loop(_one_pole_lp(pink, 260.0), n, xf)
    t = np.arange(n, dtype=np.float64) / DSP_RATE
    beat_u = np.mod(t, beat_s) / beat_s
    # Reset-free phase within each beat; rises gently on 3ms attack & decays cleanly before next beat
    bt = beat_u * beat_s
    att = np.minimum(1.0, bt / 0.004)
    # 76 -> 38 Hz swept sub thump
    phi_sub = math.tau * (38.0 * bt + (38.0 / 6.5) * (1.0 - np.exp(-bt * 6.5)))
    pulse = att * np.exp(-beat_u * 6.2) * np.sin(phi_sub) * 0.68
    # Integer-cycle drone harmonics over 6.4s: 55.0 * 6.4 = 352, 82.5 * 6.4 = 528
    drone = (0.24 * np.sin(math.tau * 55.0 * t) + 0.12 * np.sin(math.tau * 82.5 * t)) * (0.76 + 0.24 * np.sin(math.tau * t / dur))
    return _normalize_dbfs(pulse + drone + rumble * 0.28, -3.0)


def build_battle_rhythm(rng: np.random.Generator) -> np.ndarray:
    dur = 6.4  # Exact 40 sixteenth-steps @ 0.16s (matches 0.64s beat grid cleanly)
    step_s = 0.16
    n = int(round(dur * DSP_RATE))
    steps = 40
    step_n = n // steps
    notes = [55.0, 55.0, 65.41, 55.0, 73.42, 65.41, 55.0, 82.41]
    sig = np.zeros(n, dtype=np.float64)
    phase = 0.0
    for s in range(steps):
        i0 = s * step_n
        i1 = (s + 1) * step_n if s + 1 < steps else n
        m = i1 - i0
        f = notes[s % len(notes)]
        dt = np.arange(m, dtype=np.float64) / DSP_RATE
        u = dt / step_s
        ph = phase + math.tau * f * dt
        phase = float((ph[-1] + math.tau * f / DSP_RATE) % math.tau)
        att = np.minimum(1.0, dt / 0.003)
        bass = att * np.exp(-u * 2.9) * (0.55 * np.sin(ph) + 0.28 * np.sin(ph * 2.0) + 0.15 * np.sin(ph * 3.0))
        perc = np.zeros(m, dtype=np.float64)
        if s % 4 == 2:
            noise = rng.uniform(-1.0, 1.0, m)
            perc = _one_pole_lp(noise, 3400.0) * np.exp(-u * 7.2) * 0.48
        elif s % 2 == 1:
            noise = rng.uniform(-1.0, 1.0, m)
            perc = (noise - _one_pole_lp(noise, 4500.0)) * np.exp(-u * 15.0) * 0.18
        sig[i0:i1] = bass * 0.65 + perc
    # Smooth 4ms fade across the loop join to guarantee zero transient step
    fade = int(0.004 * DSP_RATE)
    w = np.linspace(0.0, 1.0, fade)
    sig[:fade] *= w
    sig[-fade:] *= w[::-1]
    return _normalize_dbfs(sig, -3.0)


def validate_ogg(path: str, expected_dur: float) -> tuple[float, float]:
    out = subprocess.check_output(
        [FFPROBE, "-v", "error", "-show_entries", "format=duration:stream=codec_name,sample_rate", "-of", "json", path],
        text=True,
    )
    info = json.loads(out)
    codec = info["streams"][0]["codec_name"]
    dur = float(info["format"]["duration"])
    assert codec == "vorbis", f"{path}: expected vorbis, got {codec}"
    assert abs(dur - expected_dur) <= 0.12, f"{path}: duration {dur:.2f}s != {expected_dur:.2f}s"
    return dur, os.path.getsize(path) / 1024.0


def main() -> None:
    rng = np.random.default_rng(45109)
    jobs = [
        ("amb_wind.ogg", 8.0, build_wind),
        ("amb_rain.ogg", 8.0, build_rain),
        ("amb_metro_bed.ogg", 8.0, build_metro_bed),
        ("amb_combat_bed.ogg", 6.4, build_combat_bed),
        ("amb_battle_rhythm.ogg", 6.4, build_battle_rhythm),
    ]
    for fn, dur_s, fn_builder in jobs:
        out_path = f"{AUDIO_DIR}/{fn}"
        samples = fn_builder(rng)
        _encode_ogg(samples, out_path)
        actual_dur, kb = validate_ogg(out_path, dur_s)
        print(f"BUILT {fn:24s} dur={actual_dur:4.2f}s size={kb:5.1f}KB")
    print("AMBIENT_LOOPS_OK")


if __name__ == "__main__":
    main()
