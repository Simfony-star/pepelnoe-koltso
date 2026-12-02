"""FFmpeg / FFprobe audio pipeline for Pepelnoe Koltso (Ash Ring) assets."""

import argparse
import json
import os
import shutil
import subprocess
import sys

ASSETS_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "assets"))


def resolve_tool(name: str) -> str:
    found = shutil.which(name)
    if found:
        return found
    win_cand = os.path.join(r"C:\ffmpeg\bin", f"{name}.exe")
    if os.path.exists(win_cand):
        return win_cand
    raise FileNotFoundError(f"Tool '{name}' not found in PATH or C:\\ffmpeg\\bin")


def probe_audio(ffprobe: str, path: str) -> dict:
    cmd = [
        ffprobe,
        "-v",
        "quiet",
        "-print_format",
        "json",
        "-show_format",
        "-show_streams",
        path,
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, check=True)
    data = json.loads(res.stdout)
    fmt = data.get("format", {})
    stream = next((s for s in data.get("streams", []) if s.get("codec_type") == "audio"), {})
    size_bytes = os.path.getsize(path)
    duration = float(fmt.get("duration") or stream.get("duration") or 0.0)
    bit_rate = int(fmt.get("bit_rate") or stream.get("bit_rate") or 0)
    return {
        "file": os.path.relpath(path, ASSETS_DIR),
        "codec": stream.get("codec_name", "?"),
        "kbps": round(bit_rate / 1000.0, 1),
        "rate_hz": int(stream.get("sample_rate") or 0),
        "ch": int(stream.get("channels") or 0),
        "dur_s": round(duration, 1),
        "mb": size_bytes / (1024.0 * 1024.0),
    }


def cmd_audit(assets_root: str) -> int:
    ffprobe = resolve_tool("ffprobe")
    audio_files = []
    for root, _, files in os.walk(assets_root):
        for f in sorted(files):
            if os.path.splitext(f)[1].lower() in (".mp3", ".ogg", ".wav"):
                audio_files.append(os.path.join(root, f))
    if not audio_files:
        print("No audio files found under", assets_root)
        return 0
    total_mb = 0.0
    est_ogg_mb = 0.0
    print(f"{'File':<32} {'Codec':<6} {'kbps':>6} {'Hz':>6} {'Ch':>2} {'Dur(s)':>7} {'Now(MB)':>8} {'~96k OGG':>8}")
    print("-" * 82)
    for p in audio_files:
        info = probe_audio(ffprobe, p)
        ogg_mb = (info["dur_s"] * 96000.0 / 8.0) / (1024.0 * 1024.0)
        total_mb += info["mb"]
        est_ogg_mb += ogg_mb
        print(
            f"{info['file']:<32} {info['codec']:<6} {info['kbps']:>6.0f} "
            f"{info['rate_hz']:>6} {info['ch']:>2} {info['dur_s']:>7.1f} "
            f"{info['mb']:>8.2f} {ogg_mb:>8.2f}"
        )
    saved_mb = max(0.0, total_mb - est_ogg_mb)
    pct = (saved_mb / total_mb * 100.0) if total_mb > 0 else 0.0
    print("-" * 82)
    print(f"TOTAL: {len(audio_files)} files | Now: {total_mb:.2f} MB | ~96k OGG: {est_ogg_mb:.2f} MB | Est. savings: {saved_mb:.2f} MB ({pct:.1f}%)")
    return 0


def cmd_to_ogg(inp: str, out: str, bitrate: str) -> int:
    ffmpeg = resolve_tool("ffmpeg")
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    cmd = [
        ffmpeg,
        "-y",
        "-i",
        inp,
        "-af",
        "loudnorm=I=-16:TP=-1.5:LRA=11",
        "-c:a",
        "libvorbis",
        "-b:a",
        bitrate,
        "-vn",
        out,
    ]
    subprocess.run(cmd, check=True)
    print(f"OGG_OK: {out} ({os.path.getsize(out) / 1024.0:.1f} KB)")
    return 0


VOICE_STYLES = {
    "clean": (
        "silenceremove=start_periods=1:start_threshold=-45dB,"
        "highpass=f=110,lowpass=f=6800,"
        "equalizer=f=2200:t=q:w=1.2:g=2.5,"
        "acompressor=threshold=-18dB:ratio=2.4:attack=10:release=80,"
        "loudnorm=I=-17:TP=-1.5,"
        "apad=pad_dur=0.06"
    ),
    "zoomer": (
        "silenceremove=start_periods=1:start_threshold=-45dB,"
        "rubberband=pitch=1.18:tempo=1.02:formant=shifted:pitchq=quality,"
        "highpass=f=140,lowpass=f=7200,"
        "equalizer=f=2600:t=q:w=1.1:g=3.0,"
        "acompressor=threshold=-18dB:ratio=2.6:attack=8:release=70,"
        "loudnorm=I=-17:TP=-1.5,"
        "apad=pad_dur=0.06"
    ),
    "streamer": (
        "silenceremove=start_periods=1:start_threshold=-45dB,"
        "rubberband=pitch=1.10:tempo=1.02:formant=shifted:pitchq=quality,"
        "highpass=f=130,lowpass=f=7200,"
        "equalizer=f=2500:t=q:w=1.2:g=2.8,"
        "acompressor=threshold=-18dB:ratio=2.5:attack=8:release=70,"
        "loudnorm=I=-17:TP=-1.5,"
        "apad=pad_dur=0.06"
    ),
    "zhek": (
        "silenceremove=start_periods=1:start_threshold=-45dB,"
        "rubberband=pitch=0.83:tempo=0.98:formant=shifted:pitchq=quality,"
        "highpass=f=90,lowpass=f=5800,"
        "equalizer=f=170:t=q:w=1.0:g=3.5,"
        "equalizer=f=1800:t=q:w=1.3:g=2.0,"
        "acompressor=threshold=-18dB:ratio=2.8:attack=10:release=80,"
        "loudnorm=I=-17:TP=-1.5,"
        "apad=pad_dur=0.06"
    ),
    "alisa_speaker": (
        "silenceremove=start_periods=1:start_threshold=-45dB,"
        "rubberband=pitch=0.96:tempo=1.02:formant=preserved:pitchq=quality,"
        "highpass=f=100,lowpass=f=8800,"
        "equalizer=f=240:t=q:w=1.1:g=2.2,"
        "equalizer=f=3100:t=q:w=1.4:g=2.4,"
        "equalizer=f=6200:t=q:w=1.2:g=1.4,"
        "acompressor=threshold=-16dB:ratio=2.2:attack=12:release=90,"
        "loudnorm=I=-16:TP=-1.5,"
        "apad=pad_dur=0.06"
    ),
    "rkn": (
        "silenceremove=start_periods=1:start_threshold=-45dB,"
        "rubberband=pitch=1.06:tempo=1.04:formant=shifted:pitchq=quality,"
        "highpass=f=180,lowpass=f=6200,"
        "equalizer=f=1400:t=q:w=1.8:g=3.2,"
        "equalizer=f=3400:t=q:w=1.4:g=2.6,"
        "acompressor=threshold=-18dB:ratio=3.0:attack=6:release=65,"
        "loudnorm=I=-17:TP=-1.5,"
        "apad=pad_dur=0.06"
    ),
}


def cmd_voice_radio(inp: str, out: str, style: str = "clean") -> int:
    ffmpeg = resolve_tool("ffmpeg")
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    af = VOICE_STYLES.get(style, VOICE_STYLES["clean"])
    cmd = [
        ffmpeg,
        "-y",
        "-i",
        inp,
        "-af",
        af,
        "-ac",
        "1",
        "-ar",
        "32000",
        "-c:a",
        "libvorbis",
        "-q:a",
        "5",
        "-vn",
        out,
    ]
    subprocess.run(cmd, check=True)
    print(f"RADIO_OK: {out} ({os.path.getsize(out) / 1024.0:.1f} KB)")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="FFmpeg audio audit & OGG/radio transcode pipeline")
    ap.add_argument("--audit", action="store_true", help="Audit all audio under assets/ without modifying files")
    ap.add_argument("--to-ogg", nargs=2, metavar=("INPUT", "OUTPUT"), help="Convert + loudnorm audio to OGG Vorbis")
    ap.add_argument("--bitrate", default="96k", help="Target OGG bitrate (default: 96k)")
    ap.add_argument("--voice-radio", nargs=2, metavar=("INPUT", "OUTPUT"), help="Apply character EQ + loudnorm to OGG")
    ap.add_argument("--style", choices=sorted(VOICE_STYLES.keys()), default="clean", help="Voice character EQ preset")
    args = ap.parse_args()
    if args.audit:
        return cmd_audit(ASSETS_DIR)
    if args.to_ogg:
        return cmd_to_ogg(args.to_ogg[0], args.to_ogg[1], args.bitrate)
    if args.voice_radio:
        return cmd_voice_radio(args.voice_radio[0], args.voice_radio[1], style=args.style)
    ap.print_help()
    return 1


if __name__ == "__main__":
    sys.exit(main())
