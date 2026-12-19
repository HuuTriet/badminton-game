"""Generate Badminton-specific 3D models (.glb), Locker racket preview cards (.png),
BWF tournament court texture, and crisp synthesized badminton racket SFX (.wav).
"""
import json
import math
import os
import random
import struct
import wave
from typing import List, Tuple

from PIL import Image, ImageDraw

ROOT = r"D:\badminton-game"
SHUTTLE_DIR = os.path.join(ROOT, "assets", "models", "shuttle")
RACKET_DIR = os.path.join(ROOT, "assets", "models", "rackets")
TEX_DIR = os.path.join(ROOT, "assets", "textures")
MAT_DIR = os.path.join(ROOT, "assets", "materials")
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")

for d in (SHUTTLE_DIR, RACKET_DIR, TEX_DIR, MAT_DIR, SFX_DIR):
    os.makedirs(d, exist_ok=True)


class MeshBuilder:
    def __init__(self) -> None:
        self.pos: List[Tuple[float, float, float]] = []
        self.norm: List[Tuple[float, float, float]] = []
        self.uv: List[Tuple[float, float]] = []
        self.idx: List[int] = []

    def extend(self, other: "MeshBuilder") -> None:
        base = len(self.pos)
        self.pos.extend(other.pos)
        self.norm.extend(other.norm)
        self.uv.extend(other.uv)
        self.idx.extend([base + i for i in other.idx])


def _norm(v: Tuple[float, float, float]) -> Tuple[float, float, float]:
    l = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    return (v[0] / l, v[1] / l, v[2] / l) if l > 1e-8 else (0.0, 1.0, 0.0)


def make_lathe(profile: List[Tuple[float, float]], slices: int = 24, axis: str = "y") -> MeshBuilder:
    """Watertight smooth lathe along +Y or +Z (strictly CCW outward!)."""
    mb = MeshBuilder()
    n = len(profile)
    for i, (r, h) in enumerate(profile):
        v = i / max(1, n - 1)
        i0, i1 = max(0, i - 1), min(n - 1, i + 1)
        dr = profile[i1][0] - profile[i0][0]
        dh = profile[i1][1] - profile[i0][1]
        for j in range(slices + 1):
            u = j / slices
            th = u * 2.0 * math.pi
            ct, st = math.cos(th), math.sin(th)
            if axis == "y":
                x, y, z = r * ct, h, -r * st
                nm = (0.0, -1.0, 0.0) if (i == 0 and r < 1e-4) else (
                    (0.0, 1.0, 0.0) if (i == n - 1 and r < 1e-4) else _norm((dh * ct, -dr, -dh * st))
                )
            else:
                # Axis along +Z (nose at -Z for Godot look_at forward!)
                x, y, z = r * ct, r * st, h
                nm = (0.0, 0.0, -1.0) if (i == 0 and r < 1e-4) else (
                    (0.0, 0.0, 1.0) if (i == n - 1 and r < 1e-4) else _norm((dh * ct, dh * st, -dr))
                )
            mb.pos.append((x, y, z))
            mb.norm.append(nm)
            mb.uv.append((u, v))
    stride = slices + 1
    for i in range(n - 1):
        for j in range(slices):
            a = i * stride + j
            b = a + 1
            c = a + stride
            d = c + 1
            mb.idx.extend([a, b, c, b, d, c])
    return mb


def make_oval_torus(rx: float, ry: float, tube_r: float, cy: float, segs: int = 36, tube_segs: int = 12) -> MeshBuilder:
    """Isometric badminton racket head frame in XY plane centered at (0, cy, 0)."""
    mb = MeshBuilder()
    for i in range(segs + 1):
        u = i / segs
        a = u * 2.0 * math.pi
        ca, sa = math.cos(a), math.sin(a)
        # Slightly squared-off modern Yonex isometric oval top!
        cx_p = rx * ca
        cy_p = cy + ry * sa
        # Outward radial direction in XY plane
        rad_x, rad_y, _ = _norm((ca / rx, sa / ry, 0.0))
        for j in range(tube_segs + 1):
            v = j / tube_segs
            b = v * 2.0 * math.pi
            cb, sb = math.cos(b), math.sin(b)
            px = cx_p + rad_x * (tube_r * cb)
            py = cy_p + rad_y * (tube_r * cb)
            pz = tube_r * sb
            nx, ny, nz = _norm((rad_x * cb, rad_y * cb, sb))
            mb.pos.append((px, py, pz))
            mb.norm.append((nx, ny, nz))
            mb.uv.append((u, v))
    stride = tube_segs + 1
    for i in range(segs):
        for j in range(tube_segs):
            a = i * stride + j
            b = a + 1
            c = a + stride
            d = c + 1
            mb.idx.extend([a, c, b, b, c, d])
    return mb


def make_oval_disc(rx: float, ry: float, cy: float, thickness: float = 0.008, segs: int = 28) -> MeshBuilder:
    """Crisp flat string bed inside the racket frame (both front & back faces)."""
    mb = MeshBuilder()
    for side in (1.0, -1.0):
        z = side * thickness * 0.5
        center_idx = len(mb.pos)
        mb.pos.append((0.0, cy, z))
        mb.norm.append((0.0, 0.0, side))
        mb.uv.append((0.5, 0.5))
        ring_start = len(mb.pos)
        for i in range(segs + 1):
            a = (i / segs) * 2.0 * math.pi
            ca, sa = math.cos(a), math.sin(a)
            mb.pos.append((rx * ca, cy + ry * sa, z))
            mb.norm.append((0.0, 0.0, side))
            mb.uv.append((0.5 + 0.5 * ca, 0.5 - 0.5 * sa))
        for i in range(segs):
            if side > 0:
                mb.idx.extend([center_idx, ring_start + i, ring_start + i + 1])
            else:
                mb.idx.extend([center_idx, ring_start + i + 1, ring_start + i])
    return mb


def write_glb(out_path: str, parts: List[Tuple[str, MeshBuilder, Tuple[float, float, float]]]) -> None:
    bin_buf = bytearray()
    bvs, accs, meshes, mats, nodes = [], [], [], [], []
    child_ids = []

    for idx, (name, mb, col) in enumerate(parts):
        mats.append({
            "name": name,
            "pbrMetallicRoughness": {"baseColorFactor": [col[0], col[1], col[2], 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.85},
        })

        def add_bv(raw: bytes, target: int) -> int:
            while len(bin_buf) % 4 != 0:
                bin_buf.append(0)
            off = len(bin_buf)
            bin_buf.extend(raw)
            bvs.append({"buffer": 0, "byteOffset": off, "byteLength": len(raw), "target": target})
            return len(bvs) - 1

        bv_p = add_bv(b"".join(struct.pack("<3f", *p) for p in mb.pos), 34962)
        bv_n = add_bv(b"".join(struct.pack("<3f", *n) for n in mb.norm), 34962)
        bv_u = add_bv(b"".join(struct.pack("<2f", *u) for u in mb.uv), 34962)
        bv_i = add_bv(b"".join(struct.pack("<H", k) for k in mb.idx), 34963)

        xs = [p[0] for p in mb.pos]
        ys = [p[1] for p in mb.pos]
        zs = [p[2] for p in mb.pos]

        ap = len(accs)
        accs.append({"bufferView": bv_p, "componentType": 5126, "count": len(mb.pos), "type": "VEC3",
                     "min": [min(xs), min(ys), min(zs)], "max": [max(xs), max(ys), max(zs)]})
        an = len(accs)
        accs.append({"bufferView": bv_n, "componentType": 5126, "count": len(mb.norm), "type": "VEC3"})
        au = len(accs)
        accs.append({"bufferView": bv_u, "componentType": 5126, "count": len(mb.uv), "type": "VEC2"})
        ai = len(accs)
        accs.append({"bufferView": bv_i, "componentType": 5123, "count": len(mb.idx), "type": "SCALAR"})

        meshes.append({
            "name": name + "Mesh",
            "primitives": [{"attributes": {"POSITION": ap, "NORMAL": an, "TEXCOORD_0": au}, "indices": ai, "material": idx}],
        })
        nodes.append({"name": name, "mesh": idx})
        child_ids.append(len(nodes))  # root will be 0, shift +1

    root_nodes = [{"name": "Root", "children": child_ids}] + nodes
    while len(bin_buf) % 4 != 0:
        bin_buf.append(0)

    gltf = {
        "asset": {"version": "2.0", "generator": "badminton-asset-gen"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": root_nodes,
        "meshes": meshes, "materials": mats, "accessors": accs,
        "bufferViews": bvs, "buffers": [{"byteLength": len(bin_buf)}],
    }
    jb = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(jb) % 4 != 0:
        jb += b" "
    tot = 12 + 8 + len(jb) + 8 + len(bin_buf)
    out = bytearray()
    out.extend(struct.pack("<4sII", b"glTF", 2, tot))
    out.extend(struct.pack("<II", len(jb), 0x4E4F534A))
    out.extend(jb)
    out.extend(struct.pack("<II", len(bin_buf), 0x004E4942))
    out.extend(bin_buf)
    with open(out_path, "wb") as f:
        f.write(out)
    print(f"[OK] {os.path.basename(out_path)}: {len(out)//1024}KB")


# 1. Build Crisp Stylized 3D Shuttlecock (nose points along -Z so look_at points cork into flight!)
cork_prof = [
    (0.0001, -0.11),
    (0.045, -0.10),
    (0.068, -0.075),
    (0.074, -0.040),
    (0.068, -0.005),
    (0.0001, 0.00),
]
band_prof = [
    (0.0001, -0.015),
    (0.074, -0.012),
    (0.076, 0.018),
    (0.0001, 0.020),
]
skirt_prof = [
    (0.0001, 0.012),
    (0.072, 0.016),
    (0.115, 0.095),
    (0.158, 0.195),
    (0.145, 0.205),
    (0.095, 0.110),
    (0.0001, 0.045),
]
write_glb(
    os.path.join(SHUTTLE_DIR, "shuttlecock.glb"),
    [
        ("ShuttleCork", make_lathe(cork_prof, 22, axis="z"), (0.98, 0.96, 0.90)),
        ("ShuttleBand", make_lathe(band_prof, 22, axis="z"), (0.94, 0.24, 0.22)),
        ("ShuttleFeathers", make_lathe(skirt_prof, 18, axis="z"), (0.98, 0.99, 1.0)),
    ],
)

# 2. Build Crisp Stylized 3D Badminton Racket (grip at origin (0,0,0), extends upward +Y to ~0.78m!)
grip_prof = [
    (0.0001, -0.05),
    (0.028, -0.045),
    (0.025, 0.14),
    (0.020, 0.17),
    (0.0001, 0.175),
]
shaft_prof = [
    (0.0001, 0.16),
    (0.013, 0.17),
    (0.012, 0.41),
    (0.022, 0.44),
    (0.0001, 0.445),
]
frame_mesh = make_oval_torus(rx=0.148, ry=0.188, tube_r=0.020, cy=0.625, segs=36, tube_segs=12)
strings_mesh = make_oval_disc(rx=0.136, ry=0.176, cy=0.625, thickness=0.008, segs=28)

write_glb(
    os.path.join(RACKET_DIR, "racket_pro.glb"),
    [
        ("RacketGrip", make_lathe(grip_prof, 16, axis="y"), (0.14, 0.16, 0.22)),
        ("RacketShaft", make_lathe(shaft_prof, 14, axis="y"), (0.96, 0.34, 0.26)),
        ("RacketFrame", frame_mesh, (0.96, 0.34, 0.26)),
        ("RacketStrings", strings_mesh, (0.98, 0.99, 1.0)),
    ],
)


# 3. Generate Crisp Racket String Bed Texture & 4 Racket Locker Preview PNGs
def draw_string_bed_tex(path: str) -> None:
    S = 256
    img = Image.new("RGBA", (S, S), (242, 246, 252, 255))
    d = ImageDraw.Draw(img)
    grid_col = (195, 206, 222, 255)
    for k in range(0, S, 16):
        d.line([(k, 0), (k, S)], fill=grid_col, width=2)
        d.line([(0, k), (S, k)], fill=grid_col, width=2)
    # Iconic stencil emblem in center!
    d.polygon([(128, 72), (176, 128), (128, 184), (80, 128)], outline=(24, 32, 48, 220), width=7)
    img.save(path, "PNG", optimize=True)


draw_string_bed_tex(os.path.join(TEX_DIR, "racket_strings.png"))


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
    # Draw angled racket across canvas
    rimg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rimg)
    # Strings clipped cleanly inside oval head!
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
    # Thick ink + colored oval frame
    rd.ellipse([156, 36, 356, 286], outline=ink, width=28)
    rd.ellipse([162, 42, 350, 280], outline=(*frame_col, 255), width=16)
    rd.arc([162, 42, 350, 280], 210, 330, fill=(*accent_col, 255), width=14)
    # Shaft + T-joint
    rd.rectangle([244, 278, 268, 386], fill=(*frame_col, 255), outline=ink, width=6)
    # Grip
    rd.rounded_rectangle([238, 380, 274, 482], radius=10, fill=(*grip_col, 255), outline=ink, width=6)
    for y in range(394, 474, 16):
        rd.line([(240, y), (272, y + 8)], fill=(*accent_col, 220), width=4)

    rot = rimg.rotate(-32, resample=Image.Resampling.BICUBIC)
    img.alpha_composite(rot)
    img.save(path, "PNG", optimize=True)


draw_racket_preview(os.path.join(TEX_DIR, "preview_racket_solar.png"), (248, 134, 86), (178, 42, 58), (242, 74, 58), (255, 214, 56), (34, 38, 52))
draw_racket_preview(os.path.join(TEX_DIR, "preview_racket_aero.png"), (42, 146, 244), (18, 56, 132), (24, 174, 252), (248, 252, 255), (26, 36, 56))
draw_racket_preview(os.path.join(TEX_DIR, "preview_racket_phantom.png"), (22, 36, 52), (10, 18, 28), (34, 42, 56), (24, 236, 192), (16, 20, 28))
draw_racket_preview(os.path.join(TEX_DIR, "preview_racket_gold.png"), (246, 196, 62), (156, 92, 18), (246, 188, 34), (255, 244, 192), (44, 26, 18))

# 4. Crisp BWF Emerald-Teal Badminton Mat Texture + Material
def draw_badminton_mat(path: str) -> None:
    W, H = 512, 256
    img = Image.new("RGBA", (W, H), (28, 136, 108, 255))
    d = ImageDraw.Draw(img)
    # Subtle matte BWF Taraflex sport court grain & subtle horizontal sheen stripes
    for y in range(0, H, 16):
        col = (31, 142, 113, 255) if (y // 16) % 2 == 0 else (26, 132, 104, 255)
        d.rectangle([0, y, W, y + 16], fill=col)
    rng = random.Random(7)
    for _ in range(1800):
        px, py = rng.randint(0, W - 1), rng.randint(0, H - 1)
        d.point((px, py), fill=(36, 152, 122, 140))
    img.save(path, "PNG", optimize=True)


draw_badminton_mat(os.path.join(TEX_DIR, "court_badminton_green.png"))
with open(os.path.join(MAT_DIR, "mat_court_badminton.tres"), "w", encoding="utf-8") as f:
    f.write('[gd_resource type="StandardMaterial3D" load_steps=2 format=3]\n\n'
            '[ext_resource type="Texture2D" path="res://assets/textures/court_badminton_green.png" id="1_tex"]\n\n'
            '[resource]\nalbedo_texture = ExtResource("1_tex")\nroughness = 0.86\nuv1_scale = Vector3(2, 1, 1)\n')


# 5. Synthesize Crisp Badminton Racket SFX (strung ping, soft net tap, booming smash crack!)
def write_wav(path: str, samples: List[float], sr: int = 22050) -> None:
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        raw = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s))
            raw.extend(struct.pack("<h", int(v * 32767)))
        wf.writeframes(raw)


def gen_racket_sfx() -> None:
    sr = 22050
    rng = random.Random(42)

    # Clear: crisp high-tension badminton string "PING!"
    n = int(sr * 0.16)
    s_clear = []
    for i in range(n):
        t = i / sr
        env = math.exp(-t * 34.0)
        ping = math.sin(2 * math.pi * (920 + 240 * math.exp(-t * 60)) * t) * 0.55
        harm = math.sin(2 * math.pi * 1860 * t) * 0.25 * math.exp(-t * 48.0)
        snap = (rng.uniform(-1, 1)) * 0.35 * math.exp(-t * 110.0)
        s_clear.append((ping + harm + snap) * env)
    write_wav(os.path.join(SFX_DIR, "racket_clear.wav"), s_clear, sr)

    # Drop: delicate tight feather "tock"
    n = int(sr * 0.10)
    s_drop = []
    for i in range(n):
        t = i / sr
        env = math.exp(-t * 52.0)
        ping = math.sin(2 * math.pi * 720 * t) * 0.45
        snap = rng.uniform(-1, 1) * 0.22 * math.exp(-t * 140.0)
        s_drop.append((ping + snap) * env)
    write_wav(os.path.join(SFX_DIR, "racket_drop.wav"), s_drop, sr)

    # Smash: explosive badminton thunder-whip "PAW-BOOM!"
    n = int(sr * 0.24)
    s_smash = []
    for i in range(n):
        t = i / sr
        env = math.exp(-t * 20.0)
        crack = math.sin(2 * math.pi * (1280 * math.exp(-t * 25) + 210) * t) * 0.65
        punch = math.sin(2 * math.pi * 145 * t) * 0.45 * math.exp(-t * 28.0)
        noise = rng.uniform(-1, 1) * 0.55 * math.exp(-t * 65.0)
        s_smash.append((crack + punch + noise) * env)
    write_wav(os.path.join(SFX_DIR, "racket_smash.wav"), s_smash, sr)


gen_racket_sfx()
print("[ALL BADMINTON ASSETS GENERATED]")
