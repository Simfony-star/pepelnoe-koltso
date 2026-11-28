"""Verify all installed dev tools across Stages 1-4 for Pepelnoe Koltso."""

import glob
import os
import shutil
import sys


def find_bin(names: list[str], extra_paths: list[str] | None = None) -> str | None:
    for n in names:
        hit = shutil.which(n)
        if hit:
            return hit
    for pat in (extra_paths or []):
        exp = os.path.expandvars(pat)
        if any(ch in exp for ch in "*?"):
            hits = sorted(glob.glob(exp, recursive=True))
            if hits:
                return hits[-1]
        elif os.path.exists(exp):
            return exp
    return None


CHECKS = [
    ("Git", ["git.exe", "git"], [r"C:\Program Files\Git\cmd\git.exe"]),
    ("FFmpeg", ["ffmpeg.exe", "ffmpeg"], [r"C:\ffmpeg\bin\ffmpeg.exe"]),
    ("FFprobe", ["ffprobe.exe", "ffprobe"], [r"C:\ffmpeg\bin\ffprobe.exe"]),
    ("gltf-transform", ["gltf-transform.cmd", "gltf-transform"], [r"%APPDATA%\npm\gltf-transform.cmd"]),
    ("oxipng", ["oxipng.exe", "oxipng"], [r"%LOCALAPPDATA%\Microsoft\WinGet\Links\oxipng.exe", r"%LOCALAPPDATA%\Microsoft\WinGet\Packages\**\oxipng.exe"]),
    ("cwebp", ["cwebp.exe", "cwebp"], [r"%LOCALAPPDATA%\Microsoft\WinGet\Links\cwebp.exe", r"%LOCALAPPDATA%\Microsoft\WinGet\Packages\**\cwebp.exe"]),
    ("Blender 5.3", ["blender.exe", "blender"], [r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"]),
    ("Material Maker", ["material_maker.exe", "material_maker"], [r"%LOCALAPPDATA%\Microsoft\WinGet\Links\material_maker.exe", r"%LOCALAPPDATA%\Microsoft\WinGet\Packages\**\material_maker.exe"]),
    ("Krita", ["krita.exe", "krita"], [r"C:\Program Files\Krita (x64)\bin\krita.exe"]),
    ("Piper TTS", ["piper.exe", "piper"], [r"%LOCALAPPDATA%\Programs\Piper\piper\piper.exe"]),
    ("Piper Voice RU Dmitri", [], [r"%LOCALAPPDATA%\Programs\Piper\voices\ru_RU-dmitri-medium.onnx"]),
    ("Piper Voice RU Irina", [], [r"%LOCALAPPDATA%\Programs\Piper\voices\ru_RU-irina-medium.onnx"]),
    ("Audacity 4", ["Audacity4.exe", "audacity.exe"], [r"C:\Program Files\Audacity 4\bin\Audacity4.exe"]),
    ("RenderDoc GUI", ["qrenderdoc.exe"], [r"C:\Program Files\RenderDoc\qrenderdoc.exe"]),
    ("RenderDoc CLI", ["renderdoccmd.exe"], [r"C:\Program Files\RenderDoc\renderdoccmd.exe"]),
]


def main() -> int:
    missing = []
    for label, names, extras in CHECKS:
        path = find_bin(names, extras)
        if path:
            print(f"OK   {label:<24} -> {path}")
        else:
            print(f"MISS {label:<24}")
            missing.append(label)
    if missing:
        print(f"MISSING_TOOLS: {missing}")
        return 1
    print(f"ALL_DEV_TOOLS_OK (count={len(CHECKS)})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
