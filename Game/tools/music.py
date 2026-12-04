"""Background music loop for GunGame: a dark, slow-driving synth track.

    python music.py out.wav

98 BPM, A minor, 16 bars (about 39 s), loops seamlessly.
Then convert:  ffmpeg -i out.wav -c:a libvorbis -q:a 4 theme.ogg
"""
import sys
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
BPM = 98
BEAT = 60.0 / BPM
BARS = 16
LEN = int(round(BARS * 4 * BEAT * SR))
rng = np.random.default_rng(7)


def note(n):          # MIDI note -> Hz
    return 440.0 * 2 ** ((n - 69) / 12)


def lp(x, hz, order=2):
    b, a = butter(order, hz / (SR / 2), "low")
    return lfilter(b, a, x)


def hp(x, hz, order=2):
    b, a = butter(order, hz / (SR / 2), "high")
    return lfilter(b, a, x)


def env(n, a, d, s, r, hold):
    """ADSR envelope, n samples total, hold = seconds before release."""
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-4), 1.0)
    dec = np.clip((t - a) / max(d, 1e-4), 0, 1)
    e = np.where(t >= a, 1 - (1 - s) * dec, e)
    rel = np.clip((t - hold) / max(r, 1e-4), 0, 1)
    return e * (1 - rel)


def saw(f, n, detune=0.0):
    t = np.arange(n) / SR
    out = np.zeros(n)
    for d in ([0.0] if detune == 0 else [-detune, 0.0, detune]):
        ph = (t * f * (1 + d)) % 1.0
        out += 2 * ph - 1
    return out / (1 if detune == 0 else 3)


def add(buf, x, at):
    at = int(at) % LEN
    n = len(x)
    end = at + n
    if end <= LEN:
        buf[at:end] += x
    else:          # wrap into the start so the loop is seamless
        k = LEN - at
        buf[at:] += x[:k]
        buf[:n - k] += x[k:]


L = np.zeros(LEN)
R = np.zeros(LEN)

# chords: Am  F  C  G  /  Am  F  Dm  E   (2 bars each pass, 2 passes)
prog = [(57, "m"), (53, ""), (48, ""), (55, ""), (57, "m"), (53, ""), (50, "m"), (52, "")]
def triad(root, q):
    return [root, root + (3 if q == "m" else 4), root + 7]

bar = 4 * BEAT
for i in range(BARS):
    root, q = prog[(i // 2) % len(prog)]
    t0 = i * bar
    # pad: detuned saws, slow attack, low-passed, once per 2 bars
    if i % 2 == 0:
        n = int(2 * bar * SR) + int(1.0 * SR)
        pad = np.zeros(n)
        for m in triad(root, q):
            pad += saw(note(m), n, 0.006)
        pad = lp(pad, 900) * env(n, 0.9, 0.5, 0.8, 1.0, 2 * bar) * 0.10
        add(L, pad * 0.9, t0 * SR)
        add(R, pad * 1.1, t0 * SR)
    # bass: 8ths on the root, an octave jump on the last of each half bar
    for k in range(8):
        m = root - 24 + (12 if k in (3, 7) else 0)
        n = int(BEAT / 2 * SR * 0.9)
        b = lp(saw(note(m), n), 420 if k % 2 == 0 else 300)
        b = b * env(n, 0.004, 0.15, 0.5, 0.05, BEAT / 2 * 0.8) * 0.32
        add(L, b, (t0 + k * BEAT / 2) * SR)
        add(R, b, (t0 + k * BEAT / 2) * SR)
    # arp: plucks over the chord on 16ths, from bar 4 on, quiet
    if i >= 4:
        tri = triad(root, q) + [triad(root, q)[0] + 12]
        pattern = [0, 1, 2, 3, 2, 1, 2, 3]
        for k in range(16):
            m = tri[pattern[k % 8]] + 12
            n = int(BEAT / 4 * SR * 1.6)
            sq = np.sign(np.sin(2 * np.pi * note(m) * np.arange(n) / SR))
            pl = lp(sq, 1800) * env(n, 0.002, 0.12, 0.0, 0.01, 0.2) * 0.045
            pan = 0.5 + 0.35 * np.sin(k * 0.7)
            add(L, pl * (1 - pan) * 2, (t0 + k * BEAT / 4) * SR)
            add(R, pl * pan * 2, (t0 + k * BEAT / 4) * SR)

# drums
def kick():
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = 45 + 90 * np.exp(-t * 30)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t * 9) * 0.55

def snare():
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    nz = hp(rng.standard_normal(n), 1500) * np.exp(-t * 18) * 0.16
    body = np.sin(2 * np.pi * 185 * t) * np.exp(-t * 25) * 0.12
    return nz + body

def hat(open_=False):
    n = int((0.18 if open_ else 0.05) * SR)
    t = np.arange(n) / SR
    return hp(rng.standard_normal(n), 7000) * np.exp(-t * (14 if open_ else 70)) * 0.05

K, S = kick(), snare()
for i in range(BARS):
    t0 = i * bar
    drums_on = i >= 2
    for b in range(4):
        if drums_on or b == 0:
            add(L, K, (t0 + b * BEAT) * SR); add(R, K, (t0 + b * BEAT) * SR)
        if drums_on and b in (1, 3):
            add(L, S * 0.9, (t0 + b * BEAT) * SR); add(R, S * 1.1, (t0 + b * BEAT) * SR)
    if drums_on:
        for k in range(8):
            h = hat(open_=(k == 7 and i % 2 == 1))
            add(L, h * 0.8, (t0 + k * BEAT / 2 + BEAT / 4 * (k % 2) * 0.08) * SR)
            add(R, h * 1.2, (t0 + k * BEAT / 2) * SR)

# gentle bus: soft clip and normalise
mix = np.stack([L, R], axis=1)
mix = np.tanh(mix * 1.4) / np.tanh(1.4)
mix *= 0.85 / np.max(np.abs(mix))
out = sys.argv[1] if len(sys.argv) > 1 else "theme.wav"
wavfile.write(out, SR, (mix * 32767).astype(np.int16))
print("wrote", out, LEN / SR, "s")
