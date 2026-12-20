r"""Studio-Grade 44.1kHz Stereo Anime Ultimate Skill & Gameplay SFX Generator.
Generates crisp, zero-clipping, high-impact audio for:
- skill_charge_surge.wav   (dramatic time-freeze bass drop + rising anime harmonic swell)
- skill_impact_meteor.wav  (Solar Meteor volcanic thunder-smash + sub-bass boom)
- skill_impact_cyclone.wav (Aero Cyclone slicing wind vortex + electric sonic whip)
- skill_impact_mirage.wav  (Phantom Mirage ethereal blade-slice + crystal chime)
- skill_phantom_brake.wav  (Phantom Mirage mid-air time-stop brake snap)
- skill_impact_thunder.wav (Dragon Thunder lightning crack + deep seismic shockwave)
- skill_ready_chime.wav    (uplifting glowing chime when Ultimate Gauge hits 100%)
- perfect_hit.wav          (crystalline sweet-spot harmonic ping on PERFECT timing)
- jump_whoosh.wav          (crisp athletic jump air whoosh + sneaker push)
- dash_step.wav            (authentic badminton court sneaker squeak + quick burst)
- clutch_counter.wav       (hype anime parry/counter ring when returning an Ultimate!)
"""
import math
import os
import random
import struct
import wave
from typing import List, Tuple

SFX_DIR = r"D:\badminton-game\assets\audio\sfx"
SR = 44100
os.makedirs(SFX_DIR, exist_ok=True)


def biquad_bp(buf: List[float], freq: float, q: float) -> List[float]:
    w0 = 2.0 * math.pi * max(40.0, min(freq, SR * 0.45)) / SR
    alpha = math.sin(w0) / (2.0 * max(q, 0.2))
    b0 = alpha
    b2 = -alpha
    a0 = 1.0 + alpha
    a1 = -2.0 * math.cos(w0)
    a2 = 1.0 - alpha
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
    dt = 1.0 / SR
    a = dt / (rc + dt)
    out = [0.0] * len(buf)
    y = 0.0
    for i, x in enumerate(buf):
        y += a * (x - y)
        out[i] = y
    return out


def soft_sat(x: float, drive: float = 1.35) -> float:
    return math.tanh(x * drive) / math.tanh(drive)


def stereo_reverb(mono_l: List[float], mono_r: List[float], wet: float = 0.32, tail_s: float = 0.30) -> Tuple[List[float], List[float]]:
    pad = int(SR * tail_s)
    n = len(mono_l) + pad
    sl = mono_l + [0.0] * pad
    sr = mono_r + [0.0] * pad
    wl = [0.0] * n
    wr = [0.0] * n
    taps_l = [(0.017, 0.46), (0.037, 0.35), (0.068, 0.25), (0.112, 0.17), (0.175, 0.10)]
    taps_r = [(0.021, 0.45), (0.043, 0.34), (0.079, 0.24), (0.129, 0.16), (0.194, 0.09)]
    for dt_s, g in taps_l:
        d = int(dt_s * SR)
        for i in range(d, n):
            wl[i] += sl[i - d] * g
    for dt_s, g in taps_r:
        d = int(dt_s * SR)
        for i in range(d, n):
            wr[i] += sr[i - d] * g
    wl = lowpass(wl, 3600.0)
    wr = lowpass(wr, 3500.0)
    out_l = [sl[i] + wl[i] * wet for i in range(n)]
    out_r = [sr[i] + wr[i] * wet for i in range(n)]
    fo = min(n, int(SR * 0.05))
    for k in range(fo):
        u = (fo - k) / fo
        out_l[n - fo + k] *= u * u
        out_r[n - fo + k] *= u * u
    return out_l, out_r


def master_and_write(filename: str, left: List[float], right: List[float], peak_target: float = 0.88, drive: float = 1.25) -> None:
    sl = [soft_sat(x, drive) for x in lowpass(left, 13500.0)]
    sr = [soft_sat(x, drive) for x in lowpass(right, 13500.0)]
    pk = max(max((abs(x) for x in sl), default=1.0), max((abs(x) for x in sr), default=1.0))
    sc = peak_target / max(pk, 1e-6)
    raw = bytearray()
    for l, r in zip(sl, sr):
        raw.extend(struct.pack("<hh", int(max(-1.0, min(1.0, l * sc)) * 32767.0), int(max(-1.0, min(1.0, r * sc)) * 32767.0)))
    out_path = os.path.join(SFX_DIR, filename)
    with wave.open(out_path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(bytes(raw))
    print(f"  [OK] {filename:26s} dur={len(sl)/SR:.2f}s peak={peak_target:.2f}")


def gen_skill_charge_surge() -> None:
    # 1.15s anime time-freeze bass drop + shimmering stereo harmonic power-up riser!
    dur = 1.15
    n = int(SR * dur)
    rng = random.Random(701)
    l = [0.0] * n
    r = [0.0] * n
    ph_sub = 0.0
    ph_r1 = 0.0
    ph_r2 = 0.0
    ph_ch = 0.0
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    wind = biquad_bp(noise, 1400.0, 1.4)
    shimmer_n = biquad_bp(noise, 4200.0, 2.5)

    for i in range(n):
        t = i / SR
        p = t / dur
        # 1. Instant dramatic anime time-freeze sub-drop ("BWWOOOM..." at t=0..0.48s)
        f_sub = 42.0 + 135.0 * math.exp(-t * 9.5)
        ph_sub += math.tau * f_sub / SR
        sub_env = min(1.0, t / 0.012) * math.exp(-t * 3.1)
        sub = math.sin(ph_sub) * sub_env * 0.95

        # 2. Rising stereo anime power-charge synth chord (sweeps up into the strike!)
        f_r1 = 220.0 * (2.0 ** (p * 1.45))
        f_r2 = 330.0 * (2.0 ** (p * 1.45))
        ph_r1 += math.tau * f_r1 / SR
        ph_r2 += math.tau * f_r2 / SR
        rise_env = (p ** 1.35) * (1.0 - max(0.0, (p - 0.92) / 0.08))
        trem = 0.80 + 0.20 * math.sin(math.tau * (8.0 + p * 18.0) * t)
        synth_l = (math.sin(ph_r1) * 0.45 + math.sin(ph_r2 + 0.6) * 0.35) * rise_env * trem
        synth_r = (math.sin(ph_r1 + 0.5) * 0.45 + math.sin(ph_r2) * 0.35) * rise_env * trem

        # 3. Crystalline anime activation sparkle ping right at t=0.02s!
        f_ch = 1174.66 # D6
        ph_ch += math.tau * f_ch / SR
        ch_env = min(1.0, t / 0.008) * math.exp(-t * 6.5)
        chime = (math.sin(ph_ch) * 0.42 + math.sin(ph_ch * 1.5) * 0.22) * ch_env

        # 4. Sweeping air rush building into impact
        whoosh = (wind[i] * 0.45 + shimmer_n[i] * 0.30) * (0.18 + 0.82 * (p * p))

        l[i] = sub + synth_l * 0.72 + chime + whoosh * 0.75
        r[i] = sub + synth_r * 0.72 + chime + whoosh * 0.75

    l, r = stereo_reverb(l, r, wet=0.35, tail_s=0.32)
    master_and_write("skill_charge_surge.wav", l, r, peak_target=0.90, drive=1.40)


def gen_skill_impact_meteor() -> None:
    # Sunny Yuna — SOLAR METEOR: thunderous fiery racket explosion + massive sub-bass drop + flame trail roar!
    dur = 0.78
    n = int(SR * dur)
    rng = random.Random(702)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    crack = biquad_bp(noise, 2400.0, 1.1)
    flame = biquad_bp(noise, 680.0, 0.9)
    l = [0.0] * n
    r = [0.0] * n
    ph_b = 0.0
    ph_w = 0.0

    for i in range(n):
        t = i / SR
        # Massive cinematic sub-bass impact boom
        f_b = 36.0 + 185.0 * math.exp(-t * 22.0)
        ph_b += math.tau * f_b / SR
        b_env = min(1.0, t / 0.003) * math.exp(-t * 4.2)
        boom = math.sin(ph_b) * b_env * 1.15

        # Searing racket-whip harmonic snap
        f_w = 180.0 + 1420.0 * math.exp(-t * 28.0)
        ph_w += math.tau * f_w / SR
        whip = math.sin(ph_w) * math.exp(-t * 14.0) * 0.75

        # Fiery plasma roar + transient crack
        c_hit = crack[i] * math.exp(-t * 48.0) * 1.45
        f_roar = flame[i] * min(1.0, t / 0.015) * math.exp(-t * 3.6) * 0.75

        pan = math.sin(t * 26.0) * 0.14
        l[i] = boom + whip + c_hit + f_roar * (1.0 - pan)
        r[i] = boom + whip + c_hit + f_roar * (1.0 + pan)

    l, r = stereo_reverb(l, r, wet=0.38, tail_s=0.35)
    master_and_write("skill_impact_meteor.wav", l, r, peak_target=0.94, drive=1.65)


def gen_skill_impact_cyclone() -> None:
    # Striker Kai — AERO CYCLONE: razor electric wind-blade whip + swirling stereo cyclone vortex!
    dur = 0.85
    n = int(SR * dur)
    rng = random.Random(703)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    wind_hi = biquad_bp(noise, 2800.0, 2.2)
    wind_mid = biquad_bp(noise, 1100.0, 1.8)
    l = [0.0] * n
    r = [0.0] * n
    ph_b = 0.0
    ph_v = 0.0

    for i in range(n):
        t = i / SR
        f_b = 48.0 + 160.0 * math.exp(-t * 26.0)
        ph_b += math.tau * f_b / SR
        punch = math.sin(ph_b) * min(1.0, t / 0.003) * math.exp(-t * 6.0) * 0.90

        # Swirling resonant hurricane tone panning left <-> right!
        f_v = 420.0 + 540.0 * math.sin(t * 15.0) * math.exp(-t * 2.2)
        ph_v += math.tau * max(160.0, f_v) / SR
        v_env = min(1.0, t / 0.008) * math.exp(-t * 2.8)
        swirl = math.sin(ph_v) * v_env * 0.45

        pan = math.sin(t * 24.0) * 0.45
        w_sig = (wind_hi[i] * 0.85 + wind_mid[i] * 0.95) * v_env
        l[i] = punch + (swirl + w_sig) * (1.0 - pan)
        r[i] = punch + (swirl + w_sig) * (1.0 + pan)

    l, r = stereo_reverb(l, r, wet=0.36, tail_s=0.32)
    master_and_write("skill_impact_cyclone.wav", l, r, peak_target=0.92, drive=1.50)


def gen_skill_impact_mirage() -> None:
    # Phantom Hana — PHANTOM MIRAGE: ghostly razor slice + neon crystalline chime chord + subtle sub!
    dur = 0.78
    n = int(SR * dur)
    rng = random.Random(704)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    slice_n = biquad_bp(noise, 4600.0, 2.0)
    l = [0.0] * n
    r = [0.0] * n
    ph_b = 0.0

    for i in range(n):
        t = i / SR
        f_b = 52.0 + 120.0 * math.exp(-t * 30.0)
        ph_b += math.tau * f_b / SR
        sub = math.sin(ph_b) * min(1.0, t / 0.003) * math.exp(-t * 6.8) * 0.78

        # Ethereal minor-9th crystal anime slash harmonics
        env_c = min(1.0, t / 0.005) * math.exp(-t * 3.8)
        c_l = (math.sin(math.tau * 880.0 * t) * 0.35 + math.sin(math.tau * 1318.5 * t) * 0.28 + math.sin(math.tau * 1975.5 * t) * 0.20) * env_c
        c_r = (math.sin(math.tau * 883.0 * t) * 0.35 + math.sin(math.tau * 1314.0 * t) * 0.28 + math.sin(math.tau * 1982.0 * t) * 0.20) * env_c
        blade = slice_n[i] * math.exp(-t * 22.0) * 1.15

        l[i] = sub + c_l + blade
        r[i] = sub + c_r + blade

    l, r = stereo_reverb(l, r, wet=0.42, tail_s=0.38)
    master_and_write("skill_impact_mirage.wav", l, r, peak_target=0.90, drive=1.35)


def gen_skill_phantom_brake() -> None:
    # Mid-air time-stop brake snap ("ZWOOP-TICK!") when Phantom Mirage stalls behind the net!
    dur = 0.36
    n = int(SR * dur)
    l = [0.0] * n
    r = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = 1600.0 * math.exp(-t * 16.0) + 180.0
        ph += math.tau * f / SR
        env = min(1.0, t / 0.004) * math.exp(-t * 11.0)
        ping = math.sin(math.tau * 1760.0 * t) * math.exp(-t * 24.0) * 0.55
        s = math.sin(ph) * env * 0.85 + ping
        l[i] = s
        r[i] = s
    l, r = stereo_reverb(l, r, wet=0.30, tail_s=0.22)
    master_and_write("skill_phantom_brake.wav", l, r, peak_target=0.86, drive=1.30)


def gen_skill_impact_thunder() -> None:
    # Iron Ren — DRAGON THUNDER: blistering lightning crack + crackling electric arcs + seismic bass!
    dur = 0.88
    n = int(SR * dur)
    rng = random.Random(705)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    snap_hi = biquad_bp(noise, 3800.0, 1.0)
    rumble = lowpass(noise, 260.0)
    l = [0.0] * n
    r = [0.0] * n
    ph_b = 0.0

    for i in range(n):
        t = i / SR
        f_b = 34.0 + 210.0 * math.exp(-t * 20.0)
        ph_b += math.tau * f_b / SR
        sub = math.sin(ph_b) * min(1.0, t / 0.002) * math.exp(-t * 3.6) * 1.25

        # Electric lightning crackle bursts
        bolt = snap_hi[i] * (math.exp(-t * 42.0) * 1.55 + (0.65 if (0.06 < t < 0.14 or 0.19 < t < 0.24) else 0.15) * math.exp(-t * 5.2))
        th = rumble[i] * min(1.0, t / 0.012) * math.exp(-t * 3.0) * 1.15
        l[i] = sub + bolt * 0.95 + th
        r[i] = sub + bolt * 1.05 + th

    l, r = stereo_reverb(l, r, wet=0.40, tail_s=0.38)
    master_and_write("skill_impact_thunder.wav", l, r, peak_target=0.94, drive=1.70)


def gen_skill_ready_chime() -> None:
    # Bright 2-note heroic anime power-full chime (A5 -> E6)!
    dur = 0.42
    n = int(SR * dur)
    l = [0.0] * n
    r = [0.0] * n
    for i in range(n):
        t = i / SR
        s1 = math.sin(math.tau * 880.0 * t) * min(1.0, t / 0.005) * math.exp(-t * 10.0) * 0.55
        t2 = t - 0.075
        s2 = 0.0
        if t2 > 0.0:
            s2 = (math.sin(math.tau * 1318.5 * t2) * 0.65 + math.sin(math.tau * 2637.0 * t2) * 0.25) * min(1.0, t2 / 0.005) * math.exp(-t2 * 8.0)
        l[i] = s1 + s2
        r[i] = s1 + s2
    l, r = stereo_reverb(l, r, wet=0.30, tail_s=0.25)
    master_and_write("skill_ready_chime.wav", l, r, peak_target=0.80, drive=1.15)


def gen_perfect_hit() -> None:
    # Crisp bright harmonic sweet-spot sparkle layered onto PERFECT timing shots!
    dur = 0.24
    n = int(SR * dur)
    l = [0.0] * n
    r = [0.0] * n
    for i in range(n):
        t = i / SR
        env = min(1.0, t / 0.003) * math.exp(-t * 18.0)
        s = (math.sin(math.tau * 1568.0 * t) * 0.55 + math.sin(math.tau * 2349.3 * t) * 0.35) * env
        l[i] = s
        r[i] = s
    l, r = stereo_reverb(l, r, wet=0.22, tail_s=0.14)
    master_and_write("perfect_hit.wav", l, r, peak_target=0.72, drive=1.10)


def gen_jump_whoosh() -> None:
    # Clean athletic jump air whoosh + soft rubber push (replaces misused racket tap!)
    dur = 0.22
    n = int(SR * dur)
    rng = random.Random(706)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    air = biquad_bp(noise, 920.0, 1.2)
    l = [0.0] * n
    r = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        p = t / dur
        f = 150.0 + 260.0 * p
        ph += math.tau * f / SR
        env = math.sin(p * math.pi)
        s = air[i] * env * 0.72 + math.sin(ph) * math.exp(-t * 18.0) * 0.32
        l[i] = s
        r[i] = s
    master_and_write("jump_whoosh.wav", l, r, peak_target=0.68, drive=1.10)


def gen_dash_step() -> None:
    # Authentic crisp badminton court sneaker squeak + fast air dash burst!
    dur = 0.19
    n = int(SR * dur)
    rng = random.Random(707)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    air = biquad_bp(noise, 1450.0, 1.4)
    l = [0.0] * n
    r = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        p = t / dur
        # Short crisp court-shoe chirp around 2.4kHz-3.0kHz in first 65ms
        f_sq = 2450.0 + 620.0 * math.sin(t * 95.0)
        ph += math.tau * f_sq / SR
        sq_env = min(1.0, t / 0.005) * math.exp(-t * 34.0)
        squeak = math.sin(ph) * sq_env * 0.36
        whoosh = air[i] * math.sin(p * math.pi) * 0.80
        l[i] = squeak + whoosh
        r[i] = squeak + whoosh
    master_and_write("dash_step.wav", l, r, peak_target=0.74, drive=1.15)


def gen_clutch_counter() -> None:
    # Hype anime parry / counter ring when returning an enemy Ultimate!
    dur = 0.42
    n = int(SR * dur)
    l = [0.0] * n
    r = [0.0] * n
    for i in range(n):
        t = i / SR
        env = min(1.0, t / 0.003) * math.exp(-t * 7.5)
        s = (
            math.sin(math.tau * 784.0 * t) * 0.45
            + math.sin(math.tau * 1174.6 * t) * 0.40
            + math.sin(math.tau * 2349.3 * t) * 0.30
        ) * env
        l[i] = s
        r[i] = s
    l, r = stereo_reverb(l, r, wet=0.35, tail_s=0.25)
    master_and_write("clutch_counter.wav", l, r, peak_target=0.86, drive=1.25)


if __name__ == "__main__":
    print("[SkillAudio] Synthesizing studio-grade 44.1kHz stereo Skill & Gameplay SFX:")
    gen_skill_charge_surge()
    gen_skill_impact_meteor()
    gen_skill_impact_cyclone()
    gen_skill_impact_mirage()
    gen_skill_phantom_brake()
    gen_skill_impact_thunder()
    gen_skill_ready_chime()
    gen_perfect_hit()
    gen_jump_whoosh()
    gen_dash_step()
    gen_clutch_counter()
    print("[SkillAudio] ALL 11 SFX GENERATED SUCCESSFULLY!")
