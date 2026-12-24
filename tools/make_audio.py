#!/usr/bin/env python3
"""Renders every sound in assets/audio/ (original, procedural; no samples, no licences).
Usage: python3 tools/make_audio.py   (needs numpy and ffmpeg with libvorbis)
Music: 4 stems that loop in sync (menu theme + 3 match layers). SFX: one-shots. Deterministic (seeded)."""
import numpy as np, subprocess, os, sys, math
SR = 44100
OUT = "assets/audio"
TMP = "/tmp/ctx_audio_tmp"
os.makedirs(OUT, exist_ok=True); os.makedirs(TMP, exist_ok=True)
rng = np.random.default_rng(20261224)

def t_(d): return np.arange(int(d * SR)) / SR
def env(n, a=0.005, d=0.1, s=0.0, r=0.05, hold=None):
    """ADSR-ish on n samples; s is sustain level; if s==0 it's a pluck (exp decay with time const d)."""
    t = np.arange(n) / SR
    e = np.minimum(t / max(a, 1e-4), 1.0)
    if s == 0.0:
        e = e * np.exp(-t / max(d, 1e-4))
    else:
        e = e * (s + (1 - s) * np.exp(-t / max(d, 1e-4)))
    rel = int(r * SR)
    if rel > 0 and n > rel:
        e[-rel:] *= np.linspace(1, 0, rel)
    return e
def fft_filter(x, fn):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X * fn(f), len(x))
def lp(x, fc, order=2): return fft_filter(x, lambda f: 1.0 / (1.0 + (f / fc) ** (2 * order)))
def hp(x, fc, order=2): return fft_filter(x, lambda f: 1.0 - 1.0 / (1.0 + (f / max(fc, 1)) ** (2 * order)))
def bp(x, fc, q=2.0):  return fft_filter(x, lambda f: 1.0 / (1.0 + ((f - fc) / (fc / q)) ** 2))
def noise(n): return rng.uniform(-1, 1, n)
def saw(f, n, harm=12):
    t = np.arange(n) / SR; y = np.zeros(n)
    f = np.asarray(f) if np.ndim(f) else f
    for k in range(1, harm + 1):
        if np.ndim(f): ph = 2 * np.pi * np.cumsum(f * k) / SR
        else: ph = 2 * np.pi * f * k * t
        y += np.sin(ph) / k
    return y * 0.6
def sine(f, n, ph0=0.0):
    if np.ndim(f): return np.sin(2 * np.pi * np.cumsum(f) / SR + ph0)
    return np.sin(2 * np.pi * f * np.arange(n) / SR + ph0)
def tri(f, n): return (2 / np.pi) * np.arcsin(sine(f, n))
def reverb(x, secs=1.6, mix=0.25, damp=3500):
    n = int(secs * SR); t = np.arange(n) / SR
    ir = noise(n) * np.exp(-t * (6.9 / secs)); ir = lp(ir, damp, 1)
    L = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, L) * np.fft.rfft(ir, L), L)
    y = y / (np.max(np.abs(y)) + 1e-9) * np.max(np.abs(x))
    out = np.zeros(L); out[:len(x)] += x * (1 - mix); out += y * mix
    return out
def norm(x, peak=0.9): return x / (np.max(np.abs(x)) + 1e-9) * peak
def place(buf, x, at):
    i = int(at * SR)
    if i >= len(buf): return
    m = min(len(x), len(buf) - i); buf[i:i + m] += x[:m]
def save(name, x, stereo=None, quality=4):
    pk = np.max(np.abs(x)); x = x * (0.8 / pk) if pk > 0.8 else x   # headroom: Vorbis can overshoot by ~1.5 dB
    if stereo is None: stereo = np.stack([x, x], 1) if x.ndim == 1 else x
    data = (np.clip(stereo, -1, 1) * 32767).astype("<i2")
    wav = f"{TMP}/{name}.wav"
    import wave
    with wave.open(wav, "wb") as w:
        w.setnchannels(2 if data.ndim == 2 else 1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", str(quality), f"{OUT}/{name}.ogg"], check=True)

# ------------------------------------------------------------------------------------- SFX
def sfx_click():  return norm(sine(1900, 2200) * env(2200, 0.001, 0.012) + 0.4 * sine(3800, 2200) * env(2200, 0.001, 0.006), 0.55)
def sfx_tick():   return norm(sine(1200, 1600) * env(1600, 0.001, 0.01), 0.4)
def sfx_back():   n = int(0.12 * SR); f = np.linspace(900, 500, n); return norm(sine(f, n) * env(n, 0.002, 0.04), 0.5)
def sfx_toggle(on=True):
    n = int(0.14 * SR); f = np.linspace(600, 1000, n) if on else np.linspace(1000, 600, n)
    return norm(tri(f, n) * env(n, 0.002, 0.05), 0.5)
def sfx_confirm():
    y = np.zeros(int(0.5 * SR))
    for i, f in enumerate([660, 880, 1320]): place(y, sine(f, 9000) * env(9000, 0.002, 0.09), i * 0.07)
    return norm(reverb(y, 0.6, 0.2), 0.6)
def sfx_coin():
    y = np.zeros(int(1.0 * SR)); place(y, sine(2093, SR) * env(SR, 0.001, 0.12), 0); place(y, sine(3136, SR) * env(SR, 0.001, 0.25), 0.07)
    return norm(reverb(y, 0.8, 0.25), 0.6)
def bat(hard=0.5, ring=1.0):
    n = int(0.45 * SR); y = np.zeros(n)
    trans = hp(noise(n), 2500 - 1000 * hard) * env(n, 0.0005, 0.006 + 0.006 * hard)      # the crack
    body = sine(np.linspace(300 + 200 * hard, 150, n), n) * env(n, 0.0008, 0.035)          # wood body
    knock = bp(noise(n), 1100 + 500 * hard, 4) * env(n, 0.0005, 0.02)
    tail = sine(780, n) * env(n, 0.001, 0.12) * 0.12 * ring
    y = trans * (0.7 + 0.5 * hard) + body * 0.9 + knock * 0.6 + tail
    return norm(reverb(y, 0.5, 0.12), 0.55 + 0.4 * hard)
def sfx_pad_thud():   # ball into pad / keeper's gloves (dot ball)
    n = int(0.3 * SR); y = lp(noise(n), 900) * env(n, 0.001, 0.03) + sine(np.linspace(140, 80, n), n) * env(n, 0.001, 0.06)
    return norm(y, 0.6)
def roar(dur=2.0, peak=0.8, rise=0.35, bright=1.0, tail=0.5):
    n = int(dur * SR); t = np.arange(n) / SR; x = noise(n)
    v = bp(x, 700, 0.9) * 0.9 + bp(x, 1400, 1.2) * 0.6 * bright + bp(x, 2600, 1.5) * 0.25 * bright + lp(x, 300, 1) * 0.4
    e = np.minimum(t / max(rise * dur, 1e-3), 1.0) ** 1.3 * np.exp(-np.maximum(t - rise * dur, 0) / (tail * dur + 1e-3))
    sw = 1 + 0.15 * np.sin(2 * np.pi * 5.3 * t) + 0.1 * np.sin(2 * np.pi * 8.1 * t + 1)
    return norm(v * e * sw, peak)
def gasp(dur=1.2): 
    n = int(dur * SR); t = np.arange(n) / SR; x = bp(noise(n), 1000, 1.0) * np.minimum(t / 0.15, 1) * np.exp(-t / 0.5)
    f = np.linspace(500, 320, n); x += 0.25 * sine(f, n) * np.exp(-t / 0.5); return norm(x, 0.6)
def groan(dur=1.6):
    n = int(dur * SR); t = np.arange(n) / SR; x = bp(noise(n), 450, 0.8) * np.minimum(t / 0.2, 1) * np.exp(-t / 0.7)
    x += 0.2 * saw(np.linspace(180, 110, n), n, 6) * np.exp(-t / 0.7); return norm(lp(x, 1500), 0.6)
def sfx_four():
    y = np.zeros(int(2.6 * SR)); place(y, bat(0.8), 0); place(y, roar(2.2, 0.8, 0.25, 1.0, 0.45), 0.12)
    place(y, sine(np.linspace(300, 1400, 14000), 14000) * env(14000, 0.01, 0.2) * 0.12, 0.02)
    return norm(y, 0.9)
def sfx_six():
    y = np.zeros(int(4.2 * SR)); place(y, bat(1.0), 0); place(y, roar(3.8, 0.95, 0.2, 1.2, 0.5), 0.1)
    for i, f in enumerate([523, 659, 784, 1047]): place(y, tri(f, 30000) * env(30000, 0.005, 0.3) * 0.16, 0.5 + i * 0.09)
    place(y, noise(20000) * np.linspace(0, 1, 20000) * 0.12, 0.0)
    return norm(reverb(y, 1.4, 0.18), 0.95)
def sfx_wicket():
    y = np.zeros(int(3.4 * SR))
    place(y, bat(0.6, 0.4) * 0.9, 0)
    for k in range(7):    # stumps rattling and bails
        f = rng.uniform(1800, 3600); n = 7000
        place(y, (sine(f, n) + 0.5 * sine(f * 2.7, n)) * env(n, 0.0005, 0.035) * 0.25, 0.03 + k * 0.045 + rng.uniform(0, 0.02))
    place(y, lp(noise(18000), 1800) * env(18000, 0.001, 0.12) * 0.5, 0.05)
    place(y, sine(np.linspace(110, 55, 26000), 26000) * env(26000, 0.002, 0.25) * 0.8, 0.0)
    place(y, gasp(1.0) * 0.8, 0.12); place(y, roar(2.4, 0.9, 0.25, 0.9, 0.45), 0.35)
    return norm(reverb(y, 1.2, 0.2), 0.95)
def sfx_dot(): return sfx_pad_thud()
def sfx_wide():
    n = int(0.5 * SR); t = np.arange(n) / SR; f = 700 + 40 * np.sin(2 * np.pi * 7 * t)
    return norm(sine(f, n) * env(n, 0.01, 0.4, 0.4) * 0.6 + bp(noise(n), 1800, 3) * 0.1, 0.45)
def sfx_noball():
    n = int(0.6 * SR); t = np.arange(n) / SR; y = np.sign(sine(180, n)) * 0.5 * (np.minimum(t / 0.01, 1)) * np.where((t % 0.3) < 0.2, 1, 0)
    return norm(lp(y, 2200), 0.5)
def sfx_appeal():
    y = np.zeros(int(2.0 * SR)); place(y, roar(1.8, 0.8, 0.12, 1.4, 0.35), 0)
    for k in range(3): place(y, bp(noise(9000), 900 + 200 * k, 3) * env(9000, 0.004, 0.08) * 0.6, 0.05 + k * 0.13)
    return norm(y, 0.7)
def sfx_whoosh():
    n = int(0.45 * SR); t = np.arange(n) / n; x = bp(noise(n), 1200, 0.7); return norm(x * np.sin(np.pi * t) ** 1.5, 0.55)
def sfx_bounce():
    n = int(0.12 * SR); return norm(sine(np.linspace(220, 120, n), n) * env(n, 0.001, 0.025) + lp(noise(n), 1200) * env(n, 0.0005, 0.01), 0.45)
def sfx_coin_toss():
    y = np.zeros(int(1.6 * SR)); n = 30000
    place(y, sine(3200, n) * env(n, 0.001, 0.4) * 0.5 + sine(4800, n) * env(n, 0.001, 0.3) * 0.2, 0)
    for k in range(5): place(y, sine(3000 + 150 * k, 9000) * env(9000, 0.001, 0.05) * 0.4, 0.9 + k * 0.1 * (0.7 ** k))
    return norm(reverb(y, 0.5, 0.15), 0.6)
def sfx_levelup():
    y = np.zeros(int(2.4 * SR))
    for i, f in enumerate([392, 494, 587, 784, 988, 1175]): place(y, (tri(f, 30000) + 0.4 * sine(f * 2, 30000)) * env(30000, 0.004, 0.35) * 0.3, i * 0.1)
    place(y, roar(1.8, 0.4, 0.2, 1.2, 0.5), 0.3)
    return norm(reverb(y, 1.2, 0.25), 0.8)
def sfx_win():
    y = np.zeros(int(4.5 * SR)); ch = [[392, 494, 587], [440, 523, 659], [523, 659, 784], [523, 659, 784, 1047]]
    for i, c in enumerate(ch):
        for f in c: place(y, (saw(f, 40000, 8) * 0.12 + tri(f * 2, 40000) * 0.08) * env(40000, 0.01, 0.5 if i < 3 else 1.6), i * 0.28)
    place(y, roar(3.5, 0.8, 0.2, 1.3, 0.55), 0.6); place(y, noise(30000) * np.linspace(0, 1, 30000) * 0.1, 0.0)
    return norm(reverb(y, 1.8, 0.25), 0.9)
def sfx_lose():
    y = np.zeros(int(3.6 * SR)); ch = [[330, 392, 494], [294, 349, 440], [262, 311, 392]]
    for i, c in enumerate(ch):
        for f in c: place(y, (saw(f, 50000, 6) * 0.12 + tri(f / 2, 50000) * 0.12) * env(50000, 0.02, 0.9), i * 0.55)
    place(y, groan(2.2) * 0.8, 0.2)
    return norm(reverb(y, 1.6, 0.3), 0.8)
def sfx_heartbeat():
    n = int(1.0 * SR); y = np.zeros(n)
    for at, a in [(0.0, 1.0), (0.22, 0.7)]: place(y, sine(np.linspace(90, 45, 12000), 12000) * env(12000, 0.004, 0.07) * a, at)
    return norm(y, 0.8)
def sfx_crowd_loop():
    L = 8.0; n = int(L * SR); t = np.arange(n) / SR; x = noise(n)
    v = bp(x, 600, 0.8) * 0.8 + bp(x, 1300, 1.0) * 0.5 + lp(x, 250, 1) * 0.5
    swell = 0.75 + 0.25 * np.sin(2 * np.pi * t / L) + 0.1 * np.sin(2 * np.pi * 3 * t / L + 1)
    v = v * swell
    cf = int(0.6 * SR); v[:cf] = v[:cf] * np.linspace(0, 1, cf) + v[-cf:] * np.linspace(1, 0, cf); v = v[:-cf]
    return norm(v, 0.5)

# ------------------------------------------------------------------------------------- MUSIC
BPM = 100.0; BEAT = 60 / BPM; BAR = 4 * BEAT; BARS = 8; LEN = BARS * BAR
CH = [(123.47, [246.94, 293.66, 369.99]), (98.0, [196.0, 246.94, 293.66]), (146.83, [293.66, 369.99, 440.0]), (110.0, [220.0, 277.18, 329.63])]  # Bm G D A
def chord_at(bar): return CH[(bar // 2) % 4]   # each chord lasts 2 bars
def render(fn, tail=2.5):
    n = int((LEN + tail) * SR); buf = np.zeros((n, 2)); fn(buf)
    L = int(LEN * SR); T = n - L; out = buf[:L].copy(); out[:T] += buf[L:]   # fold the reverb tail so it loops cleanly
    return out
def stereo_add(buf, x, at, pan=0.0):
    i = int(at * SR)
    if i >= len(buf): return
    m = min(len(x), len(buf) - i); buf[i:i + m, 0] += x[:m] * (1 - pan) ** 0.5 * 0.7071 * 1.4142; buf[i:i + m, 1] += x[:m] * (1 + pan) ** 0.5 * 0.7071 * 1.4142
def pad_voice(freqs, dur):
    n = int(dur * SR); y = np.zeros(n)
    for f in freqs:
        for det in (-0.006, 0.0, 0.007): y += saw(f * (1 + det), n, 10)
    y = lp(y, 1800, 2) * (1 - np.exp(-np.arange(n) / SR / 0.5)) * 0.5
    e = np.minimum(np.arange(n) / SR / 0.6, 1) * np.minimum((n - np.arange(n)) / SR / 0.6, 1); return y * e
def kick(): n = int(0.28 * SR); f = 50 + 110 * np.exp(-np.arange(n) / SR / 0.03); return np.tanh(1.6 * sine(f, n) * env(n, 0.001, 0.12)) * 0.9
def snare(): n = int(0.25 * SR); return (hp(noise(n), 1500) * env(n, 0.001, 0.07) * 0.6 + sine(190, n) * env(n, 0.001, 0.05) * 0.4)
def clap(): n = int(0.22 * SR); y = np.zeros(n); [place(y, bp(noise(4000), 1500, 1.5) * env(4000, 0.001, 0.015), k * 0.012) for k in range(3)]; y += bp(noise(n), 1500, 1.5) * env(n, 0.002, 0.07) * 0.8; return y * 0.7
def hat(open_=False): n = int((0.2 if open_ else 0.05) * SR); return hp(noise(n), 7000) * env(n, 0.0005, 0.05 if open_ else 0.012) * 0.3
def pluck(f, dur=0.5): n = int(dur * SR); return (tri(f, n) + 0.3 * sine(f * 2, n)) * env(n, 0.002, 0.18)
def bass_note(f, dur): n = int(dur * SR); return np.tanh(2.0 * (tri(f, n) + 0.4 * sine(f * 2, n))) * env(n, 0.004, 0.25, 0.3, 0.03) * 0.55

def stem_bed(buf):
    for b in range(BARS):
        root, tones = chord_at(b)
        if b % 2 == 0: stereo_add(buf, pad_voice(tones + [root * 2], BAR * 2.1) * 0.5, b * BAR)
        for k in range(8): stereo_add(buf, bass_note(root, BEAT * 0.5) * (0.9 if k % 2 == 0 else 0.55), b * BAR + k * BEAT / 2)
    return buf
def stem_beat(buf):
    for b in range(BARS):
        root, tones = chord_at(b)
        for k in range(4):
            at = b * BAR + k * BEAT
            if k in (0, 2) or (k == 3 and b % 2 == 1): stereo_add(buf, kick() * 0.8, at)
            if k in (1, 3): stereo_add(buf, clap() * 0.55, at)
        for k in range(8): stereo_add(buf, hat(k == 7) * (1.0 if k % 2 else 0.6), b * BAR + k * BEAT / 2, pan=0.2)
        arp = [tones[0], tones[1], tones[2], tones[1] * 2, tones[2], tones[1], tones[0] * 2, tones[1]]
        for k in range(8): stereo_add(buf, pluck(arp[k] * 2) * 0.28, b * BAR + k * BEAT / 2, pan=-0.35 if k % 2 else 0.35)
    for k in range(4): buf[:] = buf
    return buf
def stem_tension(buf):
    for b in range(BARS):
        root, tones = chord_at(b)
        for k in range(16):    # driving 16th pulse that gets louder through the 8 bars
            g = 0.35 + 0.65 * (b / (BARS - 1))
            stereo_add(buf, bass_note(root * (2 if k % 4 == 3 else 1), BEAT / 4 * 0.9) * (0.7 if k % 4 else 1.0) * g, b * BAR + k * BEAT / 4)
        if b >= 4:
            for k in range(8): stereo_add(buf, pluck(tones[2] * 4 if k % 2 else tones[0] * 4, 0.2) * 0.2, b * BAR + k * BEAT / 2, pan=0.4 * (-1) ** k)
        for k in range(2): stereo_add(buf, sfx_heartbeat()[:int(BAR / 2 * SR)] * 0.35, b * BAR + k * BAR / 2)
    n = int(BAR * 2 * SR); r = hp(noise(n), 800) * np.linspace(0, 1, n) ** 2 * 0.25
    stereo_add(buf, r, (BARS - 2) * BAR)                       # riser into the loop point
    for k in range(8): stereo_add(buf, snare() * (0.2 + 0.08 * k), (BARS - 1) * BAR + k * BEAT / 2)
    return buf
def stem_menu(buf):
    stem_bed(buf)
    mel = [(0, 587.33, 1.5), (1.5, 554.37, 0.5), (2, 493.88, 1.0), (3, 440.0, 1.0),     # D5 C#5 B4 A4
           (4, 392.0, 1.5), (5.5, 440.0, 0.5), (6, 493.88, 1.0), (7, 587.33, 1.0),
           (8, 587.33, 1.5), (9.5, 659.25, 0.5), (10, 739.99, 1.0), (11, 659.25, 1.0),
           (12, 554.37, 2.0), (14, 493.88, 1.0), (15, 440.0, 1.0)]
    for b0 in (0, 16):
        for (bt, f, d) in mel:
            if b0 + bt >= BARS * 4: continue
            n = int(d * BEAT * SR * 1.1); y = (saw(f, n, 6) * 0.22 + tri(f, n) * 0.3) * env(n, 0.02, 0.5 * d, 0.5, 0.15)
            stereo_add(buf, lp(y, 4500) * 0.8, (b0 + bt) * BEAT, pan=0.1)
    for b in range(BARS):
        root, tones = chord_at(b)
        for k in range(8): stereo_add(buf, pluck(tones[k % 3] * 2, 0.4) * 0.12, b * BAR + k * BEAT / 2, pan=-0.3 if k % 2 else 0.3)
        if b % 2 == 0: stereo_add(buf, kick() * 0.55, b * BAR); stereo_add(buf, kick() * 0.45, b * BAR + 2 * BEAT)
    return buf
def music(name, fn, wet=0.3):
    out = render(fn)
    L = len(out)
    for c in (0, 1):    # light reverb per stem, run circularly: reverb three tiled copies and keep the middle one, so the tail
        y = out[:, c]; r = reverb(np.tile(y, 3), 1.8, wet)[:3 * L]; out[:, c] = r[L:2 * L]   # wraps into the start (no tick at the loop point)
    # a few ms of raised-cosine fade over the very seam guards against any residual step
    k = int(0.004 * SR); w = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, k))
    out[:k] *= w[:, None]; out[-k:] *= w[::-1][:, None]
    out = out / (np.max(np.abs(out)) + 1e-9) * 0.72
    save(name, out, quality=3)

def main():
    items = {
        "click": sfx_click, "tick": sfx_tick, "back": sfx_back, "toggle_on": lambda: sfx_toggle(True), "toggle_off": lambda: sfx_toggle(False),
        "confirm": sfx_confirm, "coin": sfx_coin, "bat_soft": lambda: bat(0.15), "bat_med": lambda: bat(0.5), "bat_hard": lambda: bat(0.85),
        "dot": sfx_dot, "four": sfx_four, "six": sfx_six, "wicket": sfx_wicket, "wide": sfx_wide, "noball": sfx_noball, "appeal": sfx_appeal,
        "whoosh": sfx_whoosh, "bounce": sfx_bounce, "toss": sfx_coin_toss, "levelup": sfx_levelup, "win": sfx_win, "lose": sfx_lose,
        "heartbeat": sfx_heartbeat, "cheer": lambda: roar(2.0, 0.7, 0.3, 1.0, 0.5), "groan": groan, "gasp": gasp, "crowd": sfx_crowd_loop,
    }
    only = set(sys.argv[1:])
    for k, fn in items.items():
        if only and k not in only: continue
        save(k, fn(), quality=4); print("sfx", k)
    for k, fn in [("music_menu", stem_menu), ("music_bed", stem_bed), ("music_beat", stem_beat), ("music_tension", stem_tension)]:
        if only and k not in only: continue
        music(k, fn); print("music", k)
if __name__ == "__main__": main()
