"""Russian voiceover synthesizer using Piper TTS + FFmpeg radio/OGG pipeline.

Usage:
  python tools/voice_tts.py --voice dmitri --text "Погнал на самокате!" --output out.ogg --radio
  python tools/voice_tts.py --batch lines.json out_dir --radio
  python tools/voice_tts.py --self-test
"""

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS_DIR)
import audio_pipeline  # noqa: E402

PIPER_ROOT = os.path.expandvars(r"%LOCALAPPDATA%\Programs\Piper")
VOICES = {
    "dmitri": os.path.join(PIPER_ROOT, "voices", "ru_RU-dmitri-medium.onnx"),
    "irina": os.path.join(PIPER_ROOT, "voices", "ru_RU-irina-medium.onnx"),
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


def synthesize_line(text: str, output_path: str, voice: str = "dmitri", radio: bool = True, speed: float = 1.0) -> str:
    model_path = VOICES.get(voice)
    if not model_path or not os.path.exists(model_path):
        raise FileNotFoundError(f"Voice model '{voice}' missing at: {model_path}")
    piper = find_piper()
    piper_dir = os.path.dirname(piper)
    espeak_dir = os.path.join(piper_dir, "espeak-ng-data")
    out_abs = os.path.abspath(output_path)
    os.makedirs(os.path.dirname(out_abs), exist_ok=True)
    ext = os.path.splitext(out_abs)[1].lower()

    with tempfile.TemporaryDirectory(prefix="pk_tts_") as tmp:
        cfg_path = model_path + ".json"
        if os.path.exists(cfg_path):
            with open(cfg_path, "r", encoding="utf-8") as cf:
                cfg_data = json.load(cf)
            pmap = cfg_data.get("phoneme_id_map", {})
            if any(len(k) > 1 for k in pmap):
                cfg_data["phoneme_id_map"] = {k: v for k, v in pmap.items() if len(k) == 1}
                cfg_path = os.path.join(tmp, "clean_config.json")
                with open(cfg_path, "w", encoding="utf-8") as out_cf:
                    json.dump(cfg_data, out_cf, ensure_ascii=False)
        raw_wav = out_abs if (ext == ".wav" and not radio) else os.path.join(tmp, "raw.wav")
        cmd = [piper, "--model", model_path, "--config", cfg_path, "--output_file", raw_wav, "--length_scale", str(speed)]
        if os.path.isdir(espeak_dir):
            cmd.extend(["--espeak_data", espeak_dir])
        subprocess.run(
            cmd,
            input=(text.strip() + "\n").encode("utf-8"),
            cwd=piper_dir,
            capture_output=True,
            check=True,
        )
        if ext == ".wav" and not radio:
            return out_abs
        if radio:
            audio_pipeline.cmd_voice_radio(raw_wav, out_abs)
        else:
            audio_pipeline.cmd_to_ogg(raw_wav, out_abs, "96k")
    return out_abs


def run_batch(json_path: str, out_dir: str, voice: str, radio: bool, speed: float) -> int:
    with open(json_path, "r", encoding="utf-8") as fh:
        mapping = json.load(fh)
    os.makedirs(out_dir, exist_ok=True)
    for key, spec in mapping.items():
        if isinstance(spec, dict):
            line = str(spec["text"])
            v = str(spec.get("voice", voice))
            r = bool(spec.get("radio", radio))
            sp = float(spec.get("speed", speed))
        else:
            line = str(spec)
            v = voice
            r = radio
            sp = speed
        out_path = os.path.join(out_dir, f"{key}.ogg")
        synthesize_line(line, out_path, voice=v, radio=r, speed=sp)
    return 0


def run_self_test() -> int:
    ffprobe = audio_pipeline.resolve_tool("ffprobe")
    tests = [
        ("dmitri", "Самокат заряжен, двигаюсь к перекрёстку на Патриках!"),
        ("irina", "Связь установлена, глушилка Ордена обнаружена в секторе."),
    ]
    with tempfile.TemporaryDirectory(prefix="pk_tts_selftest_") as tmp:
        for v, line in tests:
            out_ogg = os.path.join(tmp, f"test_{v}.ogg")
            synthesize_line(line, out_ogg, voice=v, radio=True, speed=1.0)
            info = audio_pipeline.probe_audio(ffprobe, out_ogg)
            sz_kb = os.path.getsize(out_ogg) / 1024.0
            print(f"TTS_CHECK[{v}]: codec={info['codec']} ch={info['ch']} hz={info['rate_hz']} dur={info['dur_s']}s size={sz_kb:.1f}KB")
            assert info["codec"] == "vorbis", f"Expected vorbis, got {info['codec']}"
            assert info["dur_s"] >= 0.8, f"Duration too short: {info['dur_s']}"
            assert os.path.getsize(out_ogg) > 4096, f"Output too small: {sz_kb:.1f}KB"
    print("VOICE_TTS_SELF_TEST_OK")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Piper Russian TTS + FFmpeg radio voiceover synthesizer")
    ap.add_argument("--voice", choices=sorted(VOICES.keys()), default="dmitri", help="Russian speaker voice")
    ap.add_argument("--text", help="Russian text to synthesize (UTF-8)")
    ap.add_argument("--output", help="Output .ogg or .wav file path")
    ap.add_argument("--radio", action="store_true", help="Apply military/courier radio filter + loudnorm")
    ap.add_argument("--speed", type=float, default=1.0, help="Piper length_scale (default 1.0)")
    ap.add_argument("--batch", nargs=2, metavar=("LINES_JSON", "OUT_DIR"), help="Batch synthesize JSON map -> .ogg files")
    ap.add_argument("--self-test", action="store_true", help="Run roundtrip synthesis test for dmitri & irina")
    args = ap.parse_args()
    if args.self_test:
        return run_self_test()
    if args.batch:
        return run_batch(args.batch[0], args.batch[1], args.voice, args.radio, args.speed)
    if not args.text or not args.output:
        ap.error("--text and --output are required unless --self-test or --batch is used")
    synthesize_line(args.text, args.output, voice=args.voice, radio=args.radio, speed=args.speed)
    return 0


if __name__ == "__main__":
    sys.exit(main())
