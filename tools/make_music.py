#!/usr/bin/env python3
"""Makes the shrine's music, art/music/castle_theme.ogg, from scratch, so it needs no credit line:
    python3 tools/make_music.py            (needs numpy and ffmpeg)

castle_theme.ogg  "Lanternvale Court", an original stately minuet in 3/4 for the shrine,
                  the hub where a new game starts. It is written in the style of old
                  console castle music: a bright pulse-wave lead plucked like a
                  harpsichord, a softer pulse harmony on the beats, and a stepped
                  triangle-wave bass that walks a note per beat. 32 bars in G major
                  (A, A again, a turn to E minor, A to close), about 48 seconds, and the
                  last bar leads straight back into the first, so it loops with no seam.

Easy tweaks: BPM (speed), LEAD_DUTY (0.125 thin and bright, 0.25 classic, 0.5 round and
hollow), ECHO (0 for a dry NES sound), and the bars in MELODY and BASS."""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

RATE = 44100
BPM = 116            # quarter notes a minute; a bar is three of them
LEAD_DUTY = 0.25
ALTO_DUTY = 0.125
ECHO = 0.22          # how loud the room echo is; 0 turns it off
OUT = Path(__file__).resolve().parent.parent / "art" / "music" / "castle_theme.ogg"

BEAT = 60 / BPM
EIGHTH = BEAT / 2
BAR = 3 * BEAT

NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name: str) -> int:
    """'F#5' -> 78."""
    letter, rest = name[0], name[1:]
    shift = 0
    while rest and rest[0] in "#b":
        shift += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    return 12 * (int(rest) + 1) + NAMES[letter] + shift


def freq(m: int) -> float:
    return 440.0 * 2 ** ((m - 69) / 12)


# The tune, bar by bar, as (note, eighths). A bar is six eighths; "r" is a rest.
A1 = [  # the opening phrase, ending on the dominant
    [("D5", 2), ("G5", 1), ("A5", 1), ("B5", 2)],
    [("A5", 3), ("G5", 1), ("F#5", 2)],
    [("G5", 1), ("F#5", 1), ("E5", 2), ("B4", 2)],
    [("E5", 2), ("G5", 1), ("F#5", 1), ("E5", 2)],
    [("D5", 2), ("B4", 1), ("C5", 1), ("D5", 2)],
    [("E5", 1), ("C5", 1), ("A4", 2), ("F#5", 2)],
    [("G5", 3), ("F#5", 1), ("E5", 1), ("D5", 1)],
    [("C5", 1), ("B4", 1), ("A4", 4)],
]
A2_END = [  # the answer, climbing to the high C and closing at home
    [("G5", 1), ("A5", 1), ("B5", 2), ("E5", 2)],
    [("C6", 2), ("B5", 1), ("A5", 1), ("G5", 2)],
    [("B5", 2), ("A5", 1), ("G5", 1), ("F#5", 1), ("G5", 1)],
    [("A5", 3), ("C6", 1), ("F#5", 2)],
    [("G5", 2), ("D5", 1), ("B4", 1), ("G4", 2)],
]
B = [  # the middle: a turn to E minor and a rising sequence home
    [("E5", 2), ("B4", 1), ("E5", 1), ("G5", 2)],
    [("F#5", 3), ("E5", 1), ("D#5", 2)],
    [("E5", 1), ("F#5", 1), ("G5", 1), ("A5", 1), ("B5", 2)],
    [("C6", 2), ("B5", 1), ("A5", 1), ("E5", 2)],
    [("F#5", 2), ("A5", 1), ("F#5", 1), ("D5", 2)],
    [("G5", 2), ("B5", 1), ("G5", 1), ("D5", 2)],
    [("E5", 1), ("G5", 1), ("C6", 2), ("G5", 2)],
    [("F#5", 2), ("E5", 1), ("D5", 1), ("C5", 2)],
]
INTO_B = [("G4", 2), ("A4", 1), ("B4", 1), ("D#5", 2)]     # bar 16 turns toward E minor
INTO_TOP = [("G4", 2), ("A4", 1), ("B4", 1), ("C5", 2)]    # bar 32 walks back up to bar 1

MELODY = A1 + A1[:2] + A2_END + [INTO_B] + B + A1[:2] + A2_END + [INTO_TOP]

# The bass, a quarter note on each beat, and the chord on each beat for the harmony.
A1_BASS = [
    (["G2", "B2", "D3"], ["G", "G", "G"]),
    (["F#2", "A2", "D3"], ["D", "D", "D"]),
    (["E2", "G2", "B2"], ["Em", "Em", "Em"]),
    (["C3", "B2", "A2"], ["C", "C", "C"]),
    (["D2", "G2", "B2"], ["G", "G", "G"]),
    (["A2", "C3", "D3"], ["Am", "Am", "D"]),
    (["G2", "D3", "B2"], ["G", "G", "G"]),
    (["D2", "F#2", "A2"], ["D7", "D", "D"]),
]
A2_END_BASS = [
    (["E2", "B2", "E3"], ["Em", "Em", "Em"]),
    (["C3", "B2", "A2"], ["C", "C", "C"]),
    (["D2", "A2", "D3"], ["G", "G", "D"]),
    (["D2", "F#2", "C3"], ["D7", "D7", "D7"]),
    (["G2", "D3", "B2"], ["G", "G", "G"]),
]
INTO_B_BASS = (["G2", "A2", "B2"], ["G", "G", "B7"])
B_BASS = [
    (["E2", "G2", "B2"], ["Em", "Em", "Em"]),
    (["B2", "A2", "F#2"], ["B7", "B7", "B7"]),
    (["E2", "F#2", "G2"], ["Em", "Em", "Em"]),
    (["A2", "C3", "E3"], ["Am", "Am", "Am"]),
    (["D3", "A2", "F#2"], ["D", "D", "D"]),
    (["G2", "D3", "B2"], ["G", "G", "G"]),
    (["C3", "E3", "A2"], ["C", "C", "A7"]),
    (["D2", "F#2", "A2"], ["D7", "D7", "D7"]),
]
INTO_TOP_BASS = (["G2", "B2", "D3"], ["G", "G", "D7"])

BASS = A1_BASS + A1_BASS[:2] + A2_END_BASS + [INTO_B_BASS] + B_BASS + A1_BASS[:2] + A2_END_BASS + [INTO_TOP_BASS]

CHORDS = {  # pitch classes
    "G": [7, 11, 2], "D": [2, 6, 9], "D7": [2, 6, 9, 0], "Em": [4, 7, 11], "C": [0, 4, 7],
    "Am": [9, 0, 4], "B7": [11, 3, 6, 9], "A7": [9, 1, 4, 7],
}


# --- the NES-like voices -------------------------------------------------------------

def pulse(f: float, n: int, duty: float, phase0: float = 0.0) -> np.ndarray:
    phase = (phase0 + f * np.arange(n) / RATE) % 1.0
    return np.where(phase < duty, 1.0, -1.0)


def triangle(f: float, n: int) -> np.ndarray:
    phase = (f * np.arange(n) / RATE) % 1.0
    tri = 1 - 4 * np.abs(phase - 0.5)          # -1..1
    return np.round((tri + 1) * 7.5) / 7.5 - 1  # 16 steps, like the NES triangle


def pluck(n: int, decay: float, floor: float, release: int) -> np.ndarray:
    """A harpsichord-like shape: a fast attack, a fall to a lower level, then a short fade."""
    t = np.arange(n) / RATE
    env = floor + (1 - floor) * np.exp(-t / decay)
    env[: min(n, 60)] *= np.linspace(0, 1, min(n, 60))
    if release:
        env[-release:] *= np.linspace(1, 0, release)
    return env


def place(track: np.ndarray, start: float, sound: np.ndarray) -> None:
    """Mixes a sound in at a time; anything past the end wraps to the start, for the loop."""
    i = int(round(start * RATE))
    for k in range(0, len(sound), len(track)):
        piece = sound[k:k + len(track)]
        j = (i + k) % len(track)
        end = min(len(track), j + len(piece))
        track[j:end] += piece[: end - j]
        rest = len(piece) - (end - j)
        if rest > 0:
            track[:rest] += piece[end - j:]


def main() -> None:
    assert len(MELODY) == len(BASS) == 32
    for bar_number, bar in enumerate(MELODY, 1):
        assert sum(d for _, d in bar) == 6, f"bar {bar_number} isn't three beats"
    total = int(round(len(MELODY) * BAR * RATE))
    lead = np.zeros(total)
    alto = np.zeros(total)
    bass = np.zeros(total)

    # The lead: each note plucked, with a touch of vibrato on the long ones.
    t = 0.0
    melody_at = []                                  # (start, end, midi) to keep the harmony under it
    for bar in MELODY:
        for name, eighths in bar:
            length = eighths * EIGHTH
            if name != "r":
                m = midi(name)
                n = int(length * RATE * 0.92)
                f = freq(m)
                if eighths >= 3:
                    tt = np.arange(n) / RATE
                    wobble = 1 + 0.006 * np.sin(2 * np.pi * 5.2 * tt) * np.clip((tt - 0.25) * 3, 0, 1)
                    phase = np.cumsum(f * wobble / RATE) % 1.0
                    wave_ = np.where(phase < LEAD_DUTY, 1.0, -1.0)
                else:
                    wave_ = pulse(f, n, LEAD_DUTY)
                place(lead, t, 0.30 * wave_ * pluck(n, 0.18, 0.35, 900))
                melody_at.append((t, t + length, m))
            t += length

    def melody_note(at: float) -> int:
        for start, end, m in melody_at:
            if start <= at < end:
                return m
        return 79

    # The harmony and the bass, a note on each beat.
    alto_note = midi("B4")
    for bar_index, (bass_notes, chords) in enumerate(BASS):
        for beat in range(3):
            at = bar_index * BAR + beat * BEAT
            m = midi(bass_notes[beat])
            n = int(BEAT * RATE * 0.96)
            env = np.ones(n)
            env[-400:] = np.linspace(1, 0, 400)
            env[:40] = np.linspace(0, 1, 40)
            place(bass, at, 0.42 * triangle(freq(m), n) * env)
            if beat == 0:
                continue                             # the harmony rests on the downbeat: oom-pah-pah
            top = melody_note(at) - 3
            choices = [c for c in range(midi("G4"), midi("E5") + 1)
                       if c % 12 in CHORDS[chords[beat]] and c <= top]
            if not choices:
                continue
            alto_note = min(choices, key=lambda c: (abs(c - alto_note), -c))
            n = int(BEAT * RATE * 0.55)
            place(alto, at, 0.16 * pulse(freq(alto_note), n, ALTO_DUTY) * pluck(n, 0.08, 0.2, 500))

    mix = lead + alto + bass
    # A small room: two quiet echoes, wrapped round the loop like everything else.
    if ECHO:
        dry = mix.copy()
        for delay, gain in [(0.21, ECHO), (0.42, ECHO * 0.45)]:
            mix += gain * np.roll(dry, int(delay * RATE))
    mix -= np.mean(mix)
    mix *= 0.85 / np.max(np.abs(mix))
    mix *= 0.42     # square waves sound loud: this sits it level with the other music
    pcm = (mix * 32767).astype("<i2")

    OUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "castle_theme.wav"
        with wave.open(str(wav), "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav),
                        "-c:a", "libvorbis", "-q:a", "5", str(OUT)], check=True)
    print(f"Wrote {OUT} ({total / RATE:.1f} s)")


if __name__ == "__main__":
    main()
