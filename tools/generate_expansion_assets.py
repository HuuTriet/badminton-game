r"""Generate Expansion Assets for Badminton Mobile AAA Edition:
- 6 New Heroes: faces (normal + action), jerseys (#07, #19, #23, #08, #99, #01)
- 4 New Rackets: preview PNG cards
- 2 New Championship Arenas: Kyoto Sakura Shrine & Cyber Sky Dome court textures + .tres materials
- 9 New Studio 44.1kHz Stereo SFX: 6 Hero Elemental Skills + Plasma Flip + Emote Pop + Online Join
"""
import math
import os
import random
import struct
import wave
from typing import List, Tuple
from PIL import Image, ImageDraw, ImageFont

ROOT = r"D:\badminton-game"
TEX_DIR = os.path.join(ROOT, "assets", "textures")
MAT_DIR = os.path.join(ROOT, "assets", "materials")
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
FONT_PATH = os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-ExtraBold.ttf")
SR = 44100


# ===================== 1. FACES & JERSEYS FOR 6 NEW HEROES =====================
def draw_chibi_face(path: str, skin: Tuple[int, int, int], eye_col: Tuple[int, int, int], brow_col: Tuple[int, int, int], action: bool, sharp_brows: bool = False) -> None:
    S = 512
    img = Image.new("RGBA", (S, S), (*skin, 255))
    d = ImageDraw.Draw(img)
    ink = (26, 28, 38, 255)
    blush = (242, 152, 168, 210)

    # Eyebrows (exact UV match to face_yuna.png!)
    for side in (-1, 1):
        cx = 256 + side * 88
        if action or sharp_brows:
            y_in = 222 if action else 218
            y_out = 204 if action else 210
            d.line([(cx - side * 26, y_in), (cx + side * 24, y_out)], fill=(*brow_col, 255), width=12)
        else:
            d.arc([cx - 28, 206, cx + 28, 232], 195, 345, fill=(*brow_col, 255), width=11)

    # Expressive Anime Eyes
    for side in (-1, 1):
        cx, cy = 256 + side * 88, 266
        r_out = 36
        d.ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=ink)
        # Colored iris
        d.ellipse([cx - 24, cy - 10, cx + 24, cy + 32], fill=(*eye_col, 255))
        # Upper bright anime highlight + lower tiny sparkle
        d.ellipse([cx - 20, cy - 26, cx + 2, cy - 4], fill=(255, 255, 255, 255))
        d.ellipse([cx + 6, cy + 12, cx + 18, cy + 24], fill=(255, 255, 255, 230))
        # Rosy anime blush
        bx = 256 + side * 124
        d.ellipse([bx - 34, 306, bx + 34, 336], fill=blush)

    # Cute nose dot
    d.ellipse([251, 294, 261, 304], fill=(max(0, skin[0] - 46), max(0, skin[1] - 46), max(0, skin[2] - 40), 255))

    # Mouth (cheerful smile normal / determined shout action!)
    if action:
        d.chord([214, 326, 298, 386], 0, 180, fill=(215, 76, 94, 255), outline=ink, width=7)
        d.rectangle([226, 354, 286, 365], fill=(255, 255, 255, 255))
    else:
        d.chord([222, 332, 290, 382], 0, 180, fill=(235, 114, 130, 255), outline=ink, width=7)

    img.save(path, "PNG", optimize=True)


def draw_jersey(path: str, main_col: Tuple[int, int, int], stripe_col: Tuple[int, int, int], trim_col: Tuple[int, int, int], number_str: str) -> None:
    S = 512
    img = Image.new("RGBA", (S, S), (250, 248, 240, 255))
    d = ImageDraw.Draw(img)
    ink = (22, 26, 36, 255)

    # Exact UV layout matching jersey_yuna.png (front panel left, side gold/accent stripe, back panel right!)
    d.rectangle([0, 64, 512, 476], fill=(*stripe_col, 255))
    d.rectangle([32, 64, 224, 476], fill=(*main_col, 255), outline=ink, width=5)
    d.rectangle([288, 64, 480, 476], fill=(*main_col, 255), outline=ink, width=5)
    # Collar V-neck on front panel
    d.polygon([(88, 62), (168, 62), (128, 126)], fill=(*trim_col, 255), outline=ink)
    # Crisp horizontal accent stripe near waist
    d.rectangle([35, 428, 221, 452], fill=(*stripe_col, 255))
    d.rectangle([291, 428, 477, 452], fill=(*stripe_col, 255))

    font_front = ImageFont.truetype(FONT_PATH, 96) if os.path.exists(FONT_PATH) else ImageFont.load_default()
    font_back = ImageFont.truetype(FONT_PATH, 118) if os.path.exists(FONT_PATH) else ImageFont.load_default()

    # Draw bold outlined jersey numbers (front & back!)
    for cx, cy, fnt in [(128, 286, font_front), (384, 268, font_back)]:
        bbox = d.textbbox((0, 0), number_str, font=fnt)
        tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
        tx, ty = cx - tw // 2, cy - th // 2
        for ox in range(-6, 7, 2):
            for oy in range(-6, 7, 2):
                d.text((tx + ox, ty + oy), number_str, font=fnt, fill=ink)
        d.text((tx, ty), number_str, font=fnt, fill=(255, 255, 255, 255))

    img.save(path, "PNG", optimize=True)


NEW_HEROES = [
    ("yuki",   (252, 232, 220), (74, 206, 255),  (90, 152, 210),  (32, 166, 238), (220, 248, 255), (240, 252, 255), "07", False),
    ("raiden", (248, 224, 204), (255, 212, 42),  (42, 62, 118),   (28, 44, 96),   (255, 218, 42),  (66, 224, 255),  "19", True),
    ("mei",    (254, 235, 225), (246, 112, 166), (186, 86, 128),  (242, 114, 162),(255, 232, 240), (255, 246, 250), "23", False),
    ("jin",    (244, 220, 200), (48, 238, 128),  (32, 62, 48),    (24, 42, 36),   (44, 234, 122),  (210, 255, 225), "08", True),
    ("sora",   (248, 230, 222), (178, 108, 255), (96, 62, 158),   (66, 36, 138),  (255, 204, 72),  (230, 212, 255), "99", False),
    ("kuro",   (246, 222, 204), (255, 168, 36),  (42, 24, 28),    (30, 22, 34),   (250, 188, 34),  (255, 76, 52),   "01", True),
]

for key, skin, eye, brow, j_main, j_stripe, j_trim, num, sharp in NEW_HEROES:
    draw_chibi_face(os.path.join(TEX_DIR, f"face_{key}.png"), skin, eye, brow, False, sharp)
    draw_chibi_face(os.path.join(TEX_DIR, f"face_{key}_action.png"), skin, eye, brow, True, True)
    draw_jersey(os.path.join(TEX_DIR, f"jersey_{key}.png"), j_main, j_stripe, j_trim, num)
    print(f"  [HERO TEX] {key} (#{num})")


# ===================== 2. 4 NEW RACKET PREVIEW CARDS =====================
def draw_racket_preview(path: str, bg_top, bg_bot, frame_col, accent_col, grip_col) -> None:
    S = 512
    img = Image.new("RGBA", (S, S), (*bg_top, 255))
    d = ImageDraw.Draw(img)
    for y in range(S):
        t = y / S
        r = int(bg_top[0] * (1 - t) + bg_bot[0] * t)
        g = int(bg_top[1] * (1 - t) + bg_bot[1] * t)
        b = int(bg_top[2] * (1 - t) + bg_bot[2] * t)
        d.line([(0, y), (S, y)], fill=(r, g, b, 255))

    ink = (18, 20, 28, 255)
    rimg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rimg)
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse([166, 46, 346, 276], fill=255)
    grid_layer = Image.new("RGBA", (S, S), (246, 250, 255, 240))
    gd = ImageDraw.Draw(grid_layer)
    for x in range(178, 340, 16):
        gd.line([(x, 46), (x, 276)], fill=(182, 194, 212, 220), width=3)
    for y in range(54, 274, 16):
        gd.line([(166, y), (346, y)], fill=(182, 194, 212, 220), width=3)
    gd.polygon([(256, 118), (294, 162), (256, 206), (218, 162)], outline=(*frame_col, 240), width=10)
    rimg.paste(grid_layer, (0, 0), mask)
    rd.ellipse([156, 36, 356, 286], outline=ink, width=28)
    rd.ellipse([162, 42, 350, 280], outline=(*frame_col, 255), width=16)
    rd.arc([162, 42, 350, 280], 210, 330, fill=(*accent_col, 255), width=14)
    rd.rectangle([244, 278, 268, 386], fill=(*frame_col, 255), outline=ink, width=6)
    rd.rounded_rectangle([238, 380, 274, 482], radius=10, fill=(*grip_col, 255), outline=ink, width=6)
    for y in range(394, 474, 16):
        rd.line([(240, y), (272, y + 8)], fill=(*accent_col, 220), width=4)

    rot = rimg.rotate(-32, resample=Image.Resampling.BICUBIC)
    img.alpha_composite(rot)
    img.save(path, "PNG", optimize=True)


draw_racket_preview(os.path.join(TEX_DIR, "preview_racket_glacier.png"), (126, 228, 255), (28, 92, 168), (82, 224, 255), (240, 252, 255), (24, 46, 78))
draw_racket_preview(os.path.join(TEX_DIR, "preview_racket_plasma.png"), (48, 72, 186), (14, 20, 62), (255, 220, 44), (66, 234, 255), (20, 28, 52))
draw_racket_preview(os.path.join(TEX_DIR, "preview_racket_sakura.png"), (255, 168, 206), (168, 48, 102), (248, 114, 168), (255, 240, 246), (52, 24, 42))
draw_racket_preview(os.path.join(TEX_DIR, "preview_racket_phoenix.png"), (252, 92, 34), (96, 14, 24), (252, 194, 34), (255, 88, 36), (26, 16, 22))
print("  [OK] 4 New Racket Preview PNGs")


# ===================== 3. 2 NEW ARENA COURT TEXTURES & MATERIALS =====================
def draw_sakura_court(path: str) -> None:
    W, H = 512, 256
    img = Image.new("RGBA", (W, H), (176, 112, 82, 255))
    d = ImageDraw.Draw(img)
    for y in range(0, H, 16):
        col = (184, 118, 86, 255) if (y // 16) % 2 == 0 else (168, 104, 74, 255)
        d.rectangle([0, y, W, y + 16], fill=col)
    rng = random.Random(23)
    for _ in range(180):
        px, py = rng.randint(0, W - 1), rng.randint(0, H - 1)
        d.ellipse([px, py, px + 5, py + 3], fill=(255, 198, 220, 150))
    img.save(path, "PNG", optimize=True)


def draw_cyber_court(path: str) -> None:
    W, H = 512, 256
    img = Image.new("RGBA", (W, H), (14, 26, 56, 255))
    d = ImageDraw.Draw(img)
    for x in range(0, W, 32):
        d.line([(x, 0), (x, H)], fill=(28, 76, 134, 160), width=2)
    for y in range(0, H, 32):
        d.line([(0, y), (W, y)], fill=(28, 76, 134, 160), width=2)
    img.save(path, "PNG", optimize=True)


draw_sakura_court(os.path.join(TEX_DIR, "court_kyoto_sakura.png"))
draw_cyber_court(os.path.join(TEX_DIR, "court_cyber_dome.png"))

with open(os.path.join(MAT_DIR, "mat_court_sakura.tres"), "w", encoding="utf-8") as f:
    f.write('[gd_resource type="StandardMaterial3D" load_steps=2 format=3]\n\n'
            '[ext_resource type="Texture2D" path="res://assets/textures/court_kyoto_sakura.png" id="1_tex"]\n\n'
            '[resource]\nalbedo_texture = ExtResource("1_tex")\nroughness = 0.56\nuv1_scale = Vector3(3, 5, 1)\n')

with open(os.path.join(MAT_DIR, "mat_court_cyber.tres"), "w", encoding="utf-8") as f:
    f.write('[gd_resource type="StandardMaterial3D" load_steps=2 format=3]\n\n'
            '[ext_resource type="Texture2D" path="res://assets/textures/court_cyber_dome.png" id="1_tex"]\n\n'
            '[resource]\nalbedo_texture = ExtResource("1_tex")\nroughness = 0.28\nmetallic = 0.18\nuv1_scale = Vector3(3, 5, 1)\n')
print("  [OK] 2 New Court Textures & Materials")


# ===================== 4. 9 NEW STUDIO 44.1kHz STEREO SFX =====================
def biquad_bp(buf: List[float], freq: float, q: float) -> List[float]:
    w0 = 2.0 * math.pi * max(40.0, min(freq, SR * 0.45)) / SR
    alpha = math.sin(w0) / (2.0 * max(q, 0.2))
    b0, b2 = alpha, -alpha
    a0, a1, a2 = 1.0 + alpha, -2.0 * math.cos(w0), 1.0 - alpha
    b0 /= a0; b2 /= a0; a1 /= a0; a2 /= a0
    out = [0.0] * len(buf)
    x1 = x2 = y1 = y2 = 0.0
    for i, x0 in enumerate(buf):
        y0 = b0 * x0 + b2 * x2 - a1 * y1 - a2 * y2
        out[i] = y0
        x2, x1 = x1, x0
        y2, y1 = y1, y0
    return out


def lowpass(buf: List[float], cutoff: float) -> List[float]:
    rc = 1.0 / (2.0 * math.pi * max(60.0, cutoff))
    a = (1.0 / SR) / (rc + (1.0 / SR))
    out = [0.0] * len(buf)
    y = 0.0
    for i, x in enumerate(buf):
        y += a * (x - y)
        out[i] = y
    return out


def stereo_rev(ml: List[float], mr: List[float], wet: float = 0.34, tail_s: float = 0.30) -> Tuple[List[float], List[float]]:
    pad = int(SR * tail_s)
    n = len(ml) + pad
    sl, sr = ml + [0.0] * pad, mr + [0.0] * pad
    wl, wr = [0.0] * n, [0.0] * n
    for dt_s, g in [(0.018, 0.45), (0.041, 0.33), (0.075, 0.22), (0.128, 0.14)]:
        d = int(dt_s * SR)
        for i in range(d, n):
            wl[i] += sl[i - d] * g
    for dt_s, g in [(0.023, 0.44), (0.049, 0.32), (0.086, 0.21), (0.144, 0.13)]:
        d = int(dt_s * SR)
        for i in range(d, n):
            wr[i] += sr[i - d] * g
    wl, wr = lowpass(wl, 3800.0), lowpass(wr, 3700.0)
    ol = [sl[i] + wl[i] * wet for i in range(n)]
    or_ = [sr[i] + wr[i] * wet for i in range(n)]
    fo = min(n, int(SR * 0.045))
    for k in range(fo):
        u = (fo - k) / fo
        ol[n - fo + k] *= u * u
        or_[n - fo + k] *= u * u
    return ol, or_


def write_sfx(fname: str, l: List[float], r: List[float], peak: float = 0.90, drive: float = 1.40) -> None:
    sl = [math.tanh(x * drive) / math.tanh(drive) for x in lowpass(l, 13800.0)]
    sr = [math.tanh(x * drive) / math.tanh(drive) for x in lowpass(r, 13800.0)]
    pk = max(max((abs(x) for x in sl), default=1.0), max((abs(x) for x in sr), default=1.0))
    sc = peak / max(pk, 1e-6)
    raw = bytearray()
    for a, b in zip(sl, sr):
        raw.extend(struct.pack("<hh", int(max(-1.0, min(1.0, a * sc)) * 32767.0), int(max(-1.0, min(1.0, b * sc)) * 32767.0)))
    with wave.open(os.path.join(SFX_DIR, fname), "wb") as wf:
        wf.setnchannels(2); wf.setsampwidth(2); wf.setframerate(SR); wf.writeframes(bytes(raw))
    print(f"  [SFX] {fname:28s} dur={len(sl)/SR:.2f}s")


def gen_sfx_pack() -> None:
    rng = random.Random(901)

    # 1. Glacier Freeze: crystalline glass shatter + deep frost chime!
    n = int(SR * 0.85)
    nz = [rng.uniform(-1, 1) for _ in range(n)]
    shatter = biquad_bp(nz, 5200.0, 2.2)
    l, r = [0.0] * n, [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += math.tau * (44.0 + 130.0 * math.exp(-t * 24.0)) / SR
        sub = math.sin(ph) * math.exp(-t * 5.2) * 0.85
        ice = (math.sin(math.tau * 2093.0 * t) * 0.36 + math.sin(math.tau * 2793.8 * t) * 0.28 + math.sin(math.tau * 3520.0 * t) * 0.22) * math.exp(-t * 4.5)
        cr = shatter[i] * (math.exp(-t * 20.0) + 0.45 * math.exp(-abs(t - 0.09) * 45.0)) * 1.15
        l[i] = sub + ice + cr * 0.95
        r[i] = sub + ice * 0.96 + cr * 1.05
    l, r = stereo_rev(l, r, 0.40, 0.34)
    write_sfx("skill_impact_glacier.wav", l, r, 0.92, 1.45)

    # 2. Plasma Zigzag + Mid-flight polarity snap!
    n = int(SR * 0.80)
    nz = [rng.uniform(-1, 1) for _ in range(n)]
    zap = biquad_bp(nz, 3400.0, 1.6)
    l, r = [0.0] * n, [0.0] * n
    ph1 = ph2 = 0.0
    for i in range(n):
        t = i / SR
        ph1 += math.tau * (42.0 + 170.0 * math.exp(-t * 25.0)) / SR
        ph2 += math.tau * (620.0 + 980.0 * math.sin(t * 75.0)) / SR
        s = math.sin(ph1) * math.exp(-t * 5.0) * 0.95 + math.sin(ph2) * math.exp(-t * 7.5) * 0.42 + zap[i] * math.exp(-t * 18.0) * 1.1
        l[i], r[i] = s * (1.0 + 0.25 * math.sin(t * 40.0)), s * (1.0 - 0.25 * math.sin(t * 40.0))
    l, r = stereo_rev(l, r, 0.35, 0.28)
    write_sfx("skill_impact_plasma.wav", l, r, 0.93, 1.55)

    n = int(SR * 0.32)
    nz = [rng.uniform(-1, 1) for _ in range(n)]
    z2 = biquad_bp(nz, 4400.0, 1.8)
    l, r = [0.0] * n, [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += math.tau * (420.0 + 2100.0 * math.exp(-t * 22.0)) / SR
        s = math.sin(ph) * math.exp(-t * 14.0) * 0.85 + z2[i] * math.exp(-t * 28.0) * 0.95
        l[i], r[i] = s, s
    l, r = stereo_rev(l, r, 0.26, 0.16)
    write_sfx("skill_plasma_flip.wav", l, r, 0.88, 1.45)

    # 3. Sakura Tempest: silky pentatonic wind chime cascade + airy gale!
    n = int(SR * 0.88)
    nz = [rng.uniform(-1, 1) for _ in range(n)]
    gale = biquad_bp(nz, 1800.0, 1.5)
    l, r = [0.0] * n, [0.0] * n
    notes = [587.33, 659.25, 880.0, 1174.66, 1318.51]
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += math.tau * (56.0 + 115.0 * math.exp(-t * 24.0)) / SR
        sub = math.sin(ph) * math.exp(-t * 5.8) * 0.72
        ch = 0.0
        for idx, fq in enumerate(notes):
            tk = t - idx * 0.045
            if tk > 0:
                ch += math.sin(math.tau * fq * tk) * math.exp(-tk * 6.5) * 0.24
        w = gale[i] * min(1.0, t / 0.02) * math.exp(-t * 3.0) * 0.78
        l[i] = sub + ch + w * 0.95
        r[i] = sub + ch * 1.05 + w * 1.05
    l, r = stereo_rev(l, r, 0.42, 0.36)
    write_sfx("skill_impact_sakura.wav", l, r, 0.90, 1.30)

    # 4. Venom Cobra: razor metallic hiss-laser whip!
    n = int(SR * 0.72)
    nz = [rng.uniform(-1, 1) for _ in range(n)]
    hiss = biquad_bp(nz, 5600.0, 2.4)
    l, r = [0.0] * n, [0.0] * n
    ph1 = ph2 = 0.0
    for i in range(n):
        t = i / SR
        ph1 += math.tau * (46.0 + 190.0 * math.exp(-t * 32.0)) / SR
        ph2 += math.tau * (1850.0 * math.exp(-t * 14.0) + 280.0) / SR
        s = math.sin(ph1) * math.exp(-t * 7.0) * 0.92 + math.sin(ph2) * math.exp(-t * 11.0) * 0.65 + hiss[i] * math.exp(-t * 8.0) * 1.05
        l[i], r[i] = s, s
    l, r = stereo_rev(l, r, 0.30, 0.26)
    write_sfx("skill_impact_viper.wav", l, r, 0.92, 1.55)

    # 5. Gravity Nova: deep cosmic black-hole bass implosion + shimmering synth!
    n = int(SR * 0.95)
    nz = [rng.uniform(-1, 1) for _ in range(n)]
    dark = lowpass(nz, 380.0)
    l, r = [0.0] * n, [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += math.tau * (32.0 + 160.0 * math.exp(-t * 10.0)) / SR
        sub = math.sin(ph) * min(1.0, t / 0.01) * math.exp(-t * 2.8) * 1.18
        pad_s = (math.sin(math.tau * 220.0 * t) * 0.30 + math.sin(math.tau * 329.6 * t) * 0.25 + math.sin(math.tau * 415.3 * t) * 0.20) * math.exp(-t * 3.2)
        l[i] = sub + pad_s + dark[i] * math.exp(-t * 3.5) * 0.72
        r[i] = sub + pad_s * 0.94 + dark[i] * math.exp(-t * 3.5) * 0.72
    l, r = stereo_rev(l, r, 0.44, 0.40)
    write_sfx("skill_impact_nova.wav", l, r, 0.94, 1.60)

    # 6. Imperial Phoenix: majestic fiery roar + brass-like golden chord + seismic boom!
    n = int(SR * 0.98)
    nz = [rng.uniform(-1, 1) for _ in range(n)]
    fire = biquad_bp(nz, 1100.0, 0.9)
    l, r = [0.0] * n, [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += math.tau * (36.0 + 210.0 * math.exp(-t * 18.0)) / SR
        sub = math.sin(ph) * min(1.0, t / 0.003) * math.exp(-t * 3.4) * 1.20
        chord = (math.sin(math.tau * 440.0 * t) * 0.32 + math.sin(math.tau * 659.25 * t) * 0.28 + math.sin(math.tau * 880.0 * t) * 0.24) * math.exp(-t * 3.5)
        roar = fire[i] * min(1.0, t / 0.012) * math.exp(-t * 2.9) * 0.92
        l[i], r[i] = sub + chord + roar, sub + chord + roar
    l, r = stereo_rev(l, r, 0.42, 0.38)
    write_sfx("skill_impact_phoenix.wav", l, r, 0.95, 1.70)

    # 7. Emote Pop + Online Join Chime
    n = int(SR * 0.18)
    l, r = [0.0] * n, [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += math.tau * (420.0 + 480.0 * (t / 0.18)) / SR
        s = math.sin(ph) * math.exp(-t * 18.0) * 0.75
        l[i], r[i] = s, s
    write_sfx("emote_pop.wav", l, r, 0.72, 1.10)

    n = int(SR * 0.40)
    l, r = [0.0] * n, [0.0] * n
    for i in range(n):
        t = i / SR
        s = math.sin(math.tau * 587.33 * t) * math.exp(-t * 12.0) * 0.45
        if t > 0.09:
            t2 = t - 0.09
            s += math.sin(math.tau * 880.0 * t2) * math.exp(-t2 * 9.0) * 0.55
        if t > 0.18:
            t3 = t - 0.18
            s += math.sin(math.tau * 1174.66 * t3) * math.exp(-t3 * 7.5) * 0.62
        l[i], r[i] = s, s
    l, r = stereo_rev(l, r, 0.28, 0.20)
    write_sfx("online_join.wav", l, r, 0.80, 1.15)


gen_sfx_pack()
print("[EXPANSION ASSETS COMPLETE]")
