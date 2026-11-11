"""Generates Orbit Eats' placeholder sound effects and the Moon music loop.

Pure Python (no numpy). Run from the project root:
    python tools/gen_audio.py
Writes 22.05 kHz mono 16-bit WAVs into assets/audio/. These are original,
synthesized sounds meant as stand-ins until real audio is made; swap any file
for a recorded one with the same name.
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")


def write_wav(path, samples, peak=0.85):
    m = max(1e-9, max(abs(s) for s in samples))
    scale = peak / m if m > peak else 1.0
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * scale)) * 32767)) for s in samples))
    print("wrote", os.path.relpath(path), f"{len(samples) / RATE:.2f}s")


def env(i, n, attack=0.005, decay=None):
    """Simple attack + exponential decay envelope."""
    t = i / RATE
    a = min(1.0, t / attack) if attack > 0 else 1.0
    if decay is None:
        decay = n / RATE / 4
    return a * math.exp(-t / decay)


def tone(freq, dur, harmonics=((1, 1.0),), attack=0.005, decay=None, sweep_to=None, vol=1.0):
    n = int(dur * RATE)
    out = []
    phase = 0.0
    for i in range(n):
        f = freq if sweep_to is None else freq + (sweep_to - freq) * (i / n)
        phase += 2 * math.pi * f / RATE
        s = sum(a * math.sin(phase * h) for h, a in harmonics)
        out.append(s * env(i, n, attack, decay) * vol)
    return out


def noise(dur, decay, vol=1.0, lowpass=0.5, seed=1):
    rnd = random.Random(seed)
    n = int(dur * RATE)
    out, y = [], 0.0
    for i in range(n):
        y += lowpass * (rnd.uniform(-1, 1) - y)
        out.append(y * env(i, n, 0.001, decay) * vol)
    return out


def mix(*parts, offsets=None):
    offsets = offsets or [0] * len(parts)
    n = max(int(o * RATE) + len(p) for p, o in zip(parts, offsets))
    out = [0.0] * n
    for p, o in zip(parts, offsets):
        start = int(o * RATE)
        for i, s in enumerate(p):
            out[start + i] += s
    return out


def note(name):
    names = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    semis = names[name[0]] + (1 if "#" in name else 0)
    octave = int(name[-1])
    return 440.0 * 2 ** ((semis + (octave - 4) * 12) / 12)


# --- Sound effects -----------------------------------------------------------

def sfx():
    bell = ((1, 1.0), (2, 0.5), (3, 0.2), (4.2, 0.15))
    write_wav(f"{OUT}/sfx/coin.wav", tone(1320, 0.35, bell, decay=0.08))
    write_wav(f"{OUT}/sfx/pad_tick.wav", tone(1760, 0.08, ((1, 1.0), (2, 0.3)), decay=0.02, vol=0.5))
    write_wav(f"{OUT}/sfx/pickup.wav", tone(320, 0.09, ((1, 1.0), (2, 0.3)), decay=0.03, sweep_to=760))
    write_wav(f"{OUT}/sfx/drop.wav", tone(620, 0.09, ((1, 1.0), (2, 0.2)), decay=0.03, sweep_to=300))
    arp = [tone(note(n), 0.12, bell, decay=0.08) for n in ("C5", "E5", "G5")]
    arp.append(tone(note("C6"), 0.6, bell, decay=0.22))
    write_wav(f"{OUT}/sfx/unlock.wav", mix(*arp, offsets=[0, 0.09, 0.18, 0.27]))
    write_wav(f"{OUT}/sfx/happy.wav", mix(tone(660, 0.1, ((1, 1), (3, 0.2)), decay=0.04),
                                         tone(990, 0.16, ((1, 1), (3, 0.2)), decay=0.06), offsets=[0, 0.08]))
    write_wav(f"{OUT}/sfx/sad.wav", tone(440, 0.35, ((1, 1), (3, 0.3)), decay=0.15, sweep_to=300))
    write_wav(f"{OUT}/sfx/robot.wav", mix(tone(880, 0.07, ((1, 1), (3, 0.5), (5, 0.3)), decay=0.05),
                                         tone(1175, 0.09, ((1, 1), (3, 0.5), (5, 0.3)), decay=0.05), offsets=[0, 0.09]))
    write_wav(f"{OUT}/sfx/toasty.wav", mix(noise(0.3, 0.08, 0.6, 0.9, seed=7),
                                          tone(1568, 0.3, bell, decay=0.1, vol=0.6), offsets=[0, 0.05]))
    write_wav(f"{OUT}/sfx/popup.wav", tone(523, 0.18, ((1, 1), (2, 0.4)), decay=0.06, sweep_to=784, vol=0.8))
    write_wav(f"{OUT}/sfx/jump.wav", mix(tone(300, 0.45, ((1, 1), (2, 0.3)), attack=0.02, decay=0.2, sweep_to=900, vol=0.7),
                                        noise(0.4, 0.15, 0.4, 0.6, seed=5)))
    write_wav(f"{OUT}/sfx/thud.wav", mix(tone(140, 0.25, ((1, 1),), decay=0.07, sweep_to=50),
                                        noise(0.2, 0.05, 0.5, 0.2, seed=3)))


# --- Music: a chill lo-fi loop for the Moon ----------------------------------

MOON = {"bpm": 78, "chords": [("C4", "E4", "G4", "B4"), ("A3", "C4", "E4", "G4"), ("F3", "A3", "C4", "E4"), ("G3", "B3", "D4", "E4")],
        "roots": ["C2", "A1", "F1", "G1"], "chimes": 3, "scale": ["C6", "D6", "E6", "G6", "A6"], "seed": 42, "drums": 1.0}
# Frostbite Station: slower, twinklier, softer drums.
ICE = {"bpm": 68, "chords": [("F3", "A3", "C4", "E4"), ("D3", "F3", "A3", "C4"), ("A#2", "D3", "F3", "A3"), ("C3", "E3", "G3", "A3")],
       "roots": ["F1", "D1", "A#0", "C1"], "chimes": 6, "scale": ["F6", "G6", "A6", "C7", "D7"], "seed": 7, "drums": 0.6}
# Nimbus Station: dreamy, airy synth pads over light drums.
GAS = {"bpm": 72, "chords": [("D3", "F#3", "A3", "E4"), ("B2", "D3", "F#3", "A3"), ("G2", "B2", "D3", "F#3"), ("A2", "C#3", "E3", "B3")],
       "roots": ["D2", "B1", "G1", "A1"], "chimes": 4, "scale": ["D6", "E6", "F#6", "A6", "B6"], "seed": 11, "drums": 0.45, "pad": 0.09}
# Magma Market: punchy, drum-heavy minor groove.
LAVA = {"bpm": 90, "chords": [("A3", "C4", "E4", "G4"), ("F3", "A3", "C4", "E4"), ("D3", "F3", "A3", "C4"), ("E3", "G#3", "B3", "D4")],
        "roots": ["A1", "F1", "D1", "E1"], "chimes": 2, "scale": ["A5", "C6", "D6", "E6", "G6"], "seed": 23, "drums": 1.7}


def music(name="moon", p=MOON):
    bpm = p["bpm"]
    beat = 60 / bpm
    bars = 8
    n = int(bars * 4 * beat * RATE)
    buf = [0.0] * n

    def add(samples, at_seconds, vol=1.0):
        start = int(at_seconds * RATE)
        for i, s in enumerate(samples):
            buf[(start + i) % n] += s * vol  # wrap tails so the loop is seamless

    keys = ((1, 1.0), (2, 0.35), (3, 0.08))
    chords = p["chords"]
    roots = p["roots"]
    rnd = random.Random(p["seed"])
    dv = p["drums"]
    for bar in range(bars):
        chord = chords[(bar // 2) % 4]
        t0 = bar * 4 * beat
        # soft electric-piano chords, gently strummed
        for k, chord_note in enumerate(chord):
            add(tone(note(chord_note), 4 * beat, keys, attack=0.03, decay=1.6), t0 + k * 0.015, 0.12)
            if p.get("pad"):
                # airy detuned pad swelling in under the keys
                for detune in (0.997, 1.004):
                    add(tone(note(chord_note) * 2 * detune, 4 * beat, ((1, 1), (2, 0.15)), attack=1.2, decay=2.5), t0, p["pad"])
        # bass on beats 1 and 3
        for b in (0, 2):
            add(tone(note(roots[(bar // 2) % 4]), 1.6 * beat, ((1, 1), (2, 0.2)), attack=0.01, decay=0.5), t0 + b * beat, 0.35)
        # drums: kick 1 & 3, snare 2 & 4, swung hats
        for b in range(4):
            if b in (0, 2):
                add(tone(110, 0.3, ((1, 1),), attack=0.002, decay=0.08, sweep_to=45), t0 + b * beat, 0.5 * dv)
            else:
                add(noise(0.25, 0.06, 1.0, 0.35, seed=bar * 4 + b), t0 + b * beat, 0.18 * dv)
            for h, swing in ((0, 0.0), (1, 0.62)):
                add(noise(0.05, 0.012, 1.0, 0.95, seed=bar * 13 + b * 3 + h), t0 + (b + h * swing) * beat, 0.06 * dv)
        # twinkly chimes from the pentatonic scale
        for _ in range(p["chimes"]):
            pick = rnd.choice(p["scale"])
            when = t0 + rnd.choice([0.5, 1.5, 2.5, 3.0, 3.5]) * beat
            add(tone(note(pick), 1.2, ((1, 1), (2.76, 0.3), (5.4, 0.1)), attack=0.002, decay=0.35), when, 0.07)
    # vinyl crackle
    crackle = random.Random(9)
    for i in range(0, n, 1):
        if crackle.random() < 0.0009:
            buf[i] += crackle.uniform(-0.25, 0.25)
    # warm it up with a gentle low-pass. Run the filter over the loop once
    # without writing first, so its state at the start matches the end and
    # the loop point stays seamless.
    y = 0.0
    for i in range(n):
        y += 0.35 * (buf[i] - y)
    for i in range(n):
        y += 0.35 * (buf[i] - y)
        buf[i] = y
    write_wav(f"{OUT}/music/{name}_loop.wav", buf, peak=0.6)


if __name__ == "__main__":
    sfx()
    music("moon", MOON)
    music("ice", ICE)
    music("gas", GAS)
    music("lava", LAVA)
