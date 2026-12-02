"""Build, layer, and master 23 real CC0 1.0 combat, impact, and water SFX WAVs.

Sources (strictly CC0 1.0 Universal Public Domain):
  - Deases/GunLib (excluding non-CC0 remington files)
  - lavenderdotpet/CC0-Public-Domain-Sounds
  - OpenGameArt CC0 uploads (cannon_fire_0.ogg, Chunky Explosion.mp3, explosion.wav)

Outputs (22050 Hz, 16-bit mono WAV, normalized to -0.6 dBFS):
  assets/audio/sfx_rifle_1..3.wav
  assets/audio/sfx_shell_1..2.wav
  assets/audio/sfx_burst_small_1..2.wav
  assets/audio/sfx_burst_heavy_1..2.wav
  assets/audio/sfx_shock.wav
  assets/audio/sfx_beam.wav
  assets/audio/sfx_pulse.wav
  assets/audio/sfx_flame.wav
  assets/audio/sfx_blade.wav
  assets/audio/sfx_hit_armor_1..2.wav
  assets/audio/sfx_grunt.wav
  assets/audio/sfx_ruin_collapse.wav
  assets/audio/sfx_wood_shatter.wav
  assets/audio/sfx_build.wav
  assets/audio/sfx_emp.wav
  assets/audio/sfx_water_splash_1..2.wav
"""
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

GUNLIB_BASE = "https://raw.githubusercontent.com/Deases/GunLib/main/sounds/"
LAVENDER_BASE = "https://raw.githubusercontent.com/lavenderdotpet/CC0-Public-Domain-Sounds/main/"
OGA_BASE = "https://opengameart.org/sites/default/files/"

SOURCES = {
    # GunLib (CC0 Freesound derivatives)
    "ak47_shot": GUNLIB_BASE + "ak47_shot.ogg",
    "awp_shot": GUNLIB_BASE + "awp_shot.ogg",
    "deagle_shot": GUNLIB_BASE + "deagle_shot.ogg",
    "mp5_shot": GUNLIB_BASE + "mp5_shot.ogg",
    "tommy_shot": GUNLIB_BASE + "tommy_shot.ogg",
    "rpg_shot": GUNLIB_BASE + "rpg_shot.ogg",
    "gunlib_explo": GUNLIB_BASE + "explosion.ogg",
    "flashbang": GUNLIB_BASE + "flashbang_boom.ogg",
    "smoke_hiss": GUNLIB_BASE + "smoke_hiss.ogg",
    # Lavender CC0 pack
    "bang_03": LAVENDER_BASE + "25-CC0-bang-sfx/bang_03.ogg",
    "bang_06": LAVENDER_BASE + "25-CC0-bang-sfx/bang_06.ogg",
    "cannon_01": LAVENDER_BASE + "25-CC0-bang-sfx/cannon_01.ogg",
    "cannon_02": LAVENDER_BASE + "25-CC0-bang-sfx/cannon_02.ogg",
    "cannon_03": LAVENDER_BASE + "25-CC0-bang-sfx/cannon_03.ogg",
    "cannon_04": LAVENDER_BASE + "25-CC0-bang-sfx/cannon_04.ogg",
    "cannon_05": LAVENDER_BASE + "25-CC0-bang-sfx/cannon_05.ogg",
    "lav_explo": LAVENDER_BASE + "100-CC0-SFX/explosion.ogg",
    "wooden_01": LAVENDER_BASE + "100-CC0-SFX/wooden_01.ogg",
    "metal_hit_02": LAVENDER_BASE + "100-CC0-wood-metal-SFX/metal_hit_02.ogg",
    "metal_slam_01": LAVENDER_BASE + "100-CC0-wood-metal-SFX/metal_slam_01.ogg",
    "hammer_01": LAVENDER_BASE + "100-CC0-wood-metal-SFX/hammer_01.ogg",
    "bfh_metal_1": LAVENDER_BASE + "75-cc0-breaking-falling-hit-sfx/bfh1_metal_hit_01.ogg",
    "bfh_metal_3": LAVENDER_BASE + "75-cc0-breaking-falling-hit-sfx/bfh1_metal_hit_03.ogg",
    "bfh_rock_brk": LAVENDER_BASE + "75-cc0-breaking-falling-hit-sfx/bfh1_rock_breaking_01.ogg",
    "bfh_rock_f1": LAVENDER_BASE + "75-cc0-breaking-falling-hit-sfx/bfh1_rock_falling_01.ogg",
    "bfh_rock_f2": LAVENDER_BASE + "75-cc0-breaking-falling-hit-sfx/bfh1_rock_falling_02.ogg",
    "bfh_glass_brk": LAVENDER_BASE + "75-cc0-breaking-falling-hit-sfx/bfh1_glass_breaking_01.ogg",
    "bfh_brk_1": LAVENDER_BASE + "75-cc0-breaking-falling-hit-sfx/bfh1_breaking_01.ogg",
    "bfh_brk_2": LAVENDER_BASE + "75-cc0-breaking-falling-hit-sfx/bfh1_breaking_02.ogg",
    "bfh_hit_4": LAVENDER_BASE + "75-cc0-breaking-falling-hit-sfx/bfh1_hit_04.ogg",
    "splash_02": LAVENDER_BASE + "40-cc0-water-splash-slime-sfx/splash_02.ogg",
    "splash_08": LAVENDER_BASE + "40-cc0-water-splash-slime-sfx/splash_08.ogg",
    "sci_shoot_1": LAVENDER_BASE + "50-cc0-sci-fi-sfx/shoot_01.ogg",
    "sci_shoot_2": LAVENDER_BASE + "50-cc0-sci-fi-sfx/shoot_02.ogg",
    "sci_explo_1": LAVENDER_BASE + "50-cc0-sci-fi-sfx/explosion_01.ogg",
    "em_noise_1": LAVENDER_BASE + urllib.parse.quote("Micro Pack - NazdyNate - Electromagnetic Sounds/NazdyNate - EM Room Noise 1.wav"),
    "cell_rec_1": LAVENDER_BASE + urllib.parse.quote("Micro Pack - NazdyNate - Electromagnetic Sounds/NazdyNate -Cell Reception 1.wav"),
    "slash_1": LAVENDER_BASE + urllib.parse.quote("Micro Pack - Organic Wooshes/Slash.wav"),
    "swish_1": LAVENDER_BASE + urllib.parse.quote("Micro Pack - Organic Wooshes/Swish 1.wav"),
    "knife_unsheath": LAVENDER_BASE + urllib.parse.quote("Micro Pack - Kitchen Knives/Big Knife - Unsheath 1.wav"),
    "spell_fire_05": LAVENDER_BASE + "80-CC0-RPG-SFX/spell_fire_05.ogg",
    "spell_fire_07": LAVENDER_BASE + "80-CC0-RPG-SFX/spell_fire_07.ogg",
    "item_stone_01": LAVENDER_BASE + "80-CC0-RPG-SFX/item_stone_01.ogg",
    "item_stone_02": LAVENDER_BASE + "80-CC0-RPG-SFX/item_stone_02.ogg",
    "bfh_hit_1": LAVENDER_BASE + "75-cc0-breaking-falling-hit-sfx/bfh1_hit_01.ogg",
    "thunk_1": LAVENDER_BASE + urllib.parse.quote("Micro Pack - Organic Wooshes/Thunk 1.wav"),
    "thunk_2": LAVENDER_BASE + urllib.parse.quote("Micro Pack - Organic Wooshes/Thunk 2.wav"),
    # OpenGameArt CC0
    "oga_cannon": OGA_BASE + "cannon_fire_0.ogg",
    "oga_chunky": OGA_BASE + "Chunky%20Explosion.mp3",
    "oga_explo": OGA_BASE + "explosion.wav",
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
        # Decode -> strip leading silence -> highpass 25Hz -> 48kHz mono PCM16 WAV
        clean_wav = os.path.join(raw_dir, f"{key}.wav")
        run_checked(
            [
                FFMPEG, "-y", "-v", "error", "-i", dl_path,
                "-ac", "1", "-ar", str(SRC_RATE),
                "-af", "highpass=f=25,silenceremove=start_periods=1:start_duration=0.002:start_threshold=-42dB",
                "-t", "2.6",
                "-c:a", "pcm_s16le", clean_wav,
            ],
            f"preclean {key}",
        )
        # Fallback if aggressive threshold stripped a quiet attack: keep original w/ -56dB threshold
        if os.path.getsize(clean_wav) < 1200:
            run_checked(
                [
                    FFMPEG, "-y", "-v", "error", "-i", dl_path,
                    "-ac", "1", "-ar", str(SRC_RATE),
                    "-af", "highpass=f=25,silenceremove=start_periods=1:start_duration=0.001:start_threshold=-56dB",
                    "-t", "2.6",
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
    fade_st = max(0.02, dur - 0.035)
    full_fc = f"{filter_complex};[{out_label}]atrim=0:{dur:.3f},asetpts=PTS-STARTPTS,afade=t=out:st={fade_st:.3f}:d=0.035[final]"
    cmd += ["-filter_complex", full_fc, "-map", "[final]", "-ac", "1", "-ar", str(SRC_RATE), "-c:a", "pcm_s16le", out_wav]
    run_checked(cmd, f"mix -> {os.path.basename(out_wav)}")


def finalize_mono_wav(src_wav: str, dst_wav: str) -> dict:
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

    # Tiny 0.8ms click-safe ramp BEFORE peak normalization so transients still hit exact -0.6 dBFS
    att_n = min(len(mono), max(4, int(rate * 0.0008)))
    for k in range(att_n):
        mono[k] *= k / float(max(1, att_n))
    fade_n = min(len(mono), int(rate * 0.008))
    for k in range(fade_n):
        mono[-(k + 1)] *= k / float(max(1, fade_n))

    peak = max(1e-6, max(abs(s) for s in mono))
    target = 10.0 ** (-0.6 / 20.0)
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
    return {"rate": rate, "dur": len(mono) / float(rate), "kb": os.path.getsize(dst_wav) / 1024.0, "peak_db": peak_db, "rms_db": rms_db}


def master_stem(key: str, stem_wav: str, dur: float, plugins: list[str], out_wav: str, tmp_dir: str) -> dict:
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
    # Trim exact duration again after SoundCraft bounce so reverb tail doesn't exceed budget
    trimmed = os.path.join(tmp_dir, f"{key}_trim.wav")
    run_checked(
        [FFMPEG, "-y", "-v", "error", "-i", converted, "-t", f"{dur:.3f}", "-ac", "1", "-ar", str(OUT_RATE), "-c:a", "pcm_s16le", trimmed],
        f"trim {key}",
    )
    stats = finalize_mono_wav(trimmed, out_wav)
    if stats["rms_db"] < -36.0:
        raise RuntimeError(f"Output {key} is too quiet (rms={stats['rms_db']:.2f} dBFS)")
    print(f"BUILT {key:20s} dur={stats['dur']:.2f}s  {stats['kb']:5.1f}KB  peak={stats['peak_db']:.1f}dB  rms={stats['rms_db']:.1f}dB")
    return stats


def main() -> None:
    os.makedirs(AUDIO_OUT, exist_ok=True)
    tmp_root = tempfile.mkdtemp(prefix="combat_sfx_")
    dl_dir = os.path.join(tmp_root, "dl")
    raw_dir = os.path.join(tmp_root, "raw48")
    mix_dir = os.path.join(tmp_root, "mix48")
    os.makedirs(dl_dir, exist_ok=True)
    os.makedirs(raw_dir, exist_ok=True)
    os.makedirs(mix_dir, exist_ok=True)

    try:
        raw = download_all(dl_dir, raw_dir)

        specs = [
            # 1. Rifle / SMG / Assault bursts (3 real firearm shots)
            ("rifle_1", [raw["ak47_shot"]], "[0:a]highpass=f=90,alimiter=limit=0.95[m]", 0.34, ["compressor"]),
            ("rifle_2", [raw["mp5_shot"], raw["ak47_shot"]], "[0:a]volume=0.88[a];[1:a]asetrate=48000*0.92,aresample=48000,volume=0.45[b];[a][b]amix=inputs=2:normalize=0:duration=longest[m]", 0.32, ["compressor"]),
            ("rifle_3", [raw["tommy_shot"], raw["deagle_shot"]], "[0:a]volume=0.82[a];[1:a]highpass=f=120,volume=0.52[b];[a][b]amix=inputs=2:normalize=0:duration=longest[m]", 0.34, ["compressor"]),
            # 2. Tank / Artillery Cannon (2 heavy cannon + low-pitched AWP/RPG punch)
            ("shell_1", [raw["oga_cannon"], raw["awp_shot"]], "[0:a]volume=0.95[a];[1:a]asetrate=48000*0.56,aresample=48000,lowpass=f=2200,volume=0.72[b];[a][b]amix=inputs=2:normalize=0:duration=longest[m]", 0.72, ["subharmonic", "saturator", "room_reverb", "compressor"]),
            ("shell_2", [raw["cannon_01"], raw["rpg_shot"], raw["cannon_02"]], "[0:a]volume=0.90[a];[1:a]asetrate=48000*0.78,aresample=48000,volume=0.60[b];[2:a]volume=0.48[c];[a][b][c]amix=inputs=3:normalize=0:duration=longest[m]", 0.74, ["subharmonic", "saturator", "compressor"]),
            # 3. Small explosions (flashbang + bang + rock crumble — zero retro synth)
            ("burst_small_1", [raw["flashbang"], raw["bang_03"], raw["bfh_rock_f1"]], "[0:a]volume=0.88[a];[1:a]volume=0.58[b];[2:a]adelay=65|65,volume=0.45[c];[a][b][c]amix=inputs=3:normalize=0:duration=longest[m]", 0.85, ["saturator", "room_reverb", "compressor"]),
            ("burst_small_2", [raw["bang_06"], raw["cannon_02"], raw["bfh_rock_f2"]], "[0:a]volume=0.92[a];[1:a]asetrate=48000*1.18,aresample=48000,volume=0.70[b];[2:a]adelay=55|55,volume=0.48[c];[a][b][c]amix=inputs=3:normalize=0:duration=longest[m]", 0.85, ["saturator", "room_reverb", "compressor"]),
            # 4. Heavy explosions (huge multi-layered blast + rock debris + subharmonic)
            ("burst_heavy_1", [raw["gunlib_explo"], raw["oga_chunky"], raw["bfh_rock_brk"]], "[0:a]volume=0.92[a];[1:a]adelay=20|20,volume=0.78[b];[2:a]adelay=90|90,volume=0.52[c];[a][b][c]amix=inputs=3:normalize=0:duration=longest[m]", 1.40, ["subharmonic", "saturator", "room_reverb", "maximizer"]),
            ("burst_heavy_2", [raw["oga_explo"], raw["cannon_04"], raw["bfh_brk_1"]], "[0:a]volume=0.95[a];[1:a]asetrate=48000*0.65,aresample=48000,volume=0.65[b];[2:a]adelay=80|80,volume=0.50[c];[a][b][c]amix=inputs=3:normalize=0:duration=longest[m]", 1.40, ["subharmonic", "saturator", "room_reverb", "maximizer"]),
            # 5. Deep shockwave pressure thump
            ("shock", [raw["cannon_05"]], "[0:a]asetrate=48000*0.52,aresample=48000,lowpass=f=240[m]", 0.62, ["subharmonic", "compressor"]),
            # 6. Neuro / Tesla high-voltage arc snap + EM static crackle + electric shatter (zero synth pew)
            ("beam", [raw["ak47_shot"], raw["em_noise_1"], raw["cell_rec_1"], raw["bfh_glass_brk"]], "[0:a]bandpass=f=1100:w=900,volume=0.75[a];[1:a]highpass=f=320,volume=1.05[b];[2:a]atrim=0:0.28,highpass=f=450,volume=0.85[c];[3:a]atrim=0:0.16,highpass=f=1400,volume=0.45[d];[a][b][c][d]amix=inputs=4:normalize=0:duration=longest[m]", 0.42, ["flanger", "saturator", "compressor"]),
            # 7. Rail / Drone kinetic-magnetic pulse shot (punchy damped magnum crack + metallic EM snap)
            ("pulse", [raw["deagle_shot"], raw["cell_rec_1"], raw["bfh_metal_1"]], "[0:a]bandpass=f=460:w=520,volume=0.85[a];[1:a]atrim=0:0.14,highpass=f=600,volume=0.70[b];[2:a]atrim=0:0.15,asetrate=48000*1.4,aresample=48000,volume=0.50[c];[a][b][c]amix=inputs=3:normalize=0:duration=longest[m]", 0.28, ["phaser", "compressor"]),
            # 8. Warm natural flame ignition whoosh + fire roar (no harsh clipped static)
            ("flame", [raw["spell_fire_07"], raw["spell_fire_05"]], "[0:a]highpass=f=65,lowpass=f=5200,volume=0.95[a];[1:a]highpass=f=80,lowpass=f=4200,adelay=30|30,volume=0.45[b];[a][b]amix=inputs=2:normalize=0:duration=longest[m]", 0.56, ["compressor"]),
            # 9. Electric baton slash + steel edge + spark
            ("blade", [raw["slash_1"], raw["knife_unsheath"], raw["cell_rec_1"]], "[0:a]volume=0.92[a];[1:a]adelay=15|15,volume=0.55[b];[2:a]atrim=0:0.16,highpass=f=800,volume=0.45[c];[a][b][c]amix=inputs=3:normalize=0:duration=longest[m]", 0.26, ["compressor"]),
            # 10. Armor metallic ricochet & crunch (2 variations)
            ("hit_armor_1", [raw["bfh_metal_1"], raw["metal_hit_02"]], "[0:a]volume=0.85[a];[1:a]volume=0.60[b];[a][b]amix=inputs=2:normalize=0:duration=longest[m]", 0.26, ["compressor"]),
            ("hit_armor_2", [raw["bfh_metal_3"], raw["metal_hit_02"]], "[0:a]volume=0.85[a];[1:a]asetrate=48000*1.12,aresample=48000,volume=0.55[b];[a][b]amix=inputs=2:normalize=0:duration=longest[m]", 0.26, ["compressor"]),
            # 11. Flesh/armor thud grunt impact
            ("grunt", [raw["bfh_hit_4"]], "[0:a]lowpass=f=1800,volume=1.0[m]", 0.20, ["compressor"]),
            # 12. Building collapse rubble + glass + cannon boom
            ("ruin_collapse", [raw["bfh_rock_brk"], raw["bfh_rock_f2"], raw["bfh_glass_brk"], raw["cannon_03"]], "[0:a]volume=0.85[a];[1:a]adelay=140|140,volume=0.75[b];[2:a]adelay=45|45,volume=0.45[c];[3:a]lowpass=f=280,volume=0.65[d];[a][b][c][d]amix=inputs=4:normalize=0:duration=longest[m]", 1.25, ["subharmonic", "room_reverb", "compressor"]),
            # 13. Timber / fence shatter
            ("wood_shatter", [raw["wooden_01"], raw["bfh_brk_2"]], "[0:a]volume=0.85[a];[1:a]volume=0.68[b];[a][b]amix=inputs=2:normalize=0:duration=longest[m]", 0.36, ["compressor"]),
            # 14. Heavy concrete foundation drop + crisp paving tile stone tap/thock
            ("build", [raw["thunk_2"], raw["item_stone_01"], raw["bfh_hit_1"]], "[0:a]asetrate=48000*0.76,aresample=48000,lowpass=f=900,volume=0.95[a];[1:a]lowpass=f=2400,adelay=12|12,volume=0.62[b];[2:a]lowpass=f=650,volume=0.45[c];[a][b][c]amix=inputs=3:normalize=0:duration=longest[m]", 0.34, ["compressor"]),
            ("slab", [raw["item_stone_02"], raw["thunk_1"]], "[0:a]highpass=f=120,lowpass=f=3800,volume=0.88[a];[1:a]lowpass=f=850,volume=0.58[b];[a][b]amix=inputs=2:normalize=0:duration=longest[m]", 0.24, ["compressor"]),
            # 15. EMP concussive detonation + raw EM static arc (zero 8-bit siren)
            ("emp", [raw["flashbang"], raw["em_noise_1"], raw["cell_rec_1"]], "[0:a]lowpass=f=900,volume=0.92[a];[1:a]highpass=f=240,volume=0.95[b];[2:a]atrim=0:0.65,highpass=f=380,volume=0.75[c];[a][b][c]amix=inputs=3:normalize=0:duration=longest[m]", 0.92, ["subharmonic", "flanger", "saturator", "maximizer"]),
            # 16. Water splashes (2 variations)
            ("water_splash_1", [raw["splash_02"]], "[0:a]highpass=f=60[m]", 0.58, ["room_reverb", "compressor"]),
            ("water_splash_2", [raw["splash_08"]], "[0:a]highpass=f=60[m]", 0.62, ["room_reverb", "compressor"]),
        ]

        total_kb = 0.0
        for key, inputs, fcomplex, dur, plugins in specs:
            stem_wav = os.path.join(mix_dir, f"{key}_stem.wav")
            ffmpeg_mix(inputs, fcomplex, "m", dur, stem_wav)
            out_wav = os.path.join(AUDIO_OUT, f"sfx_{key}.wav")
            st = master_stem(key, stem_wav, dur, plugins, out_wav, tmp_root)
            total_kb += st["kb"]

        print(f"ALL_24_SFX_BUILT total_size={total_kb:.1f}KB ({total_kb / 1024.0:.2f}MB)")
    finally:
        shutil.rmtree(tmp_root, ignore_errors=True)


if __name__ == "__main__":
    main()
