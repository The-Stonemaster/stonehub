#!/usr/bin/env python3
"""Erzeugt alle Klänge und die Musik von Stonehub als WAV (eigener kleiner Synthesizer, keine fremden Dateien).

    python3 tools/make_audio.py      -> game/audio/*.wav

Die WAV-Dateien liegen im Repo, damit auf dem Deck nichts berechnet werden muss.
Nur nötig, wenn Klänge geändert werden. Ausgabe ist deterministisch (fester Zufallswert).

Stil:
  hub_*       Hauptmenü – weiche Sinus-Klicks (an PSP-/XMB-Menüs angelehnt)
  bl_menu_*   Bodenlos-Menüs – 8-Bit-Rechteck-Blips
  bl_*        Bodenlos im Spiel – Chiptune-Effekte
  music_bodenlos  Hintergrundmusik Bodenlos (Schleife)
  music_hub       ruhige Hintergrundmusik Hauptmenü (Schleife, nahtlos)
  gc_*            Galactic Crystal – weiche Weltraum-Klänge (Sinus/Dreieck, Rauschen)
  music_galactic  Hintergrundmusik Galactic Crystal (schwebende Schleife, nahtlos)
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "game" / "audio"
rng = random.Random(1234)


# --- Grundbausteine ---------------------------------------------------------------

def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def osc(kind, phase, duty=0.5):
    """Eine Schwingung bei Phase 0..1."""
    p = phase % 1.0
    if kind == "square":
        return 1.0 if p < duty else -1.0
    if kind == "triangle":
        return 4.0 * p - 1.0 if p < 0.5 else 3.0 - 4.0 * p
    if kind == "sine":
        return math.sin(p * 2 * math.pi)
    if kind == "saw":
        return 2.0 * p - 1.0
    raise ValueError(kind)


def tone(dur, f0, f1=None, kind="square", duty=0.5, vol=0.5, attack=0.003, decay=None,
         vibrato=0.0, vib_rate=0.0, curve=1.0):
    """Ton mit Frequenzverlauf f0 → f1, Hüllkurve: kurzer Anstieg, dann (exponentieller) Abfall."""
    f1 = f0 if f1 is None else f1
    n = int(dur * RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        k = (i / max(n - 1, 1)) ** curve
        f = f0 + (f1 - f0) * k
        if vibrato:
            f *= 1.0 + vibrato * math.sin(2 * math.pi * vib_rate * t)
        phase += f / RATE
        env = min(1.0, t / attack) if attack > 0 else 1.0
        if decay is None:
            env *= 1.0 - i / n
        else:
            env *= math.exp(-t / decay)
        out.append(osc(kind, phase, duty) * env * vol)
    return out


def noise(dur, vol=0.4, decay=0.05, lowpass=1.0, attack=0.001):
    """Rauschen; lowpass < 1 macht es dumpfer."""
    n = int(dur * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        last += (rng.uniform(-1, 1) - last) * lowpass
        env = min(1.0, t / attack) * math.exp(-t / decay)
        out.append(last * env * vol)
    return out


def silence(dur):
    return [0.0] * int(dur * RATE)


def concat(*parts):
    out = []
    for p in parts:
        out.extend(p)
    return out


def mix(*parts, offsets=None):
    """Mischt Spuren; offsets in Sekunden."""
    offsets = offsets or [0.0] * len(parts)
    n = max(int(o * RATE) + len(p) for p, o in zip(parts, offsets))
    out = [0.0] * n
    for p, o in zip(parts, offsets):
        s = int(o * RATE)
        for i, v in enumerate(p):
            out[s + i] += v
    return out


def notes(seq, step, kind="square", duty=0.5, vol=0.4, decay=None, gap=0.0):
    """Notenfolge (MIDI, 0 = Pause), jede Note eine Schrittlänge."""
    out = []
    for n in seq:
        if n == 0:
            out.extend(silence(step))
        else:
            out.extend(tone(step - gap, midi(n), kind=kind, duty=duty, vol=vol, decay=decay))
            out.extend(silence(gap))
    return out


def save(name, data, peak=0.9):
    """Normalisiert auf peak und schreibt 16-Bit-Mono-WAV."""
    m = max(1e-9, max(abs(v) for v in data))
    scale = min(1.0, peak / m) if m > peak else 1.0
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * scale)) * 32767)) for v in data))
    print(f"  {name}.wav  {len(data) / RATE:.2f} s")


# --- Hauptmenü (weich) --------------------------------------------------------------

def hub_sounds():
    save("hub_move", mix(tone(0.07, 1320, kind="sine", vol=0.35, decay=0.018),
                         tone(0.07, 2640, kind="sine", vol=0.08, decay=0.01)))
    save("hub_accept", mix(tone(0.35, midi(88), kind="sine", vol=0.32, decay=0.09),
                           tone(0.35, midi(95), kind="sine", vol=0.22, decay=0.09),
                           offsets=[0.0, 0.045]))
    save("hub_back", tone(0.14, 900, 520, kind="sine", vol=0.35, decay=0.05))


# --- Bodenlos: Menüs (8-Bit) ----------------------------------------------------------

def bl_menu_sounds():
    save("bl_menu_move", tone(0.035, 880, kind="square", duty=0.25, vol=0.22, decay=None))
    save("bl_menu_accept", concat(tone(0.05, midi(76), kind="square", duty=0.25, vol=0.25),
                                  tone(0.09, midi(83), kind="square", duty=0.25, vol=0.25)))
    save("bl_menu_back", concat(tone(0.05, midi(76), kind="square", duty=0.25, vol=0.25),
                                tone(0.09, midi(69), kind="square", duty=0.25, vol=0.25)))
    save("bl_tick", tone(0.02, 1760, kind="square", duty=0.5, vol=0.12))


# --- Bodenlos: im Spiel -----------------------------------------------------------------

def bl_game_sounds():
    save("bl_jump", tone(0.13, 280, 620, kind="square", duty=0.5, vol=0.25, curve=0.6))
    save("bl_double", tone(0.14, 520, 1100, kind="square", duty=0.25, vol=0.24, curve=0.5,
                           vibrato=0.03, vib_rate=40))
    save("bl_wall", mix(noise(0.05, vol=0.25, decay=0.015, lowpass=0.5),
                        tone(0.11, 420, 860, kind="square", duty=0.5, vol=0.22, curve=0.5)))
    save("bl_dash", mix(noise(0.2, vol=0.35, decay=0.08, lowpass=0.25),
                        tone(0.16, 900, 300, kind="saw", vol=0.08)))
    save("bl_spring", tone(0.34, 180, 880, kind="square", duty=0.5, vol=0.25, curve=0.7,
                           vibrato=0.08, vib_rate=18))
    save("bl_coin", concat(tone(0.055, midi(88), kind="square", duty=0.25, vol=0.2, decay=None),
                           tone(0.16, midi(93), kind="square", duty=0.25, vol=0.2, decay=0.06)))
    save("bl_land", noise(0.06, vol=0.18, decay=0.02, lowpass=0.12))
    save("bl_bank", concat(*[tone(0.05, midi(n), kind="square", duty=0.25, vol=0.2)
                             for n in (72, 76, 79, 84)],
                           tone(0.18, midi(88), kind="square", duty=0.25, vol=0.2, decay=0.07)))
    save("bl_lost", tone(0.4, 620, 140, kind="square", duty=0.5, vol=0.22, curve=0.8))
    save("bl_nope", tone(0.08, 220, kind="square", duty=0.5, vol=0.15))
    # Stamm greifen: hölzernes „Tock“ (nur Töne, kein Rauschen → Zufallsfolge der anderen Klänge bleibt gleich)
    save("bl_grab", mix(tone(0.07, 330, 240, kind="triangle", vol=0.45, decay=0.02),
                        tone(0.05, 660, kind="square", duty=0.25, vol=0.06, decay=0.01)))
    save("bl_door", mix(tone(0.25, 140, 90, kind="triangle", vol=0.4, decay=0.08),
                        noise(0.12, vol=0.25, decay=0.03, lowpass=0.15), offsets=[0.05, 0.0]))
    # Ziel-Fanfare
    lead = notes([67, 72, 76, 79, 0, 76, 79], 0.11, duty=0.25, vol=0.25, gap=0.01)
    lead += tone(0.6, midi(84), kind="square", duty=0.25, vol=0.25, decay=0.3)
    bass = notes([48, 0, 52, 0, 55, 0, 52], 0.11, kind="triangle", vol=0.4)
    bass += tone(0.6, midi(48), kind="triangle", vol=0.4, decay=0.35)
    save("bl_goal", mix(lead, bass))
    # Neuer Rekord: funkelndes Arpeggio
    save("bl_record", concat(*[tone(0.045, midi(n), kind="square", duty=0.125, vol=0.18)
                               for n in (84, 88, 91, 96, 91, 96, 100)],
                             tone(0.3, midi(103), kind="square", duty=0.125, vol=0.18, decay=0.12)))


# --- Bodenlos: Musik ---------------------------------------------------------------------

def bl_music():
    bpm = 140
    eighth = 60 / bpm / 2
    # Akkordfolge pro Takt (Grundton), C – Am – F – G …
    roots = [48, 45, 41, 43, 48, 45, 41, 48,   # Teil A
             48, 45, 41, 43, 48, 45, 41, 48]   # Teil B
    roots_late = {6: 43, 14: 43}  # zweite Takthälfte: G
    # Melodie in Achteln; 0 = Pause, -1 = Ton halten
    mel = [
        76, 0, 79, 0, 84, 0, 79, 76,
        81, 0, 76, 0, 72, 74, 76, 0,
        77, 0, 81, 0, 84, 0, 81, 77,
        79, 0, 74, 0, 71, 72, 74, 0,
        76, 79, 84, 79, 76, 79, 84, 88,
        86, 84, 81, 76, 84, 81, 76, 72,
        77, 81, 84, 81, 79, 83, 86, 83,
        84, -1, -1, -1, 79, -1, 84, 0,
        79, -1, 76, -1, 72, -1, 76, 79,
        81, -1, -1, 84, 83, 81, 79, 76,
        77, -1, 81, -1, 79, 77, 76, 74,
        74, -1, 79, -1, 83, -1, 86, -1,
        88, -1, 86, 84, 83, 84, 86, 88,
        84, -1, 81, -1, 76, -1, 81, 84,
        81, 79, 77, 81, 83, 81, 79, 83,
        84, -1, -1, -1, -1, -1, 0, 0,
    ]
    total = int(len(mel) * eighth * RATE)
    track = [0.0] * total

    def put(samples, at):
        s = int(at * RATE)
        for i, v in enumerate(samples):
            if s + i < total:
                track[s + i] += v

    # Melodie: Rechteck 25 %, Länge inkl. gehaltener Achteln
    i = 0
    while i < len(mel):
        n = mel[i]
        length = 1
        while i + length < len(mel) and mel[i + length] == -1:
            length += 1
        if n > 0:
            put(tone(length * eighth * 0.92, midi(n), kind="square", duty=0.25, vol=0.16,
                     decay=0.25 + 0.1 * length, vibrato=0.004 if length > 2 else 0.0, vib_rate=6), i * eighth)
        i += length
    # Bass: Dreieck, Oktavsprung in Achteln
    for bar, root in enumerate(roots):
        for k in range(8):
            r = roots_late.get(bar, root) if k >= 4 else root
            put(tone(eighth * 0.85, midi(r + (12 if k % 2 else 0)), kind="triangle", vol=0.32,
                     decay=0.2), (bar * 8 + k) * eighth)
    # Begleitung: kurze Akkord-Stöße auf den Zählzeiten 2 und 4 (Rechteck 12,5 %, leise)
    chords = {48: (64, 67, 72), 45: (64, 69, 72), 41: (65, 69, 72), 43: (62, 67, 71)}
    for bar, root in enumerate(roots):
        for k in (2, 6):
            r = roots_late.get(bar, root) if k >= 4 else root
            for n in chords[r]:
                put(tone(eighth * 0.5, midi(n), kind="square", duty=0.125, vol=0.035, decay=0.05),
                    (bar * 8 + k) * eighth)
    # Schlagzeug
    for bar in range(len(roots)):
        for k in range(8):
            at = (bar * 8 + k) * eighth
            if k in (0, 4):
                put(tone(0.12, 160, 45, kind="sine", vol=0.55, decay=0.05, curve=0.4), at)  # Bassdrum
            if k in (2, 6):
                put(noise(0.14, vol=0.22, decay=0.04, lowpass=0.6), at)  # Snare
            put(noise(0.03, vol=0.06 if k % 2 else 0.09, decay=0.008, lowpass=1.0), at)  # Hi-Hat
    save("music_bodenlos", track, peak=0.8)


# --- Hauptmenü: Musik --------------------------------------------------------------------

def hub_music():
    """Ruhige Schleife: weiche Akkordflächen, Arpeggio mit Echo, runder Bass. Ohne Schlagzeug.
    Ausklänge über das Ende hinaus werden an den Anfang gelegt → nahtlose Schleife."""
    bpm = 72
    beat = 60 / bpm
    bars = 8
    total = int(bars * 4 * beat * RATE)
    track = [0.0] * total

    def put(samples, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(samples):
            track[(s0 + i) % total] += v * vol

    def pad(dur, freq, vol):
        """Weiche Fläche: Sinus + leiser, minimal verstimmter Dreieck, langsamer Ein- und Ausklang."""
        n = int(dur * RATE)
        out = []
        ph1 = ph2 = 0.0
        for i in range(n):
            t = i / RATE
            ph1 += freq / RATE
            ph2 += freq * 1.004 / RATE
            env = min(1.0, t / 1.2) * min(1.0, (dur - t) / 1.5)
            out.append((osc("sine", ph1) * 0.75 + osc("triangle", ph2) * 0.25) * env * vol)
        return out

    # Fmaj7 – Em7 – Dm7 – Cmaj7, zweimal (zweite Runde mit anderem Arpeggio-Muster)
    chords = [
        (53, [65, 69, 72, 76]),   # Fmaj7
        (52, [64, 67, 71, 74]),   # Em7
        (50, [62, 65, 69, 72]),   # Dm7
        (48, [64, 67, 71, 72]),   # Cmaj7
    ] * 2
    bar_len = 4 * beat
    for b, (root, ch) in enumerate(chords):
        at = b * bar_len
        for n in ch[:3]:
            put(pad(bar_len + 1.6, midi(n), 0.07), at)
        put(tone(bar_len * 0.95, midi(root - 12), kind="sine", vol=0.32, attack=0.04, decay=1.6), at)
        put(tone(bar_len * 0.45, midi(root - 12), kind="sine", vol=0.18, attack=0.04, decay=0.8), at + 2.5 * beat)
        # Arpeggio in Achteln, mit zwei Echos (punktierte Achtel)
        pattern = [0, 1, 2, 3, 2, 1, 2, 3] if b < 4 else [3, 2, 1, 2, 0, 2, 3, 1]
        for k, idx in enumerate(pattern):
            note = ch[idx] + 12
            at_n = at + k * beat / 2
            blip = tone(0.9, midi(note), kind="sine", vol=0.11, attack=0.005, decay=0.25)
            put(blip, at_n)
            put(blip, at_n + beat * 0.75, 0.45)
            put(blip, at_n + beat * 1.5, 0.2)
    save("music_hub", track, peak=0.6)


# --- Galactic Crystal ---------------------------------------------------------------------

def gc_sounds():
    save("gc_menu_move", tone(0.06, 1500, 1700, kind="sine", vol=0.3, decay=0.02))
    save("gc_menu_accept", mix(tone(0.25, midi(84), kind="triangle", vol=0.3, decay=0.07),
                               tone(0.25, midi(91), kind="sine", vol=0.2, decay=0.08), offsets=[0.0, 0.04]))
    save("gc_menu_back", tone(0.12, 1100, 600, kind="sine", vol=0.32, decay=0.04))
    save("gc_pickup", mix(tone(0.12, midi(96), kind="sine", vol=0.3, decay=0.035),
                          tone(0.12, midi(103), kind="sine", vol=0.14, decay=0.03)))
    save("gc_boost", mix(noise(0.5, vol=0.4, decay=0.2, lowpass=0.16),
                         tone(0.45, 90, 240, kind="saw", vol=0.1, curve=0.5)))
    save("gc_drone", concat(tone(0.06, midi(79), kind="square", duty=0.25, vol=0.14),
                            tone(0.1, midi(86), kind="square", duty=0.25, vol=0.14, decay=0.05)))
    save("gc_break", mix(noise(0.35, vol=0.45, decay=0.09, lowpass=0.3),
                         tone(0.3, 220, 60, kind="triangle", vol=0.35, curve=0.6),
                         concat(silence(0.06), *[tone(0.06, midi(n), kind="sine", vol=0.16, decay=0.03)
                                                 for n in (91, 96, 100)])))
    save("gc_sell", mix(concat(*[tone(0.05, midi(n), kind="sine", vol=0.25, decay=0.03) for n in (84, 88, 91, 96)],
                               tone(0.32, midi(100), kind="sine", vol=0.25, decay=0.12)),
                        noise(0.08, vol=0.12, decay=0.02, lowpass=0.9)))
    save("gc_buy", mix(tone(0.2, midi(76), kind="triangle", vol=0.3, decay=0.07),
                       tone(0.25, midi(83), kind="triangle", vol=0.28, decay=0.08), offsets=[0.0, 0.07]))
    save("gc_place", mix(noise(0.05, vol=0.3, decay=0.012, lowpass=0.4),
                         tone(0.08, 300, 180, kind="triangle", vol=0.35, decay=0.03)))
    save("gc_rotate", tone(0.07, 600, 900, kind="triangle", vol=0.25, decay=0.03))
    save("gc_remove", tone(0.1, 500, 250, kind="triangle", vol=0.3, decay=0.04))
    save("gc_error", concat(tone(0.07, 200, kind="square", duty=0.5, vol=0.12), silence(0.02),
                            tone(0.09, 160, kind="square", duty=0.5, vol=0.12)))


def gc_music():
    """Schwebende Weltraum-Schleife: Flächen, pulsierender Bass, Kristall-Glöckchen mit Echo.
    Ausklänge über das Ende hinaus werden an den Anfang gelegt → nahtlose Schleife."""
    bpm = 84
    beat = 60 / bpm
    bars = 8
    total = int(bars * 4 * beat * RATE)
    track = [0.0] * total

    def put(samples, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(samples):
            track[(s0 + i) % total] += v * vol

    def pad(dur, freq, vol):
        n = int(dur * RATE)
        out = []
        ph1 = ph2 = 0.0
        for i in range(n):
            t = i / RATE
            ph1 += freq / RATE
            ph2 += freq * 1.006 / RATE
            env = min(1.0, t / 1.6) * min(1.0, (dur - t) / 1.8)
            wob = 1.0 + 0.15 * math.sin(2 * math.pi * 0.25 * t)
            out.append((osc("sine", ph1) * 0.6 + osc("triangle", ph2) * 0.4) * env * vol * wob)
        return out

    # Dm9 – Bbmaj7 – Fmaj7 – C(add9), zweimal
    chords = [
        (50, [62, 65, 69, 76]),
        (46, [62, 65, 69, 70]),
        (53, [60, 65, 69, 72]),
        (48, [60, 64, 67, 74]),
    ] * 2
    bar_len = 4 * beat
    bells = [[2, 3, 1, 3, 2, 0, 3, 1], [3, 1, 2, 0, 3, 2, 1, 3]]
    for b, (root, ch) in enumerate(chords):
        at = b * bar_len
        for n in ch[:3]:
            put(pad(bar_len + 1.8, midi(n), 0.065), at)
        for k in range(8):  # weicher Bass in Achteln
            put(tone(beat * 0.45, midi(root - 12), kind="triangle", vol=0.2 if k % 2 == 0 else 0.11,
                     attack=0.01, decay=0.18), at + k * beat / 2)
        pattern = bells[b // 4]
        for k, idx in enumerate(pattern):
            if (k + b) % 3 == 2:
                continue
            note = ch[idx] + 12
            t0 = at + k * beat / 2
            bell = mix(tone(1.0, midi(note), kind="sine", vol=0.1, attack=0.003, decay=0.35),
                       tone(1.0, midi(note) * 2.01, kind="sine", vol=0.03, attack=0.003, decay=0.18))
            put(bell, t0)
            put(bell, t0 + beat * 0.75, 0.4)
            put(bell, t0 + beat * 1.5, 0.16)
    save("music_galactic", track, peak=0.6)


if __name__ == "__main__":
    print(f"-> {OUT}")
    hub_sounds()
    bl_menu_sounds()
    bl_game_sounds()
    bl_music()
    hub_music()
    gc_sounds()
    gc_music()
