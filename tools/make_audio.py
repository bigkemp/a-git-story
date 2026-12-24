#!/usr/bin/env python3
"""Composes and renders all of A Git Story's audio from code: fantasy music loops (harp, lute,
flute, strings, choir, cello, horns, bells and frame drums in a hall) and the sound effects, all in
stereo. Each sky mood has its own track. Writes .ogg files to assets/audio/.

Run: python3 tools/make_audio.py [music|sfx]   (needs numpy and ffmpeg)
"""
import os
import subprocess
import sys
import wave
import numpy as np

RATE = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(7)
NOTE = {"C": -9, "C#": -8, "D": -7, "D#": -6, "Eb": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1,
        "Ab": -1, "A": 0, "A#": 1, "Bb": 1, "B": 2}


def hz(name, octave=0):
    """'D4' -> frequency."""
    n, o = name[:-1], int(name[-1]) + octave
    return 440.0 * 2 ** ((NOTE[n] + (o - 4) * 12) / 12)


def axis(sec):
    return np.arange(int(sec * RATE)) / RATE


def adsr(n, a, d, s, r):
    a, d, r = (max(1, int(v * RATE)) for v in (a, d, r))
    x = np.arange(n)
    e = np.interp(x, [0, a, a + d, max(a + d + 1, n - r), n], [0, 1, s, s, 0])
    return e


def band(x, lo, hi):
    """Smooth band-pass by FFT; lo/hi in Hz (0 / None for open ends)."""
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    g = np.ones_like(f)
    if lo:
        g *= 1 / (1 + (lo / np.maximum(f, 1e-6)) ** 4)
    if hi:
        g *= 1 / (1 + (f / hi) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def noise(sec, lo=0, hi=None):
    return band(rng.uniform(-1, 1, int(sec * RATE)), lo, hi)


# --- Instruments ---------------------------------------------------------------------------------

def harp(f, sec, bright=0.6):
    """A plucked string: stiff partials that die faster the higher they are, and a finger click."""
    t = axis(sec)
    x = np.zeros_like(t)
    for h in range(1, 15):
        fh = f * h * np.sqrt(1 + 0.00012 * h * h)
        if fh > RATE * 0.45:
            break
        amp = np.sin(np.pi * h * 0.21) / h ** (1.55 - bright * 0.7)
        x += amp * np.sin(2 * np.pi * fh * t + h * 0.7) * np.exp(-t * (1.1 + f / 420 + h * (1.5 - bright * 0.7)))
    x[:400] += rng.uniform(-1, 1, min(400, len(x)))[: len(x[:400])] * np.linspace(0.12, 0, 400)[: len(x[:400])]
    return x * np.interp(t, [0, 0.003, sec - 0.05, sec], [0, 1, 1, 0])


def flute(f, sec):
    t = axis(sec)
    vib = 1 + 0.005 * np.sin(2 * np.pi * 5.1 * t) * np.clip((t - 0.18) * 4, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * vib) / RATE
    air = noise(sec, f * 0.8, f * 3.5) * 0.35
    x = np.sin(ph) + 0.32 * np.sin(2 * ph + 0.4) + 0.12 * np.sin(3 * ph) + 0.04 * np.sin(4 * ph)
    return (x + air * (0.35 + 0.9 * np.exp(-t * 22))) * adsr(len(t), 0.055, 0.12, 0.82, 0.13)


def bowed(f, sec, attack=0.35, bright=1500):
    """A string section: five detuned saws, softened, swelling in. Returns stereo."""
    t = axis(sec)
    out = np.zeros((len(t), 2))
    for k, det in enumerate((-0.0042, -0.0019, 0.0, 0.0023, 0.0046)):
        vib = 1 + det + 0.0028 * np.sin(2 * np.pi * (4.6 + k * 0.31) * t + k)
        ph = np.cumsum(f * vib) / RATE + k * 0.37
        saw = 2 * (ph % 1) - 1
        pan = (k + 0.5) / 5
        out[:, 0] += saw * np.sqrt(1 - pan)
        out[:, 1] += saw * np.sqrt(pan)
    for c in (0, 1):
        out[:, c] = band(out[:, c], 60, bright)
    return out * adsr(len(t), attack, 0.1, 0.95, min(0.6, sec * 0.35))[:, None] * 0.4


def choir(f, sec):
    """Far voices singing 'ah': a buzzy source through three formants."""
    t = axis(sec)
    x = np.zeros_like(t)
    for det in (-0.005, 0.0, 0.006):
        vib = 1 + det + 0.006 * np.sin(2 * np.pi * (4.9 + det * 60) * t)
        ph = np.cumsum(f * vib) / RATE
        x += 2 * (ph % 1) - 1
    y = band(x, 500, 900) + 0.6 * band(x, 1000, 1300) + 0.25 * band(x, 2400, 2900) + 0.4 * band(x, 100, 320)
    return y * adsr(len(t), 0.5, 0.1, 0.95, 0.6) * 0.5


def cello(f, sec):
    t = axis(sec)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t * 3, 0, 1)
    ph = np.cumsum(f * vib) / RATE
    x = band(2 * (ph % 1) - 1, 50, 900) + 0.3 * np.sin(2 * np.pi * ph)
    return x * adsr(len(t), 0.07, 0.2, 0.75, 0.16)


def horn(f, sec, attack=0.05):
    t = axis(sec)
    ph = 2 * np.pi * np.cumsum(f * (1 + 0.002 * np.sin(2 * np.pi * 5 * t))) / RATE
    bright = np.clip(t / (attack * 2.5), 0, 1)
    x = sum(np.sin(h * ph) * bright ** (h * 0.35) / h ** 1.25 for h in range(1, 9))
    return x * adsr(len(t), attack, 0.12, 0.78, 0.16)


def bell(f, sec):
    t = axis(sec)
    x = np.zeros_like(t)
    for r, a, d in ((1, 1, 2.4), (2.0, 0.55, 3.4), (2.76, 0.4, 4.6), (5.4, 0.22, 8), (8.93, 0.1, 13)):
        if f * r < RATE * 0.45:
            x += a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * d)
    return x * np.interp(t, [0, 0.002, sec - 0.03, sec], [0, 1, 1, 0])


def drum(sec=0.5, pitch=72, skin=0.3, ring=8):
    t = axis(sec)
    f = pitch * (1 + 1.1 * np.exp(-t * 34))
    x = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * ring)
    return x + noise(sec, 700, 5200) * np.exp(-t * 42) * skin * 3


def shaker(sec=0.12):
    t = axis(sec)
    return noise(sec, 5200, 12000) * np.exp(-t * 34) * np.clip(t * 120, 0, 1) * 3


# --- The hall ------------------------------------------------------------------------------------

def room(sec, dark):
    """A stereo impulse response: early slaps, then a dense tail that darkens as it dies."""
    n = int(sec * RATE)
    t = np.arange(n) / RATE
    ir = np.zeros((n, 2))
    r = np.random.default_rng(99)
    for c in (0, 1):
        w = r.normal(0, 1, n) * np.exp(-t * 6.9 / sec)
        lo = band(w, 160, dark)
        hi = band(w, dark, 9000) * np.exp(-t * 7)
        ir[:, c] = (lo + 0.5 * hi) * np.clip(t * 60, 0, 1)
        for d, g in ((0.013, 3), (0.021, 2.4), (0.034, 2), (0.047, 1.5)):
            ir[int((d + c * 0.003) * RATE), c] += g
    return ir / np.sqrt((ir ** 2).sum(0))


def wet(x, sec=2.2, dark=2600, mix=0.3, loop=True):
    """Convolve with the hall. For loops the tail wraps round to the start, so they join unheard."""
    ir = room(sec, dark)
    n = len(x) if loop else len(x) + len(ir)
    out = np.empty((n, 2))
    for c in (0, 1):
        k = np.zeros(n)
        for i in range(0, len(ir), n):
            seg = ir[i:i + n, c]
            k[: len(seg)] += seg
        out[:, c] = np.fft.irfft(np.fft.rfft(x[:, c], n) * np.fft.rfft(k, n), n)
    dry = x if loop else np.vstack([x, np.zeros((len(ir), 2))])
    return dry * (1 - mix * 0.5) + out * mix


class Score:
    """A looping stereo mix; notes that ring past the end wrap round to the start."""

    def __init__(self, beats, bpm):
        self.beat = 60.0 / bpm
        self.n = int(round(beats * self.beat * RATE))
        self.x = np.zeros((self.n, 2))

    def add(self, snd, beat, gain, pan=0.5, loose=0.0):
        if snd.ndim == 1:
            snd = np.stack([snd * np.cos(pan * np.pi / 2), snd * np.sin(pan * np.pi / 2)], 1) * 1.25
        at = int((beat * self.beat + rng.uniform(-loose, loose)) * RATE)
        pos = 0
        while pos < len(snd):
            i = (at + pos) % self.n
            k = min(len(snd) - pos, self.n - i)
            self.x[i:i + k] += snd[pos:pos + k] * gain
            pos += k

    def line(self, notes, play, gain, pan=0.5, start=0.0, octave=0, hold=0.97, extra=0.0):
        b = start
        for note, d in notes:
            if note:
                self.add(play(hz(note, octave), d * self.beat * hold + extra), b, gain * rng.uniform(0.9, 1.06), pan, 0.008)
            b += d
        return b

    def master(self, loud=0.19, **hall):
        x = wet(self.x, **hall)
        x -= x.mean(0)
        x *= loud / np.sqrt((x ** 2).mean())
        return np.tanh(x * 1.1) / 1.1


def save(name, x, q="1"):
    os.makedirs(OUT, exist_ok=True)
    if x.ndim == 1:
        x = np.stack([x, x], 1)
    tmp = os.path.join("/tmp", name + ".wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(x, -1, 1) * 32000).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", q,
                    "-map_metadata", "-1", os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(tmp)


# --- Music ---------------------------------------------------------------------------------------

def up(note, k=1):
    return note[:-1] + str(int(note[-1]) + k)


def arrange(chords, melody, bpm, arp=(0, 2, 1, 2, 0, 2), beats=6, full_from=0.5, drums="soft", lead=flute, lead_gain=0.17,
            pad=0.075, voices=0.0, harp_gain=0.2, bright=0.6, bells=0.0, bass=0.13, counter=None, hall=None, lead_octave=0):
    """The first part is spare; from `full_from` on, the strings, drums and counter-line join."""
    bars = len(chords)
    s = Score(bars * beats, bpm)
    for i, ch in enumerate(chords):
        b0 = i * beats
        full = i >= bars * full_from
        for b in range(beats):
            note = ch[arp[b % len(arp)]]
            if b % beats == 3:
                note = up(note)
            s.add(harp(hz(note), s.beat * 3.4, bright), b0 + b, harp_gain * (1.12 if b == 0 else 0.9), 0.3 + 0.25 * (b % 3) / 2, 0.01)
            if full and b % 2 == 1:
                s.add(harp(hz(up(ch[(b // 2) % 3])), s.beat * 2.4, bright + 0.15), b0 + b + 0.5, harp_gain * 0.42, 0.74, 0.01)
        root = ch[0][:-1]
        s.add(cello(hz(root + "2"), s.beat * beats * 0.98), b0, bass, 0.45)
        if full:
            s.add(cello(hz(ch[2][:-1] + "2"), s.beat * beats * 0.45), b0 + beats * 0.5, bass * 0.6, 0.55)
        swell = pad * (1.0 if full else 0.5)
        for k, n in enumerate(ch):
            if swell > 0:
                s.add(bowed(hz(n), s.beat * beats * 1.12, 0.5 if not full else 0.25), b0, swell)
            if voices and (full or i % 2 == 0):
                s.add(choir(hz(n), s.beat * beats * 1.1), b0, voices * (1 if full else 0.6), 0.25 + 0.25 * k)
        if bells and i % 2 == 1:
            s.add(bell(hz(up(ch[2], 2)), 2.4), b0 + beats * 0.75, bells, 0.7)
            s.add(bell(hz(up(ch[1], 2)), 2.4), b0 + beats * 0.75 + 0.5, bells * 0.7, 0.35)
        if drums and (full or drums != "soft"):
            hit = {"soft": 0.24, "march": 0.42, "war": 0.55}[drums]
            for b in range(beats):
                if b % beats == 0:
                    s.add(drum(0.7, 62, 0.25, 6), b0 + b, hit, 0.5)
                elif b % 3 == 0:
                    s.add(drum(0.4, 98, 0.5, 11), b0 + b, hit * 0.5, 0.42)
                elif drums != "soft" and b % 3 == 2:
                    s.add(drum(0.25, 128, 0.7, 16), b0 + b, hit * 0.3, 0.6)
                s.add(shaker(), b0 + b + (0.5 if drums == "war" else 0), 0.035 if b % 3 else 0.06, 0.66)
            if drums == "war" and i % 4 == 3:
                for k in range(4):
                    s.add(drum(0.3, 90 + 14 * k, 0.5, 12), b0 + beats - 1 + k * 0.25, hit * (0.35 + 0.12 * k), 0.35 + 0.1 * k)
    s.line(melody, lead, lead_gain, 0.52, octave=lead_octave)
    if counter:
        counter(s)
    return s


D_MINOR = [("D3", "F3", "A3"), ("C3", "E3", "G3"), ("Bb2", "D3", "F3"), ("C3", "E3", "G3"),
           ("D3", "F3", "A3"), ("C3", "E3", "G3"), ("Bb2", "D3", "F3"), ("A2", "C#3", "E3")]
WALK_A = [("D5", 1), ("E5", 1), ("F5", 1), ("E5", 2), ("D5", 1), ("C5", 3), ("G4", 3),
          ("Bb4", 2), ("A4", 1), ("G4", 2), ("F4", 1), ("E4", 3), ("C5", 3)]
WALK_B = [("D5", 2), ("F5", 1), ("A5", 3), ("G5", 2), ("F5", 1), ("E5", 3), ("F5", 1), ("E5", 1), ("D5", 1),
          ("C5", 3), ("Bb4", 2), ("A4", 1), ("A4", 3)]


def title_theme():
    chords = [("D3", "F3", "A3"), ("F3", "A3", "C4"), ("C3", "E3", "G3"), ("D3", "F3", "A3"),
              ("Bb2", "D3", "F3"), ("F3", "A3", "C4"), ("C3", "E3", "G3"), ("A2", "C#3", "E3")] * 2
    m1 = [("A4", 3), ("D5", 2), ("C5", 1), ("A4", 4), ("G4", 2), ("G4", 3), ("F4", 1), ("G4", 2), ("A4", 6),
          ("D5", 3), ("F5", 2), ("C5", 1), ("A4", 6), ("F4", 2), ("G4", 2), ("A4", 2), ("A4", 3), ("E5", 3)]
    m2 = [("D5", 3), ("F5", 3), ("E5", 2), ("D5", 1), ("C5", 3), ("A4", 3), ("C5", 3), ("D5", 4), ("E5", 2),
          ("A4", 6), ("F5", 2), ("E5", 2), ("D5", 2), ("C5", 3), ("A4", 3), ("C#5", 6)]
    horns = lambda s: s.line([("F4", 6), ("A4", 6), ("G4", 6), ("F4", 6), ("D4", 6), ("F4", 6), ("E4", 6), ("E4", 6)], horn, 0.045, 0.3, start=48)
    return arrange(chords, m1 + m2, 92, voices=0.05, counter=horns).master(sec=2.8, mix=0.36)


def level_theme():
    """Dusk: the walking tune, first alone, then with the whole camp playing."""
    return arrange(D_MINOR * 2, WALK_A + WALK_B + WALK_A + WALK_B, 108,
                   counter=lambda s: s.line([("A4", 6), ("G4", 6), ("F4", 6), ("E4", 6), ("F4", 6), ("G4", 6), ("D4", 6), ("E4", 6)], bowed, 0.055, start=48)).master(mix=0.3)


def aurora_theme():
    """Ice and starlight: bells and choir, the walking tune slowed and opened out."""
    chords = [("D3", "A3", "E4"), ("Bb2", "F3", "D4"), ("F3", "C4", "A4"), ("C3", "G3", "E4")] * 4
    mel = [("A5", 4), ("G5", 2), ("F5", 6), ("E5", 3), ("F5", 3), ("G5", 6), ("A5", 3), ("C6", 3), ("Bb5", 3), ("A5", 3), ("F5", 6), ("E5", 6),
           ("D5", 2), ("F5", 2), ("A5", 2), ("G5", 6), ("F5", 3), ("E5", 1), ("F5", 2), ("C5", 6), ("D5", 4), ("E5", 2), ("F5", 3), ("D5", 3), ("C5", 6), (None, 6)]
    return arrange(chords, mel, 88, arp=(0, 1, 2, 1, 2, 1), voices=0.085, bells=0.06, drums=None, pad=0.06, harp_gain=0.17, bright=0.85,
                   lead_gain=0.12, bass=0.1).master(sec=3.6, dark=4200, mix=0.46)


def storm_theme():
    """Low strings and a heavier step, with thunder rolling somewhere behind it."""
    chords = [("D3", "F3", "A3"), ("Bb2", "D3", "F3"), ("G2", "Bb2", "D3"), ("A2", "C#3", "E3")] * 4
    mel = [("D4", 2), ("F4", 1), ("A4", 3), ("Bb4", 2), ("A4", 1), ("F4", 3), ("G4", 2), ("Bb4", 1), ("D5", 3), ("C#5", 3), ("A4", 3),
           ("D5", 2), ("C5", 1), ("A4", 3), ("Bb4", 1), ("A4", 1), ("G4", 1), ("F4", 3), ("G4", 3), ("D4", 3), ("A4", 6)] * 2

    def rumble(s):
        for b in (20, 68):
            t = axis(4.0)
            s.add(noise(4.0, 30, 170) * np.exp(-t * 0.9) * np.clip(t * 5, 0, 1) * (0.6 + 0.4 * np.sin(t * 7) ** 2) * 4, b, 0.14, 0.4)
        s.line([("A3", 6), ("F3", 6), ("D3", 6), ("E3", 6)] * 2, horn, 0.05, 0.3, start=48)
    return arrange(chords, mel, 100, arp=(0, 2, 1, 0, 2, 1), lead=cello, lead_gain=0.17, drums="march", pad=0.09, bright=0.35, full_from=0.5,
                   counter=rumble, bass=0.15).master(sec=2.6, dark=1700, mix=0.34)


def dawn_theme():
    """The sun is up: the tune turned to F major, quick harp and a dancing drum."""
    chords = [("F3", "A3", "C4"), ("C3", "E3", "G3"), ("D3", "F3", "A3"), ("Bb2", "D3", "F3"),
              ("F3", "A3", "C4"), ("C3", "E3", "G3"), ("Bb2", "D3", "F3"), ("C3", "E3", "G3")] * 2
    a = [("A4", 1), ("C5", 1), ("F5", 1), ("E5", 2), ("F5", 1), ("G5", 3), ("E5", 3), ("F5", 2), ("E5", 1), ("D5", 2), ("C5", 1), ("Bb4", 3), ("D5", 3)]
    b = [("C5", 1), ("F5", 1), ("A5", 1), ("G5", 2), ("F5", 1), ("E5", 1), ("F5", 1), ("G5", 1), ("C5", 3), ("D5", 2), ("F5", 1), ("Bb5", 2), ("A5", 1), ("G5", 6)]
    return arrange(chords, a + b + a + b, 116, bright=0.8, pad=0.07, lead_gain=0.15, bells=0.025,
                   counter=lambda s: s.line([("C5", 6), ("G4", 6), ("A4", 6), ("F4", 6), ("C5", 6), ("C5", 6), ("D5", 6), ("E5", 6)], bowed, 0.05, start=48)).master(sec=2.0, dark=3600, mix=0.28)


def finale_theme():
    """The ember sky: war drums, horns and choir over the title's melody in a darker key."""
    chords = [("A2", "C3", "E3"), ("F2", "A2", "C3"), ("G2", "B2", "D3"), ("E2", "G#2", "B2")] * 4
    mel = []
    for i in range(4):
        mel += [("E5", 3), ("A5", 2), ("G5", 1), ("E5", 4), ("D5", 2), ("C5", 3), ("D5", 1), ("E5", 2), ("G#4", 6)] \
            if i % 2 == 0 else [("A4", 2), ("C5", 2), ("E5", 2), ("F5", 3), ("E5", 3), ("D5", 2), ("C5", 2), ("B4", 2), ("B4", 6)]

    def brass(s):
        for i, ch in enumerate(chords):
            if i % 2 == 0 or i >= 8:
                for k, n in enumerate(ch):
                    s.add(horn(hz(up(n)), s.beat * (2.6 if i >= 8 else 5)), i * 6, 0.05, 0.3 + 0.2 * k)
                    if i >= 8:
                        s.add(horn(hz(up(n)), s.beat * 1.4), i * 6 + 4, 0.04, 0.3 + 0.2 * k)
    return arrange(chords, mel, 128, arp=(0, 2, 1, 2, 0, 1), drums="war", pad=0.09, voices=0.06, lead_gain=0.14, full_from=0.5, counter=brass,
                   bright=0.5).master(sec=2.4, dark=2200, mix=0.3, loud=0.2)


def dungeon_theme():
    chords = [("A2", "C3", "E3"), ("G2", "B2", "D3"), ("F2", "A2", "C3"), ("E2", "G#2", "B2")] * 4
    mel = []
    for i in range(4):
        mel += [(None, 6), ("E4", 2), ("F4", 1), ("E4", 3), ("D4", 2), ("B3", 1), ("C4", 3), ("C4", 1), ("B3", 1), ("G#3", 4)] \
            if i % 2 == 0 else [("A4", 3), ("G4", 3), ("F4", 2), ("E4", 1), ("D4", 3), ("C4", 6), ("B3", 6)]
    return arrange(chords, mel, 120, arp=(0, 1, 2, 1, 0, 1), drums="march", bright=0.3, voices=0.05, lead_gain=0.13, pad=0.06).master(sec=3.2, dark=1500, mix=0.42)


def riddle_theme():
    """Slow and curious: a harp circling in D dorian, bells asking questions."""
    chords = [("D3", "F3", "A3"), ("E3", "G3", "B3"), ("C3", "E3", "G3"), ("D3", "F3", "A3")] * 4
    mel = []
    for i in range(4):
        mel += [(None, 3), ("A4", 3), ("B4", 2), ("C5", 1), ("B4", 3), ("G4", 3), ("E4", 3), ("F4", 2), ("G4", 1), ("D4", 3)] \
            if i % 2 == 0 else [(None, 3), ("D5", 3), ("B4", 3), ("E5", 3), ("C5", 1), ("G4", 2), ("E4", 3), ("A4", 6)]
    return arrange(chords, mel, 84, arp=(0, 1, 2, 1, 2, 1), drums=None, bright=0.4, bells=0.09, voices=0.05, lead_gain=0.1, pad=0.045).master(sec=3.8, dark=2400, mix=0.48)


MUSIC = {"title": title_theme, "level": level_theme, "aurora": aurora_theme, "storm": storm_theme, "dawn": dawn_theme,
         "finale": finale_theme, "dungeon": dungeon_theme, "riddle": riddle_theme}


# --- Effects -------------------------------------------------------------------------------------

def one(sec, *layers, hall=0.22, size=0.9, dark=3800):
    """Layers of (sound, second, gain, pan) in a small room; trailing silence trimmed."""
    x = np.zeros((int(sec * RATE), 2))
    for snd, at, gain, pan in layers:
        i = int(at * RATE)
        k = min(len(snd), len(x) - i)
        x[i:i + k, 0] += snd[:k] * gain * np.cos(pan * np.pi / 2) * 1.3
        x[i:i + k, 1] += snd[:k] * gain * np.sin(pan * np.pi / 2) * 1.3
    if hall:
        x = wet(x, size, dark, hall, loop=False)
    x *= 0.85 / (np.abs(x).max() + 1e-9)
    loud = np.where(np.abs(x).max(1) > 0.004)[0][-1]
    x = x[: loud + 1]
    f = min(len(x), int(0.02 * RATE))
    x[-f:] *= np.linspace(1, 0, f)[:, None]
    return x


def notes(names, play, gap, sec, gain=0.5, spread=0.5):
    return [(play(hz(n), sec), i * gap, gain, 0.5 + spread * (i / max(1, len(names) - 1) - 0.5)) for i, n in enumerate(names)]


def whoosh(sec, lo, hi, peak=0.4):
    """Air rushing past, its colour sliding from lo to hi."""
    t = axis(sec)
    k = t / sec
    a, b = noise(sec, lo * 0.6, lo * 1.6), noise(sec, hi * 0.6, hi * 1.6)
    return (a * (1 - k) + b * k) * np.interp(k, [0, peak, 1], [0, 1, 0]) ** 1.5 * 3


def sweep(f0, f1, sec, decay=6):
    t = axis(sec)
    return np.sin(2 * np.pi * np.cumsum(f0 * (f1 / f0) ** (t / sec)) / RATE) * np.exp(-t * decay)


def sfx_all():
    t = lambda s: axis(s)
    grass = lambda sec, d: noise(sec, 900, 5200) * np.exp(-t(sec) * d) * 3
    return {
        "step": one(0.14, (grass(0.1, 48), 0, 0.5, 0.45), (grass(0.07, 60), 0.028, 0.3, 0.6), (drum(0.1, 120, 0.1, 40), 0, 0.35, 0.5), hall=0.06, size=0.3),
        "jump": one(0.4, (whoosh(0.24, 500, 2400, 0.25), 0, 0.45, 0.5), (sweep(260, 620, 0.16, 12), 0, 0.35, 0.5), (grass(0.06, 60), 0, 0.3, 0.5), hall=0.1, size=0.4),
        "land": one(0.4, (drum(0.3, 66, 0.35, 15), 0, 0.9, 0.5), (grass(0.16, 26), 0.004, 0.4, 0.55), hall=0.12, size=0.4),
        "appear": one(1.2, (whoosh(0.5, 400, 3200, 0.6), 0, 0.22, 0.4), *notes(["D5", "F5", "A5", "D6", "A6"], bell, 0.055, 0.9, 0.3), hall=0.32, size=1.4),
        "block": one(0.5, (drum(0.25, 105, 0.6, 20), 0, 0.8, 0.5), (noise(0.2, 300, 1500) * np.exp(-t(0.2) * 30) * 3, 0, 0.5, 0.45), (bell(hz("A5"), 0.4), 0.01, 0.16, 0.6), hall=0.18, size=0.7),
        "key": one(0.08, (noise(0.05, 1800, 7000) * np.exp(-t(0.05) * 110) * 3, 0, 0.5, 0.5), (sweep(1300, 800, 0.03, 60), 0, 0.2, 0.5), hall=0),
        "click": one(0.2, (sweep(620, 380, 0.09, 40), 0, 0.6, 0.5), (noise(0.04, 1500, 6000) * np.exp(-t(0.04) * 120) * 3, 0, 0.4, 0.5), hall=0.08, size=0.3),
        "ok": one(1.2, *notes(["D4", "A4", "D5", "F5", "A5"], lambda f, s: harp(f, s, 0.9), 0.055, 1.0, 0.5), (bell(hz("D6"), 0.9), 0.25, 0.14, 0.6), hall=0.26, size=1.3),
        "error": one(0.6, (horn(hz("D3"), 0.36, 0.02), 0, 0.4, 0.4), (horn(hz("D#3"), 0.36, 0.02), 0, 0.4, 0.6), (drum(0.4, 58, 0.3, 11), 0, 0.6, 0.5), hall=0.2, size=0.9, dark=1500),
        "fall": one(1.0, (whoosh(0.8, 2600, 300, 0.2), 0, 0.5, 0.5), (sweep(880, 110, 0.75, 2.6), 0, 0.35, 0.5), hall=0.25, size=1.0),
        "push": one(1.9, (whoosh(1.0, 300, 4200, 0.75), 0, 0.42, 0.35), *notes(["D4", "A4", "D5", "F5", "A5", "D6"], bell, 0.075, 1.2, 0.26, 0.8),
                    *[(horn(hz(n), 0.9, 0.12), 0.42, 0.14, p) for n, p in (("D4", 0.35), ("A4", 0.5), ("D5", 0.65))], hall=0.34, size=1.8),
        "win": one(3.0, *[(horn(hz(n), d), at, 0.34, 0.45) for n, d, at in (("D4", 0.17, 0), ("F#4", 0.17, 0.17), ("A4", 0.17, 0.34), ("D5", 1.6, 0.51))],
                   *[(horn(hz(n), 1.6), 0.51, 0.2, p) for n, p in (("A4", 0.3), ("F#4", 0.7), ("D4", 0.5))], (drum(1.0, 60, 0.3, 5), 0.51, 0.7, 0.5),
                   *[(bell(hz(n), 1.4), 0.55 + i * 0.07, 0.1, 0.3 + 0.1 * i) for i, n in enumerate(["D6", "F#6", "A6", "D7"])], hall=0.34, size=2.0),
        "star": one(1.1, *notes(["A5", "E6", "A6"], bell, 0.06, 0.9, 0.4), hall=0.32, size=1.2),
        "page": one(0.5, (whoosh(0.3, 1600, 5200, 0.55), 0, 0.5, 0.4), (whoosh(0.12, 3000, 6500, 0.3), 0.2, 0.35, 0.65), hall=0.06, size=0.3),
        "door": one(0.9, (drum(0.6, 48, 0.5, 8), 0.08, 0.9, 0.5), (noise(0.3, 200, 900) * np.exp(-t(0.3) * 14) * 3, 0, 0.4, 0.4), hall=0.25, size=1.0, dark=1800),
        "hint": one(1.0, *notes(["E5", "C5", "G5"], bell, 0.1, 0.8, 0.4), hall=0.3, size=1.2),
        "thunder": one(3.4, (noise(0.5, 400, 6000) * np.exp(-t(0.5) * 14) * 3, 0, 0.7, 0.55),
                       (noise(3.2, 28, 260) * np.exp(-t(3.2) * 1.25) * (0.55 + 0.45 * np.sin(t(3.2) * 8) ** 2) * 5, 0.05, 0.9, 0.42), hall=0.3, size=2.2, dark=900),
        "spell": one(1.1, (whoosh(0.45, 700, 3600, 0.5), 0, 0.26, 0.6), *notes(["D6", "A5", "E6"], bell, 0.05, 0.8, 0.32), hall=0.32, size=1.3),
        "cast": one(1.3, (sweep(110, 52, 0.5, 6), 0, 0.8, 0.5), (whoosh(0.7, 350, 3800, 0.55), 0, 0.45, 0.3), (whoosh(0.7, 500, 3000, 0.7), 0.05, 0.4, 0.75),
                    *notes(["D5", "A5", "D6"], bell, 0.09, 0.9, 0.14), hall=0.34, size=1.6),
    }


if __name__ == "__main__":
    which = sys.argv[1:] or ["music", "sfx"]
    if "music" in which:
        for name, make in MUSIC.items():
            x = make()
            save("music_" + name, x, "0.5")
            print("%-8s %.1f s" % (name, len(x) / RATE))
    if "sfx" in which:
        for name, x in sfx_all().items():
            save("sfx_" + name, x, "2")
    print("done")
