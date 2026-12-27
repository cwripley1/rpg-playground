#!/usr/bin/env python3
"""Generates Nintendo 64-style character talking voice clips into art/sfx/:
    python3 tools/make_story_sounds.py [--piper-dir PATH]

Uses the lightweight open-source Piper neural TTS model (en_US-amy-low for Kit the wisp,
en_US-ryan-low for Corvin) when installed to synthesize real human phonetic syllables, then
trims, pitch/formant-shifts, and adds N64-style retro character + subtle lantern-wisp
shimmer. Falls back to a pure-Python formant synthesizer if Piper is unavailable.

Produces:
  - kit_talk_1.wav .. kit_talk_6.wav     (cheeky, expressive N64 wisp gibberish syllables)
  - corvin_talk_1.wav .. corvin_talk_4.wav (deep, solemn N64 hooded-elder mumbles)
  - page_tick_1.wav, page_tick_2.wav     (soft quill-on-parchment ticks for Maren's journal)
"""
import argparse
import io
import math
import os
import random
import shutil
import struct
import subprocess
import tempfile
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "art" / "sfx"
OUT.mkdir(parents=True, exist_ok=True)


def read_wav_mono(path_or_bytes):
    """Reads a 16-bit PCM WAV file or bytes into (samples_float_list, sample_rate)."""
    src = io.BytesIO(path_or_bytes) if isinstance(path_or_bytes, (bytes, bytearray)) else str(path_or_bytes)
    with wave.open(src, "rb") as w:
        ch = w.getnchannels()
        sw = w.getsampwidth()
        sr = w.getframerate()
        n = w.getnframes()
        raw = w.readframes(n)
    if sw != 2:
        raise ValueError(f"Expected 16-bit PCM WAV, got {sw * 8}-bit")
    vals = struct.unpack(f"<{n * ch}h", raw)
    if ch == 1:
        samples = [v / 32768.0 for v in vals]
    else:
        samples = [sum(vals[i : i + ch]) / (ch * 32768.0) for i in range(0, len(vals), ch)]
    return samples, sr


def save_wav(path, samples, sr=RATE, peak=0.88):
    mean = sum(samples) / max(1, len(samples))
    centered = [s - mean for s in samples]
    max_abs = max((abs(s) for s in centered), default=1.0) or 1.0
    scale = peak / max_abs
    pcm = bytearray()
    for s in centered:
        v = max(-1.0, min(1.0, s * scale))
        pcm += struct.pack("<h", int(v * 32767))
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(sr)
        f.writeframes(pcm)
    print(f"wrote {Path(path).name}: {len(samples)} frames ({len(samples)/sr*1000:.0f} ms)")


def resample_cubic(samples, ratio):
    """Resamples audio by `ratio` (>1 speeds up & pitches up; <1 slows down & pitches down)."""
    n = len(samples)
    if n < 4:
        return samples[:]
    out_n = max(1, int(n / ratio))
    out = [0.0] * out_n
    for i in range(out_n):
        pos = i * ratio
        idx = int(pos)
        frac = pos - idx
        p0 = samples[max(0, min(n - 1, idx - 1))]
        p1 = samples[max(0, min(n - 1, idx))]
        p2 = samples[max(0, min(n - 1, idx + 1))]
        p3 = samples[max(0, min(n - 1, idx + 2))]
        # Catmull-Rom cubic interpolation for clean pitch-shifting without aliasing harshness
        a = -0.5 * p0 + 1.5 * p1 - 1.5 * p2 + 0.5 * p3
        b = p0 - 2.5 * p1 + 2.0 * p2 - 0.5 * p3
        c = -0.5 * p0 + 0.5 * p2
        d = p1
        out[i] = ((a * frac + b) * frac + c) * frac + d
    return out


def resample_pitch_bend(samples, base_ratio, bend_semitones):
    """Resamples with a smooth expressive pitch curve across the syllable (N64 intonation!)."""
    n = len(samples)
    if n < 4:
        return samples[:]
    out = []
    pos = 0.0
    while pos < n - 2:
        u = pos / max(1.0, n - 1)
        # Smooth arch or glide across the syllable
        semi = bend_semitones * (u - 0.35)
        r = base_ratio * (2.0 ** (semi / 12.0))
        idx = int(pos)
        frac = pos - idx
        p0 = samples[max(0, idx - 1)]
        p1 = samples[idx]
        p2 = samples[min(n - 1, idx + 1)]
        p3 = samples[min(n - 1, idx + 2)]
        a = -0.5 * p0 + 1.5 * p1 - 1.5 * p2 + 0.5 * p3
        b = p0 - 2.5 * p1 + 2.0 * p2 - 0.5 * p3
        c = -0.5 * p0 + 0.5 * p2
        out.append(((a * frac + b) * frac + c) * frac + p1)
        pos += r
    return out


def one_pole_hp(samples, cutoff, sr=RATE):
    rc = 1.0 / (2.0 * math.pi * cutoff)
    dt = 1.0 / sr
    a = rc / (rc + dt)
    out = [0.0] * len(samples)
    px = py = 0.0
    for i, x in enumerate(samples):
        y = a * (py + x - px)
        px, py = x, y
        out[i] = y
    return out


def one_pole_lp(samples, cutoff, sr=RATE):
    rc = 1.0 / (2.0 * math.pi * cutoff)
    dt = 1.0 / sr
    a = dt / (rc + dt)
    out = [0.0] * len(samples)
    y = 0.0
    for i, x in enumerate(samples):
        y += a * (x - y)
        out[i] = y
    return out


def bandpass(samples, fc, q, sr=RATE):
    out = [0.0] * len(samples)
    y1 = y2 = x1 = x2 = 0.0
    w = max(0.01, min(math.pi - 0.01, 2.0 * math.pi * fc / sr))
    alpha = math.sin(w) / (2.0 * q)
    a0 = 1.0 + alpha
    a1 = -2.0 * math.cos(w)
    a2 = 1.0 - alpha
    for i, x0 in enumerate(samples):
        y0 = (alpha * (x0 - x2) - a1 * y1 - a2 * y2) / a0
        x2, x1 = x1, x0
        y2, y1 = y1, y0
        out[i] = y0
    return out


def trim_active_syllable(samples, sr, target_ms):
    """Finds the voiced core of a spoken syllable and extracts a tight, punchy window."""
    if not samples:
        return samples
    peak = max(abs(s) for s in samples) or 1.0
    thresh = peak * 0.14
    start = 0
    for i, s in enumerate(samples):
        if abs(s) >= thresh:
            start = max(0, i - int(0.008 * sr))
            break
    end = len(samples)
    for i in range(len(samples) - 1, start, -1):
        if abs(samples[i]) >= peak * 0.08:
            end = min(len(samples), i + int(0.014 * sr))
            break
    core = samples[start:end]
    max_len = int(target_ms / 1000.0 * sr)
    if len(core) > max_len:
        core = core[:max_len]
    return core


def shape_envelope(samples, sr=RATE, fade_in_ms=6.0, fade_out_ms=22.0):
    n = len(samples)
    if n == 0:
        return samples
    fi = min(n // 3, int(fade_in_ms / 1000.0 * sr))
    fo = min(n // 2, int(fade_out_ms / 1000.0 * sr))
    out = samples[:]
    for i in range(fi):
        out[i] *= 0.5 * (1.0 - math.cos(math.pi * i / max(1, fi)))
    for i in range(fo):
        idx = n - 1 - i
        out[idx] *= 0.5 * (1.0 - math.cos(math.pi * i / max(1, fo)))
    return out


def n64_retro_warmth(samples, sr=RATE, lp_hz=6800.0, crunch=0.14):
    """Applies subtle N64-era ADPCM/16kHz warmth: soft saturation + mild bandwidth rolloff."""
    # Gentle vintage bandwidth shaping (N64 voice samples typically ran 11-16 kHz)
    warm = one_pole_lp(samples, lp_hz, sr)
    peak = max((abs(s) for s in warm), default=1.0) or 1.0
    out = []
    for s in warm:
        x = s / peak
        # Soft harmonic warmth + tiny bit-depth quantization character
        y = math.tanh(x * (1.0 + crunch * 2.5))
        q = round(y * 160.0) / 160.0
        out.append(y * (1.0 - crunch) + q * crunch)
    return out


def add_wisp_shimmer(samples, shimmer_hz, sr=RATE, amount=0.065):
    """Adds a delicate crystalline lantern-wisp overtone tucked beneath the vocal attack."""
    out = samples[:]
    n = len(out)
    peak = max((abs(s) for s in out), default=1.0) or 1.0
    for i in range(n):
        t = i / sr
        env = min(1.0, t / 0.008) * math.exp(-t / 0.048)
        bell = (
            0.65 * math.sin(2.0 * math.pi * shimmer_hz * t)
            + 0.35 * math.sin(2.0 * math.pi * shimmer_hz * 1.502 * t)
        )
        out[i] += bell * env * peak * amount
    return out


def synthesize_piper(model_path, text, length_scale=0.72, noise_scale=0.667):
    """Runs Piper CLI on a short syllable and returns (samples, sample_rate)."""
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp_wav = tf.name
    try:
        cmd = [
            "piper",
            "-m", str(model_path),
            "-f", tmp_wav,
            "--length-scale", str(length_scale),
            "--noise-scale", str(noise_scale),
        ]
        subprocess.run(cmd, input=text.encode("utf-8"), check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return read_wav_mono(tmp_wav)
    finally:
        if os.path.exists(tmp_wav):
            os.remove(tmp_wav)


def synth_fallback_syllable(seed, dur_s, f0_start, f0_end, formants, noise_amt=0.14):
    """Pure-Python formant fallback if Piper TTS is not installed."""
    rng = random.Random(seed)
    n = int(dur_s * RATE)
    glottal = [0.0] * n
    ph = 0.0
    for i in range(n):
        u = i / max(1, n - 1)
        f0 = f0_start + (f0_end - f0_start) * u
        ph = (ph + f0 / RATE) % 1.0
        g = 0.5 * (1.0 - math.cos(math.pi * ph / 0.42)) if ph < 0.42 else (
            math.cos(math.pi * (ph - 0.42) / 0.32) if ph < 0.58 else 0.0
        )
        glottal[i] = (g - 0.24) + noise_amt * math.exp(-u * 6.0) * rng.uniform(-1.0, 1.0)
    out = [0.0] * n
    for fc, q, gain in formants:
        b = bandpass(glottal, fc, q)
        for i in range(n):
            out[i] += b[i] * gain
    return out, RATE


def build_kit_voices(amy_model):
    """Builds 6 distinct N64 Banjo-Kazooie / Zelda-wisp voice syllables for Kit."""
    # Each entry: (filename, piper_text, pitch_ratio, bend_semitones, shimmer_hz, target_ms, fallback_cfg)
    specs = [
        ("kit_talk_1.wav", "bwee!", 1.62, +2.4, 2180.0, 102, (11, 0.095, 420, 520, [(780, 5, 1.0), (2250, 7, 0.8), (3200, 9, 0.4)])),
        ("kit_talk_2.wav", "kwa!",  1.56, -1.8, 1960.0, 96,  (22, 0.090, 460, 390, [(920, 5, 1.0), (1680, 7, 0.8), (2850, 9, 0.4)])),
        ("kit_talk_3.wav", "peep!", 1.68, +1.5, 2420.0, 88,  (33, 0.084, 490, 560, [(620, 6, 0.9), (2480, 8, 0.9), (3400, 9, 0.35)])),
        ("kit_talk_4.wav", "nyeh!", 1.54, -2.5, 1840.0, 100, (44, 0.094, 440, 365, [(840, 5, 1.0), (2050, 7, 0.85), (3050, 9, 0.4)])),
        ("kit_talk_5.wav", "meep!", 1.64, +0.8, 2290.0, 92,  (55, 0.088, 455, 495, [(680, 5, 0.9), (2350, 7, 0.85), (3280, 9, 0.35)])),
        ("kit_talk_6.wav", "twa!",  1.60, +3.0, 2080.0, 96,  (66, 0.092, 430, 540, [(880, 5, 1.0), (1820, 7, 0.8), (2980, 9, 0.4)])),
    ]
    for fname, word, ratio, bend, shimmer_hz, target_ms, fb in specs:
        if amy_model and amy_model.exists():
            raw, sr = synthesize_piper(amy_model, word, length_scale=0.68, noise_scale=0.65)
            # Resample from Piper's native rate (16kHz for low) to RATE while applying N64 pitch shift + bend
            eff_ratio = ratio * (sr / RATE)
            trimmed = trim_active_syllable(raw, sr, target_ms * ratio * 1.15)
            shifted = resample_pitch_bend(trimmed, eff_ratio, bend)
        else:
            shifted, _ = synth_fallback_syllable(*fb)
        max_n = int(target_ms / 1000.0 * RATE)
        if len(shifted) > max_n:
            shifted = shifted[:max_n]
        sig = one_pole_hp(shifted, 210.0, RATE)
        sig = n64_retro_warmth(sig, RATE, lp_hz=6600.0, crunch=0.14)
        sig = add_wisp_shimmer(sig, shimmer_hz, RATE, amount=0.055)
        sig = shape_envelope(sig, RATE, fade_in_ms=5.0, fade_out_ms=20.0)
        save_wav(OUT / fname, sig, RATE, peak=0.86)


def build_corvin_voices(ryan_model):
    """Builds 4 deep, weathered N64 hooded-elder mumbles for Corvin."""
    specs = [
        ("corvin_talk_1.wav", "morr.", 0.84, -1.6, 118, (101, 0.115, 132, 112, [(420, 5, 1.0), (1020, 7, 0.7), (2200, 9, 0.25)])),
        ("corvin_talk_2.wav", "voh.",  0.80, -1.2, 115, (102, 0.112, 126, 110, [(460, 5, 1.0), (960, 7, 0.65), (2100, 9, 0.25)])),
        ("corvin_talk_3.wav", "humm.", 0.82, -2.0, 120, (103, 0.118, 120, 104, [(360, 5, 1.0), (1120, 7, 0.6), (2050, 9, 0.22)])),
        ("corvin_talk_4.wav", "groh.", 0.78, -1.4, 114, (104, 0.110, 130, 114, [(490, 5, 1.0), (1050, 7, 0.65), (2180, 9, 0.25)])),
    ]
    for fname, word, ratio, bend, target_ms, fb in specs:
        if ryan_model and ryan_model.exists():
            raw, sr = synthesize_piper(ryan_model, word, length_scale=0.82, noise_scale=0.60)
            eff_ratio = ratio * (sr / RATE)
            trimmed = trim_active_syllable(raw, sr, target_ms * ratio * 1.15)
            shifted = resample_pitch_bend(trimmed, eff_ratio, bend)
        else:
            shifted, _ = synth_fallback_syllable(*fb)
        max_n = int(target_ms / 1000.0 * RATE)
        if len(shifted) > max_n:
            shifted = shifted[:max_n]
        sig = one_pole_hp(shifted, 75.0, RATE)
        sig = n64_retro_warmth(sig, RATE, lp_hz=2900.0, crunch=0.16)
        sig = shape_envelope(sig, RATE, fade_in_ms=7.0, fade_out_ms=26.0)
        save_wav(OUT / fname, sig, RATE, peak=0.82)


def build_page_ticks():
    """Builds 2 gentle, warm quill-on-parchment ticks for Maren's journal pages."""
    for idx, (seed, center_hz) in enumerate([(701, 2150.0), (702, 2480.0)], start=1):
        rng = random.Random(seed)
        n = int(0.038 * RATE)
        noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
        scratch = bandpass(noise, center_hz, 2.2, RATE)
        body = bandpass(noise, 680.0, 1.8, RATE)
        out = []
        for i in range(n):
            t = i / RATE
            env = min(1.0, t / 0.003) * math.exp(-t / 0.011)
            # Subtle soft wooden quill tap + crisp paper grain
            tap = math.sin(2.0 * math.pi * (920.0 + idx * 140.0) * t) * math.exp(-t / 0.006) * 0.22
            out.append((scratch[i] * 0.8 + body[i] * 0.35 + tap) * env)
        out = shape_envelope(out, RATE, fade_in_ms=2.0, fade_out_ms=10.0)
        save_wav(OUT / f"page_tick_{idx}.wav", out, RATE, peak=0.62)


def render_preview(preview_dir):
    """Renders realistic sentence previews of Kit & Corvin speaking so we can audition them."""
    preview_dir = Path(preview_dir)
    preview_dir.mkdir(parents=True, exist_ok=True)

    def make_sentence_preview(name, files, text, base_step_ms, pitch_min, pitch_max):
        clips = [read_wav_mono(OUT / f)[0] for f in files]
        rng = random.Random(42)
        total = []
        pos_ms = 0.0
        # Render phrase syllable-by-syllable like dialogue.gd
        syllable_idx = 0
        for ch_i, ch in enumerate(text):
            if ch in ".!?":
                pos_ms += 170.0
                continue
            if ch == ",":
                pos_ms += 95.0
                continue
            if ch == " ":
                pos_ms += 38.0
                continue
            if ch_i % 3 != 0:
                continue
            clip = clips[syllable_idx % len(clips)]
            syllable_idx += 1
            # Slight rising inflection near '?' or '!'
            look = text[ch_i : ch_i + 10]
            pitch = rng.uniform(pitch_min, pitch_max)
            if "?" in look:
                pitch *= 1.09
            elif "!" in look:
                pitch *= 1.06
            shifted = resample_cubic(clip, pitch)
            start = int(pos_ms / 1000.0 * RATE)
            need = start + len(shifted)
            if len(total) < need:
                total.extend([0.0] * (need - len(total)))
            for k, v in enumerate(shifted):
                total[start + k] += v * 0.85
            pos_ms += base_step_ms + rng.uniform(-8.0, 12.0)
        total.extend([0.0] * int(0.15 * RATE))
        save_wav(preview_dir / name, total, RATE, peak=0.88)

    make_sentence_preview(
        "kit_preview.wav",
        [f"kit_talk_{i}.wav" for i in range(1, 7)],
        "Up. Now. Something's wrong! It's me, Kit. Tap me if you get lost?",
        base_step_ms=76.0,
        pitch_min=0.94,
        pitch_max=1.10,
    )
    make_sentence_preview(
        "corvin_preview.wav",
        [f"corvin_talk_{i}.wav" for i in range(1, 5)],
        "You again. Her little sweeper. Bring me every gem.",
        base_step_ms=98.0,
        pitch_min=0.94,
        pitch_max=1.05,
    )


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--piper-dir", type=Path, default=None, help="Directory containing Piper .onnx voice models")
    ap.add_argument("--preview-dir", type=Path, default=None, help="Optional directory to write sentence previews")
    args = ap.parse_args()

    has_piper = shutil.which("piper") is not None
    amy = (args.piper_dir / "en_US-amy-low.onnx") if (has_piper and args.piper_dir) else None
    ryan = (args.piper_dir / "en_US-ryan-low.onnx") if (has_piper and args.piper_dir) else None
    print("Engine:", "Piper neural TTS + N64 DSP" if (amy and amy.exists()) else "Pure-Python formant fallback")
    build_kit_voices(amy)
    build_corvin_voices(ryan)
    build_page_ticks()
    if args.preview_dir:
        render_preview(args.preview_dir)


if __name__ == "__main__":
    main()
