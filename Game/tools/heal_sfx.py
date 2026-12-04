"""Heal pack pickup sound: a soft rising two-note chime with a shimmer."""
import sys
import numpy as np
from scipy.io import wavfile
SR = 44100
n = int(0.55 * SR)
t = np.arange(n) / SR
out = np.zeros(n)
for start, f in [(0.0, 659.25), (0.09, 987.77), (0.18, 1318.5)]:
    tt = t - start
    on = tt >= 0
    e = np.where(on, np.exp(-np.clip(tt, 0, None) * 7.0) * np.clip(tt / 0.006, 0, 1), 0)
    out += e * (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * f * 2 * tt))
# shimmer: a gentle upward sweep
sweep = np.sin(2 * np.pi * np.cumsum(500 + 1800 * t / t[-1]) / SR) * np.exp(-t * 6) * 0.12
out += sweep
out *= 0.8 / np.max(np.abs(out))
wavfile.write(sys.argv[1], SR, (out * 32767).astype(np.int16))
