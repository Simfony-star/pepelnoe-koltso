"""Russian voiceover synthesizer using Edge Neural TTS (default) or Piper + FFmpeg voice pipeline.

Usage:
  python tools/voice_tts.py --voice dmitry --style zoomer --text "Погнали!" --output out.ogg --radio
  python tools/voice_tts.py --batch lines.json out_dir --radio
  python tools/voice_tts.py --self-test
"""

import argparse
import asyncio
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS_DIR)
import audio_pipeline  # noqa: E402

PIPER_ROOT = os.path.expandvars(r"%LOCALAPPDATA%\Programs\Piper")
PIPER_VOICES = {
    "dmitri": os.path.join(PIPER_ROOT, "voices", "ru_RU-dmitri-medium.onnx"),
    "dmitry": os.path.join(PIPER_ROOT, "voices", "ru_RU-dmitri-medium.onnx"),
    "irina": os.path.join(PIPER_ROOT, "voices", "ru_RU-irina-medium.onnx"),
    "svetlana": os.path.join(PIPER_ROOT, "voices", "ru_RU-irina-medium.onnx"),
}
EDGE_VOICES = {
    "dmitry": "ru-RU-DmitryNeural",
    "dmitri": "ru-RU-DmitryNeural",
    "svetlana": "ru-RU-SvetlanaNeural",
    "irina": "ru-RU-SvetlanaNeural",
}


def find_piper() -> str:
    for cand in (
        os.path.join(PIPER_ROOT, "piper", "piper.exe"),
        os.path.join(PIPER_ROOT, "piper.exe"),
    ):
        if os.path.exists(cand):
            return cand
    found = shutil.which("piper")
    if found:
        return found
    raise FileNotFoundError(f"piper.exe not found under {PIPER_ROOT}")


async def _synth_edge_mp3(text: str, voice_name: str, out_mp3: str, rate: str = "+0%", pitch: str = "+0Hz") -> None:
    import edge_tts

    last_err: Exception | None = None
    for attempt in range(6):
        if attempt > 0:
            await asyncio.sleep(float(min(12, 2 ** (attempt - 1))))
        use_pitch = pitch if attempt < 4 else "+0Hz"
        use_rate = rate if attempt < 5 else "+0%"
        try:
            comm = edge_tts.Communicate(text.strip(), voice=voice_name, rate=use_rate, pitch=use_pitch)
            await comm.save(out_mp3)
            if os.path.exists(out_mp3) and os.path.getsize(out_mp3) > 512:
                return
        except Exception as exc:
            last_err = exc
    raise RuntimeError(f"Edge TTS failed after 6 attempts for {text!r}: {last_err}")


def _synth_piper_wav(text: str, voice: str, out_wav: str, speed: float, tmp_dir: str) -> None:
    model_path = PIPER_VOICES.get(voice)
    if not model_path or not os.path.exists(model_path):
        raise FileNotFoundError(f"Piper voice model '{voice}' missing at: {model_path}")
    piper = find_piper()
    piper_dir = os.path.dirname(piper)
    espeak_dir = os.path.join(piper_dir, "espeak-ng-data")
    cfg_path = model_path + ".json"
    if os.path.exists(cfg_path):
        with open(cfg_path, "r", encoding="utf-8") as cf:
            cfg_data = json.load(cf)
        pmap = cfg_data.get("phoneme_id_map", {})
        if any(len(k) > 1 for k in pmap):
            cfg_data["phoneme_id_map"] = {k: v for k, v in pmap.items() if len(k) == 1}
            cfg_path = os.path.join(tmp_dir, "clean_config.json")
            with open(cfg_path, "w", encoding="utf-8") as out_cf:
                json.dump(cfg_data, out_cf, ensure_ascii=False)
    cmd = [piper, "--model", model_path, "--config", cfg_path, "--output_file", out_wav, "--length_scale", str(speed)]
    if os.path.isdir(espeak_dir):
        cmd.extend(["--espeak_data", espeak_dir])
    subprocess.run(
        cmd,
        input=(text.strip() + "\n").encode("utf-8"),
        cwd=piper_dir,
        capture_output=True,
        check=True,
    )


def synthesize_line(
    text: str,
    output_path: str,
    voice: str = "dmitry",
    radio: bool = True,
    speed: float = 1.0,
    rate: str = "+0%",
    pitch: str = "+0Hz",
    engine: str = "edge",
    style: str = "clean",
) -> str:
    out_abs = os.path.abspath(output_path)
    os.makedirs(os.path.dirname(out_abs), exist_ok=True)
    ext = os.path.splitext(out_abs)[1].lower()

    with tempfile.TemporaryDirectory(prefix="pk_tts_") as tmp:
        if engine == "edge":
            edge_name = EDGE_VOICES.get(voice)
            if not edge_name:
                raise ValueError(f"Unknown Edge voice '{voice}', choose from {sorted(EDGE_VOICES)}")
            raw_src = os.path.join(tmp, "raw.mp3")
            asyncio.run(_synth_edge_mp3(text, edge_name, raw_src, rate=rate, pitch=pitch))
        else:
            raw_src = out_abs if (ext == ".wav" and not radio) else os.path.join(tmp, "raw.wav")
            _synth_piper_wav(text, voice, raw_src, speed=speed, tmp_dir=tmp)
            if ext == ".wav" and not radio:
                return out_abs

        if radio:
            audio_pipeline.cmd_voice_radio(raw_src, out_abs, style=style)
        else:
            audio_pipeline.cmd_to_ogg(raw_src, out_abs, "96k")
    return out_abs


def run_batch(
    json_path: str,
    out_dir: str,
    voice: str,
    radio: bool,
    speed: float,
    rate: str,
    pitch: str,
    engine: str,
    style: str,
    keys_filter: set[str] | None = None,
) -> int:
    with open(json_path, "r", encoding="utf-8") as fh:
        mapping = json.load(fh)
    os.makedirs(out_dir, exist_ok=True)
    for key, spec in mapping.items():
        if keys_filter and key not in keys_filter:
            continue
        if isinstance(spec, dict):
            line = str(spec["text"])
            v = str(spec.get("voice", voice))
            r = bool(spec.get("radio", radio))
            sp = float(spec.get("speed", speed))
            rt = str(spec.get("rate", rate))
            pt = str(spec.get("pitch", pitch))
            eng = str(spec.get("engine", engine))
            st = str(spec.get("style", style))
        else:
            line = str(spec)
            v = voice
            r = radio
            sp = speed
            rt = rate
            pt = pitch
            eng = engine
            st = style
        out_path = os.path.join(out_dir, f"{key}.ogg")
        synthesize_line(line, out_path, voice=v, radio=r, speed=sp, rate=rt, pitch=pt, engine=eng, style=st)
        if eng == "edge":
            time.sleep(2.2)
    return 0


def run_self_test(engine: str = "edge") -> int:
    ffprobe = audio_pipeline.resolve_tool("ffprobe")
    tests = [
        ("dmitry", "zoomer", "+18%", "+0Hz", "Погнали по тротуару, расступись!"),
        ("svetlana", "clean", "+8%", "+0Hz", "Внимание, база под атакой!"),
    ]
    with tempfile.TemporaryDirectory(prefix="pk_tts_selftest_") as tmp:
        for v, st, rt, pt, line in tests:
            out_ogg = os.path.join(tmp, f"test_{v}_{st}.ogg")
            synthesize_line(line, out_ogg, voice=v, radio=True, rate=rt, pitch=pt, engine=engine, style=st)
            info = audio_pipeline.probe_audio(ffprobe, out_ogg)
            sz_kb = os.path.getsize(out_ogg) / 1024.0
            print(f"TTS_CHECK[{engine}:{v}:{st}]: codec={info['codec']} ch={info['ch']} hz={info['rate_hz']} dur={info['dur_s']}s size={sz_kb:.1f}KB")
            assert info["codec"] == "vorbis", f"Expected vorbis, got {info['codec']}"
            assert info["dur_s"] >= 0.8, f"Duration too short: {info['dur_s']}"
            assert os.path.getsize(out_ogg) > 4096, f"Output too small: {sz_kb:.1f}KB"
    print("VOICE_TTS_SELF_TEST_OK")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Edge Neural / Piper Russian TTS + FFmpeg voice pipeline")
    ap.add_argument("--engine", choices=("edge", "piper"), default="edge", help="TTS backend (default: edge)")
    ap.add_argument("--voice", choices=sorted(EDGE_VOICES.keys()), default="dmitry", help="Russian speaker voice")
    ap.add_argument("--style", choices=sorted(audio_pipeline.VOICE_STYLES.keys()), default="clean", help="Character formant/EQ style")
    ap.add_argument("--text", help="Russian text to synthesize (UTF-8)")
    ap.add_argument("--output", help="Output .ogg or .wav file path")
    ap.add_argument("--radio", action="store_true", help="Apply character EQ + loudnorm")
    ap.add_argument("--rate", default="+0%", help="Edge TTS speaking rate (e.g. +18%%)")
    ap.add_argument("--pitch", default="+0Hz", help="Edge TTS pitch shift (e.g. -8Hz)")
    ap.add_argument("--speed", type=float, default=1.0, help="Piper length_scale fallback")
    ap.add_argument("--batch", nargs=2, metavar=("LINES_JSON", "OUT_DIR"), help="Batch synthesize JSON map -> .ogg files")
    ap.add_argument("--keys", default="", help="Optional comma-separated subset of keys for --batch")
    ap.add_argument("--self-test", action="store_true", help="Run roundtrip synthesis test for zoomer & clean")
    args = ap.parse_args()
    if args.self_test:
        return run_self_test(engine=args.engine)
    if args.batch:
        keys_f = {k.strip() for k in args.keys.split(",") if k.strip()} or None
        return run_batch(
            args.batch[0],
            args.batch[1],
            args.voice,
            args.radio,
            args.speed,
            args.rate,
            args.pitch,
            args.engine,
            args.style,
            keys_filter=keys_f,
        )
    if not args.text or not args.output:
        ap.error("--text and --output are required unless --self-test or --batch is used")
    synthesize_line(
        args.text,
        args.output,
        voice=args.voice,
        radio=args.radio,
        speed=args.speed,
        rate=args.rate,
        pitch=args.pitch,
        engine=args.engine,
        style=args.style,
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
