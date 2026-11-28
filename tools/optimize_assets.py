"""Safe asset audit & lossless optimization helpers (gltf-transform, oxipng, cwebp)."""

import argparse
import glob
import os
import shutil
import subprocess
import sys
import tempfile

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ASSETS_DIR = os.path.join(ROOT_DIR, "assets")


def resolve_bin(names: list[str], extra_globs: list[str] | None = None) -> str:
    for n in names:
        found = shutil.which(n)
        if found:
            return found
    for pat in (extra_globs or []):
        matches = sorted(glob.glob(os.path.expandvars(pat), recursive=True))
        if matches:
            return matches[-1]
    raise FileNotFoundError(f"Could not find any of: {names}")


def get_tools() -> dict[str, str]:
    winget_pkg = r"%LOCALAPPDATA%\Microsoft\WinGet\Packages"
    winget_links = r"%LOCALAPPDATA%\Microsoft\WinGet\Links"
    npm_roaming = r"%APPDATA%\npm"
    return {
        "gltf_transform": resolve_bin(
            ["gltf-transform.cmd", "gltf-transform"],
            [os.path.join(npm_roaming, "gltf-transform.cmd")],
        ),
        "oxipng": resolve_bin(
            ["oxipng.exe", "oxipng"],
            [
                os.path.join(winget_links, "oxipng.exe"),
                os.path.join(winget_pkg, "**", "oxipng.exe"),
            ],
        ),
        "cwebp": resolve_bin(
            ["cwebp.exe", "cwebp"],
            [
                os.path.join(winget_links, "cwebp.exe"),
                os.path.join(winget_pkg, "**", "cwebp.exe"),
            ],
        ),
    }


def fmt_pct(before: int, after: int) -> str:
    delta = after - before
    pct = (delta / before * 100.0) if before > 0 else 0.0
    sign = "+" if delta > 0 else ""
    return f"{before / 1024.0:.1f} KB -> {after / 1024.0:.1f} KB ({sign}{delta / 1024.0:.1f} KB, {sign}{pct:.1f}%)"


def cmd_audit_all() -> int:
    buckets: dict[str, list[int]] = {}
    for root, _, files in os.walk(ASSETS_DIR):
        for f in files:
            ext = os.path.splitext(f)[1].lower() or "(none)"
            sz = os.path.getsize(os.path.join(root, f))
            entry = buckets.setdefault(ext, [0, 0])
            entry[0] += 1
            entry[1] += sz
    total_bytes = sum(v[1] for v in buckets.values())
    print(f"{'Ext':<10} {'Files':>6} {'Size (MB)':>10}")
    print("-" * 30)
    for ext, (cnt, sz) in sorted(buckets.items(), key=lambda kv: -kv[1][1]):
        print(f"{ext:<10} {cnt:>6} {sz / (1024.0 * 1024.0):>10.2f}")
    print("-" * 30)
    print(f"{'TOTAL':<10} {sum(v[0] for v in buckets.values()):>6} {total_bytes / (1024.0 * 1024.0):>10.2f}")
    return 0


def cmd_dry_run() -> int:
    tools = get_tools()
    sample_glb = os.path.join(ASSETS_DIR, "models", "krylov_monument.glb")
    sample_png = os.path.join(ASSETS_DIR, "textures", "moscow_wall_art.png")
    sample_jpg = None
    for root, _, files in os.walk(ASSETS_DIR):
        for f in sorted(files):
            if f.lower().endswith(".jpg"):
                sample_jpg = os.path.join(root, f)
                break
        if sample_jpg:
            break

    with tempfile.TemporaryDirectory(prefix="pk_opt_dry_") as tmp:
        # 1. GLB lossless dedup/prune/weld without Draco (full Godot 4.7.2 compatibility)
        in_glb = os.path.join(tmp, "in.glb")
        out_glb = os.path.join(tmp, "out.glb")
        shutil.copy2(sample_glb, in_glb)
        subprocess.run(
            [tools["gltf_transform"], "optimize", in_glb, out_glb, "--compress", "false"],
            check=True,
            capture_output=True,
            text=True,
        )
        print("DRYRUN_GLB :", os.path.basename(sample_glb), fmt_pct(os.path.getsize(in_glb), os.path.getsize(out_glb)))

        # 2. Lossless PNG optimization with oxipng
        in_png = os.path.join(tmp, "in.png")
        out_png = os.path.join(tmp, "out.png")
        shutil.copy2(sample_png, in_png)
        subprocess.run(
            [tools["oxipng"], "-o", "4", "--quiet", "--out", out_png, in_png],
            check=True,
            capture_output=True,
            text=True,
        )
        print("DRYRUN_PNG :", os.path.basename(sample_png), fmt_pct(os.path.getsize(in_png), os.path.getsize(out_png)))

        # 3. JPG -> WebP quality 84 dry-run check with cwebp
        if sample_jpg:
            out_webp = os.path.join(tmp, "out.webp")
            subprocess.run(
                [tools["cwebp"], "-q", "84", "-quiet", sample_jpg, "-o", out_webp],
                check=True,
                capture_output=True,
                text=True,
            )
            print("DRYRUN_WEBP:", os.path.basename(sample_jpg), fmt_pct(os.path.getsize(sample_jpg), os.path.getsize(out_webp)))

    print("OPTIMIZE_DRYRUN_OK")
    return 0


def cmd_apply_safe() -> int:
    tools = get_tools()

    png_files: list[str] = []
    glb_files: list[str] = []
    for root, _, files in os.walk(ASSETS_DIR):
        for f in sorted(files):
            full = os.path.join(root, f)
            low = f.lower()
            if low.endswith(".png"):
                png_files.append(full)
            elif low.endswith(".glb"):
                glb_files.append(full)

    png_before_total = 0
    png_after_total = 0
    png_changed = 0
    for p in png_files:
        b = os.path.getsize(p)
        png_before_total += b
        subprocess.run(
            [tools["oxipng"], "-o", "4", "--quiet", p],
            check=True,
            capture_output=True,
            text=True,
        )
        a = os.path.getsize(p)
        png_after_total += a
        if a < b:
            png_changed += 1
            print(f"  PNG  {os.path.relpath(p, ASSETS_DIR)}: {fmt_pct(b, a)}")
    print(f"PNG_TOTAL ({png_changed}/{len(png_files)} shrunk): {fmt_pct(png_before_total, png_after_total)}")

    glb_before_total = 0
    glb_after_total = 0
    glb_changed = 0
    with tempfile.TemporaryDirectory(prefix="pk_opt_safe_") as tmp:
        for g in glb_files:
            b = os.path.getsize(g)
            glb_before_total += b
            t1 = os.path.join(tmp, "t1.glb")
            t2 = os.path.join(tmp, "t2.glb")
            out = os.path.join(tmp, "out.glb")
            for p_tmp in (t1, t2, out):
                if os.path.exists(p_tmp):
                    os.remove(p_tmp)
            subprocess.run([tools["gltf_transform"], "dedup", g, t1], check=True, capture_output=True, text=True)
            subprocess.run([tools["gltf_transform"], "prune", t1, t2], check=True, capture_output=True, text=True)
            subprocess.run([tools["gltf_transform"], "weld", t2, out], check=True, capture_output=True, text=True)
            a = os.path.getsize(out) if os.path.exists(out) else b
            if 0 < a < b:
                shutil.copy2(out, g)
                glb_after_total += a
                glb_changed += 1
                print(f"  GLB  {os.path.relpath(g, ASSETS_DIR)}: {fmt_pct(b, a)}")
            else:
                glb_after_total += b
    print(f"GLB_TOTAL ({glb_changed}/{len(glb_files)} shrunk): {fmt_pct(glb_before_total, glb_after_total)}")
    print(f"SAFE_OPT_TOTAL: {fmt_pct(png_before_total + glb_before_total, png_after_total + glb_after_total)}")
    print("OPTIMIZE_SAFE_OK")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="GLB/PNG/WebP asset audit and lossless optimizer")
    ap.add_argument("--dry-run", action="store_true", help="Test gltf-transform, oxipng, and cwebp in temp dir")
    ap.add_argument("--audit-all", action="store_true", help="Summarize assets/ sizes by extension")
    ap.add_argument("--apply-safe", action="store_true", help="Run lossless oxipng -o 4 and safe gltf-transform dedup/prune/weld on assets/")
    args = ap.parse_args()
    if args.audit_all:
        return cmd_audit_all()
    if args.dry_run:
        return cmd_dry_run()
    if args.apply_safe:
        return cmd_apply_safe()
    ap.print_help()
    return 1


if __name__ == "__main__":
    sys.exit(main())
