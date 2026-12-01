"""Normalize and master all 24 in-game voice lines via SoundCraft CLI (soundcraft-cli.exe)
and re-encode cleanly to 32kHz mono Ogg Vorbis.
"""
import glob
import os
import subprocess
import tempfile

SC_CLI = r"C:\Program Files\ArtCraft\SoundCraft\soundcraft-cli.exe"
FFMPEG = r"C:\ffmpeg\bin\ffmpeg.exe"
VOICES_DIR = r"C:\Users\Simfony\Desktop\ms\assets\audio\voices"


def main():
    files = sorted(glob.glob(os.path.join(VOICES_DIR, "*.ogg")))
    assert files, f"No voice .ogg files found in {VOICES_DIR}"
    with tempfile.TemporaryDirectory(prefix="sc_voices_") as tmp:
        for src in files:
            name = os.path.basename(src)
            wav_tmp = os.path.join(tmp, os.path.splitext(name)[0] + ".wav")
            res = subprocess.run(
                [SC_CLI, "convert", "--normalize", "--rate", "32000", "--bit-depth", "16", src, wav_tmp],
                capture_output=True, text=True
            )
            if res.returncode != 0:
                raise RuntimeError(f"soundcraft-cli failed on {name}: {res.stdout}\n{res.stderr}")
            ogg_tmp = os.path.join(tmp, name)
            subprocess.run(
                [FFMPEG, "-y", "-i", wav_tmp, "-ac", "1", "-ar", "32000", "-c:a", "libvorbis", "-q:a", "3", ogg_tmp],
                capture_output=True, check=True
            )
            os.replace(ogg_tmp, src)
        print(f"SOUNDCRAFT_MASTER_OK: {len(files)} voice files normalized & re-encoded cleanly.")


if __name__ == "__main__":
    main()
