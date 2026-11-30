#!/usr/bin/env python3
"""Convert Google Flow MP4 speech clips to Generals ZH WAVs.

Usage:
  python3 convert-flow-mp4.py INPUT.mp4 OUT.wav

Output: mono PCM 22050 Hz 16-bit, energy-trimmed, gated RMS ~0.20 FS,
soft knee 30000->32000. Requires ffmpeg + numpy.
"""
from __future__ import annotations
import argparse, subprocess, sys, tempfile
from pathlib import Path
import numpy as np
import wave

TARGET_GATED = 0.20 * 32767
PAD = 0.04

def load(path: Path):
    with wave.open(str(path), "rb") as w:
        assert w.getsampwidth() == 2 and w.getnchannels() == 1
        rate = w.getframerate()
        samples = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float64)
    return rate, samples

def save(path: Path, rate: int, samples: np.ndarray):
    clipped = np.clip(np.rint(samples), -32768, 32767).astype(np.int16)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
        w.writeframes(clipped.tobytes())

def gated_rms(samples, rate, thr_frac=0.1):
    win = max(1, int(rate * 0.02))
    peak = np.abs(samples).max() if len(samples) else 1
    thr = peak * thr_frac
    chunks = [samples[i:i+win] for i in range(0, len(samples)-win, win)
              if np.mean(np.abs(samples[i:i+win])) > thr]
    if not chunks: return 0.0
    a = np.concatenate(chunks)
    return float(np.sqrt(np.mean(a * a)))

def energy_window(samples, rate):
    abs_s = np.abs(samples)
    win = int(0.02 * rate)
    env = np.array([np.mean(abs_s[i:i+win]) for i in range(0, len(abs_s)-win, win)])
    thr = max(1000.0, 0.18 * env.max())
    active = np.where(env > thr)[0]
    if len(active) == 0:
        thr = max(500.0, 0.10 * env.max())
        active = np.where(env > thr)[0]
    if len(active) == 0:
        return 0, len(samples)
    s0 = max(0, active[0]*win - int(PAD*rate))
    s1 = min(len(samples), (active[-1]+1)*win + int(PAD*rate))
    return s0, s1

def shape_gain(clip, rate):
    lo, hi = 0.5, 40.0
    best = clip
    for _ in range(24):
        mid = (lo + hi) / 2
        trial = clip * mid
        ax = np.abs(trial)
        shaped = trial.copy()
        over = ax > 30000
        if over.any():
            excess = ax[over] - 30000
            max_ex = excess.max()
            shaped[over] = np.sign(trial[over]) * (30000 + excess * (2000 / max(max_ex, 1e-9)))
            shaped = np.clip(shaped, -32000, 32000)
        g = gated_rms(shaped, rate)
        if g < TARGET_GATED: lo = mid
        else: hi = mid
        best = shaped
    return best

def convert(src: Path, dest: Path):
    with tempfile.TemporaryDirectory() as td:
        raw = Path(td) / "raw.wav"
        subprocess.run(
            ["ffmpeg", "-y", "-i", str(src), "-ac", "1", "-ar", "22050",
             "-sample_fmt", "s16", "-vn", str(raw)],
            check=True, capture_output=True,
        )
        rate, samples = load(raw)
        s0, s1 = energy_window(samples, rate)
        best = shape_gain(samples[s0:s1].copy(), rate)
        save(dest, rate, best)
        peak = float(np.max(np.abs(best)) / 32767 * 100)
        at_fs = int(np.sum(np.abs(best) >= 32767))
        print(f"{dest.name}: dur={len(best)/rate:.2f}s peak={peak:.1f}% at_fs={at_fs}")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("input_mp4")
    ap.add_argument("output_wav")
    args = ap.parse_args()
    convert(Path(args.input_mp4), Path(args.output_wav))

if __name__ == "__main__":
    main()
