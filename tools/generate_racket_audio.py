r"""Clean, Zero-Distortion 44.1kHz Stereo Acoustic Badminton Racket SFX Generator.
Transparent mastering (zero overdrive fuzz!), crisp taut 28-30lb braided string bed,
woody cork snap, clean warm sub-body for Jump Smash, and natural hall reflections.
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


def rms_db(buf: List[float], limit: int = 0) -> float:
    sl = buf[:limit] if limit > 0 else buf
    r = math.sqrt(sum(x * x for x in sl) / max(1, len(sl)))
    return 20.0 * math.log10(max(r, 1e-6))


def biquad_bp(buf: List[float], freq: float, q: float) -> List[float]:
    w0 = 2.0 * math.pi * min(freq, SR * 0.45) / SR
    alpha = math.sin(w0) / (2.0 * q)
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
    rc = 1.0 / (2.0 * math.pi * cutoff)
    dt = 1.0 / SR
    a = dt / (rc + dt)
    out = [0.0] * len(buf)
    y = 0.0
    for i, x in enumerate(buf):
        y += a * (x - y)
        out[i] = y
    return out


def clean_master_stereo(left: List[float], right: List[float], peak_target: float = 0.78) -> Tuple[List[float], List[float]]:
    """Transparent clean mastering: gentle high-shelf smooth + clean peak normalization (ZERO distortion!)."""
    sl = lowpass(left, 10500.0)
    sr = lowpass(right, 10500.0)
    pk = max(max((abs(x) for x in sl), default=1.0), max((abs(x) for x in sr), default=1.0))
    sc = peak_target / max(pk, 1e-6)
    out_l = [x * sc for x in sl]
    out_r = [x * sc for x in sr]
    return out_l, out_r


def write_stereo_wav(path: str, left: List[float], right: List[float]) -> None:
    raw = bytearray()
    for l, r in zip(left, right):
        raw.extend(struct.pack("<hh", int(max(-1.0, min(1.0, l)) * 32767.0), int(max(-1.0, min(1.0, r)) * 32767.0)))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(bytes(raw))
    n120 = min(len(left), int(SR * 0.12))
    print(f"  [CLEAN WAV] {os.path.basename(path):24s} peak={max(abs(x) for x in left):.2f} rms_120ms={rms_db(left, n120):5.1f}dB")


def karplus_strong_bed(n: int, freq: float, decay: float, brighten: float, seed: int) -> List[float]:
    rng = random.Random(seed)
    delay = max(8, int(round(SR / freq)))
    ring = [rng.uniform(-1.0, 1.0) for _ in range(delay)]
    for k in range(delay):
        ring[k] = 0.50 * ring[k] + 0.50 * ring[(k - 1) % delay]
    out = [0.0] * n
    idx = 0
    for i in range(n):
        cur = ring[idx]
        nxt = ring[(idx + 1) % delay]
        out[i] = cur
        ring[idx] = (brighten * cur + (1.0 - brighten) * nxt) * decay
        idx = (idx + 1) % delay
    return out


def apply_gym_hall_stereo(mono: List[float], wet: float = 0.30, tail_sec: float = 0.24) -> Tuple[List[float], List[float]]:
    pad = int(SR * tail_sec)
    n = len(mono) + pad
    src = mono + [0.0] * pad
    wet_l = [0.0] * n
    wet_r = [0.0] * n
    taps_l = [(0.014, 0.48), (0.029, 0.36), (0.052, 0.26), (0.088, 0.18), (0.138, 0.11)]
    taps_r = [(0.018, 0.46), (0.036, 0.35), (0.061, 0.25), (0.102, 0.17), (0.156, 0.10)]
    for dt_s, g in taps_l:
        d = int(dt_s * SR)
        for i in range(d, n):
            wet_l[i] += src[i - d] * g
    for dt_s, g in taps_r:
        d = int(dt_s * SR)
        for i in range(d, n):
            wet_r[i] += src[i - d] * g
    wet_l = lowpass(wet_l, 2900.0)
    wet_r = lowpass(wet_r, 2800.0)
    out_l = [src[i] + wet_l[i] * wet for i in range(n)]
    out_r = [src[i] + wet_r[i] * wet for i in range(n)]
    fo = int(SR * 0.04)
    for k in range(fo):
        u = (fo - k) / fo
        out_l[n - fo + k] *= u * u
        out_r[n - fo + k] *= u * u
    return out_l, out_r


def synth_clean_strike(
    dur_s: float,
    base_hz: float,
    snap_gain: float,
    string_gain: float,
    body_gain: float,
    hall_wet: float,
    hall_tail: float,
    peak_target: float,
    seed: int,
) -> Tuple[List[float], List[float]]:
    rng = random.Random(seed)
    n = int(SR * dur_s)
    mono = [0.0] * n

    # 1. Clean crisp cork-on-string snap (rounded 1.5ms attack — zero clicky harshness!)
    snap_n = min(n, int(SR * 0.045))
    raw = [rng.uniform(-1.0, 1.0) * math.exp(-(k / SR) * 125.0) for k in range(snap_n)]
    mid_snap = biquad_bp(raw, 1750.0, 1.35)
    hi_snap = biquad_bp(raw, 3300.0, 1.60)
    for k in range(snap_n):
        t = k / SR
        atk = min(1.0, t / 0.0015)
        mono[k] += (mid_snap[k] * 1.15 + hi_snap[k] * 0.75) * atk * snap_gain

    # 2. Taut 28-30lb badminton string bed harmonic ping ("PẶC-TENG!")
    ks1 = karplus_strong_bed(n, base_hz, 0.968, 0.56, seed + 11)
    ks2 = karplus_strong_bed(n, base_hz * 1.58, 0.960, 0.52, seed + 23)
    for k in range(n):
        t = k / SR
        atk = min(1.0, t / 0.0015)
        env = atk * math.exp(-t * 25.0)
        drum = (
            math.sin(math.tau * (base_hz * 0.65) * t) * 0.55 * math.exp(-t * 38.0)
            + math.sin(math.tau * (base_hz * 1.08) * t) * 0.30 * math.exp(-t * 50.0)
        )
        mono[k] += ((ks1[k] * 0.55 + ks2[k] * 0.32) * env + drum) * string_gain

    # 3. Clean warm acoustic bass punch (pure sine sweep — ZERO harmonic distortion!)
    if body_gain > 0.01:
        ph = 0.0
        for k in range(min(n, int(SR * 0.16))):
            t = k / SR
            f = 58.0 + 110.0 * math.exp(-t * 55.0)
            ph += math.tau * f / SR
            env = min(1.0, t / 0.0025) * math.exp(-t * 20.0)
            mono[k] += math.sin(ph) * env * body_gain

    l, r = apply_gym_hall_stereo(mono, wet=hall_wet, tail_sec=hall_tail)
    return clean_master_stereo(l, r, peak_target=peak_target)


def synth_net_clip(seed: int) -> Tuple[List[float], List[float]]:
    rng = random.Random(seed)
    n = int(SR * 0.16)
    raw = [rng.uniform(-1.0, 1.0) * math.exp(-(i / SR) * 58.0) for i in range(n)]
    cord = biquad_bp(raw, 1380.0, 2.2)
    ks = karplus_strong_bed(n, 290.0, 0.95, 0.45, seed + 5)
    mono = [cord[i] * 0.8 + ks[i] * math.exp(-(i / SR) * 28.0) * 0.40 for i in range(n)]
    l, r = apply_gym_hall_stereo(mono, wet=0.22, tail_sec=0.12)
    return clean_master_stereo(l, r, peak_target=0.68)


def remaster_clean_ambience() -> None:
    raw_amb = r"C:\Users\Minh\.gemini\antigravity\brain\e608ef84-994a-4c36-b5a5-3cdeaefe73fa\scratch\large_crowd_raw.wav"
    if not os.path.exists(raw_amb):
        return
    with wave.open(raw_amb, "rb") as wf:
        sr = wf.getframerate()
        wf.setpos(int(sr * 4.0))
        raw = wf.readframes(int(sr * 9.5))
    vals = struct.unpack(f"<{len(raw)//2}h", raw)
    al = [v / 32768.0 for v in vals[0::2]]
    ar = [v / 32768.0 for v in vals[1::2]]
    loop_n = int(sr * 8.5)
    xf_n = int(sr * 1.0)
    out_l = al[:loop_n]
    out_r = ar[:loop_n]
    for i in range(xf_n):
        a = 0.5 - 0.5 * math.cos(math.pi * i / xf_n)
        out_l[i] = out_l[i] * a + al[loop_n + i] * (1.0 - a)
        out_r[i] = out_r[i] * a + ar[loop_n + i] * (1.0 - a)
    # Pure linear scaling (ZERO overdrive!)
    pk = max(max(abs(x) for x in out_l), max(abs(x) for x in out_r))
    sc = 0.42 / max(pk, 1e-6)
    raw_out = bytearray()
    for l, r in zip(out_l, out_r):
        raw_out.extend(struct.pack("<hh", int(l * sc * 32767.0), int(r * sc * 32767.0)))
    dst = os.path.join(SFX_DIR, "crowd_ambience.wav")
    with wave.open(dst, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(bytes(raw_out))
    print(f"  [CLEAN AMB] crowd_ambience.wav peak=0.42 rms={rms_db([x * sc for x in out_l]):5.1f}dB")


def generate_all() -> None:
    print("[CleanAudio] Generating zero-distortion 44.1kHz stereo SFX:")
    for idx, (hz, sd) in enumerate([(525.0, 101), (555.0, 102)]):
        l, r = synth_clean_strike(0.18, hz, 0.90, 0.95, 0.16, 0.26, 0.20, 0.72, sd)
        write_stereo_wav(os.path.join(SFX_DIR, "racket_clear.wav" if idx == 0 else "racket_clear_2.wav"), l, r)

    l, r = synth_clean_strike(0.13, 620.0, 0.65, 0.68, 0.04, 0.16, 0.13, 0.60, 201)
    write_stereo_wav(os.path.join(SFX_DIR, "racket_drop.wav"), l, r)

    l, r = synth_clean_strike(0.24, 625.0, 1.35, 1.15, 0.58, 0.34, 0.26, 0.80, 301)
    write_stereo_wav(os.path.join(SFX_DIR, "racket_smash.wav"), l, r)

    l, r = synth_clean_strike(0.30, 665.0, 1.65, 1.30, 0.92, 0.40, 0.32, 0.85, 401)
    write_stereo_wav(os.path.join(SFX_DIR, "racket_jump_smash.wav"), l, r)

    l, r = synth_net_clip(501)
    write_stereo_wav(os.path.join(SFX_DIR, "net_clip.wav"), l, r)

    remaster_clean_ambience()


if __name__ == "__main__":
    generate_all()
