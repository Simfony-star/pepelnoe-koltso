"""Master gameplay trailer (1280x720 30fps H.264+AAC MP4) and itch.io animated GIF teaser.

Combines real multi-frame live WebGL gameplay bursts with kinetic Cyrillic/Latin typography,
in-game combat music (syndicate_combat_1.mp3 + f7_boss_theme.mp3), and combat SFX.

Outputs:
  export/itch_webgl/media/pepelnoe_koltso_trailer.mp4
  export/itch_webgl/media/itch_teaser.gif
"""
import glob
import os
import subprocess
import sys
import tempfile
import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO = "C:/Users/Simfony/Desktop/ms"
OUT_DIR = f"{REPO}/export/itch_webgl/media"
FFMPEG = "C:/ffmpeg/bin/ffmpeg.exe"
FFPROBE = "C:/ffmpeg/bin/ffprobe.exe"
SB_SHOTS = "C:/Users/Simfony/.gemini/antigravity/brain/ea47e530-579b-4f50-91b9-8315d43ac37c/browser_sandbox/screenshots"

W, H = 1280, 720
FPS = 30

BG_SLATE = (11, 17, 21)
PAPER = (246, 238, 217)
COPPER = (243, 173, 122)
MINT = (152, 213, 189)
CYAN = (56, 178, 255)


def _font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont:
    cands = (
        ["C:/Windows/Fonts/segoeuib.ttf", "C:/Windows/Fonts/arialbd.ttf"]
        if bold
        else ["C:/Windows/Fonts/bahnschrift.ttf", "C:/Windows/Fonts/segoeui.ttf"]
    )
    for p in cands:
        if os.path.exists(p):
            return ImageFont.truetype(p, size=size)
    return ImageFont.load_default()


def _bahn(size: int) -> ImageFont.FreeTypeFont:
    p = "C:/Windows/Fonts/bahnschrift.ttf"
    if os.path.exists(p):
        f = ImageFont.truetype(p, size=size)
        try:
            f.set_variation_by_axes([700, 100])
        except Exception:
            pass
        return f
    return _font(size, bold=True)


F_BIG = _font(62, True)
F_MED = _font(36, True)
F_SUB = _bahn(24)
F_TAG = _bahn(18)
F_CTA = _bahn(26)


def load_rgb(path: str) -> np.ndarray:
    im = Image.open(path).convert("RGB")
    if im.size != (W, H):
        im = im.resize((W, H), Image.Resampling.LANCZOS)
    return np.array(im, dtype=np.float32)


def zoom_crop(arr: np.ndarray, scale: float, cx: float = 0.5, cy: float = 0.5) -> np.ndarray:
    if abs(scale - 1.0) < 0.001:
        return arr
    im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")
    cw = W / scale
    ch = H / scale
    x0 = max(0.0, min(W - cw, cx * W - cw * 0.5))
    y0 = max(0.0, min(H - ch, cy * H - ch * 0.5))
    out = im.crop((x0, y0, x0 + cw, y0 + ch)).resize((W, H), Image.Resampling.BILINEAR)
    return np.array(out, dtype=np.float32)


def sample_burst(frames: list[np.ndarray], u: float) -> np.ndarray:
    if len(frames) == 1:
        return frames[0]
    pos = max(0.0, min(1.0, u)) * (len(frames) - 1)
    i0 = int(pos)
    i1 = min(len(frames) - 1, i0 + 1)
    t = pos - i0
    if t < 0.05:
        return frames[i0]
    return frames[i0] * (1.0 - t) + frames[i1] * t


def draw_lower_third(arr: np.ndarray, title: str, sub: str, alpha: float) -> np.ndarray:
    if alpha <= 0.01:
        return arr
    im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB").convert("RGBA")
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)

    a_bg = int(218 * alpha)
    a_tx = int(255 * alpha)
    a_ac = int(245 * alpha)
    y0, y1 = H - 122, H - 26
    x0 = 36
    bt = d.textbbox((0, 0), title, font=F_MED)
    bs = d.textbbox((0, 0), sub, font=F_TAG)
    box_w = max(720, max(bt[2] - bt[0], bs[2] - bs[0]) + 52)
    x1 = min(W - 36, x0 + box_w)
    d.rounded_rectangle([(x0, y0), (x1, y1)], radius=5, fill=(11, 17, 21, a_bg), outline=(243, 173, 122, int(160 * alpha)), width=2)
    d.rectangle([(x0, y0), (x0 + 6, y1)], fill=(243, 173, 122, a_ac))
    d.text((x0 + 24, y0 + 12), title, font=F_MED, fill=PAPER + (a_tx,))
    d.text((x0 + 24, y0 + 58), sub, font=F_TAG, fill=MINT + (a_ac,))
    out = Image.alpha_composite(im, ov).convert("RGB")
    return np.array(out, dtype=np.float32)


def make_end_card() -> np.ndarray:
    key = Image.open(f"{REPO}/assets/menu_kremlin.jpg").convert("RGB").resize((W, H), Image.Resampling.LANCZOS)
    arr = np.array(key, dtype=np.float32) * 0.24 + np.array(BG_SLATE, dtype=np.float32) * 0.76
    im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB").convert("RGBA")

    icon = Image.open(f"{REPO}/assets/icon.png").convert("RGBA").resize((148, 148), Image.Resampling.LANCZOS)
    im.alpha_composite(icon, (W // 2 - 74, 92))

    d = ImageDraw.Draw(im)
    def center_text(y: int, txt: str, font, col):
        bb = d.textbbox((0, 0), txt, font=font)
        tw = bb[2] - bb[0]
        x = (W - tw) // 2 - bb[0]
        d.text((x + 2, y + 3), txt, font=font, fill=(6, 9, 12, 230))
        d.text((x, y), txt, font=font, fill=col + (255,))

    center_text(262, "ПЕПЕЛЬНОЕ КОЛЬЦО", F_BIG, PAPER)
    center_text(340, "ASHEN RING  ·  3D RTS IN POST-APOCALYPTIC MOSCOW", F_SUB, COPPER)
    d.rectangle([(W // 2 - 220, 386), (W // 2 + 220, 390)], fill=MINT + (235,))
    center_text(412, "13 МИССИЙ  ·  3 ФРАКЦИИ  ·  RU / EN  ·  PVP 1×1", F_CTA, MINT)
    center_text(466, "WEBGL  ·  WINDOWS  ·  LINUX  ·  MACOS", F_SUB, PAPER)
    d.rounded_rectangle([(W // 2 - 260, 524), (W // 2 + 260, 586)], radius=6, fill=(18, 28, 34, 235), outline=COPPER + (230,), width=2)
    center_text(540, "AMVFEED.COM   ·   SIMFONY-STAR.ITCH.IO", F_CTA, COPPER)
    return np.array(im.convert("RGB"), dtype=np.float32)


def collect_burst(steps: list[int]) -> list[np.ndarray]:
    paths = []
    for st in steps:
        paths.extend(sorted(glob.glob(f"{SB_SHOTS}/step_{st}_shot_*.png")))
    if not paths:
        raise RuntimeError(f"No burst frames found for steps {steps}")
    return [load_rgb(p) for p in paths]


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    burst_menu = collect_burst([275, 305])
    burst_city = collect_burst([323, 328, 330])
    burst_patriki = collect_burst([344, 346, 348])
    shot_camp = load_rgb(f"{OUT_DIR}/shot_2_campaign.jpg")
    shot_fin = load_rgb(f"{OUT_DIR}/shot_5_finale.jpg")
    end_card = make_end_card()

    print(f"LOADED BURSTS: menu={len(burst_menu)} city={len(burst_city)} patriki={len(burst_patriki)}")

    # Timeline segments: (duration_s, render_fn(u))
    def seg_menu(u: float) -> np.ndarray:
        fr = sample_burst(burst_menu, u)
        fr = zoom_crop(fr, 1.0 + 0.04 * u, 0.54, 0.48)
        a = min(1.0, u / 0.15, (1.0 - u) / 0.15)
        return draw_lower_third(fr, "ПЕПЕЛЬНОЕ КОЛЬЦО · ASHEN RING", "3D RTS В РУИНАХ МОСКВЫ  ·  RU / EN", a)

    def seg_campaign(u: float) -> np.ndarray:
        fr = zoom_crop(shot_camp, 1.02 + 0.08 * u, 0.46 + 0.08 * u, 0.48)
        a = min(1.0, u / 0.18, (1.0 - u) / 0.18)
        return draw_lower_third(fr, "13 МИССИЙ ПО МОСКВЕ", "ПАТРИАРШИЕ · СИТИ · ЗИЛ · ВДНХ · ОСТАНКИНО · МЕТРО-2 · КРЕМЛЬ", a)

    def seg_patriki(u: float) -> np.ndarray:
        fr = sample_burst(burst_patriki, u)
        fr = zoom_crop(fr, 1.02 + 0.09 * u, 0.48, 0.48)
        a = min(1.0, u / 0.12, (1.0 - u) / 0.12)
        return draw_lower_third(fr, "СИНДИКАТ САМОКАТА ПРОТИВ ОРДЕНА ИПОТЕКИ", "ДОБЫЧА ЛИТИЯ · БАЗЫ · ЗАХВАТ ВЫШЕК 5G И МЕТРО", a)

    def seg_city_emp(u: float) -> np.ndarray:
        fr = sample_burst(burst_city, u)
        # Zoom slightly tighter around the EMP superweapon detonation
        fr = zoom_crop(fr, 1.04 + 0.10 * np.sin(u * np.pi), 0.44, 0.50)
        a = min(1.0, u / 0.12, (1.0 - u) / 0.12)
        return draw_lower_third(fr, "СУПЕРОРУЖИЕ И ТАКТИЧЕСКИЙ БОЙ", "EMP-ДРОНЫ · АРТУДАР ЖКХ · БЛОКИРОВКА 451 · PVP 1×1", a)

    def seg_finale(u: float) -> np.ndarray:
        fr = zoom_crop(shot_fin, 1.14 - 0.12 * u, 0.50, 0.45)
        a = min(1.0, u / 0.18, (1.0 - u) / 0.18)
        return draw_lower_third(fr, "ФИНАЛЬНЫЙ ШТУРМ КРЕМЛЯ", "3 УНИКАЛЬНЫЕ ФРАКЦИИ · ОЗВУЧКА · ДЕНЬ/НОЧЬ И ДОЖДЬ", a)

    def seg_end(u: float) -> np.ndarray:
        fr = zoom_crop(end_card, 1.03 - 0.03 * u, 0.50, 0.50)
        if u > 0.85:
            fade = max(0.0, (1.0 - u) / 0.15)
            fr = fr * fade
        return fr

    segments = [
        (3.6, seg_menu),
        (3.6, seg_campaign),
        (6.0, seg_patriki),
        (6.6, seg_city_emp),
        (3.6, seg_finale),
        (4.1, seg_end),
    ]
    xfade_frames = 10  # 0.33s smooth crossfade between scenes

    all_frames: list[np.ndarray] = []
    for s_idx, (dur, fn) in enumerate(segments):
        n_f = int(round(dur * FPS))
        cur = [fn(i / max(1, n_f - 1)) for i in range(n_f)]
        if s_idx == 0:
            # Fade in from black over 0.4s
            for i in range(min(12, len(cur))):
                cur[i] = cur[i] * (i / 12.0)
            all_frames.extend(cur)
        else:
            xf = min(xfade_frames, len(all_frames), len(cur))
            for k in range(xf):
                t = (k + 1) / float(xf + 1)
                idx = len(all_frames) - xf + k
                all_frames[idx] = all_frames[idx] * (1.0 - t) + cur[k] * t
            all_frames.extend(cur[xf:])

    total_frames = len(all_frames)
    total_s = total_frames / float(FPS)
    print(f"RENDERED_FRAMES={total_frames} DURATION={total_s:.2f}s")

    mp4_out = f"{OUT_DIR}/pepelnoe_koltso_trailer.mp4"
    gif_out = f"{OUT_DIR}/itch_teaser.gif"

    with tempfile.TemporaryDirectory(prefix="pk_trailer_") as td:
        raw_vid = os.path.join(td, "video_only.mp4")
        # Pipe raw RGB24 directly to ffmpeg
        cmd_v = [
            FFMPEG, "-y",
            "-f", "rawvideo", "-vcodec", "rawvideo",
            "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS),
            "-i", "-",
            "-c:v", "libx264", "-preset", "medium", "-crf", "19",
            "-pix_fmt", "yuv420p", "-movflags", "+faststart",
            raw_vid,
        ]
        proc = subprocess.Popen(cmd_v, stdin=subprocess.PIPE)
        assert proc.stdin is not None
        for fr in all_frames:
            proc.stdin.write(np.clip(fr, 0, 255).astype(np.uint8).tobytes())
        proc.stdin.close()
        rc = proc.wait()
        if rc != 0:
            sys.exit(f"ffmpeg video encode failed with rc={rc}")

        # Mix game combat music + F7 boss climax + timed combat SFX
        mus1 = f"{REPO}/assets/music/syndicate_combat_1.mp3"
        mus2 = f"{REPO}/assets/music/f7_boss_theme.mp3"
        sfx_burst = f"{REPO}/assets/audio/sfx_burst_heavy_1.wav"
        sfx_emp = f"{REPO}/assets/audio/sfx_emp.wav"
        sfx_ban = f"{REPO}/assets/audio/sfx_ban_hammer.wav"

        fc = (
            f"[1:a]atrim=start=2:duration=20.6,asetpts=PTS-STARTPTS,volume=0.58,"
            f"afade=t=in:st=0:d=0.6,afade=t=out:st=19.2:d=1.4[m1];"
            f"[2:a]atrim=start=8:duration={total_s - 18.8:.2f},asetpts=PTS-STARTPTS,volume=0.62,"
            f"afade=t=in:st=0:d=1.2,afade=t=out:st={max(1.0, total_s - 21.0):.2f}:d=2.2,"
            f"adelay=19000|19000[m2];"
            f"[3:a]volume=0.50,adelay=8600|8600[s1];"
            f"[4:a]volume=0.65,adelay=15200|15200[s2];"
            f"[5:a]volume=0.65,adelay=20200|20200[s3];"
            f"[m1][m2][s1][s2][s3]amix=inputs=5:duration=longest:normalize=0,"
            f"atrim=duration={total_s:.2f},alimiter=limit=0.92[aout]"
        )
        cmd_mux = [
            FFMPEG, "-y",
            "-i", raw_vid,
            "-i", mus1, "-i", mus2, "-i", sfx_burst, "-i", sfx_emp, "-i", sfx_ban,
            "-filter_complex", fc,
            "-map", "0:v:0", "-map", "[aout]",
            "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-ar", "44100",
            "-movflags", "+faststart", "-shortest",
            mp4_out,
        ]
        subprocess.check_call(cmd_mux)

        # Extract 3 keyframes for visual inspection into scratch
        scratch = "C:/Users/Simfony/.gemini/antigravity/brain/5b0d9c6e-7598-47c6-8093-6e9486cbdd17/scratch"
        for tag, ts in [("kf1_patriki", "9.5"), ("kf2_emp", "16.0"), ("kf3_endcard", "24.8")]:
            subprocess.check_call([FFMPEG, "-y", "-ss", ts, "-i", mp4_out, "-frames:v", "1", f"{scratch}/trailer_{tag}.png"])

        # Build punchy looping GIF teaser (< 2.8 MB, 640x360, 12fps) from live combat highlights + end card
        gif_raw = os.path.join(td, "gif_clip.mp4")
        gif_frames = []
        # 2.0s Patriki burst + 2.4s Zaryadye EMP burst + 1.1s end card (66 frames @ 12fps = 5.5s)
        for i in range(24):
            u = i / 23.0
            gif_frames.append(draw_lower_third(zoom_crop(sample_burst(burst_patriki, u), 1.05, 0.48, 0.48), "ПЕПЕЛЬНОЕ КОЛЬЦО · 3D RTS", "13 МИССИЙ В РУИНАХ МОСКВЫ  ·  RU / EN", 1.0))
        for i in range(28):
            u = i / 27.0
            gif_frames.append(draw_lower_third(zoom_crop(sample_burst(burst_city, u), 1.06, 0.44, 0.50), "EMP-ДРОНЫ · АРТУДАР · PVP 1×1", "WEBGL · WINDOWS · LINUX · MACOS", 1.0))
        for i in range(14):
            gif_frames.append(end_card)

        p_g = subprocess.Popen([
            FFMPEG, "-y", "-f", "rawvideo", "-vcodec", "rawvideo",
            "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", "12", "-i", "-",
            "-vf", "scale=640:360:flags=lanczos", "-c:v", "libx264", "-crf", "16", "-pix_fmt", "yuv420p",
            gif_raw,
        ], stdin=subprocess.PIPE)
        assert p_g.stdin is not None
        for fr in gif_frames:
            p_g.stdin.write(np.clip(fr, 0, 255).astype(np.uint8).tobytes())
        p_g.stdin.close()
        if p_g.wait() != 0:
            sys.exit("gif intermediate encode failed")

        pal = os.path.join(td, "palette.png")
        subprocess.check_call([FFMPEG, "-y", "-i", gif_raw, "-vf", "palettegen=max_colors=128:stats_mode=diff", pal])
        subprocess.check_call([FFMPEG, "-y", "-i", gif_raw, "-i", pal, "-lavfi", "paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle", "-loop", "0", gif_out])

    mp4_mb = os.path.getsize(mp4_out) / (1024 * 1024)
    gif_mb = os.path.getsize(gif_out) / (1024 * 1024)
    print(f"TRAILER_READY: {mp4_out} ({mp4_mb:.2f} MB)")
    print(f"GIF_READY:     {gif_out} ({gif_mb:.2f} MB)")
    if gif_mb > 3.0:
        # Re-compress slightly smaller if > 3.0 MB (itch.io prefers <= 3 MB GIFs)
        print("Re-optimizing GIF to stay under 2.8 MB...")
        with tempfile.TemporaryDirectory(prefix="pk_gif2_") as td2:
            pal2 = os.path.join(td2, "pal.png")
            subprocess.check_call([FFMPEG, "-y", "-i", gif_out, "-vf", "fps=10,scale=560:315:flags=lanczos,palettegen=max_colors=96:stats_mode=diff", pal2])
            tmp_g = os.path.join(td2, "out.gif")
            subprocess.check_call([FFMPEG, "-y", "-i", gif_out, "-i", pal2, "-lavfi", "fps=10,scale=560:315:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle", "-loop", "0", tmp_g])
            import shutil
            shutil.move(tmp_g, gif_out)
        print(f"GIF_OPTIMIZED: {os.path.getsize(gif_out)/(1024*1024):.2f} MB")


if __name__ == "__main__":
    main()
