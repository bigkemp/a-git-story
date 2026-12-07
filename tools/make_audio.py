#!/usr/bin/env python3
"""Composes and renders all of A Git Story's audio from code: fantasy music loops (lute, harp,
flute, drone and frame drum) and the sound effects. Writes .ogg files to assets/audio/.

Run: python3 tools/make_audio.py   (needs numpy and ffmpeg)
"""
import os
import subprocess
import wave
import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)


def t_axis(sec):
    return np.arange(int(sec * RATE)) / RATE


def env_adsr(n, a=0.01, d=0.1, s=0.6, r=0.2):
    a_n, d_n, r_n = int(a * RATE), int(d * RATE), int(r * RATE)
    s_n = max(0, n - a_n - d_n - r_n)
    e = np.concatenate([
        np.linspace(0, 1, max(a_n, 1)),
        np.linspace(1, s, max(d_n, 1)),
        np.full(s_n, s),
        np.linspace(s, 0, max(r_n, 1)),
    ])
    return e[:n] if len(e) >= n else np.pad(e, (0, n - len(e)))


def lowpass(x, k):
    """One-pole low-pass, k in (0, 1]; smaller is darker."""
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += k * (v - acc)
        y[i] = acc
    return y


def pluck(freq, sec, bright=0.5, decay=0.996):
    """Karplus-Strong plucked string (lute, harp)."""
    n = int(sec * RATE)
    period = max(2, int(RATE / freq))
    buf = rng.uniform(-1, 1, period)
    buf = lowpass(buf, 0.3 + bright * 0.6)
    out = np.empty(n)
    idx = 0
    for i in range(n):
        v = buf[idx]
        nxt = buf[(idx + 1) % period]
        buf[idx] = decay * 0.5 * (v + nxt)
        out[i] = v
        idx = (idx + 1) % period
    return out * np.linspace(1, 0.6, n)


def flute(freq, sec, vib=5.0):
    t = t_axis(sec)
    f = freq * (1 + 0.006 * np.sin(2 * np.pi * vib * t) * np.clip(t * 3, 0, 1))
    ph = 2 * np.pi * np.cumsum(f) / RATE
    tone = np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.08 * np.sin(3 * ph)
    breath = lowpass(rng.uniform(-1, 1, len(t)), 0.2) * 0.08
    return (tone + breath) * env_adsr(len(t), 0.06, 0.1, 0.8, 0.12)


def drone(freq, sec):
    t = t_axis(sec)
    x = np.zeros_like(t)
    for h, amp in [(1, 1.0), (2, 0.4), (3, 0.25), (4, 0.12), (5, 0.06)]:
        x += amp * np.sin(2 * np.pi * freq * h * t + h)
    x *= 0.85 + 0.15 * np.sin(2 * np.pi * 0.2 * t)
    return x * env_adsr(len(t), 0.5, 0.1, 1.0, 0.5)


def drum(sec=0.35, pitch=90, noise=0.3):
    t = t_axis(sec)
    f = pitch * (1 + 1.5 * np.exp(-t * 30))
    body = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 9)
    hiss = lowpass(rng.uniform(-1, 1, len(t)), 0.5) * np.exp(-t * 25) * noise
    return body + hiss


def bell(freq, sec):
    t = t_axis(sec)
    mod = np.sin(2 * np.pi * freq * 1.4 * t) * 2.0 * np.exp(-t * 4)
    return np.sin(2 * np.pi * freq * t + mod) * np.exp(-t * 3.5)


def horn(freq, sec):
    t = t_axis(sec)
    ph = 2 * np.pi * freq * t
    x = sum(np.sin(h * ph) / h ** 1.2 for h in range(1, 8))
    x = lowpass(x, 0.25)
    return x * env_adsr(len(t), 0.04, 0.08, 0.75, 0.1)


NOTE = {"C": -9, "C#": -8, "D": -7, "D#": -6, "Eb": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1,
        "Ab": -1, "A": 0, "A#": 1, "Bb": 1, "B": 2}


def hz(name):
    """'D4' -> frequency."""
    n, o = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((NOTE[n] + (o - 4) * 12) / 12)


def mix_into(buf, sound, at_sec, gain):
    i = int(at_sec * RATE)
    if i >= len(buf):
        return
    end = min(len(buf), i + len(sound))
    buf[i:end] += sound[: end - i] * gain


def reverb(x, mix=0.25):
    y = x.copy()
    for delay, g in [(0.031, 0.5), (0.047, 0.4), (0.071, 0.33), (0.113, 0.25), (0.173, 0.18), (0.29, 0.1)]:
        d = int(delay * RATE)
        y[d:] += x[:-d] * g * mix * 2
    return y


def master(x, peak=0.85):
    x = reverb(x)
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    return np.tanh(x * 1.2) / np.tanh(1.2)


def save(name, x):
    os.makedirs(OUT, exist_ok=True)
    tmp = os.path.join("/tmp", name + ".wav")
    data = (np.clip(x, -1, 1) * 32000).astype(np.int16)
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "2",
                    os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(tmp)


# --- Music -------------------------------------------------------------------------------------

def song(chords, melody, bpm, bars_per_chord=1, beats=6, arp=(0, 2, 1, 2, 0, 2), drums=True,
         flute_gain=0.32, dark=False):
    """chords: list of (root, third, fifth) note names, one per bar. melody: list of
    (note or None, beats) covering the whole piece."""
    beat = 60.0 / bpm
    total = len(chords) * bars_per_chord * beats * beat
    buf = np.zeros(int(total * RATE) + RATE)
    t = 0.0
    for chord in chords:
        bar_len = bars_per_chord * beats * beat
        mix_into(buf, drone(hz(chord[0][:-1] + "2"), bar_len + 0.3), t, 0.10)
        for b in range(bars_per_chord * beats):
            note = chord[arp[b % len(arp)]]
            if b % beats == 3 and not dark:
                note = note[:-1] + str(int(note[-1]) + 1)
            mix_into(buf, pluck(hz(note), beat * 2.2, 0.55 if not dark else 0.35), t + b * beat, 0.42)
            if drums and b % 3 == 0:
                mix_into(buf, drum(0.4, 70 if b % 6 == 0 else 110, 0.25 if not dark else 0.45), t + b * beat,
                         0.38 if b % 6 == 0 else 0.18)
        t += bar_len
    t = 0.0
    for note, beats_ in melody:
        if note:
            mix_into(buf, flute(hz(note), beats_ * beat * 0.95), t, flute_gain)
        t += beats_ * beat
    return master(buf[: int(total * RATE)])


def title_theme():
    chords = [("D3", "F3", "A3"), ("F3", "A3", "C4"), ("C3", "E3", "G3"), ("D3", "F3", "A3"),
              ("Bb2", "D3", "F3"), ("F3", "A3", "C4"), ("C3", "E3", "G3"), ("A2", "C#3", "E3")] * 2
    m1 = [("A4", 3), ("D5", 2), ("C5", 1), ("A4", 4), ("G4", 2), ("F4", 3), ("G4", 1), ("A4", 2), ("C5", 6),
          ("E5", 3), ("D5", 2), ("C5", 1), ("A4", 6), ("F4", 2), ("G4", 2), ("A4", 2), ("Bb4", 3), ("A4", 3),
          ("G4", 4), ("E4", 2), ("A4", 6)]
    m2 = [("D5", 3), ("F5", 3), ("E5", 2), ("D5", 1), ("C5", 3), ("A4", 3), ("C5", 3), ("D5", 4), ("E5", 2),
          ("A4", 6), ("F5", 2), ("E5", 2), ("D5", 2), ("C5", 3), ("A4", 3), ("Bb4", 3), ("C5", 3),
          ("E5", 4), ("C#5", 2), ("D5", 6)]
    return song(chords, m1 + m2, 96)


def level_theme():
    chords = [("D3", "F3", "A3"), ("C3", "E3", "G3"), ("Bb2", "D3", "F3"), ("C3", "E3", "G3"),
              ("D3", "F3", "A3"), ("C3", "E3", "G3"), ("Bb2", "D3", "F3"), ("A2", "C#3", "E3")] * 2
    mel = []
    phrase_a = [("D5", 1), ("E5", 1), ("F5", 1), ("E5", 2), ("D5", 1), ("C5", 3), ("G4", 3),
                ("Bb4", 2), ("A4", 1), ("G4", 2), ("F4", 1), ("E4", 3), ("C5", 3)]
    phrase_b = [("D5", 2), ("F5", 1), ("A5", 3), ("G5", 2), ("F5", 1), ("E5", 3), ("F5", 1), ("E5", 1), ("D5", 1),
                ("C5", 3), ("Bb4", 2), ("A4", 1), ("A4", 6)]
    for _ in range(2):
        mel += phrase_a + phrase_b
    return song(chords, mel, 112, flute_gain=0.26)


def dungeon_theme():
    chords = [("A2", "C3", "E3"), ("G2", "B2", "D3"), ("F2", "A2", "C3"), ("E2", "G#2", "B2")] * 4
    mel = []
    for i in range(4):
        mel += [(None, 6), ("E4", 2), ("F4", 1), ("E4", 3), ("D4", 2), ("C4", 1), ("B3", 3), ("C4", 1), ("B3", 1),
                ("A3", 4)] if i % 2 == 0 else [("A4", 3), ("G4", 3), ("F4", 2), ("E4", 1), ("D4", 3), ("E4", 6),
                                              ("G#4", 6)]
    return song(chords, mel, 126, arp=(0, 1, 2, 1, 0, 1), dark=True, flute_gain=0.22)


def riddle_theme():
    """Slow and curious: a harp circling in D dorian, bells asking questions."""
    chords = [("D3", "F3", "A3"), ("E3", "G3", "B3"), ("C3", "E3", "G3"), ("D3", "F3", "A3")] * 4
    mel = []
    for i in range(4):
        mel += [(None, 3), ("A4", 3), ("B4", 2), ("C5", 1), ("A4", 6), ("G4", 3), ("E4", 3), ("F4", 2), ("G4", 1), ("D4", 6)] \
            if i % 2 == 0 else [(None, 6), ("D5", 3), ("C5", 3), ("B4", 2), ("A4", 1), ("G4", 3), ("A4", 6)]
    x = song(chords, mel, 84, arp=(0, 1, 2, 1, 2, 1), drums=False, dark=True, flute_gain=0.18)
    bells = np.zeros(len(x))
    beat = 60.0 / 84
    for bar in range(len(chords)):
        if bar % 2 == 1:
            mix_into(bells, bell(hz(["A5", "E5", "G5", "D5"][bar % 4]), 1.6), bar * 6 * beat + 4.5 * beat, 0.18)
    return master(reverb(x + bells[: len(x)], 0.35))


def finale_theme():
    """The ember sky: driving drums, horns, the title melody in a darker key."""
    chords = [("A2", "C3", "E3"), ("F2", "A2", "C3"), ("G2", "B2", "D3"), ("E2", "G#2", "B2")] * 4
    mel = []
    for i in range(4):
        mel += [("E5", 3), ("A5", 2), ("G5", 1), ("E5", 4), ("D5", 2), ("C5", 3), ("D5", 1), ("E5", 2), ("G#4", 6)] \
            if i % 2 == 0 else [("A4", 2), ("C5", 2), ("E5", 2), ("F5", 3), ("E5", 3), ("D5", 2), ("C5", 2), ("B4", 2), ("A4", 6)]
    x = song(chords, mel, 132, arp=(0, 2, 1, 2, 0, 1), flute_gain=0.2)
    beat = 60.0 / 132
    horns = np.zeros(len(x))
    for bar, ch in enumerate(chords):
        if bar % 2 == 0:
            for n in ch:
                mix_into(horns, horn(hz(n[:-1] + str(int(n[-1]) + 1)), 6 * beat * 0.9), bar * 6 * beat, 0.09)
    return master(x + horns[: len(x)])


def thunder():
    t = t_axis(2.4)
    n = lowpass(rng.uniform(-1, 1, len(t)), 0.05)
    env = np.exp(-t * 1.6) * (0.6 + 0.4 * np.sin(t * 9) ** 2)
    crack = lowpass(rng.uniform(-1, 1, len(t)), 0.6) * np.exp(-t * 18)
    return n * env * 2.5 + crack * 0.6


# --- Effects -----------------------------------------------------------------------------------

def sfx_all():
    out = {}
    t = t_axis(0.09)
    out["step"] = lowpass(rng.uniform(-1, 1, len(t)), 0.35) * np.exp(-t * 60) * 0.5 + drum(0.09, 160, 0) * 0.3
    t = t_axis(0.22)
    sweep = np.sin(2 * np.pi * np.cumsum(300 + 900 * t / 0.22) / RATE) * np.exp(-t * 12)
    out["jump"] = lowpass(rng.uniform(-1, 1, len(t)), 0.25) * np.exp(-t * 14) * 0.6 + sweep * 0.35
    out["land"] = drum(0.18, 80, 0.7) * 0.9
    snd = np.zeros(int(0.7 * RATE))
    for i, n in enumerate(["D5", "F5", "A5", "D6"]):
        mix_into(snd, bell(hz(n), 0.5), i * 0.05, 0.5)
    out["appear"] = snd
    t = t_axis(0.16)
    out["block"] = drum(0.16, 140, 0.9) * 0.6 + bell(hz("A5"), 0.16) * 0.15
    t = t_axis(0.04)
    out["key"] = lowpass(rng.uniform(-1, 1, len(t)), 0.7) * np.exp(-t * 90) * 0.5
    out["click"] = drum(0.07, 420, 0.2) * 0.6
    snd = np.zeros(int(0.8 * RATE))
    for i, n in enumerate(["D4", "F4", "A4", "D5"]):
        mix_into(snd, pluck(hz(n), 0.6, 0.7), i * 0.06, 0.6)
    out["ok"] = snd
    out["error"] = (horn(hz("D3"), 0.35) + horn(hz("D#3"), 0.35)) * 0.4
    t = t_axis(0.7)
    f = 900 * np.exp(-t * 3) + 120
    out["fall"] = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 2.5) * 0.5 + \
        lowpass(rng.uniform(-1, 1, len(t)), 0.15) * 0.3 * np.exp(-t * 3)
    snd = np.zeros(int(1.4 * RATE))
    for i, n in enumerate(["D4", "A4", "D5", "F5", "A5", "D6"]):
        mix_into(snd, bell(hz(n), 0.8), i * 0.07, 0.4)
    mix_into(snd, lowpass(rng.uniform(-1, 1, int(0.6 * RATE)), 0.4) * np.linspace(0, 1, int(0.6 * RATE)) ** 2, 0, 0.2)
    out["push"] = snd
    snd = np.zeros(int(2.2 * RATE))
    for i, (n, d) in enumerate([("D4", 0.18), ("F#4", 0.18), ("A4", 0.18), ("D5", 1.2)]):
        mix_into(snd, horn(hz(n), d + 0.05), sum(x[1] for x in [("D4", 0.18), ("F#4", 0.18), ("A4", 0.18)][:i]), 0.5)
        if i == 3:
            mix_into(snd, horn(hz("A4"), d), 0.54, 0.35)
            mix_into(snd, horn(hz("F#4"), d), 0.54, 0.3)
    out["win"] = snd
    snd = np.zeros(int(0.6 * RATE))
    for i, n in enumerate(["A5", "E6"]):
        mix_into(snd, bell(hz(n), 0.5), i * 0.06, 0.5)
    out["star"] = snd
    t = t_axis(0.35)
    out["page"] = lowpass(rng.uniform(-1, 1, len(t)), 0.5) * np.sin(np.pi * t / 0.35) ** 2 * 0.5
    t = t_axis(0.5)
    out["door"] = drum(0.5, 55, 0.6) * 0.8
    snd = np.zeros(int(0.5 * RATE))
    for i, n in enumerate(["E5", "C5"]):
        mix_into(snd, bell(hz(n), 0.4), i * 0.09, 0.45)
    out["hint"] = snd
    out["thunder"] = thunder()
    snd = np.zeros(int(0.5 * RATE))
    for i, n in enumerate(["D6", "A5"]):
        mix_into(snd, bell(hz(n), 0.35), i * 0.05, 0.35)
    out["spell"] = snd
    return out


if __name__ == "__main__":
    print("composing music...")
    save("music_title", title_theme())
    save("music_level", level_theme())
    save("music_dungeon", dungeon_theme())
    save("music_riddle", riddle_theme())
    save("music_finale", finale_theme())
    print("effects...")
    for name, x in sfx_all().items():
        x = x / (np.max(np.abs(x)) + 1e-9) * 0.8
        save("sfx_" + name, x)
    print("done:", sorted(os.listdir(OUT)))
