"""Synthesize, DSP-process, and master signature SFX via SoundCraft CLI.

Outputs (22050 Hz, 16-bit mono WAV, normalized):
  assets/audio/sfx_ban_hammer.wav   (~1.15s — RKN Boss Ban-Hammer smash)
  assets/audio/sfx_rkn_siren.wav    (~1.65s — Boss Phase / Overdrive 451 klaxon)
  assets/audio/sfx_orbital_emp.wav  (~1.20s — EMP / Reserve Drop discharge)
"""
import json
import math
import os
import random
import shutil
import struct
import subprocess
import tempfile
import wave

REPO = r"C:\Users\Simfony\Desktop\ms"
AUDIO_OUT = os.path.join(REPO, "assets", "audio")
SCRAFT_DIR = os.path.join(REPO, "art_src", "audio")
SOUNDCRAFT_CLI = r"C:\Program Files\ArtCraft\SoundCraft\soundcraft-cli.exe"
SRC_RATE = 48000


def _write_wav_mono(path: str, samples: list[float], rate: int = SRC_RATE) -> None:
    peak = max(1e-6, max(abs(s) for s in samples))
    scale = 0.88 / peak
    pcm = bytearray()
    for s in samples:
        v = max(-1.0, min(1.0, s * scale))
        pcm += struct.pack("<h", int(v * 32767.0))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(rate)
        wf.writeframes(bytes(pcm))


def _gen_raw_ban_hammer(path: str) -> float:
    """Colossal mecha-gavel impact: metallic anvil strike + seismic sub-drop + censor buzz."""
    dur = 1.05
    n = int(dur * SRC_RATE)
    rng = random.Random(45101)
    out = [0.0] * n
    phase_sub = 0.0
    lp = 0.0
    # Inharmonic steel anvil partials
    partials = [(218.0, 0.36, 7.5), (347.0, 0.28, 9.0), (582.0, 0.22, 12.0), (912.0, 0.16, 16.0), (1480.0, 0.12, 22.0)]
    for i in range(n):
        t = i / float(SRC_RATE)
        # Seismic sub-drop: 150 Hz -> 34 Hz
        f_sub = 34.0 + 116.0 * math.exp(-t * 14.0)
        phase_sub += math.tau * f_sub / SRC_RATE
        sub = math.sin(phase_sub) * math.exp(-t * 3.8) * 0.95
        # Steel anvil clang
        metal = sum(amp * math.sin(math.tau * fq * t) * math.exp(-t * dec) for fq, amp, dec in partials)
        # Supersonic impact transient + rumble noise
        noise = rng.uniform(-1.0, 1.0)
        lp += 0.14 * (noise - lp)
        crack = noise * math.exp(-t * 65.0) * 0.85
        rumble = lp * math.exp(-t * 4.5) * 0.65
        # Short harsh censor square-buzz on impact
        buzz = (1.0 if math.sin(math.tau * 110.0 * t) >= 0 else -1.0) * 0.16 * math.exp(-t * 11.0)
        out[i] = sub + metal + crack + rumble + buzz
    _write_wav_mono(path, out)
    return 1.20


def _gen_raw_rkn_siren(path: str) -> float:
    """Dystopian dual-tone RKN GIGA-BLOCKADE klaxon horn with metallic harmonic grit."""
    dur = 1.50
    n = int(dur * SRC_RATE)
    out = [0.0] * n
    ph1 = 0.0
    ph2 = 0.0
    for i in range(n):
        t = i / float(SRC_RATE)
        # Two menacing rising-and-locking horn swells
        if t < 0.72:
            u = t / 0.72
            f1 = 185.0 + 145.0 * (1.0 - math.exp(-u * 4.2))
            env = math.sin(min(1.0, u * 7.0) * math.pi * 0.5) * (1.0 - 0.18 * u)
        else:
            u = (t - 0.72) / 0.78
            f1 = 220.0 + 195.0 * (1.0 - math.exp(-u * 3.8))
            env = math.sin(min(1.0, u * 8.0) * math.pi * 0.5) * math.exp(-max(0.0, u - 0.52) * 4.5)
        f2 = f1 * 1.498  # Tritone/fifth industrial dissonance
        ph1 += math.tau * f1 / SRC_RATE
        ph2 += math.tau * f2 / SRC_RATE
        # Rich saw-like horn timbre
        s1 = math.sin(ph1) + 0.52 * math.sin(2.0 * ph1) + 0.30 * math.sin(3.0 * ph1) + 0.16 * math.sin(5.0 * ph1)
        s2 = math.sin(ph2) + 0.44 * math.sin(2.0 * ph2) + 0.22 * math.sin(3.0 * ph2)
        sub = math.sin(ph1 * 0.5) * 0.45
        out[i] = (s1 * 0.55 + s2 * 0.35 + sub) * env
    _write_wav_mono(path, out)
    return 1.65


def _gen_raw_orbital_emp(path: str) -> float:
    """High-voltage EMP capacitor charge-up -> plasma snap -> deep resonant sub-discharge."""
    dur = 1.10
    n = int(dur * SRC_RATE)
    rng = random.Random(45103)
    out = [0.0] * n
    ph_chg = 0.0
    ph_dis = 0.0
    for i in range(n):
        t = i / float(SRC_RATE)
        val = 0.0
        if t < 0.28:
            # Fast rising charge whine (220 Hz -> 1650 Hz)
            u = t / 0.28
            f = 220.0 + 1430.0 * (u * u)
            ph_chg += math.tau * f / SRC_RATE
            val += (math.sin(ph_chg) * 0.45 + math.sin(ph_chg * 2.01) * 0.22) * u
        else:
            td = t - 0.28
            # Huge EMP drop (520 Hz -> 38 Hz) + electric arc crackle
            f = 38.0 + 482.0 * math.exp(-td * 9.5)
            ph_dis += math.tau * f / SRC_RATE
            sub = math.sin(ph_dis) * math.exp(-td * 3.6) * 0.92
            arc = (math.sin(ph_dis * 3.7) * 0.32 + rng.uniform(-1.0, 1.0) * 0.38) * math.exp(-td * 16.0)
            ring = math.sin(math.tau * 840.0 * td) * 0.18 * math.exp(-td * 12.0)
            val += sub + arc + ring
        out[i] = val
    _write_wav_mono(path, out)
    return 1.22


def downmix_mono_wav(src_wav: str, dst_wav: str) -> dict:
    """Ensure compact 16-bit 22050 Hz mono WAV and compute RMS/peak stats."""
    with wave.open(src_wav, "rb") as wf:
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        rate = wf.getframerate()
        nframes = wf.getnframes()
        raw = wf.readframes(nframes)
    if sw != 2:
        raise RuntimeError(f"Expected 16-bit WAV from soundcraft-cli convert, got {sw*8}-bit")
    total_samples = struct.unpack(f"<{nframes * ch}h", raw)
    mono = []
    if ch == 1:
        mono = [s / 32768.0 for s in total_samples]
    else:
        for i in range(0, len(total_samples), ch):
            mono.append(sum(total_samples[i : i + ch]) / (ch * 32768.0))
    # Remove any tiny DC offset and peak-normalize cleanly to -0.5 dBFS
    mean = sum(mono) / max(1, len(mono))
    mono = [s - mean for s in mono]
    peak = max(1e-6, max(abs(s) for s in mono))
    target = 10.0 ** (-0.5 / 20.0)
    scale = target / peak
    mono = [max(-1.0, min(1.0, s * scale)) for s in mono]
    # Short 8ms fade-out at the very end to avoid clicks
    fade_n = min(len(mono), int(rate * 0.008))
    for k in range(fade_n):
        mono[-(k + 1)] *= k / float(max(1, fade_n))

    pcm = struct.pack(f"<{len(mono)}h", *[int(s * 32767.0) for s in mono])
    with wave.open(dst_wav, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(rate)
        wf.writeframes(pcm)

    rms = math.sqrt(sum(s * s for s in mono) / max(1, len(mono)))
    peak_db = 20.0 * math.log10(max(1e-6, max(abs(s) for s in mono)))
    rms_db = 20.0 * math.log10(max(1e-6, rms))
    return {"rate": rate, "dur": len(mono) / float(rate), "kb": os.path.getsize(dst_wav) // 1024, "peak_db": peak_db, "rms_db": rms_db}


def master_via_soundcraft(
    key: str,
    raw_wav: str,
    bounce_end: float,
    plugins: list[str],
    out_wav: str,
) -> None:
    """Import raw stem into SoundCraft, chain DSP inserts, bounce, convert, and verify."""
    os.makedirs(SCRAFT_DIR, exist_ok=True)
    scraft_path = os.path.join(SCRAFT_DIR, f"sfx_{key}.scraft")
    tmp_dir = tempfile.mkdtemp(prefix=f"scraft_{key}_")
    try:
        bounced = os.path.join(tmp_dir, f"{key}_bounced.wav")
        converted = os.path.join(tmp_dir, f"{key}_22k.wav")
        cmd = [
            SOUNDCRAFT_CLI,
            "run",
            "--cmd",
            f"file.import_audio={json.dumps({'path': raw_wav, 'new_tracks': True})}",
        ]
        for slot, plug in enumerate(plugins):
            cmd += [
                "--cmd",
                f"mix.insert={json.dumps({'track': 2, 'slot': slot, 'plugin': plug})}",
            ]
        cmd += [
            "--start",
            "0",
            "--end",
            f"{bounce_end:.2f}",
            "--bounce",
            bounced,
            "--save",
            scraft_path,
        ]
        res = subprocess.run(cmd, capture_output=True, text=True)
        if res.returncode != 0:
            raise RuntimeError(f"SoundCraft run failed for {key}:\n{res.stdout}\n{res.stderr}")

        res2 = subprocess.run(
            [SOUNDCRAFT_CLI, "convert", "--bit-depth", "16", "--rate", "22050", "--normalize", bounced, converted],
            capture_output=True,
            text=True,
        )
        if res2.returncode != 0:
            raise RuntimeError(f"SoundCraft convert failed for {key}:\n{res2.stdout}\n{res2.stderr}")

        stats = downmix_mono_wav(converted, out_wav)
        info = json.loads(subprocess.check_output([SOUNDCRAFT_CLI, "info", out_wav], text=True))
        print(
            f"[SoundCraft] {key}: {stats['dur']:.2f}s, {stats['rate']}Hz mono, {stats['kb']}KB, "
            f"peak={stats['peak_db']:.2f}dBFS, rms={stats['rms_db']:.2f}dBFS, info_ch={info.get('channels', '?')}"
        )
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)


def main() -> None:
    os.makedirs(AUDIO_OUT, exist_ok=True)
    raw_dir = tempfile.mkdtemp(prefix="sfx_raw_")
    try:
        jobs = [
            (
                "ban_hammer",
                _gen_raw_ban_hammer,
                ["subharmonic", "saturator", "plate_reverb", "maximizer"],
            ),
            (
                "rkn_siren",
                _gen_raw_rkn_siren,
                ["phaser", "saturator", "plate_reverb", "maximizer"],
            ),
            (
                "orbital_emp",
                _gen_raw_orbital_emp,
                ["flanger", "subharmonic", "room_reverb", "compressor"],
            ),
        ]
        for key, gen_fn, plugins in jobs:
            raw_path = os.path.join(raw_dir, f"{key}_raw.wav")
            bounce_end = gen_fn(raw_path)
            out_wav = os.path.join(AUDIO_OUT, f"sfx_{key}.wav")
            master_via_soundcraft(key, raw_path, bounce_end, plugins, out_wav)
    finally:
        shutil.rmtree(raw_dir, ignore_errors=True)
    print("SFX_CRAFT_DONE")


if __name__ == "__main__":
    main()
