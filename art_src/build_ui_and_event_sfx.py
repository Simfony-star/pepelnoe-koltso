"""Build, layer, and master 19 CC0 1.0 UI, event, vocal, stinger, and ambient SFX WAVs.

Replaces the remaining 19 procedural GDScript synth SFX in scripts/sound_bank.gd:
  click, order, attack_order, repair, alert, ready, cash,
  scream_1..4, promotion, streak, uber_deploy, victory, defeat,
  thunder, metal_creak, distant_battle

Strictly CC0 1.0 Public Domain sources (lavenderdotpet/CC0-Public-Domain-Sounds):
  - kenney_uiaudio, kenney_interfacesounds, kenney_rpgaudio
  - bb - Toolbox Rummaging, bb - Smol Mechanisms, bb - Novice Cello
  - warfork-cc0 (UI, kill, male/female voice pain/death)
  - 80-CC0-RPG-SFX, 100-CC0-SFX, 100-cc0-sfx-2, 25-CC0-bang-sfx

Outputs (22050 Hz, 16-bit mono WAV) in assets/audio/sfx_*.wav.
"""
import cmath
import json
import math
import os
import shutil
import struct
import subprocess
import tempfile
import urllib.parse
import urllib.request
import wave

REPO = r"C:\Users\Simfony\Desktop\ms"
AUDIO_OUT = os.path.join(REPO, "assets", "audio")
FFMPEG = r"C:\ffmpeg\bin\ffmpeg.exe"
SOUNDCRAFT_CLI = r"C:\Program Files\ArtCraft\SoundCraft\soundcraft-cli.exe"
SRC_RATE = 48000
OUT_RATE = 22050

LAVENDER_BASE = "https://raw.githubusercontent.com/lavenderdotpet/CC0-Public-Domain-Sounds/main/"


def qurl(rel_path: str) -> str:
    return LAVENDER_BASE + urllib.parse.quote(rel_path)


SOURCES = {
    # UI & mechanical tools
    "switch2": qurl("kenney_uiaudio/Audio/switch2.ogg"),
    "click_002": qurl("kenney_interfacesounds/Audio/click_002.ogg"),
    "confirmation_001": qurl("kenney_interfacesounds/Audio/confirmation_001.ogg"),
    "confirmation_002": qurl("kenney_interfacesounds/Audio/confirmation_002.ogg"),
    "maximize_004": qurl("kenney_interfacesounds/Audio/maximize_004.ogg"),
    "error_006": qurl("kenney_interfacesounds/Audio/error_006.ogg"),
    "bb_click1": qurl("bb - Toolbox Rummaging (Sept 2021)/Click 1.wav"),
    "metal_hinge_1": qurl("bb - Toolbox Rummaging (Sept 2021)/Metal Hinge 1.wav"),
    "spring_plastic_1": qurl("bb - Smol Mechanisms (May 2021)/Spring Loaded Plastic 1.wav"),
    "ratchet_muted_2": qurl("bb - Smol Mechanisms (May 2021)/Ratchet Muted 2.wav"),
    "pipe_wrench_2": qurl("bb - Smol Mechanisms (May 2021)/Pipe Wrench 2.wav"),
    "warfork_ok": qurl("warfork-cc0/sounds/menu/ok.wav"),
    "timer_bip_bip": qurl("warfork-cc0/sounds/misc/timer_bip_bip.wav"),
    "warfork_kill": qurl("warfork-cc0/sounds/misc/kill.wav"),
    # Human vocals (Warfork CC0)
    "male_death": qurl("warfork-cc0/sounds/players/male/death.ogg"),
    "male_pain100": qurl("warfork-cc0/sounds/players/male/pain100.ogg"),
    "female_death": qurl("warfork-cc0/sounds/players/female/death.ogg"),
    "male_falldeath": qurl("warfork-cc0/sounds/players/male/falldeath.ogg"),
    # Coins & creak
    "item_coins_01": qurl("80-CC0-RPG-SFX/item_coins_01.ogg"),
    "handle_coins": qurl("kenney_rpgaudio/Audio/handleCoins.ogg"),
    "creak1": qurl("kenney_rpgaudio/Audio/creak1.ogg"),
    # Acoustic Cello (BB Novice Cello)
    "cello_c2_sforzando": qurl("bb - Novice Cello (Nov 2021)/C2 - Sforzando 1.wav"),
    "cello_c2_sustain": qurl("bb - Novice Cello (Nov 2021)/C2 - Sustain 1.wav"),
    "cello_g2_pluck": qurl("bb - Novice Cello (Nov 2021)/G2 - Pluck 1.wav"),
    "cello_g2_sforzando": qurl("bb - Novice Cello (Nov 2021)/G2 - Sforzando 1.wav"),
    "cello_g2_sustain": qurl("bb - Novice Cello (Nov 2021)/G2 - Sustain 1.wav"),
    "cello_d3_pluck": qurl("bb - Novice Cello (Nov 2021)/D3 - Pluck 1.wav"),
    "cello_d3_sforzando": qurl("bb - Novice Cello (Nov 2021)/D3 - Sforzando 1.wav"),
    "cello_a3_sforzando": qurl("bb - Novice Cello (Nov 2021)/A3 - Sforzando 1.wav"),
    "cello_a3_sustain": qurl("bb - Novice Cello (Nov 2021)/A3 - Sustain 1.wav"),
    # Bells, gongs, thunder, distant artillery
    "bell_01": qurl("100-CC0-SFX/bell_01.ogg"),
    "gong_01": qurl("100-CC0-SFX/gong_01.ogg"),
    "gong_02": qurl("100-CC0-SFX/gong_02.ogg"),
    "thunder_01": qurl("100-cc0-sfx-2/sfx100v2_thunder_01.ogg"),
    "bang_03": qurl("25-CC0-bang-sfx/bang_03.ogg"),
    "cannon_02": qurl("25-CC0-bang-sfx/cannon_02.ogg"),
    "cannon_04": qurl("25-CC0-bang-sfx/cannon_04.ogg"),
    "cannon_05": qurl("25-CC0-bang-sfx/cannon_05.ogg"),
}


def run_checked(cmd: list[str], label: str) -> str:
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"{label} failed (rc={res.returncode}):\nSTDOUT:\n{res.stdout}\nSTDERR:\n{res.stderr}")
    return res.stdout


def download_all(dl_dir: str, raw_dir: str) -> dict[str, str]:
    raw_map: dict[str, str] = {}
    for key, url in SOURCES.items():
        ext = os.path.splitext(urllib.parse.urlparse(url).path)[1] or ".ogg"
        dl_path = os.path.join(dl_dir, f"{key}{ext}")
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"})
        with urllib.request.urlopen(req, timeout=30) as resp:
            data = resp.read()
        if len(data) < 512:
            raise RuntimeError(f"Downloaded too few bytes for {key} ({len(data)}) from {url}")
        with open(dl_path, "wb") as f:
            f.write(data)
        clean_wav = os.path.join(raw_dir, f"{key}.wav")
        run_checked(
            [
                FFMPEG, "-y", "-v", "error", "-i", dl_path,
                "-ac", "1", "-ar", str(SRC_RATE),
                "-af", "highpass=f=25,silenceremove=start_periods=1:start_duration=0.002:start_threshold=-42dB",
                "-t", "3.0",
                "-c:a", "pcm_s16le", clean_wav,
            ],
            f"preclean {key}",
        )
        if os.path.getsize(clean_wav) < 1200:
            run_checked(
                [
                    FFMPEG, "-y", "-v", "error", "-i", dl_path,
                    "-ac", "1", "-ar", str(SRC_RATE),
                    "-af", "highpass=f=25,silenceremove=start_periods=1:start_duration=0.001:start_threshold=-56dB",
                    "-t", "3.0",
                    "-c:a", "pcm_s16le", clean_wav,
                ],
                f"preclean fallback {key}",
            )
        if os.path.getsize(clean_wav) < 800:
            raise RuntimeError(f"Decoded WAV too tiny for {key}: {os.path.getsize(clean_wav)} bytes")
        raw_map[key] = clean_wav
    print(f"Downloaded & pre-cleaned {len(raw_map)} CC0 audio stems.")
    return raw_map


def ffmpeg_mix(inputs: list[str], filter_complex: str, out_label: str, dur: float, out_wav: str) -> None:
    cmd = [FFMPEG, "-y", "-v", "error"]
    for p in inputs:
        cmd += ["-i", p]
    fade_st = max(0.015, dur - 0.030)
    full_fc = f"{filter_complex};[{out_label}]atrim=0:{dur:.3f},asetpts=PTS-STARTPTS,afade=t=out:st={fade_st:.3f}:d=0.030[final]"
    cmd += ["-filter_complex", full_fc, "-map", "[final]", "-ac", "1", "-ar", str(SRC_RATE), "-c:a", "pcm_s16le", out_wav]
    run_checked(cmd, f"mix -> {os.path.basename(out_wav)}")


def _fft_radix2(x: list[complex]) -> list[complex]:
    n = len(x)
    if n <= 1:
        return x
    even = _fft_radix2(x[0::2])
    odd = _fft_radix2(x[1::2])
    half = n // 2
    out = [0j] * n
    for k in range(half):
        w = cmath.exp(-2j * math.pi * k / n) * odd[k]
        out[k] = even[k] + w
        out[k + half] = even[k] - w
    return out


def compute_spectral_centroid(mono: list[float], rate: int) -> float:
    n_fft = 1024
    hop = 512
    hann = [0.5 * (1.0 - math.cos(2.0 * math.pi * i / (n_fft - 1))) for i in range(n_fft)]
    if len(mono) < n_fft:
        padded = mono + [0.0] * (n_fft - len(mono))
        frames = [padded]
    else:
        frames = [mono[i : i + n_fft] for i in range(0, len(mono) - n_fft + 1, hop)]
    num = 0.0
    den = 0.0
    bin_hz = rate / float(n_fft)
    for fr in frames:
        spec = _fft_radix2([complex(fr[i] * hann[i], 0.0) for i in range(n_fft)])
        for k in range(1, n_fft // 2):
            mag = abs(spec[k])
            num += (k * bin_hz) * mag
            den += mag
    return (num / den) if den > 1e-9 else 0.0


def finalize_mono_wav(src_wav: str, dst_wav: str, target_peak_db: float) -> dict:
    with wave.open(src_wav, "rb") as wf:
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        rate = wf.getframerate()
        nframes = wf.getnframes()
        raw = wf.readframes(nframes)
    if sw != 2:
        raise RuntimeError(f"Expected 16-bit WAV, got {sw * 8}-bit")
    total = struct.unpack(f"<{nframes * ch}h", raw)
    if ch == 1:
        mono = [s / 32768.0 for s in total]
    else:
        mono = [sum(total[i : i + ch]) / (ch * 32768.0) for i in range(0, len(total), ch)]

    mean = sum(mono) / max(1, len(mono))
    mono = [s - mean for s in mono]

    att_n = min(len(mono), max(4, int(rate * 0.0008)))
    for k in range(att_n):
        mono[k] *= k / float(max(1, att_n))
    fade_n = min(len(mono), int(rate * 0.008))
    for k in range(fade_n):
        mono[-(k + 1)] *= k / float(max(1, fade_n))

    peak = max(1e-6, max(abs(s) for s in mono))
    target = 10.0 ** (target_peak_db / 20.0)
    scale = target / peak
    mono = [max(-1.0, min(1.0, s * scale)) for s in mono]

    pcm = struct.pack(f"<{len(mono)}h", *[int(s * 32767.0) for s in mono])
    with wave.open(dst_wav, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(rate)
        wf.writeframes(pcm)

    rms = math.sqrt(sum(s * s for s in mono) / max(1, len(mono)))
    peak_db = 20.0 * math.log10(max(1e-6, max(abs(s) for s in mono)))
    rms_db = 20.0 * math.log10(max(1e-6, rms))
    centroid_hz = compute_spectral_centroid(mono, rate)
    return {
        "rate": rate,
        "dur": len(mono) / float(rate),
        "kb": os.path.getsize(dst_wav) / 1024.0,
        "peak_db": peak_db,
        "rms_db": rms_db,
        "centroid_hz": centroid_hz,
    }


def master_stem(key: str, stem_wav: str, dur: float, plugins: list[str], target_peak_db: float, out_wav: str, tmp_dir: str) -> dict:
    scraft_tmp = os.path.join(tmp_dir, f"{key}.scraft")
    converted = os.path.join(tmp_dir, f"{key}_22k.wav")
    if plugins:
        bounced = os.path.join(tmp_dir, f"{key}_bounced.wav")
        cmd = [
            SOUNDCRAFT_CLI, "run",
            "--cmd", f"file.import_audio={json.dumps({'path': stem_wav, 'new_tracks': True})}",
        ]
        for slot, plug in enumerate(plugins):
            cmd += ["--cmd", f"mix.insert={json.dumps({'track': 2, 'slot': slot, 'plugin': plug})}"]
        cmd += ["--start", "0", "--end", f"{dur:.2f}", "--bounce", bounced, "--save", scraft_tmp]
        run_checked(cmd, f"SoundCraft run {key}")
        run_checked(
            [SOUNDCRAFT_CLI, "convert", "--bit-depth", "16", "--rate", str(OUT_RATE), "--normalize", bounced, converted],
            f"SoundCraft convert {key}",
        )
    else:
        run_checked(
            [SOUNDCRAFT_CLI, "convert", "--bit-depth", "16", "--rate", str(OUT_RATE), "--normalize", stem_wav, converted],
            f"SoundCraft convert {key}",
        )
    trimmed = os.path.join(tmp_dir, f"{key}_trim.wav")
    run_checked(
        [FFMPEG, "-y", "-v", "error", "-i", converted, "-t", f"{dur:.3f}", "-ac", "1", "-ar", str(OUT_RATE), "-c:a", "pcm_s16le", trimmed],
        f"trim {key}",
    )
    stats = finalize_mono_wav(trimmed, out_wav, target_peak_db)
    if stats["rms_db"] < -34.0:
        stats["error"] = f"too quiet (rms={stats['rms_db']:.2f} dBFS)"
    elif stats["peak_db"] > -0.5:
        stats["error"] = f"too hot/clipping (peak={stats['peak_db']:.2f} dBFS)"
    elif stats["centroid_hz"] > 3600.0:
        stats["error"] = f"too bright/shrill (centroid={stats['centroid_hz']:.1f} Hz > 3600 Hz)"
    status_tag = "FAIL " + stats["error"] if "error" in stats else "OK"
    print(
        f"BUILT {key:16s} dur={stats['dur']:.2f}s  {stats['kb']:5.1f}KB  "
        f"peak={stats['peak_db']:5.1f}dB  rms={stats['rms_db']:5.1f}dB  centroid={stats['centroid_hz']:6.1f}Hz  [{status_tag}]"
    )
    return stats


def main() -> None:
    os.makedirs(AUDIO_OUT, exist_ok=True)
    tmp_root = tempfile.mkdtemp(prefix="ui_event_sfx_")
    dl_dir = os.path.join(tmp_root, "dl")
    raw_dir = os.path.join(tmp_root, "raw48")
    mix_dir = os.path.join(tmp_root, "mix48")
    os.makedirs(dl_dir, exist_ok=True)
    os.makedirs(raw_dir, exist_ok=True)
    os.makedirs(mix_dir, exist_ok=True)

    try:
        raw = download_all(dl_dir, raw_dir)

        specs = [
            # UI & tool interactions
            ("click", [raw["switch2"], raw["click_002"]],
             "[0:a]volume=0.85[a];[1:a]volume=0.65[b];[a][b]amix=inputs=2:normalize=0:duration=longest,highpass=f=120,lowpass=f=4200[m]",
             0.09, ["compressor"], -3.5),
            ("order", [raw["confirmation_001"], raw["bb_click1"]],
             "[0:a]volume=0.85[a];[1:a]volume=0.70[b];[a][b]amix=inputs=2:normalize=0:duration=longest,highpass=f=120,lowpass=f=4400[m]",
             0.18, ["compressor"], -2.5),
            ("attack_order", [raw["warfork_ok"], raw["spring_plastic_1"]],
             "[0:a]asetrate=48000*0.84,aresample=48000,volume=0.90[a];[1:a]volume=0.68[b];[a][b]amix=inputs=2:normalize=0:duration=longest,lowpass=f=3800[m]",
             0.22, ["compressor"], -2.5),
            ("repair", [raw["ratchet_muted_2"], raw["pipe_wrench_2"]],
             "[0:a]volume=0.88[a];[1:a]adelay=55|55,volume=0.72[b];[a][b]amix=inputs=2:normalize=0:duration=longest,highpass=f=120,lowpass=f=2200,lowpass=f=2400[m]",
             0.30, ["compressor"], -3.5),
            ("alert", [raw["error_006"], raw["timer_bip_bip"]],
             "[0:a]volume=0.85[a];[1:a]volume=0.55[b];[a][b]amix=inputs=2:normalize=0:duration=longest,highpass=f=140,lowpass=f=3200[m]",
             0.52, ["room_reverb", "compressor"], -2.5),
            ("ready", [raw["confirmation_002"], raw["maximize_004"]],
             "[0:a]volume=0.88[a];[1:a]volume=0.45[b];[a][b]amix=inputs=2:normalize=0:duration=longest,highpass=f=140,lowpass=f=4400[m]",
             0.34, ["room_reverb", "compressor"], -2.5),
            ("cash", [raw["item_coins_01"], raw["handle_coins"]],
             "[0:a]asetrate=48000*0.86,aresample=48000,volume=0.88[a];[1:a]asetrate=48000*0.88,aresample=48000,volume=0.55[b];[a][b]amix=inputs=2:normalize=0:duration=longest,highpass=f=180,lowpass=f=2400,lowpass=f=2800[m]",
             0.30, ["compressor"], -3.5),
            # Human infantry death screams
            ("scream_1", [raw["male_death"]],
             "[0:a]highpass=f=110,lowpass=f=4200,volume=1.0[m]",
             0.52, ["room_reverb", "compressor"], -2.0),
            ("scream_2", [raw["male_pain100"]],
             "[0:a]asetrate=48000*0.92,aresample=48000,highpass=f=110,lowpass=f=4000,volume=1.0[m]",
             0.50, ["room_reverb", "compressor"], -2.0),
            ("scream_3", [raw["female_death"]],
             "[0:a]highpass=f=130,lowpass=f=4400,volume=1.0[m]",
             0.48, ["room_reverb", "compressor"], -2.0),
            ("scream_4", [raw["male_falldeath"]],
             "[0:a]asetrate=48000*0.86,aresample=48000,highpass=f=100,lowpass=f=3800,volume=1.0[m]",
             0.54, ["room_reverb", "compressor"], -2.0),
            # Acoustic cello & gong stingers/fanfares
            ("promotion", [raw["cello_g2_pluck"], raw["cello_d3_pluck"], raw["cello_a3_sforzando"], raw["bell_01"]],
             "[0:a]volume=0.82[a];[1:a]adelay=110|110,volume=0.88[b];[2:a]adelay=220|220,volume=1.0[c];[3:a]lowpass=f=3800,adelay=220|220,volume=0.25[d];[a][b][c][d]amix=inputs=4:normalize=0:duration=longest[m]",
             0.72, ["room_reverb", "compressor"], -1.2),
            ("streak", [raw["warfork_kill"], raw["cello_d3_sforzando"]],
             "[0:a]volume=0.90[a];[1:a]volume=0.72[b];[a][b]amix=inputs=2:normalize=0:duration=longest,highpass=f=90,lowpass=f=4200[m]",
             0.42, ["compressor"], -1.5),
            ("uber_deploy", [raw["cello_c2_sforzando"], raw["gong_01"], raw["cannon_05"]],
             "[0:a]asetrate=48000*0.78,aresample=48000,volume=1.0[a];[1:a]lowpass=f=1800,volume=0.65[b];[2:a]lowpass=f=260,volume=0.55[c];[a][b][c]amix=inputs=3:normalize=0:duration=longest[m]",
             1.25, ["subharmonic", "room_reverb", "compressor"], -1.0),
            ("victory", [raw["cello_c2_sustain"], raw["cello_g2_sforzando"], raw["cello_d3_sforzando"], raw["cello_a3_sustain"], raw["gong_02"]],
             "[0:a]volume=0.75[a];[1:a]adelay=130|130,volume=0.82[b];[2:a]asetrate=48000*1.12246,aresample=48000,adelay=260|260,volume=0.88[c];[3:a]asetrate=48000*1.18921,aresample=48000,adelay=400|400,volume=1.0[d];[4:a]lowpass=f=2800,adelay=400|400,volume=0.28[e];[a][b][c][d][e]amix=inputs=5:normalize=0:duration=longest[m]",
             1.65, ["room_reverb", "compressor"], -1.0),
            ("defeat", [raw["cello_d3_sforzando"], raw["cello_c2_sustain"], raw["cello_g2_sustain"], raw["cello_c2_sustain"], raw["gong_01"]],
             "[0:a]volume=0.78[a];[1:a]asetrate=48000*1.12246,aresample=48000,adelay=240|240,volume=0.82[b];[2:a]asetrate=48000*0.8909,aresample=48000,adelay=480|480,volume=0.88[c];[3:a]asetrate=48000*0.8409,aresample=48000,adelay=650|650,volume=0.95[d];[4:a]lowpass=f=1200,volume=0.35[e];[a][b][c][d][e]amix=inputs=5:normalize=0:duration=longest[m]",
             1.45, ["room_reverb", "compressor"], -1.0),
            # Environmental ambient one-shots
            ("thunder", [raw["thunder_01"], raw["cannon_05"]],
             "[0:a]volume=0.92[a];[1:a]lowpass=f=180,volume=0.55[b];[a][b]amix=inputs=2:normalize=0:duration=longest[m]",
             2.10, ["subharmonic", "room_reverb", "compressor"], -1.0),
            ("metal_creak", [raw["metal_hinge_1"], raw["creak1"]],
             "[0:a]asetrate=48000*0.58,aresample=48000,volume=0.90[a];[1:a]asetrate=48000*0.72,aresample=48000,volume=0.55[b];[a][b]amix=inputs=2:normalize=0:duration=longest,lowpass=f=2400[m]",
             1.05, ["room_reverb", "compressor"], -2.5),
            ("distant_battle", [raw["cannon_02"], raw["bang_03"], raw["cannon_04"]],
             "[0:a]volume=0.88[a];[1:a]adelay=280|280,volume=0.65[b];[2:a]adelay=620|620,volume=0.78[c];[a][b][c]amix=inputs=3:normalize=0:duration=longest,lowpass=f=480[m]",
             1.40, ["room_reverb", "compressor"], -2.5),
        ]

        total_kb = 0.0
        failures = []
        for key, inputs, fcomplex, dur, plugins, peak_db in specs:
            stem_wav = os.path.join(mix_dir, f"{key}_stem.wav")
            ffmpeg_mix(inputs, fcomplex, "m", dur, stem_wav)
            out_wav = os.path.join(AUDIO_OUT, f"sfx_{key}.wav")
            st = master_stem(key, stem_wav, dur, plugins, peak_db, out_wav, tmp_root)
            total_kb += st["kb"]
            if "error" in st:
                failures.append(f"{key}: {st['error']}")

        if failures:
            raise RuntimeError("Quality check failed:\n  " + "\n  ".join(failures))
        print(f"ALL_19_UI_EVENT_SFX_BUILT total_size={total_kb:.1f}KB ({total_kb / 1024.0:.2f}MB)")
    finally:
        shutil.rmtree(tmp_root, ignore_errors=True)


if __name__ == "__main__":
    main()
