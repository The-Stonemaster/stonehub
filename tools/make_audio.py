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
  tr_*            Tractioneer – Diesel (zwei nahtlose Schleifen für die Drehzahl), Schalter, Druckluft,
                  Schlamm, Wasser, Naturkulisse; Menüklicks mechanisch
  music_tractioneer  ruhige Folk-Schleife (gezupfte Gitarre, Bass, Shaker) für Fahrzeugwahl und Pause
  ww_*            Würfelwelt – Abbauen je Material, Setzen, Essen, Eimer, Truhe, Tierlaute (Schaf, Kuh,
                  Huhn, Schwein), Menüklicks hölzern
  music_wuerfelwelt  ruhiges Klavierstück (Glockenklavier + weiche Flächen), wird im Spiel ab und zu
                  einmal gespielt
  aa_*            Alge Alge Alge – Hebel, Walzen (Schleife), Anschlag, Münzen, Gewinn-Glocken, Jackpot-Fanfare,
                  Glück, Funken, Ticketdrucker, Kasse, Glücksbringer; Menüklicks als Spielhallen-Blips
  music_alge      Spielhallen-Lounge (E-Piano, Bass, leichtes Schlagzeug, Melodie mit Echo), nahtlose Schleife
  cs_*            CS:NO – Schüsse je Waffe, Mechanik, Schritte, Granaten, Treffer (Helm-„Dink“), Bombe,
                  Rundenklänge, Menüklicks knackig
  music_csno      treibende Synthesizer-Schleife für Start- und Pausenmenü
  mw_*            Mondwerk – Bauen (Servo + Klonk), Abreißen, Drehen, Fehler, Missions-Funkton (Quindar-Piepser
                  wie im Apollo-Sprechfunk) mit Glocken, Countdown, Raketenstart, Mondnacht/Morgen; Menüs sphärisch
  music_mondwerk  weite, ruhige Weltraum-Schleife (Flächen, Echo-Arpeggio, Sonar, Melodie), läuft im Spiel
  sc_*            Steinclicker – Klopfen auf Stein (dumpfer Schlag + Splitter-Klick), Kaufen (Holzschlag + Marimba),
                  Upgrade, Goldstein (Funkeln, Glocken), Erfolg, neues Zeitalter (Grollen + Glocken); Menüs als Kieselklacken
  music_steinclicker  entspannte Lithophon-Lounge (Marimba, weiche Flächen, Bass, leiser Shaker), nahtlose Schleife
  jp_*            Jumpocalypse – Sprung, Landung, Draufspringen, Treffer, Husten im Nebel, Absturz, Kronkorken,
                  Kisten, Raketenrucksack, Bröckeln, Ranken, Knarzen, Krähe, Warnung, Trümmer, Böe, Stromausfall,
                  Donner, Höhenmarke, neue Figur; Menüs als rostige Metall-Blips
  music_jumpocalypse  treibende Chiptune-Schleife in a-Moll (Rechteck-Melodie mit Echo, Achtel-Bass, Rausch-Schlagzeug)
  ss_*            Schwimmstein – Paddel- und Ruderschläge, Spritzer, Anstoßen an Fliesen, Kentern, Aufrichten,
                  Großbaum, Flaschenpost (Glas, Glocken), Papier, Funkeln; Schleifen für Plätschern, Rauschen am
                  Rumpf, Außenborder, Z-Antrieb, Jetski, Luftschraube, Schaufelrad, Luftzug, Wasserfall,
                  Hallen-Atmosphäre; Menüs als Wassertropfen
  music_schwimmstein  verträumte Hallen-Musik (E-Piano, Flächen, Glockenspiel mit Echo, Tropfen), 76 BPM
  at_*            Athena – Schwert, Bogen, Steinzauber (Geschoss, Block, Steinhaut, Beben), Treffer, Herzen,
                  Kristalle, Kiesel, Truhe, Fanfare für Gegenstände, Rätsel gelöst, Türen, Schlösser, Treppen,
                  Schalter, Strom, Laser, Bossklänge; Menüs als weiche 16-Bit-Blips
  music_athena        Oberwelt: heldenhafter Marsch in D-Dur (Pulse-Melodie, Streicher, Bass, Schlagzeug), 132 BPM
  music_athena_dorf   Dorf und Häuser: ruhige Harfe und Flöte in F-Dur, 92 BPM
  music_athena_tempel Wurzeltempel: geheimnisvoll in a-Moll (Flächen, gezupfte Arpeggios, Tropfen), 84 BPM
  music_athena_turm   Athenas Turm: Synthesizer-Arpeggios in e-Moll, pulsierender Bass, 120 BPM
  music_athena_boss   Bosskampf: treibend in c-Moll (Bass-Ostinato, Streicher-Stöße, Schlagzeug), 150 BPM
  music_athena_finale Athenas Thema: warm in G-Dur (Streicher, Glocken, sanfte Melodie), Titelbild und Abspann, 76 BPM
  ps_*            Pokestein – DS-artige Rechteck-Blips (Menü, Text), Feldklänge (Zerschlagen, Graben, Stemmen, Lava,
                  Rumpeln, Kristallschalter, Zeichenstein), Kampf (Treffer je Wirkung, Fangstein-Wackeln, Gefangen,
                  Erfahrung, Stufe, Werte, Zustände), kleine Fanfaren, Entwicklung, sechs Wesensrufe (ps_ruf_1–6)
  music_pokestein_titel        Titelbild und Abspann: feierlich in C-Dur, 96 BPM
  music_pokestein_ort          Orte: gemütlich in F-Dur (Flöte, Harfe), 104 BPM
  music_pokestein_route        Routen: unternehmungslustig in G-Dur (Puls-Melodie, Marsch), 126 BPM
  music_pokestein_nacht        Orte und Routen bei Nacht: ruhig in a-Moll (Glocken, Echo), 80 BPM
  music_pokestein_hoehle       Höhlen: tropfend in d-Moll, 88 BPM
  music_pokestein_fundstaette  Fundstätten: uralt in e-Moll (Flöte, Glocken), 72 BPM
  music_pokestein_rast         Rasthaus und Laden: warm in C-Dur, 92 BPM
  music_pokestein_kampf        Kampf gegen wilde Wesen: treibend in a-Moll, 150 BPM
  music_pokestein_trainer      Trainer und Rivale: heldenhaft in d-Moll, 160 BPM
  music_pokestein_waechter     Wächter und Lithara: gewaltig in c-Moll, 138 BPM
  ow_*            Orbitwerk – Vektor-Automaten-Klänge: Menüs als runde Sinus-Blips, Bauen (Servo + Andocken),
                  Ausbau (aufsteigender Zweiklang), Abriss, Fehler, Raketenstart (Fauchen), Sonde angekommen
                  (Funkpiepser + Glocken), Fracht (Klick), Körperwechsel (Wusch), Zoom, Mission, Station,
                  Meilenstein, Segment (Laserzirpen), Sphäre geschlossen, neues Sonnensystem, Technologie, Willkommen
  music_orbitwerk weite Synthesizer-Schleife in d-Moll (Echo-Arpeggio aus Rechteck und Dreieck, Flächen, runder
                  Bass, leiser Shaker), 96 BPM – ruhig genug für stundenlanges Spielen
  sk_*            Stonecart – Handheld-Blips für Menüs, Countdown, Kart-Motor (zwei nahtlose Schleifen), Drift-
                  quietschen (Schleife), Hüpfer, Funken (blau/rot), Schub, Landung, Bande, Sturz, Bergung, Münzen,
                  Item-Kisten, Treffer, Explosion, Blitz, Tinte, Beben, Horn, Kristall-Warnung, Runde, letzte Runde,
                  Ziel-Fanfare, kleine Stimmen (Formantsynthese)
  music_stonecart_titel     Titel und Menüs: Kiesel-Cup-Thema in C-Dur, 140 BPM
  music_stonecart_wiesen    Kieselwiesen: sonnig in F-Dur, 150 BPM
  music_stonecart_schlucht  Rotfels-Schlucht: Galopp-Bass und gezupfte Melodie in e-Moll, 136 BPM
  music_stonecart_stadt     Rankenstadt: treibender Synth-Bass in a-Moll, 152 BPM
  music_stonecart_sterne    Sternenbahn: schwebende Arpeggios in d-Moll, 128 BPM
  music_stonecart_stern     Glitzerstern (unbesiegbar): schnell in C-Dur, 172 BPM
  music_stonecart_ziel      Ergebnis: entspannt in G-Dur, 112 BPM
  music_stonecart_pokal     Siegerehrung: Fanfare in B-Dur, 100 BPM
  sg_*            Steingott – Kieselklicks und Steinglocken für Menüs, Schöpfungs-Gong (Volk setzen), Glocken für
                  Städte und Zeitalter, Kriegshorn mit Trommeln, Frieden (Akkord), Eroberung (Fanfare), Untergang,
                  Gefecht (Schuss, Kanone, Rakete/Feuer, Biss), Explosion, Ausladen, Donner, Erdbeben, Meteor
                  (Fallen, Einschlag), Segen (Glockenregen), Fluch (Schwebung)
  music_steingott ruhige, weite Schleife in D-Dorisch (Streicherflächen, Harfe, Pauke, Flöte mit Echo), 72 BPM
  sl_*            Schlidderstein – acht Motoren (je zwei nahtlose Schleifen bei 2000 und 5000 U/min), Reifen-
                  quietschen (zwei Schleifen), Schotter, Wind, Turbo, Schleifen an Wänden; Abblasen, Auspuffknallen,
                  Begrenzer, Schalten, Anlasser, Abwürgen, Handbremse, Aufprall, Leitplanke, Wasser; Synth-Akkorde
                  für Drift, Richtungswechsel, Gutschrift, Verlust, Tore und Medaillen; Menüs als Werkzeugklicks
  music_schlidderstein_titel    Titelbild: schneller Synth-Tanz in a-Moll, 150 BPM
  music_schlidderstein_ring     Kieselring: d-Moll, 156 BPM
  music_schlidderstein_pass     Mondpass: h-Moll mit Arpeggio, 160 BPM
  music_schlidderstein_hafen    Hafenbecken: Breakbeat in c-Moll, 140 BPM
  music_schlidderstein_bruch    Steinbruch: rockiger Synthesizer in e-Moll, 138 BPM
  music_schlidderstein_insel_1  Freie Fahrt: Küste am Nachmittag in F-Dur, 108 BPM
  music_schlidderstein_insel_2  Freie Fahrt: Abendfahrt in a-Moll, 100 BPM
  music_schlidderstein_garage   Garage: lässig in G-Dur, 96 BPM
  kw_*            Kehrwerk – Emaille- und Holzklicks für Menüs, Blättern, Fegen (Feld sauber), Abladen (Klappern), Kasse,
                  Einstellen, Ausbau, Reparatur, Panne, Fähnchen, Stufe, Fundstück, Auftrag, Brief, Projekt fertig,
                  Morgenglocke, Feierabend, Hafenfest
  music_kehrwerk        Arbeitstag: beschwingte Hafen-Bossa in G-Dur (gezupfte Saiten, Marimba, Besen), 116 BPM
  music_kehrwerk_abend  Abend: ruhige Fassung in e-Moll (Saiten, Glocken, Flächen), 84 BPM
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


# --- Tractioneer ----------------------------------------------------------------------------

trng = random.Random(2026)  # eigener Zufall, damit die übrigen Klänge unverändert bleiben


def lowpass(data, a):
    """Einpoliger Tiefpass (a klein = dumpfer)."""
    out = []
    y = 0.0
    for v in data:
        y += (v - y) * a
        out.append(y)
    return out


def circular(total, events):
    """Legt Klangstücke ringförmig in eine Schleife der Länge total (Samples) → nahtlos."""
    track = [0.0] * total
    for samples, at in events:
        s0 = int(at) % total
        for i, v in enumerate(samples):
            track[(s0 + i) % total] += v
    return track


def periodic_lowpass(loop, a):
    """Tiefpass auf eine Schleife, ohne Sprung an der Nahtstelle (zweimal durchlaufen, zweite Runde nehmen)."""
    y = 0.0
    out = [0.0] * len(loop)
    for rnd in range(2):
        for i, v in enumerate(loop):
            y += (v - y) * a
            if rnd == 1:
                out[i] = y
    return out


def diesel_loop(firing_hz, firings, bright):
    """Sechszylinder-Diesel: Verbrennungsstöße mit Resonanz und Nagelgeräusch, je Zylinder leicht
    verschieden; nahtlos (ganze Arbeitsspiele, ringförmig gemischt)."""
    per = int(round(RATE / firing_hz))
    total = per * firings
    amps = [1.0, 0.9, 1.06, 0.94, 1.03, 0.88]
    shift = [0, 3, -2, 4, -3, 1]
    events = []
    for k in range(firings):
        cyl = k % 6
        n = int(per * 2.2)
        burst = []
        ph = 0.0
        f_res = 210.0 + 40.0 * bright
        last = 0.0
        for i in range(n):
            t = i / RATE
            env = math.exp(-t / (0.0065 - 0.0015 * bright))
            ph += f_res * (1.0 - 0.25 * min(1.0, t * 60)) / RATE
            last += (trng.uniform(-1, 1) - last) * (0.16 + 0.18 * bright)
            knock = math.exp(-t / 0.0016) * trng.uniform(-1, 1) * (0.1 + 0.16 * bright)
            burst.append((math.sin(2 * math.pi * ph) * 0.8 + last * 0.45 + knock) * env * amps[cyl])
        events.append((burst, k * per + shift[cyl]))
    loop = circular(total, events)
    # Brummen der Kurbelwelle (halbe Zündfrequenz) und Auspuffwummern
    crank = firing_hz / 3.0
    for i in range(total):
        t = i / RATE
        loop[i] += 0.16 * math.sin(2 * math.pi * crank * 1.5 * t) + 0.12 * math.sin(2 * math.pi * firing_hz * t)
    loop = periodic_lowpass(loop, 0.15 + 0.13 * bright)
    if bright > 0.5:  # leises Turbopfeifen (ganzzahlige Perioden in der Schleife)
        cycles = round(2300.0 * total / RATE)
        for i in range(total):
            loop[i] += 0.025 * math.sin(2 * math.pi * cycles * i / total)
    return loop


def noise_loop(dur, blob_fn, count, bed=0.0, bed_lp=0.05):
    total = int(dur * RATE)
    events = [(blob_fn(), trng.uniform(0, total)) for _ in range(count)]
    loop = circular(total, events)
    if bed > 0.0:
        floor = periodic_lowpass([trng.uniform(-1, 1) for _ in range(total)], bed_lp)
        for i in range(total):
            loop[i] += floor[i] * bed
    return loop


def mud_blob():
    n = int(trng.uniform(0.05, 0.16) * RATE)
    f0 = trng.uniform(90, 220)
    out = []
    ph = 0.0
    last = 0.0
    for i in range(n):
        t = i / RATE
        env = math.sin(math.pi * i / n) ** 2
        ph += (f0 * (1.0 + 1.5 * t / (n / RATE))) / RATE
        last += (trng.uniform(-1, 1) - last) * 0.12
        out.append((math.sin(2 * math.pi * ph) * 0.5 + last * 1.2) * env * trng.uniform(0.3, 0.6))
    return out


def water_blob():
    n = int(trng.uniform(0.04, 0.14) * RATE)
    out = []
    a = 0.0
    b = 0.0
    for i in range(n):
        env = math.exp(-i / (n * 0.35))
        x = trng.uniform(-1, 1)
        a += (x - a) * 0.55
        b += (a - b) * 0.25
        out.append((a - b) * env * trng.uniform(0.4, 0.8))
    return out


def chirp(f0, f1, dur, vol):
    n = int(dur * RATE)
    out = []
    ph = 0.0
    for i in range(n):
        k = i / max(n - 1, 1)
        f = f0 + (f1 - f0) * k
        ph += f / RATE
        env = math.sin(math.pi * k) ** 1.5
        out.append(math.sin(2 * math.pi * ph) * env * vol)
    return out


def pluck(freq, dur, vol, damp=0.996):
    """Gezupfte Saite (Karplus-Strong)."""
    period = max(2, int(RATE / freq))
    buf = [trng.uniform(-1, 1) for _ in range(period)]
    out = []
    idx = 0
    n = int(dur * RATE)
    last = 0.0
    for i in range(n):
        v = buf[idx]
        nxt = buf[(idx + 1) % period]
        buf[idx] = (v + nxt) * 0.5 * damp
        idx = (idx + 1) % period
        last += (v - last) * 0.6
        out.append(last * vol * min(1.0, i / 40.0))
    return out


def tr_sounds():
    # Menü: mechanische Kippschalter
    save("tr_menu_move", mix(noise(0.03, vol=0.35, decay=0.004, lowpass=0.7),
                             tone(0.04, 1400, 900, kind="triangle", vol=0.18, decay=0.008)))
    save("tr_menu_accept", mix(noise(0.05, vol=0.45, decay=0.006, lowpass=0.6),
                               tone(0.08, 520, 380, kind="triangle", vol=0.3, decay=0.02),
                               concat(silence(0.05), tone(0.12, 784, kind="sine", vol=0.18, decay=0.04))))
    save("tr_menu_back", mix(noise(0.05, vol=0.4, decay=0.006, lowpass=0.5),
                             tone(0.09, 420, 260, kind="triangle", vol=0.3, decay=0.025)))
    hiss = lowpass([trng.uniform(-1, 1) for _ in range(int(0.32 * RATE))], 0.55)
    hiss = [v * math.exp(-i / (0.09 * RATE)) * 0.35 for i, v in enumerate(hiss)]
    clunk = mix(noise(0.06, vol=0.6, decay=0.01, lowpass=0.25), tone(0.12, 140, 70, kind="triangle", vol=0.6, decay=0.03))
    save("tr_toggle_on", mix(clunk, hiss, offsets=[0.0, 0.03]))
    save("tr_toggle_off", mix(hiss, clunk, offsets=[0.0, 0.12]))
    save("tr_shift", mix(noise(0.08, vol=0.55, decay=0.012, lowpass=0.3),
                         tone(0.1, 180, 90, kind="triangle", vol=0.45, decay=0.025),
                         concat(silence(0.03), noise(0.05, vol=0.25, decay=0.008, lowpass=0.8))))
    pss = lowpass([trng.uniform(-1, 1) for _ in range(int(0.6 * RATE))], 0.7)
    pss = [v * min(1.0, i / 300.0) * math.exp(-i / (0.16 * RATE)) * 0.5 for i, v in enumerate(pss)]
    save("tr_handbrake", mix(noise(0.05, vol=0.5, decay=0.01, lowpass=0.3), pss, offsets=[0.0, 0.02]))
    # Anlasser: schnelles Orgeln, dann springt der Diesel an
    crank = []
    for k in range(9):
        crank.extend(mix(noise(0.07, vol=0.3, decay=0.02, lowpass=0.35),
                         tone(0.07, 95 + k * 4, kind="saw", vol=0.12, decay=0.03)))
    run = diesel_loop(35.0, 30, 0.2)
    ramp = [v * min(1.0, i / (0.5 * RATE)) * (1.0 - max(0.0, (i - 0.6 * RATE) / (0.3 * RATE))) for i, v in enumerate(run[:int(0.9 * RATE)])]
    save("tr_start", concat(crank, mix(noise(0.12, vol=0.5, decay=0.04, lowpass=0.2), ramp)), peak=0.85)
    # Motor (Schleifen): Leerlauf 700/min, hohe Drehzahl 1500/min
    save("tr_engine_low", diesel_loop(35.0, 36, 0.0), peak=0.8)
    save("tr_engine_high", diesel_loop(75.0, 72, 1.0), peak=0.8)
    save("tr_mud_loop", periodic_lowpass(noise_loop(2.0, mud_blob, 26, bed=0.25, bed_lp=0.04), 0.2), peak=0.7)
    save("tr_water_loop", periodic_lowpass(noise_loop(2.0, water_blob, 40, bed=0.18, bed_lp=0.3), 0.5), peak=0.7)
    save("tr_bump", mix(tone(0.25, 90, 45, kind="sine", vol=0.6, decay=0.06), noise(0.12, vol=0.4, decay=0.03, lowpass=0.15)))
    # Naturkulisse: Wind und vereinzelte Vögel (16 s, nahtlos)
    total = int(16.0 * RATE)
    wind = periodic_lowpass([trng.uniform(-1, 1) for _ in range(total)], 0.025)
    for i in range(total):
        wind[i] *= 0.55 + 0.45 * math.sin(2 * math.pi * 2 * i / total) * math.sin(2 * math.pi * 3 * i / total + 1.0)
    events = []
    for _ in range(9):
        at = trng.uniform(0, total)
        base = trng.uniform(2600, 4200)
        for j in range(trng.randint(2, 5)):
            events.append((chirp(base, base * trng.uniform(0.75, 1.25), trng.uniform(0.05, 0.12), 0.12),
                           at + j * trng.uniform(0.09, 0.16) * RATE))
    birds = circular(total, events)
    save("tr_ambient", [w * 0.9 + b for w, b in zip(wind, birds)], peak=0.6)


def tr_music():
    """Ruhige Folk-Schleife: gezupfte Gitarre (Picking), weicher Bass, leiser Shaker. G – Em – C – D."""
    bpm = 92
    beat = 60 / bpm
    bars = 8
    total = int(bars * 4 * beat * RATE)
    events = []
    chords = [(43, [55, 59, 62, 67]), (40, [52, 55, 59, 64]), (36, [48, 55, 60, 64]), (38, [50, 54, 57, 62])] * 2
    pick = [0, 2, 1, 3, 0, 2, 1, 3]
    for b, (root, ch) in enumerate(chords):
        at = b * 4 * beat
        events.append((pluck(midi(root), 2.4, 0.32, 0.997), at * RATE))
        events.append((pluck(midi(root + 7), 1.2, 0.18, 0.996), (at + 2 * beat) * RATE))
        for k, idx in enumerate(pick):
            note = ch[idx] + (12 if (b % 4 == 3 and k >= 6) else 0)
            events.append((pluck(midi(note), 1.4, 0.16, 0.995), (at + k * beat / 2) * RATE))
        for k in range(8):  # Shaker in Achteln
            v = 0.05 if k % 2 == 0 else 0.03
            events.append((noise(0.05, vol=v, decay=0.012, lowpass=0.9), (at + k * beat / 2) * RATE))
    # einfache Melodie in der zweiten Hälfte (weiches Dreieck mit Vibrato)
    mel = [(4, 71), (4.5, 74), (5, 76), (6, 74), (6.5, 71), (7, 69), (8, 67), (9, 69), (10, 71), (11, 67),
           (12, 64), (12.5, 67), (13, 69), (14, 66), (15, 62)]
    for k, (pos, note) in enumerate(mel):
        dur = (mel[k + 1][0] - pos) * beat if k + 1 < len(mel) else 1.5 * beat
        events.append((tone(dur * 0.95, midi(note), kind="triangle", vol=0.07, attack=0.03, decay=0.6,
                            vibrato=0.006, vib_rate=5.0), (16 * beat + pos * beat) * RATE))
    save("music_tractioneer", circular(total, events), peak=0.6)


# --- Würfelwelt ------------------------------------------------------------------------------

wrng = random.Random(1717)  # eigener Zufall, damit alle übrigen Klänge bitgleich bleiben


def wnoise(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.001):
    n = int(dur * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        last += (wrng.uniform(-1, 1) - last) * lp
        out.append(last * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def wband(dur, vol, decay, lp_a, lp_b):
    """Rauschen durch zwei Tiefpässe, Differenz = einfacher Bandpass."""
    n = int(dur * RATE)
    a = b = 0.0
    out = []
    for i in range(n):
        t = i / RATE
        x = wrng.uniform(-1, 1)
        a += (x - a) * lp_a
        b += (x - b) * lp_b
        out.append((a - b) * math.exp(-t / decay) * vol)
    return out


def wpluck(freq, dur, vol, damp=0.996, bright=0.5):
    period = max(2, int(RATE / freq))
    buf = [wrng.uniform(-1, 1) for _ in range(period)]
    out = []
    idx = 0
    last = 0.0
    for i in range(int(dur * RATE)):
        v = buf[idx]
        nxt = buf[(idx + 1) % period]
        buf[idx] = (v * bright + nxt * (1.0 - bright)) * damp
        idx = (idx + 1) % period
        last += (v - last) * 0.5
        out.append(last * vol * min(1.0, i / 30.0))
    return out


def formant_saw(dur, f0, f1, vol, vib=0.0, vib_rate=5.0, lp=0.15, attack=0.03, release=0.15):
    """Sägezahn mit Tiefpass und Hüllkurve – für Tierlaute."""
    n = int(dur * RATE)
    out = []
    ph = 0.0
    y = 0.0
    for i in range(n):
        t = i / RATE
        k = i / max(1, n - 1)
        f = f0 + (f1 - f0) * k
        f *= 1.0 + vib * math.sin(2 * math.pi * vib_rate * t)
        ph += f / RATE
        x = 2.0 * (ph % 1.0) - 1.0
        y += (x - y) * lp
        env = min(1.0, t / attack) * min(1.0, (dur - t) / release)
        out.append(y * env * vol)
    return out


def ww_sounds():
    # Menü: hölzerne Klicks
    save("ww_menu_move", mix(tone(0.05, 740, 620, kind="triangle", vol=0.3, decay=0.012),
                             wband(0.03, 0.15, 0.006, 0.6, 0.1)))
    save("ww_menu_accept", concat(tone(0.07, midi(79), kind="triangle", vol=0.3, decay=0.03),
                                  tone(0.16, midi(86), kind="triangle", vol=0.28, decay=0.06)))
    save("ww_menu_back", concat(tone(0.06, midi(79), kind="triangle", vol=0.28, decay=0.025),
                                tone(0.12, midi(72), kind="triangle", vol=0.28, decay=0.05)))
    save("ww_nope", tone(0.12, 160, 130, kind="triangle", vol=0.35, decay=0.05))
    save("ww_craft", mix(concat(*[tone(0.06, midi(n), kind="triangle", vol=0.22, decay=0.04) for n in (72, 76, 79)],
                                tone(0.25, midi(84), kind="sine", vol=0.24, decay=0.1)),
                         wband(0.08, 0.12, 0.02, 0.5, 0.05)))
    save("ww_pickup", tone(0.09, 600, 1400, kind="sine", vol=0.3, decay=0.03, curve=0.5))
    # Abbauen und Setzen je Material
    save("ww_dig_stone", mix(wband(0.12, 0.6, 0.025, 0.7, 0.08), tone(0.06, 180, 120, kind="triangle", vol=0.25, decay=0.015)))
    save("ww_dig_wood", mix(tone(0.12, 220, 160, kind="triangle", vol=0.5, decay=0.03),
                            tone(0.1, 440, 330, kind="sine", vol=0.15, decay=0.02), wband(0.06, 0.25, 0.012, 0.4, 0.05)))
    save("ww_dig_gravel", mix(*[wband(0.05, 0.35, 0.012, 0.45, 0.05) for _ in range(1)],
                              concat(silence(0.04), wband(0.06, 0.3, 0.015, 0.35, 0.04)),
                              concat(silence(0.08), wband(0.05, 0.25, 0.012, 0.4, 0.05))))
    save("ww_dig_sand", mix(wnoise(0.2, vol=0.3, decay=0.06, lp=0.35), concat(silence(0.05), wnoise(0.12, vol=0.2, decay=0.04, lp=0.4))))
    save("ww_dig_grass", mix(wband(0.22, 0.4, 0.06, 0.5, 0.15), concat(silence(0.06), wband(0.14, 0.3, 0.04, 0.6, 0.2))))
    save("ww_dig_wool", wnoise(0.16, vol=0.45, decay=0.05, lp=0.08))
    save("ww_dig_snow", mix(wnoise(0.16, vol=0.3, decay=0.045, lp=0.25), concat(silence(0.05), wnoise(0.1, vol=0.25, decay=0.03, lp=0.3))))
    save("ww_dig_glass", mix(wband(0.08, 0.3, 0.02, 0.9, 0.3), tone(0.1, 2400, kind="sine", vol=0.1, decay=0.03)))
    save("ww_glass", mix(wband(0.3, 0.45, 0.07, 0.95, 0.4),
                         *[concat(silence(0.02 * k), tone(0.25, f, kind="sine", vol=0.12, decay=0.06))
                           for k, f in enumerate((2600, 3300, 2900, 3900, 3100))]))
    save("ww_place_soft", mix(wnoise(0.08, vol=0.35, decay=0.02, lp=0.15), tone(0.08, 130, 90, kind="sine", vol=0.3, decay=0.03)))
    save("ww_tool_break", mix(wband(0.18, 0.5, 0.04, 0.8, 0.1), tone(0.3, 900, 200, kind="square", duty=0.25, vol=0.12, curve=0.6)))
    save("ww_hoe", mix(wband(0.2, 0.45, 0.05, 0.3, 0.03), tone(0.08, 300, 180, kind="triangle", vol=0.2, decay=0.03)))
    # Spieler
    save("ww_hurt", mix(tone(0.18, 260, 140, kind="triangle", vol=0.45, decay=0.07, curve=0.6),
                        wnoise(0.08, vol=0.25, decay=0.02, lp=0.3)))
    save("ww_splash", mix(wnoise(0.45, vol=0.5, decay=0.12, lp=0.35), wband(0.3, 0.3, 0.08, 0.6, 0.15)))
    save("ww_eat", concat(*[mix(wband(0.06, 0.5, 0.015, 0.55, 0.08), tone(0.04, 200, 150, kind="triangle", vol=0.15, decay=0.01))
                            for _ in range(2)]))
    save("ww_drink", concat(tone(0.09, 300, 520, kind="sine", vol=0.35, decay=0.04), tone(0.09, 280, 480, kind="sine", vol=0.3, decay=0.04)))
    save("ww_burp", formant_saw(0.32, 120, 95, 0.4, vib=0.08, vib_rate=22.0, lp=0.08, attack=0.02, release=0.08))
    # Eimer, Truhe
    slosh = lambda up: mix(wnoise(0.35, vol=0.35, decay=0.1, lp=0.25),
                          tone(0.3, 300 if up else 700, 700 if up else 300, kind="sine", vol=0.12, decay=0.1))
    save("ww_bucket_fill", slosh(True))
    save("ww_bucket_empty", slosh(False))
    save("ww_milk", mix(slosh(True), tone(0.15, 600, 800, kind="sine", vol=0.1, decay=0.05)))
    save("ww_chest_open", mix(formant_saw(0.35, 180, 260, 0.18, lp=0.05, attack=0.05, release=0.1),
                              concat(silence(0.28), tone(0.1, 160, 110, kind="triangle", vol=0.35, decay=0.03))))
    save("ww_chest_close", mix(formant_saw(0.25, 240, 170, 0.15, lp=0.05, attack=0.03, release=0.08),
                               concat(silence(0.18), mix(tone(0.12, 140, 90, kind="triangle", vol=0.5, decay=0.03),
                                                         wnoise(0.06, vol=0.3, decay=0.015, lp=0.2)))))
    # Tiere (eigene, verspielte Laute)
    save("ww_schaf", formant_saw(0.65, 330, 300, 0.45, vib=0.06, vib_rate=7.5, lp=0.12, attack=0.04, release=0.2))
    save("ww_kuh", formant_saw(1.0, 118, 100, 0.55, vib=0.015, vib_rate=4.0, lp=0.05, attack=0.12, release=0.3))
    save("ww_huhn", concat(tone(0.07, 620, 800, kind="square", duty=0.3, vol=0.12, decay=0.03), silence(0.05),
                           tone(0.08, 700, 900, kind="square", duty=0.3, vol=0.12, decay=0.03), silence(0.04),
                           tone(0.12, 560, 640, kind="square", duty=0.3, vol=0.1, decay=0.05)))
    grunt = []
    for i in range(int(0.45 * RATE)):
        t = i / RATE
        am = 0.5 + 0.5 * math.sin(2 * math.pi * 28 * t)
        grunt.append(math.sin(2 * math.pi * (140 - 40 * t) * t) * am * math.exp(-t / 0.2) * 0.4)
    save("ww_schwein", mix(grunt, wnoise(0.4, vol=0.25, decay=0.15, lp=0.12)))
    save("ww_shear", concat(wband(0.04, 0.5, 0.008, 0.95, 0.4), silence(0.07), wband(0.04, 0.5, 0.008, 0.95, 0.4)))
    save("ww_egg", tone(0.12, 520, 180, kind="sine", vol=0.4, decay=0.04, curve=0.6))
    save("ww_poof", wnoise(0.4, vol=0.4, decay=0.12, lp=0.1, attack=0.02))


def ww_music():
    """Ruhiges Stück (ca. 64 s): Glockenklavier über weichen Flächen, viel Raum, ohne Schlagzeug.
    Fmaj7 – Am7 – Dm9 – G(sus) – Cmaj7 – Em7 – Fmaj7 – G. Wird im Spiel einmal gespielt, dann Stille."""
    bpm = 60
    beat = 60 / bpm
    bars = 16
    total = int(bars * 4 * beat * RATE) + int(4 * RATE)
    track = [0.0] * total

    def put(samples, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(samples):
            if s0 + i < total:
                track[s0 + i] += v * vol

    def piano(freq, dur, vol):
        n = int(dur * RATE)
        out = []
        for i in range(n):
            t = i / RATE
            env = min(1.0, t / 0.006) * math.exp(-t / 1.1)
            v = math.sin(2 * math.pi * freq * t) + 0.35 * math.sin(2 * math.pi * freq * 2.0 * t) * math.exp(-t / 0.4) \
                + 0.12 * math.sin(2 * math.pi * freq * 3.01 * t) * math.exp(-t / 0.2)
            out.append(v * env * vol)
        return out

    def pad(freq, dur, vol):
        n = int(dur * RATE)
        out = []
        for i in range(n):
            t = i / RATE
            env = min(1.0, t / 2.0) * min(1.0, (dur - t) / 2.0)
            out.append((math.sin(2 * math.pi * freq * t) * 0.7 + math.sin(2 * math.pi * freq * 1.003 * t) * 0.3) * env * vol)
        return out

    chords = [(53, [65, 69, 72, 76]), (57, [64, 67, 69, 72]), (50, [62, 65, 69, 76]), (55, [62, 67, 72, 74]),
              (48, [64, 67, 71, 74]), (52, [62, 64, 67, 71]), (53, [65, 69, 72, 76]), (55, [62, 65, 67, 71])] * 2
    melody = [
        [(0, 76), (1.5, 74), (2, 72)], [(0, 69), (2, 72)], [(0, 74), (1, 76), (2, 77), (3, 76)], [(0, 74), (2.5, 72)],
        [(0, 71), (1, 72), (2, 76)], [(0, 74), (2, 71)], [(0, 72), (1.5, 69), (2, 72), (3, 77)], [(0, 76), (2, 74)],
        [(0, 81), (1, 79), (2, 76)], [(0, 76), (1, 77), (2, 76), (3, 72)], [(0, 74), (2, 69)], [(0, 71), (1, 74), (2, 79)],
        [(0, 79), (1.5, 76), (2, 74)], [(0, 72), (2, 74)], [(0, 76), (1, 72), (2, 69)], [(0, 71), (2, 74), (3, 72)],
    ]
    for b, (root, ch) in enumerate(chords):
        at = b * 4 * beat
        put(pad(midi(root - 12), 4 * beat + 1.5, 0.08), at)
        for n in ch[:3]:
            put(pad(midi(n), 4 * beat + 1.5, 0.035), at)
        # gebrochene Begleitung, leise
        for k, idx in enumerate([0, 2, 1, 3]):
            put(piano(midi(ch[idx]), 2.5, 0.05), at + k * beat + 0.5 * beat)
        for pos, note in melody[b]:
            put(piano(midi(note), 3.0, 0.13), at + pos * beat)
    # sanft ausblenden
    fade = int(4 * RATE)
    for i in range(fade):
        track[total - fade + i] *= 1.0 - i / fade
    save("music_wuerfelwelt", track, peak=0.55)


# --- Alge Alge Alge (Spielhalle) ------------------------------------------------------
# Eigener Zufall, damit alle übrigen Klänge bitgleich bleiben.

arng = random.Random(4711)


def anoise(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.001):
    n = int(dur * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        last += (arng.uniform(-1, 1) - last) * lp
        env = min(1.0, t / attack) * math.exp(-t / decay)
        out.append(last * env * vol)
    return out


def ahigh(data, a=0.15):
    """Einfacher Hochpass (Signal minus Tiefpass)."""
    out = []
    low = 0.0
    for v in data:
        low += (v - low) * a
        out.append(v - low)
    return out


def partials(freq, dur, vol, decay, parts, attack=0.002, detune=0.0):
    """Summe von Teiltönen (Verhältnis, Lautstärke) mit eigenem Abklingen – Glocken, Münzen."""
    n = int(dur * RATE)
    out = [0.0] * n
    for ratio, amp in parts:
        f = freq * ratio * (1.0 + arng.uniform(-detune, detune))
        d = decay / (0.6 + ratio * 0.4)
        for i in range(n):
            t = i / RATE
            out[i] += math.sin(2 * math.pi * f * t) * amp * math.exp(-t / d) * min(1.0, t / attack)
    return [v * vol for v in out]


def clink(freq=2600.0, vol=0.3):
    return partials(freq, 0.22, vol, 0.07, [(1.0, 1.0), (1.47, 0.55), (2.09, 0.4), (2.76, 0.22)], detune=0.01)


def abell(freq, dur, vol, decay=0.5):
    return partials(freq, dur, vol, decay, [(1.0, 1.0), (2.0, 0.45), (2.76, 0.3), (5.4, 0.12)])


def coin_cascade(dur, count, vol, base=2400.0):
    events = []
    for k in range(count):
        t = (k / count) ** 1.6 * dur * 0.85 + arng.uniform(0, 0.03)
        events.append((t, clink(base * arng.uniform(0.85, 1.25), vol * arng.uniform(0.5, 1.0))))
    n = int(dur * RATE) + int(0.25 * RATE)
    out = [0.0] * n
    for t, c in events:
        s0 = int(t * RATE)
        for i, v in enumerate(c):
            if s0 + i < n:
                out[s0 + i] += v
    return out


def aa_sounds():
    # Menü: kurze Spielhallen-Blips
    save("aa_menu_move", tone(0.045, 1250, 1350, kind="square", duty=0.25, vol=0.13, decay=0.02))
    save("aa_menu_accept", concat(tone(0.05, midi(79), kind="square", duty=0.25, vol=0.15, decay=0.03),
                                  tone(0.09, midi(86), kind="square", duty=0.25, vol=0.15, decay=0.05)))
    save("aa_menu_back", concat(tone(0.05, midi(81), kind="square", duty=0.25, vol=0.14, decay=0.03),
                                tone(0.08, midi(74), kind="square", duty=0.25, vol=0.14, decay=0.05)))
    # Hebel: Ratsche, Feder, Anschlag
    ratchet = []
    offs = []
    t = 0.0
    for k in range(7):
        ratchet.append(anoise(0.02, 0.5, 0.004, 0.6))
        offs.append(t)
        t += 0.032 - k * 0.002
    spring = tone(0.32, 420, 180, kind="sine", vol=0.18, decay=0.12, vibrato=0.08, vib_rate=28)
    thud = mix(tone(0.16, 110, 48, kind="sine", vol=0.6, decay=0.05), anoise(0.05, 0.35, 0.01, 0.3))
    save("aa_lever", mix(*ratchet, spring, thud, offsets=offs + [0.2, 0.2]))
    # Walzen: nahtlose Schleife (1 s) aus Brummen und gleichmäßigem Ticken
    n = RATE
    loop = [0.0] * n
    for i in range(n):
        tt = i / RATE
        loop[i] = 0.10 * math.sin(2 * math.pi * 60 * tt) + 0.05 * math.sin(2 * math.pi * 120 * tt) \
            + 0.03 * math.sin(2 * math.pi * 240 * tt)
    ticks = 28
    for k in range(ticks):
        click = anoise(0.018, 0.45, 0.003, 0.5)
        s0 = int(k / ticks * n)
        for i, v in enumerate(click):
            loop[(s0 + i) % n] += v
    save("aa_reels", loop, peak=0.7)
    save("aa_reel_stop", mix(tone(0.14, 140, 70, kind="sine", vol=0.6, decay=0.045),
                             anoise(0.04, 0.4, 0.008, 0.45), tone(0.05, 900, 700, kind="square", duty=0.3, vol=0.08, decay=0.01)))
    save("aa_coin_insert", mix(clink(2500, 0.32), clink(2900, 0.28), clink(2300, 0.3),
                               tone(0.2, 160, 80, kind="sine", vol=0.25, decay=0.06), offsets=[0.0, 0.07, 0.14, 0.2]))
    save("aa_hit", mix(abell(1046.5, 0.45, 0.32, 0.3), tone(0.05, 2093, kind="square", duty=0.25, vol=0.06, decay=0.02)))
    arp = lambda ns, step, vol: concat(*[tone(step, midi(m), kind="triangle", vol=vol, decay=step * 0.9) for m in ns])
    save("aa_win_small", mix(coin_cascade(0.8, 10, 0.25), arp([72, 76, 79, 84], 0.07, 0.3)))
    save("aa_win_big", mix(coin_cascade(1.6, 22, 0.25), arp([72, 76, 79, 84, 88, 91, 96], 0.07, 0.3),
                           abell(2093, 1.0, 0.18, 0.5), offsets=[0.0, 0.0, 0.5]))
    # Jackpot: Fanfare, Klingel, Münzregen
    fan = concat(*[tone(d, midi(m), kind="square", duty=0.35, vol=0.22, decay=d * 1.2)
                   for m, d in [(72, 0.12), (72, 0.12), (72, 0.12), (76, 0.36), (79, 0.18), (76, 0.12), (84, 0.6)]])
    fan2 = concat(*[tone(d, midi(m), kind="triangle", vol=0.2, decay=d * 1.3)
                    for m, d in [(60, 0.12), (60, 0.12), (60, 0.12), (64, 0.36), (67, 0.18), (64, 0.12), (72, 0.6)]])
    ring = []
    for k in range(26):
        ring.extend(abell(1760 if k % 2 == 0 else 1975, 0.055, 0.14, 0.06)[:int(0.055 * RATE)])
    save("aa_jackpot", mix(fan, fan2, ring, coin_cascade(2.6, 40, 0.22), offsets=[0.0, 0.0, 1.55, 0.4]), peak=0.85)
    # Glück und Funken
    sparkle = []
    offs = []
    for k in range(9):
        sparkle.append(tone(0.18, midi(84 + [0, 4, 7, 12, 16, 19, 24, 19, 24][k]), kind="sine", vol=0.18, decay=0.08))
        offs.append(k * 0.045)
    save("aa_luck", mix(*sparkle, anoise(0.5, 0.05, 0.25, 0.9), offsets=offs + [0.0]))
    crackle = []
    offs = []
    for k in range(10):
        crackle.append(ahigh(anoise(0.03, 0.5, 0.006, 1.0), 0.3))
        offs.append(arng.uniform(0, 0.4))
    save("aa_sparks", mix(*crackle, offsets=offs))
    save("aa_none", tone(0.16, 230, 170, kind="sine", vol=0.3, decay=0.06))
    save("aa_mult", mix(tone(0.3, 220, 330, kind="saw", vol=0.12, decay=0.15), tone(0.3, 277, 415, kind="saw", vol=0.1, decay=0.15),
                        tone(0.3, 330, 494, kind="saw", vol=0.1, decay=0.15)))
    # Ticketdrucker: schnelles Rattern
    printer = []
    for k in range(18):
        printer.extend(tone(0.012, 1800 + (k % 3) * 120, kind="square", duty=0.2, vol=0.12, decay=0.004))
        printer.extend(silence(0.012))
    save("aa_ticket", printer)
    # Kasse, Verkaufen, Neu bestücken
    drawer = ahigh(anoise(0.25, 0.25, 0.1, 0.5), 0.08)
    save("aa_buy", mix(abell(2093, 0.7, 0.3, 0.3), abell(2637, 0.6, 0.18, 0.25), drawer, offsets=[0.0, 0.06, 0.12]))
    save("aa_sell", mix(ahigh(anoise(0.18, 0.3, 0.06, 0.6), 0.2), clink(2700, 0.3), offsets=[0.0, 0.12]))
    shuffle = []
    offs = []
    for k in range(5):
        shuffle.append(ahigh(anoise(0.06, 0.35, 0.02, 0.7), 0.15))
        offs.append(k * 0.06)
    save("aa_reroll", mix(*shuffle, tone(0.12, midi(84), kind="square", duty=0.25, vol=0.12, decay=0.05),
                          offsets=offs + [0.32]))
    save("aa_equip", mix(tone(0.08, 600, 950, kind="sine", vol=0.35, decay=0.04), anoise(0.015, 0.3, 0.004, 0.6)))
    save("aa_pickup", tone(0.07, 320, 520, kind="sine", vol=0.3, decay=0.035))
    save("aa_activate", mix(tone(0.38, 260, 1500, kind="square", duty=0.3, vol=0.14, decay=0.25, vibrato=0.04, vib_rate=22, curve=0.6),
                            tone(0.38, 520, 3000, kind="sine", vol=0.1, decay=0.2, curve=0.6)))
    save("aa_empty", concat(tone(0.08, 110, kind="square", duty=0.5, vol=0.18, decay=0.06), silence(0.03),
                            tone(0.08, 104, kind="square", duty=0.5, vol=0.18, decay=0.06)))
    save("aa_round_end", arp([67, 72, 76, 79, 84], 0.09, 0.28))
    save("aa_unlock", mix(arp([60, 64, 67, 72, 76, 79], 0.06, 0.28), abell(1568, 0.8, 0.2, 0.4), offsets=[0.0, 0.36]))
    swoosh = []
    n = int(0.36 * RATE)
    last = 0.0
    for i in range(n):
        k = i / n
        last += (arng.uniform(-1, 1) - last) * (0.05 + 0.25 * math.sin(math.pi * k))
        swoosh.append(last * math.sin(math.pi * k) * 0.35)
    save("aa_turn", swoosh)


def aa_music():
    """Spielhallen-Lounge: E-Piano-Akkorde, Bass, leichtes Schlagzeug, Melodie mit Echo. 112 BPM, 16 Takte,
    nahtlos (Nachklang am Ende wird an den Anfang gefaltet)."""
    bpm = 112
    beat = 60.0 / bpm
    bars = 16
    total = int(bars * 4 * beat * RATE)
    track = [0.0] * total

    def put(sound, at):
        s0 = int(at * RATE)
        for i, v in enumerate(sound):
            track[(s0 + i) % total] += v

    def epiano(f, dur, vol):
        n = int(dur * RATE)
        out = []
        for i in range(n):
            t = i / RATE
            env = math.exp(-t / 0.9) * min(1.0, t / 0.004)
            mod = 1.2 * math.exp(-t / 0.25)
            out.append(math.sin(2 * math.pi * f * t + mod * math.sin(2 * math.pi * f * 2 * t)) * env * vol)
        return out

    def bass(f, dur, vol):
        n = int(dur * RATE)
        out = []
        ph = 0.0
        for i in range(n):
            t = i / RATE
            ph += f / RATE
            env = min(1.0, t / 0.006) * (1.0 - 0.5 * min(1.0, t / dur))
            if t > dur - 0.03:
                env *= max(0.0, (dur - t) / 0.03)
            out.append((0.7 * osc("triangle", ph) + 0.3 * math.sin(2 * math.pi * ph * 0.5)) * env * vol)
        return out

    def kick():
        return tone(0.22, 125, 42, kind="sine", vol=0.42, decay=0.09, curve=0.4)

    def snare():
        return mix(ahigh(anoise(0.16, 0.22, 0.05, 0.9), 0.25), tone(0.1, 190, 160, kind="sine", vol=0.1, decay=0.04))

    def hat(v):
        return ahigh(anoise(0.04, v, 0.012, 1.0), 0.5)

    def lead(f, dur, vol):
        return tone(dur, f, kind="square", duty=0.25, vol=vol, attack=0.006, decay=dur * 0.7)

    chords = [  # Cmaj7 – Am7 – Dm7 – G7 (Grundton, Akkord)
        (48, [64, 67, 71, 74]), (45, [64, 67, 69, 72]), (50, [65, 69, 72, 76]), (43, [65, 67, 71, 74]),
    ] * 4
    bass_pat = [(0, 0, 1.0), (1.5, 7, 0.5), (2, 12, 0.9), (3, 7, 0.5), (3.5, 10, 0.4)]
    melody = [  # je Takt: (Position in Schlägen, Note, Länge in Schlägen)
        [(0, 76, 1), (1, 79, 0.5), (1.5, 76, 0.5), (2, 74, 1.5)], [(0, 72, 1), (1, 76, 1), (2.5, 74, 1)],
        [(0, 77, 1), (1, 76, 0.5), (1.5, 74, 0.5), (2, 72, 1.5)], [(0, 71, 1), (1.5, 74, 1), (3, 79, 1)],
        [(0, 76, 1.5), (1.5, 79, 0.5), (2, 84, 1)], [(0, 81, 1), (1, 79, 1), (2, 76, 1.5)],
        [(0, 77, 0.5), (0.5, 76, 0.5), (1, 74, 1), (2, 77, 1), (3, 81, 0.5)], [(0, 79, 2), (2.5, 74, 1)],
    ]
    for b in range(bars):
        at = b * 4 * beat
        root, ch = chords[b]
        # E-Piano: Akkord auf 1 und kurz auf der „Und“ von 2
        for nn in ch:
            put(epiano(midi(nn), 2.2 * beat, 0.05), at)
            put(epiano(midi(nn), 1.2 * beat, 0.03), at + 1.5 * beat)
        for pos, iv, ln in bass_pat:
            put(bass(midi(root - 12 + iv), ln * beat * 0.9, 0.16), at + pos * beat)
        for k in range(4):
            put(kick() if k in (0, 2) else snare(), at + k * beat)
            put(hat(0.07), at + k * beat + 0.5 * beat)
            put(hat(0.035), at + k * beat)
        if b >= 8:  # Melodie in der zweiten Hälfte, mit Echo
            for pos, nn, ln in melody[b - 8]:
                put(lead(midi(nn), ln * beat * 0.9, 0.07), at + pos * beat)
                put(lead(midi(nn), ln * beat * 0.9, 0.025), at + (pos + 0.75) * beat)
        elif b % 2 == 1:  # erste Hälfte: kleine Glockenmotive
            for k, nn in enumerate([84, 79, 76]):
                put(abell(midi(nn), 0.5, 0.04, 0.3), at + (2 + k * 0.5) * beat)
    save("music_alge", track, peak=0.5)



# --- Steinfall --------------------------------------------------------------------------
# Glasklare Klänge zu den Edelsteinen und Korobeiniki (russisches Volkslied, 19. Jh., gemeinfrei)
# als eigenes Arrangement. Eigener Zufall, damit alle übrigen Klänge bitgleich bleiben.

srng = random.Random(3003)


def snoise(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.001):
    n = int(dur * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        last += (srng.uniform(-1, 1) - last) * lp
        out.append(last * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def sbell(freq, dur, vol, decay=0.25):
    """Glasiger Glockenton aus Teiltönen."""
    n = int(dur * RATE)
    parts = [(1.0, 1.0), (2.0, 0.35), (3.01, 0.18), (4.2, 0.08)]
    out = [0.0] * n
    for ratio, amp in parts:
        f = freq * ratio
        d = decay / (0.7 + ratio * 0.3)
        w = 2 * math.pi * f / RATE
        for i in range(n):
            out[i] += math.sin(w * i) * amp * math.exp(-i / RATE / d) * min(1.0, i / (0.002 * RATE))
    return [v * vol for v in out]


def sarp(seq, step, vol, decay=0.3, tail=0.5):
    return mix(*[sbell(midi(nn), step * 2 + tail, vol, decay) for nn in seq], offsets=[k * step for k in range(len(seq))])


def sf_sounds():
    save("sf_menu_move", sbell(2093, 0.12, 0.16, 0.04))
    save("sf_menu_accept", mix(sbell(1568, 0.3, 0.16, 0.09), sbell(2349, 0.35, 0.16, 0.1), offsets=[0, 0.05]))
    save("sf_menu_back", mix(sbell(1760, 0.25, 0.15, 0.07), sbell(1175, 0.3, 0.15, 0.08), offsets=[0, 0.05]))
    save("sf_move", mix(tone(0.03, 1700, kind="sine", vol=0.18, decay=0.008), snoise(0.015, 0.05, 0.004, 0.6)), peak=0.5)
    save("sf_rotate", tone(0.06, 950, 1400, kind="triangle", vol=0.22, decay=0.02), peak=0.6)
    save("sf_lock", mix(tone(0.09, 260, 120, kind="sine", vol=0.45, decay=0.03), snoise(0.05, 0.18, 0.012, 0.35)), peak=0.7)
    save("sf_harddrop", mix(tone(0.22, 170, 42, kind="sine", vol=0.7, decay=0.07, curve=0.6),
                            snoise(0.12, 0.35, 0.03, 0.25), sbell(1320, 0.2, 0.06, 0.05)))
    save("sf_hold", mix(tone(0.13, 480, 1500, kind="sine", vol=0.25, decay=None, curve=0.7), sbell(1760, 0.3, 0.12, 0.08),
                        offsets=[0, 0.08]), peak=0.7)
    save("sf_nope", concat(tone(0.05, 190, kind="square", duty=0.3, vol=0.12, decay=0.03), silence(0.03),
                           tone(0.06, 160, kind="square", duty=0.3, vol=0.12, decay=0.03)), peak=0.5)
    save("sf_clear1", sarp([76, 83], 0.05, 0.22, 0.2))
    save("sf_clear2", sarp([76, 81, 88], 0.045, 0.22, 0.22))
    save("sf_clear3", sarp([76, 79, 84, 91], 0.04, 0.22, 0.25))
    save("sf_clear4", mix(sarp([69, 76, 81, 84, 88, 93], 0.035, 0.24, 0.4, 0.9),
                          *[sbell(midi(nn), 1.3, 0.08, 0.5) for nn in (81, 88, 93)],
                          offsets=[0, 0.2, 0.22, 0.24]))
    # T-Spin: wirbelnder Anstieg mit Zittern
    sw = tone(0.28, 600, 2400, kind="triangle", vol=0.18, decay=None, vibrato=0.06, vib_rate=28, curve=1.6)
    save("sf_tspin", mix(sw, sbell(2637, 0.4, 0.14, 0.12), offsets=[0, 0.22]), peak=0.75)
    save("sf_b2b", mix(tone(0.3, 110, 70, kind="sine", vol=0.4, decay=0.1), sbell(1319, 0.5, 0.12, 0.18),
                       sbell(1976, 0.5, 0.1, 0.18)), peak=0.75)
    save("sf_combo", sbell(1319, 0.3, 0.2, 0.1), peak=0.7)
    save("sf_allclear", mix(sarp([72, 76, 79, 84, 88, 91, 96], 0.06, 0.2, 0.4, 1.0),
                            *[sbell(midi(nn), 1.6, 0.08, 0.6) for nn in (84, 88, 91)], offsets=[0, 0.42, 0.42, 0.42]))
    save("sf_levelup", concat(notes([69, 72, 76, 81], 0.06, kind="square", duty=0.25, vol=0.14, decay=0.05),
                              tone(0.3, midi(84), kind="square", duty=0.25, vol=0.14, decay=0.12)), peak=0.7)
    save("sf_ready", tone(0.14, 660, kind="square", duty=0.5, vol=0.14, decay=0.08), peak=0.6)
    save("sf_go", mix(tone(0.3, 990, kind="square", duty=0.5, vol=0.13, decay=0.15),
                      tone(0.3, 1320, kind="square", duty=0.25, vol=0.09, decay=0.15)), peak=0.65)
    save("sf_tick", tone(0.05, 1760, kind="sine", vol=0.25, decay=0.015), peak=0.6)
    save("sf_gameover", mix(notes([76, 72, 69, 64], 0.2, kind="triangle", vol=0.3, decay=0.15),
                            tone(1.2, midi(45), kind="triangle", vol=0.3, decay=0.4), offsets=[0, 0.8]))
    save("sf_finish", mix(notes([69, 73, 76, 81, 0, 76, 81], 0.1, kind="square", duty=0.25, vol=0.13, decay=0.08),
                          *[tone(1.4, midi(nn), kind="square", duty=0.25, vol=0.07, decay=0.5) for nn in (69, 73, 76, 81)],
                          offsets=[0, 0.7, 0.7, 0.7, 0.7]), peak=0.8)
    save("sf_record", sarp([81, 85, 88, 93, 97, 100], 0.05, 0.18, 0.3, 0.8))
    save("sf_logo", mix(snoise(0.04, 0.25, 0.01, 0.5), tone(0.07, 700, 420, kind="sine", vol=0.25, decay=0.02)), peak=0.6)


def sf_music():
    """Korobeiniki in a-Moll, 144 BPM, Form A A B A (32 Takte, ca. 53 s, nahtlos).
    Eigenes Arrangement: Rechteck-Melodie mit leichtem Vibrato, Dreieck-Bass (Grundton/Oktave),
    Glas-Arpeggios, leichtes Schlagzeug; der B-Teil ruhiger mit Flächen."""
    bpm = 144
    e8 = 60 / bpm / 2
    bar = 8 * e8
    total = int(32 * bar * RATE)
    track = [0.0] * total

    def put(samples, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(samples):
            track[(s0 + i) % total] += v * vol

    a_mel = [(76, 2), (71, 1), (72, 1), (74, 2), (72, 1), (71, 1),
             (69, 2), (69, 1), (72, 1), (76, 2), (74, 1), (72, 1),
             (71, 3), (72, 1), (74, 2), (76, 2),
             (72, 2), (69, 2), (69, 2), (0, 2),
             (74, 3), (77, 1), (81, 2), (79, 1), (77, 1),
             (76, 3), (72, 1), (76, 2), (74, 1), (72, 1),
             (71, 2), (71, 1), (72, 1), (74, 2), (76, 2),
             (72, 2), (69, 2), (69, 2), (0, 2)]
    b_mel = [(76, 4), (72, 4), (74, 4), (71, 4), (72, 4), (69, 4), (68, 4), (71, 4),
             (76, 4), (72, 4), (74, 4), (71, 4), (72, 2), (76, 2), (81, 4), (80, 8)]
    am, e, dm, c = (45, [57, 60, 64]), (40, [56, 59, 64]), (38, [57, 62, 65]), (36, [55, 60, 64])
    a_ch = [am, am, e, am, dm, c, e, am]
    b_ch = [am, e, am, e, am, e, am, e]
    form = [("A", 0), ("A", 1), ("B", 0), ("A", 2)]

    def lead(nn, dur, soft):
        f = midi(nn)
        if soft:
            return mix(tone(dur, f, kind="triangle", vol=0.2, attack=0.02, decay=dur * 0.9),
                       sbell(f, dur + 0.3, 0.05, 0.3))
        return mix(tone(dur * 0.92, f, kind="square", duty=0.25, vol=0.11, attack=0.004, decay=None,
                        vibrato=0.004, vib_rate=5.5),
                   tone(dur * 0.92, f * 1.003, kind="square", duty=0.5, vol=0.04, attack=0.004, decay=None))

    kick = tone(0.14, 130, 42, kind="sine", vol=0.5, decay=0.05, curve=0.5)
    snare = mix(snoise(0.12, 0.25, 0.04, 0.7), tone(0.08, 220, 160, kind="triangle", vol=0.12, decay=0.03))
    hat = snoise(0.03, 0.08, 0.008, 1.0)

    for sec, (part, var) in enumerate(form):
        t0 = sec * 8 * bar
        mel = a_mel if part == "A" else b_mel
        ch = a_ch if part == "A" else b_ch
        at = t0
        for nn, ln in mel:
            if nn:
                put(lead(nn if part == "A" else nn - 12, ln * e8, part == "B"), at)
                if part == "A" and var == 2:  # letzte Runde: Melodie zusätzlich eine Oktave höher, leise
                    put(sbell(midi(nn + 12), ln * e8 + 0.2, 0.045, 0.15), at)
            at += ln * e8
        for b in range(8):
            bt = t0 + b * bar
            root, tri = ch[b]
            if part == "A":
                for k in range(8):  # Bass: Grundton / Oktave in Achteln
                    nn = root if k % 2 == 0 else root + 12
                    put(tone(e8 * 0.9, midi(nn), kind="triangle", vol=0.26, attack=0.003, decay=None), bt + k * e8)
                if var >= 1:  # Glas-Arpeggio in Sechzehnteln
                    for k in range(16):
                        nn = tri[[0, 1, 2, 1][k % 4]] + 12
                        put(sbell(midi(nn), 0.22, 0.035, 0.06), bt + k * e8 / 2)
                for k in range(4):
                    put(kick if k % 2 == 0 else snare, bt + k * 2 * e8)
                for k in range(8):
                    put(hat, bt + k * e8 + (e8 * 0.0), 0.8 if k % 2 else 0.5)
            else:
                put(tone(bar * 0.95, midi(root), kind="triangle", vol=0.26, attack=0.02, decay=bar * 0.6), bt)
                for nn in tri:
                    put(tone(bar + 0.3, midi(nn + 12), kind="sine", vol=0.045, attack=0.25, decay=bar), bt)
                for k in range(8):
                    nn = tri[[0, 1, 2, 1, 2, 1, 0, 1][k]] + 24
                    put(sbell(midi(nn), 0.4, 0.03, 0.12), bt + k * e8)
                for k in range(8):
                    put(hat, bt + k * e8, 0.35 if k % 2 else 0.2)
    save("music_steinfall", track, peak=0.6)

# --- Poly-evolve ---------------------------------------------------------------------------
# Eigener Zufall, damit alle übrigen Klänge bitgleich bleiben.

prng = random.Random(9090)


def pnoise(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.001):
    n = int(dur * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        last += (prng.uniform(-1, 1) - last) * lp
        out.append(last * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def pe_sounds():
    # Menü: weiche, runde Blips
    save("pe_menu_move", tone(0.05, 880, 980, kind="sine", vol=0.25, decay=0.02))
    save("pe_menu_accept", concat(tone(0.05, midi(76), kind="triangle", vol=0.28, decay=0.03),
                                  tone(0.12, midi(83), kind="triangle", vol=0.28, decay=0.05)))
    save("pe_menu_back", concat(tone(0.05, midi(79), kind="triangle", vol=0.26, decay=0.03),
                                tone(0.1, midi(72), kind="triangle", vol=0.26, decay=0.04)))
    # Schüsse: dumpfes „Plopp“ (Tonhöhe stellt das Spiel je Kugelgröße ein)
    save("pe_shot", mix(tone(0.09, 420, 150, kind="sine", vol=0.5, decay=0.025, curve=0.5),
                        pnoise(0.05, vol=0.25, decay=0.012, lp=0.35)))
    save("pe_shot_big", mix(tone(0.26, 160, 45, kind="sine", vol=0.7, decay=0.07, curve=0.5),
                            pnoise(0.18, vol=0.45, decay=0.05, lp=0.15)))
    save("pe_drone", tone(0.08, 500, 900, kind="triangle", vol=0.2, decay=0.03, curve=0.6))
    # Formen platzen, Panzer zerstört
    save("pe_pop", mix(tone(0.12, 900, 300, kind="sine", vol=0.35, decay=0.04, curve=0.4),
                       pnoise(0.07, vol=0.25, decay=0.015, lp=0.6)))
    save("pe_kill", mix(tone(0.35, 300, 60, kind="square", duty=0.3, vol=0.18, decay=0.1, curve=0.5),
                        pnoise(0.3, vol=0.45, decay=0.08, lp=0.25),
                        concat(silence(0.12), tone(0.2, midi(84), kind="sine", vol=0.2, decay=0.08))))
    save("pe_hurt", mix(tone(0.1, 240, 140, kind="triangle", vol=0.35, decay=0.035), pnoise(0.05, vol=0.2, decay=0.015, lp=0.3)))
    save("pe_death", mix(tone(0.9, 330, 70, kind="square", duty=0.25, vol=0.16, decay=0.35, curve=0.7),
                         pnoise(0.5, vol=0.5, decay=0.15, lp=0.2)))
    # Fortschritt
    save("pe_stat", tone(0.07, 700, 1100, kind="sine", vol=0.3, decay=0.03, curve=0.5))
    save("pe_levelup", concat(*[tone(0.06, midi(n), kind="triangle", vol=0.22, decay=0.05) for n in (72, 76, 79)],
                              tone(0.22, midi(84), kind="sine", vol=0.24, decay=0.09)))
    sweep = tone(0.4, 300, 1600, kind="triangle", vol=0.14, decay=0.3, curve=0.7)
    save("pe_evolve", mix(sweep, concat(silence(0.3), *[tone(0.08, midi(n), kind="sine", vol=0.22, decay=0.06)
                                                         for n in (79, 84, 88)], tone(0.35, midi(91), kind="sine", vol=0.22, decay=0.15))))
    # Ereignisse
    horn = mix(tone(0.9, midi(45), kind="saw", vol=0.16, attack=0.08, decay=0.5),
               tone(0.9, midi(52), kind="saw", vol=0.12, attack=0.08, decay=0.5))
    save("pe_boss", concat(horn, silence(0.1), horn))
    save("pe_capture", concat(*[tone(0.09, midi(n), kind="square", duty=0.3, vol=0.15, decay=0.07) for n in (67, 72, 76, 79)]))
    save("pe_win", concat(*[tone(d, midi(n), kind="square", duty=0.3, vol=0.18, decay=d) for n, d in
                            [(72, 0.12), (76, 0.12), (79, 0.12), (84, 0.45), (79, 0.12), (84, 0.6)]]))
    save("pe_lose", concat(*[tone(d, midi(n), kind="triangle", vol=0.24, decay=d) for n, d in
                             [(72, 0.2), (68, 0.2), (65, 0.25), (60, 0.7)]]))


def pe_music():
    """Leichte, flotte Synth-Schleife (120 BPM, 8 Takte) für Menüs, Pause und Todesbildschirm.
    Am – F – C – G, Arpeggio mit Echo, runder Bass, leichtes Schlagzeug. Nahtlos (Nachklang gefaltet)."""
    bpm = 120
    beat = 60.0 / bpm
    bars = 8
    total = int(bars * 4 * beat * RATE)
    track = [0.0] * total

    def put(sound, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(sound):
            track[(s0 + i) % total] += v * vol

    chords = [(45, [57, 60, 64, 69]), (41, [57, 60, 65, 69]), (48, [55, 60, 64, 67]), (43, [55, 59, 62, 67])] * 2
    for b, (root, ch) in enumerate(chords):
        at = b * 4 * beat
        for k in range(8):
            put(tone(beat * 0.45, midi(root - 12 + (12 if k % 4 == 3 else 0)), kind="triangle", vol=0.3, decay=0.12),
                at + k * beat / 2)
        pattern = [0, 1, 2, 3, 2, 1, 2, 3] if b % 2 == 0 else [3, 2, 1, 2, 0, 2, 3, 1]
        for k, idx in enumerate(pattern):
            blip = tone(0.3, midi(ch[idx] + 12), kind="square", duty=0.25, vol=0.07, decay=0.08)
            put(blip, at + k * beat / 2)
            put(blip, at + k * beat / 2 + beat * 0.75, 0.35)
        for k in range(4):
            if k in (0, 2):
                put(tone(0.12, 150, 45, kind="sine", vol=0.45, decay=0.05, curve=0.4), at + k * beat)
            else:
                put(pnoise(0.12, vol=0.16, decay=0.035, lp=0.6), at + k * beat)
            put(pnoise(0.03, vol=0.05, decay=0.008, lp=1.0), at + k * beat + beat / 2)
    mel = [(0, 76), (1, 72), (1.5, 74), (2, 76), (3, 79), (4, 77), (5, 76), (6, 72), (8, 72), (9, 74), (10, 76),
           (11, 79), (12, 81), (13, 79), (14, 76), (15, 74)]
    for half in (0, 16):
        for k, (pos, n) in enumerate(mel):
            if half == 0 and pos >= 8:
                continue
            nxt = mel[k + 1][0] if k + 1 < len(mel) else 16
            put(tone((nxt - pos) * beat * 0.9, midi(n), kind="triangle", vol=0.12, attack=0.01, decay=0.4,
                     vibrato=0.005, vib_rate=5.5), (half + pos) * beat)
    save("music_polyevolve", track, peak=0.6)


# --- CS:NO ---------------------------------------------------------------------------------
crng = random.Random(4242)  # eigener Zufall, damit alle übrigen Klänge bitgleich bleiben


def cnoise(dur, vol=0.5, decay=0.05, lp=1.0, attack=0.0005, hp=0.0):
    """Rauschen mit Hüllkurve; lp < 1 dumpfer, hp > 0 entfernt Tiefen."""
    n = int(dur * RATE)
    out = []
    last = 0.0
    low = 0.0
    for i in range(n):
        t = i / RATE
        last += (crng.uniform(-1, 1) - last) * lp
        v = last
        if hp > 0.0:
            low += (v - low) * hp
            v -= low
        env = min(1.0, t / attack) * math.exp(-t / decay)
        out.append(v * env * vol)
    return out


def thump(dur, f0, f1, vol, decay):
    """Tiefer Schlag: Sinus, der schnell von f0 nach f1 fällt."""
    n = int(dur * RATE)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        f = f1 + (f0 - f1) * math.exp(-t / max(decay * 0.5, 0.001))
        ph += f / RATE
        out.append(math.sin(2 * math.pi * ph) * math.exp(-t / decay) * vol)
    return out


def ring(dur, f, vol, decay, partials=((1.0, 1.0), (2.76, 0.5), (5.4, 0.25))):
    """Metallischer Klang aus Teiltönen (Glocke, Helm, Granate)."""
    n = int(dur * RATE)
    out = []
    for i in range(n):
        t = i / RATE
        v = 0.0
        for mult, a in partials:
            v += math.sin(2 * math.pi * f * mult * t) * a * math.exp(-t * math.sqrt(mult) / decay)
        out.append(v * vol * min(1.0, t / 0.0008))
    return out


def gunshot(crack_decay, crack_lp, body_f0, body_f1, body_decay, tail_decay, tail_lp, length,
            body_vol=0.9, crack_vol=0.9, tail_vol=0.4):
    crack = cnoise(length, crack_vol, crack_decay, crack_lp)
    body = thump(length, body_f0, body_f1, body_vol, body_decay)
    tail = lowpass(cnoise(length, tail_vol, tail_decay, 1.0, attack=0.004), tail_lp)
    return mix(crack, body, tail)


def swoosh(dur, vol, f_lo=0.05, f_hi=0.5):
    """Rauschen mit wanderndem Filter (Messer, Wurf)."""
    n = int(dur * RATE)
    out = []
    a = 0.0
    b = 0.0
    for i in range(n):
        k = i / max(n - 1, 1)
        cut = f_lo + (f_hi - f_lo) * math.sin(math.pi * k)
        a += (crng.uniform(-1, 1) - a) * cut
        b += (a - b) * cut * 0.5
        out.append((a - b) * math.sin(math.pi * k) ** 2 * vol)
    return out


def grunt(dur, f0, f1, vol, f_a=520.0, f_b=900.0):
    """Kurzer Laut (Aua) aus Obertönen mit zwei Formanten."""
    n = int(dur * RATE)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        k = i / max(n - 1, 1)
        f = f0 + (f1 - f0) * k
        ph += f / RATE
        v = 0.0
        for h in range(1, 18):
            fh = f * h
            amp = math.exp(-((fh - f_a) / 160.0) ** 2) + 0.55 * math.exp(-((fh - f_b) / 220.0) ** 2) + 0.15 / h
            v += math.sin(2 * math.pi * ph * h) * amp
        env = min(1.0, t / 0.02) * (1.0 - k) ** 1.4
        out.append(v * env * vol * 0.25)
    return out


def sqr(dur, f, vol, decay=None, duty=0.5):
    return tone(dur, f, kind="square", duty=duty, vol=vol, attack=0.002, decay=decay)


def place(track, samples, at):
    s0 = int(at * RATE)
    for i, v in enumerate(samples):
        if 0 <= s0 + i < len(track):
            track[s0 + i] += v


def cs_sounds():
    # Menüklicks: knackig wie Konsolenmenüs der 2010er
    save("cs_menu_move", mix(ring(0.07, 2200, 0.3, 0.012, ((1.0, 1.0), (2.0, 0.3))), cnoise(0.02, 0.12, 0.004, 0.9)), peak=0.5)
    save("cs_menu_accept", concat(tone(0.05, 1500, 1900, kind="sine", vol=0.35, decay=0.04),
                                  tone(0.09, 2250, 2400, kind="sine", vol=0.35, decay=0.05)), peak=0.55)
    save("cs_menu_back", tone(0.11, 1800, 1050, kind="sine", vol=0.35, decay=0.05), peak=0.5)
    # Schüsse
    save("cs_shot_pistol", gunshot(0.012, 0.85, 260, 90, 0.03, 0.08, 0.25, 0.4))
    save("cs_shot_heavy", gunshot(0.018, 0.7, 170, 55, 0.06, 0.2, 0.18, 0.75, body_vol=1.0, tail_vol=0.5))
    save("cs_shot_smg", gunshot(0.01, 0.9, 300, 110, 0.022, 0.06, 0.3, 0.3))
    save("cs_shot_shotgun", gunshot(0.02, 0.55, 120, 40, 0.09, 0.28, 0.12, 1.0, body_vol=1.0, tail_vol=0.55))
    rifle_t = gunshot(0.015, 0.75, 190, 60, 0.045, 0.16, 0.2, 0.6, tail_vol=0.45)
    save("cs_shot_rifle_t", mix(rifle_t, ring(0.05, 1500, 0.08, 0.01), offsets=[0, 0.004]))
    save("cs_shot_rifle_ct", gunshot(0.012, 0.9, 220, 75, 0.035, 0.13, 0.25, 0.55, tail_vol=0.4))
    save("cs_shot_sniper", gunshot(0.03, 0.8, 110, 35, 0.12, 0.45, 0.1, 1.7, body_vol=1.0, crack_vol=1.0, tail_vol=0.6))
    # Waffen-Mechanik
    click = mix(ring(0.04, 2600, 0.35, 0.01), cnoise(0.02, 0.3, 0.004, 0.8, hp=0.3))
    clack = mix(thump(0.08, 320, 160, 0.4, 0.02), ring(0.06, 1800, 0.25, 0.015))
    save("cs_reload", mix(click, cnoise(0.12, 0.25, 0.04, 0.6), clack, swoosh(0.16, 0.3, 0.08, 0.5), click,
                          offsets=[0.0, 0.12, 0.48, 0.66, 0.84]), peak=0.7)
    save("cs_draw", mix(cnoise(0.2, 0.35, 0.05, 0.9, attack=0.01, hp=0.35), ring(0.12, 3100, 0.12, 0.03)), peak=0.55)
    save("cs_dry", mix(ring(0.05, 3500, 0.4, 0.008), cnoise(0.03, 0.25, 0.004, 0.9)), peak=0.5)
    save("cs_shell", mix(click, thump(0.08, 260, 140, 0.35, 0.02), offsets=[0.0, 0.03]), peak=0.55)
    save("cs_knife", swoosh(0.24, 0.6, 0.03, 0.55), peak=0.55)
    save("cs_knife_hit", mix(thump(0.16, 140, 60, 0.8, 0.04), cnoise(0.12, 0.5, 0.03, 0.5)), peak=0.75)
    save("cs_step", mix(cnoise(0.12, 0.6, 0.022, 0.32), thump(0.1, 120, 60, 0.35, 0.018)), peak=0.6)
    save("cs_land", mix(cnoise(0.22, 0.7, 0.05, 0.25), thump(0.2, 90, 40, 0.8, 0.05)), peak=0.7)
    # Granaten
    save("cs_pin", mix(ring(0.3, 2600, 0.4, 0.06, ((1.0, 1.0), (2.4, 0.6))), click), peak=0.55)
    save("cs_throw", swoosh(0.2, 0.5, 0.05, 0.4), peak=0.5)
    save("cs_nade_bounce", mix(ring(0.16, 1900, 0.5, 0.04), thump(0.08, 300, 150, 0.4, 0.02)), peak=0.6)
    save("cs_he_boom", mix(cnoise(1.8, 1.0, 0.35, 0.15, attack=0.002), thump(1.5, 85, 30, 1.0, 0.35),
                           cnoise(0.15, 0.8, 0.03, 0.9)), peak=0.95)
    save("cs_flash_pop", mix(cnoise(0.6, 1.0, 0.07, 0.85), ring(0.5, 4000, 0.25, 0.18), thump(0.3, 160, 60, 0.6, 0.05)), peak=0.9)
    ear = []
    n = int(3.0 * RATE)
    for i in range(n):
        t = i / RATE
        ear.append((math.sin(2 * math.pi * 3300 * t) + 0.6 * math.sin(2 * math.pi * 3307 * t)) * math.exp(-t / 1.1) * min(1.0, t / 0.05))
    save("cs_ear_ring", ear, peak=0.3)
    save("cs_smoke_pop", mix(thump(0.08, 200, 80, 0.6, 0.03), cnoise(2.2, 0.35, 0.9, 0.9, attack=0.06, hp=0.35)), peak=0.6)
    # Treffer
    save("cs_hit", mix(thump(0.12, 160, 70, 0.9, 0.03), cnoise(0.06, 0.4, 0.015, 0.4)), peak=0.7)
    save("cs_hit_armor", mix(thump(0.1, 220, 110, 0.7, 0.025), cnoise(0.08, 0.5, 0.02, 0.7)), peak=0.7)
    save("cs_headshot", mix(ring(0.55, 2350, 0.8, 0.22, ((1.0, 1.0), (2.32, 0.55), (4.1, 0.3), (6.8, 0.12))),
                            thump(0.06, 400, 200, 0.3, 0.01)), peak=0.75)
    save("cs_hurt", mix(grunt(0.22, 150, 120, 1.0), thump(0.08, 140, 70, 0.4, 0.02)), peak=0.7)
    save("cs_death", mix(grunt(0.45, 120, 80, 1.0, 480, 820), thump(0.3, 100, 40, 0.6, 0.08), offsets=[0, 0.12]), peak=0.75)
    # Bombe
    plant = [0.0] * int(1.0 * RATE)
    for k, f in enumerate([1250, 1190, 1320, 1250, 1400, 1190, 1250]):
        place(plant, sqr(0.06, f, 0.3, decay=0.03, duty=0.4), k * 0.11)
    place(plant, sqr(0.18, 1500, 0.32, decay=0.08), 0.8)
    save("cs_plant", lowpass(plant, 0.5), peak=0.5)
    defuse = [0.0] * int(0.9 * RATE)
    for k in range(5):
        place(defuse, click, k * 0.13)
    place(defuse, cnoise(0.2, 0.3, 0.05, 0.7, hp=0.4), 0.66)
    save("cs_defuse", defuse, peak=0.55)
    save("cs_bomb_beep", lowpass(sqr(0.09, 1450, 0.5, decay=0.05, duty=0.45), 0.6), peak=0.5)
    alert = [0.0] * int(1.0 * RATE)
    for k in range(4):
        place(alert, tone(0.2, 988 if k % 2 == 0 else 740, kind="square", duty=0.3, vol=0.3, attack=0.005, decay=0.25,
                          vibrato=0.01, vib_rate=8), k * 0.22)
    save("cs_bomb_planted", lowpass(alert, 0.35), peak=0.55)
    ok = [0.0] * int(1.2 * RATE)
    for k, nn in enumerate([84, 88, 91, 96]):
        place(ok, ring(0.7, midi(nn), 0.35, 0.3, ((1.0, 1.0), (2.0, 0.3), (3.0, 0.15))), k * 0.09)
    save("cs_bomb_defused", ok, peak=0.6)
    save("cs_bomb_boom", mix(lowpass(cnoise(3.2, 1.0, 0.8, 1.0, attack=0.003), 0.08), thump(2.6, 60, 25, 1.0, 0.8),
                             cnoise(0.3, 0.9, 0.06, 0.8)), peak=0.98)
    # Runden
    rs = [0.0] * int(0.8 * RATE)
    place(rs, cnoise(0.12, 0.25, 0.05, 0.8, hp=0.5), 0.0)
    place(rs, sqr(0.12, midi(81), 0.22, decay=0.1, duty=0.25), 0.12)
    place(rs, sqr(0.3, midi(88), 0.22, decay=0.2, duty=0.25), 0.26)
    save("cs_round_start", lowpass(rs, 0.4), peak=0.5)

    def brass(dur, freq, vol):
        n = int(dur * RATE)
        out = []
        ph = 0.0
        y = 0.0
        for i in range(n):
            t = i / RATE
            ph += freq / RATE
            v = 2.0 * (ph % 1.0) - 1.0 + 0.5 * (2.0 * ((ph * 1.005) % 1.0) - 1.0)
            env = min(1.0, t / 0.03) * math.exp(-t / (dur * 0.6))
            y += (v - y) * (0.06 + 0.1 * math.exp(-t / 0.2))
            out.append(y * env * vol)
        return out
    win = [0.0] * int(2.4 * RATE)
    for k, nn in enumerate([60, 64, 67]):
        place(win, brass(0.3, midi(nn), 0.3), k * 0.13)
    for nn in [72, 76, 79, 60]:
        place(win, brass(1.8, midi(nn), 0.22), 0.42)
    save("cs_win", win, peak=0.6)
    lose = [0.0] * int(2.4 * RATE)
    for k, nn in enumerate([69, 65, 62]):
        place(lose, brass(0.55, midi(nn), 0.28), k * 0.3)
    for nn in [50, 57, 62]:
        place(lose, brass(1.6, midi(nn), 0.18), 0.85)
    save("cs_lose", lose, peak=0.55)
    save("cs_buy", mix(ring(0.25, 2600, 0.35, 0.06), ring(0.35, 3300, 0.35, 0.08), cnoise(0.05, 0.2, 0.01, 0.9),
                       offsets=[0.0, 0.08, 0.0]), peak=0.55)
    save("cs_pickup", mix(thump(0.08, 260, 130, 0.5, 0.02), ring(0.08, 1500, 0.3, 0.02)), peak=0.55)


def cs_music():
    """Menümusik: treibende Synthesizer-Schleife (Am–F–C–G, 120 BPM, 16 Takte, nahtlos)."""
    beat = 0.5
    bars = 16
    total = int(bars * 4 * beat * RATE)
    ev = []

    def at(b, k):
        return (b * 4 + k) * beat * RATE

    kick = thump(0.32, 115, 45, 0.9, 0.11)
    snare = mix(cnoise(0.25, 0.5, 0.07, 0.7), thump(0.12, 230, 170, 0.25, 0.03))
    hat = cnoise(0.05, 0.16, 0.012, 1.0, hp=0.6)
    prog = [(57, [69, 72, 76]), (53, [69, 72, 77]), (48, [67, 72, 76]), (55, [67, 71, 74])]

    def pad(freq, dur, vol):
        n = int(dur * RATE)
        out = []
        for i in range(n):
            t = i / RATE
            env = min(1.0, t / 0.4) * min(1.0, (dur - t) / 0.5)
            v = math.sin(2 * math.pi * freq * t) + 0.4 * math.sin(2 * math.pi * freq * 2.003 * t) + 0.2 * math.sin(2 * math.pi * freq * 3.01 * t)
            out.append(v * env * vol)
        return out

    def bassnote(freq, dur, vol):
        n = int(dur * RATE)
        out = []
        ph = 0.0
        y = 0.0
        for i in range(n):
            t = i / RATE
            ph += freq / RATE
            v = 1.0 if (ph % 1.0) < 0.5 else -1.0
            y += (v - y) * 0.08
            out.append(y * math.exp(-t / 0.18) * vol)
        return out

    def arp(freq, dur, vol):
        n = int(dur * RATE)
        out = []
        ph = 0.0
        for i in range(n):
            t = i / RATE
            ph += freq / RATE
            v = (1.0 if (ph % 1.0) < 0.25 else -0.4)
            out.append(v * math.exp(-t / 0.07) * vol)
        return out

    lead_line = [[(0, 76), (1.5, 74), (2, 72), (3, 71)], [(0, 72), (2, 69)], [(0, 67), (1, 69), (2, 72), (3, 74)], [(0, 71), (2, 67)],
                 [(0, 76), (1, 77), (1.5, 76), (2, 74), (3, 72)], [(0, 72), (2, 74)], [(0, 76), (2, 79)], [(0, 78), (1, 79), (2, 74)]]
    for b in range(bars):
        root, ch = prog[b % 4]
        for k in range(4):
            if k in (0, 2):
                ev.append((kick, at(b, k)))
            if k in (1, 3):
                ev.append((snare, at(b, k)))
        if b % 4 == 3:
            ev.append((kick, at(b, 3.5)))
        for h in range(8):
            ev.append((hat, at(b, h * 0.5 + 0.25) if h % 2 == 0 else at(b, h * 0.5)))
        for e in range(8):
            ev.append((bassnote(midi(root - 12) * (2 if e in (3, 6) else 1), 0.26, 0.32), at(b, e * 0.5)))
        for nn in ch:
            ev.append((pad(midi(nn - 12), 4 * beat + 0.4, 0.06), at(b, 0)))
        if b >= 4:
            order = [0, 1, 2, 1, 0, 2, 1, 2] * 2
            for s16 in range(16):
                nn = ch[order[s16]]
                ev.append((arp(midi(nn), 0.16, 0.07), at(b, s16 * 0.25)))
                ev.append((arp(midi(nn), 0.16, 0.025), at(b, s16 * 0.25 + 0.75)))  # Echo
        if b >= 8:
            for pos, nn in lead_line[b - 8]:
                ev.append((brass_lead(midi(nn), 0.45, 0.13), at(b, pos)))
    track = circular(total, ev)
    save("music_csno", track, peak=0.6)


def brass_lead(freq, dur, vol):
    n = int(dur * RATE)
    out = []
    ph = 0.0
    y = 0.0
    for i in range(n):
        t = i / RATE
        ph += freq * (1.0 + 0.004 * math.sin(2 * math.pi * 5.5 * t)) / RATE
        v = 2.0 * (ph % 1.0) - 1.0
        y += (v - y) * 0.12
        env = min(1.0, t / 0.02) * math.exp(-t / (dur * 0.9))
        out.append(y * env * vol)
    return out


# --- Mondwerk --------------------------------------------------------------------------------
mrng = random.Random(1969)  # eigener Zufall, damit alle übrigen Klänge bitgleich bleiben


def mnoise(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.001):
    n = int(dur * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        last += (mrng.uniform(-1, 1) - last) * lp
        out.append(last * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def mpad(dur, freq, vol, att=1.4, rel=1.8, detune=1.005, wob_rate=0.2):
    """Weiche Fläche mit langsamem Schweben (Sinus + gefilterte Säge)."""
    n = int(dur * RATE)
    out = []
    ph1 = ph2 = 0.0
    y = 0.0
    for i in range(n):
        t = i / RATE
        ph1 += freq / RATE
        ph2 += freq * detune / RATE
        saw = 2.0 * (ph2 % 1.0) - 1.0
        y += (saw - y) * 0.06
        env = min(1.0, t / att) * min(1.0, max(0.0, dur - t) / rel)
        wob = 1.0 + 0.12 * math.sin(2 * math.pi * wob_rate * t)
        out.append((osc("sine", ph1) * 0.7 + y * 0.5) * env * vol * wob)
    return out


def quindar(f, dur=0.25, vol=0.22):
    """Funk-Piepton wie im Apollo-Sprechfunk (Einleitung 2525 Hz, Ende 2475 Hz)."""
    return tone(dur, f, kind="sine", vol=vol, attack=0.004, decay=None)


def mw_sounds():
    # Menüs: sphärische, runde Töne
    save("mw_menu_move", mix(tone(0.07, 1046, kind="sine", vol=0.2, decay=0.03),
                             tone(0.07, 1568, kind="sine", vol=0.06, decay=0.02)))
    save("mw_menu_accept", concat(tone(0.06, midi(81), kind="sine", vol=0.22, decay=0.04),
                                  mix(tone(0.22, midi(88), kind="sine", vol=0.22, decay=0.09),
                                      tone(0.22, midi(93), kind="sine", vol=0.07, decay=0.06))))
    save("mw_menu_back", concat(tone(0.06, midi(84), kind="sine", vol=0.2, decay=0.04),
                                tone(0.16, midi(76), kind="sine", vol=0.2, decay=0.07)))
    # Bauen: kurzes Servo-Surren, dann ein satter Klonk
    servo = tone(0.08, 600, 1100, kind="square", duty=0.3, vol=0.05, decay=0.05, curve=0.6)
    clonk = mix(tone(0.16, 190, 85, kind="sine", vol=0.55, decay=0.05, curve=0.5),
                mnoise(0.08, vol=0.28, decay=0.02, lp=0.3),
                tone(0.12, 1300, kind="triangle", vol=0.06, decay=0.03))
    save("mw_build", concat(servo, clonk))
    save("mw_demolish", mix(tone(0.22, 900, 220, kind="square", duty=0.25, vol=0.07, decay=0.12, curve=0.7),
                            mnoise(0.25, vol=0.35, decay=0.07, lp=0.4),
                            concat(silence(0.08), tone(0.1, 140, 70, kind="sine", vol=0.4, decay=0.04))))
    save("mw_rotate", concat(tone(0.03, 1800, kind="square", duty=0.2, vol=0.08, decay=0.01),
                             silence(0.03), tone(0.04, 1300, kind="square", duty=0.2, vol=0.08, decay=0.012)))
    save("mw_error", concat(tone(0.09, 196, kind="square", duty=0.4, vol=0.12, decay=0.06), silence(0.04),
                            tone(0.12, 165, kind="square", duty=0.4, vol=0.12, decay=0.07)))
    # Mission erfüllt: Funk-Piepser, dann aufsteigende Glocken
    bells = []
    for k, n in enumerate((72, 76, 79, 84, 88)):
        b = mix(tone(1.2, midi(n), kind="sine", vol=0.16, attack=0.003, decay=0.45),
                tone(1.2, midi(n) * 2.0, kind="sine", vol=0.04, attack=0.003, decay=0.2))
        bells.append((b, 0.42 + k * 0.11))
    save("mw_mission", mix(quindar(2525.0), *[b for b, _ in bells],
                           offsets=[0.0] + [o for _, o in bells]))
    # Countdown: Funk-Piepser und tiefes Grollen, das anschwillt
    rumble = []
    y = 0.0
    n = int(1.8 * RATE)
    for i in range(n):
        t = i / RATE
        y += (mrng.uniform(-1, 1) - y) * 0.02
        rumble.append(y * min(1.0, t / 1.4) * 0.9)
    save("mw_countdown", mix(quindar(2525.0, 0.2), quindar(2475.0, 0.2), rumble, offsets=[0.0, 0.35, 0.3]))
    # Start: lautes Fauchen mit Knistern, langsam abklingend
    roar = []
    y1 = y2 = 0.0
    n = int(4.5 * RATE)
    for i in range(n):
        t = i / RATE
        w = mrng.uniform(-1, 1)
        y1 += (w - y1) * 0.08
        y2 += (w - y2) * 0.015
        crack = mrng.uniform(-1, 1) * 0.6 if mrng.random() < 0.002 + 0.01 * math.exp(-t) else 0.0
        env = min(1.0, t / 0.35) * math.exp(-max(0.0, t - 1.2) / 1.4)
        roar.append((y1 * 0.5 + y2 * 1.6 + crack) * env)
    save("mw_launch", roar, peak=0.85)
    # Mondnacht: absinkende Fläche · Morgen: aufsteigende Glöckchen
    save("mw_night", mix(mpad(1.8, midi(52), 0.12, att=0.3, rel=1.2),
                         tone(1.6, midi(64), midi(57), kind="sine", vol=0.08, attack=0.2, decay=0.8)))
    save("mw_day", concat(*[tone(0.18, midi(n), kind="sine", vol=0.13, attack=0.01, decay=0.12) for n in (67, 71, 74)],
                          tone(0.6, midi(79), kind="sine", vol=0.14, attack=0.01, decay=0.3)))


def mw_music():
    """Weite, ruhige Weltraum-Schleife (66 BPM, 16 Takte, ca. 58 s), nahtlos: Ausklänge werden an den
    Anfang gefaltet. Em(add9) – Cmaj7 – Gmaj7 – D(sus2), zweite Hälfte mit Melodie; dazu leise
    Sonar-Pings und ein weicher Bass – kein Schlagzeug, damit sie im Spiel nicht nervt."""
    bpm = 66
    beat = 60.0 / bpm
    bars = 16
    total = int(bars * 4 * beat * RATE)
    track = [0.0] * total

    def put(sound, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(sound):
            track[(s0 + i) % total] += v * vol

    chords = [(40, [52, 59, 66, 67]), (36, [52, 55, 59, 64]), (43, [55, 59, 62, 66]), (38, [50, 57, 62, 64])] * 4
    bar_len = 4 * beat
    arps = [[0, 2, 1, 3, 2, 1], [3, 1, 2, 0, 2, 3]]
    for b, (root, ch) in enumerate(chords):
        at = b * bar_len
        for k, n in enumerate(ch[:3]):
            put(mpad(bar_len + 2.0, midi(n), 0.05, wob_rate=0.15 + k * 0.04), at)
        put(tone(bar_len * 0.9, midi(root - 12), kind="sine", vol=0.26, attack=0.3, decay=2.2), at)
        put(tone(beat * 1.2, midi(root), kind="triangle", vol=0.07, attack=0.05, decay=0.6), at + 2.5 * beat)
        pat = arps[(b // 4) % 2]
        for k, idx in enumerate(pat):
            t0 = at + k * beat * 2.0 / 3.0
            note = ch[idx] + 12
            blip = mix(tone(1.4, midi(note), kind="sine", vol=0.08, attack=0.004, decay=0.4),
                       tone(1.4, midi(note) * 3.0, kind="sine", vol=0.012, attack=0.004, decay=0.15))
            put(blip, t0)
            put(blip, t0 + beat, 0.38)
            put(blip, t0 + beat * 2.0, 0.15)
        if b % 4 == 1:
            ping = mix(tone(2.5, 1318.5, kind="sine", vol=0.05, attack=0.002, decay=0.9),
                       tone(2.5, 1975.5, kind="sine", vol=0.015, attack=0.002, decay=0.5))
            put(ping, at + 1.5 * beat)
            put(ping, at + 3.0 * beat, 0.3)
    # Melodie in der zweiten Hälfte (Takte 9–16)
    mel = [(0, 71, 3), (3, 69, 1), (4, 67, 4), (8, 66, 2), (10, 67, 2), (12, 69, 4),
           (16, 71, 3), (19, 74, 1), (20, 76, 4), (24, 74, 2), (26, 71, 2), (28, 69, 4)]
    for pos, n, d in mel:
        put(tone(d * beat * 0.95, midi(n), kind="triangle", vol=0.07, attack=0.08, decay=d * beat * 0.6,
                 vibrato=0.004, vib_rate=4.5), (32 + pos) * beat)
        put(tone(d * beat * 0.95, midi(n), kind="triangle", vol=0.025, attack=0.08, decay=d * beat * 0.6,
                 vibrato=0.004, vib_rate=4.5), (32 + pos) * beat + beat * 0.75)
    save("music_mondwerk", track, peak=0.55)


# --- Steinclicker ----------------------------------------------------------------------------
scrng = random.Random(4711)  # eigener Zufall, damit alle übrigen Klänge bitgleich bleiben


def cnz(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.0005):
    n = int(dur * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        last += (scrng.uniform(-1, 1) - last) * lp
        out.append(last * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def mallet(freq, dur, vol, decay=0.35):
    """Marimba/Lithophon: Grundton mit hellem Anschlag (Teiltöne klingen schnell ab)."""
    return mix(tone(dur, freq, kind="sine", vol=vol, attack=0.002, decay=decay),
               tone(dur, freq * 4.0, kind="sine", vol=vol * 0.35, attack=0.001, decay=0.035),
               tone(dur, freq * 9.9, kind="sine", vol=vol * 0.12, attack=0.001, decay=0.01))


def knock(f0=210.0, vol=0.6):
    """Schlag auf Stein: kurzer dumpfer Körper, trockenes Knacken, Splitter."""
    return mix(tone(0.12, f0, f0 * 0.55, kind="sine", vol=vol, attack=0.001, decay=0.028, curve=0.4),
               cnz(0.06, vol=vol * 0.55, decay=0.008, lp=0.6),
               tone(0.05, 2300.0, kind="triangle", vol=vol * 0.12, attack=0.0005, decay=0.008),
               concat(silence(0.012), cnz(0.05, vol=vol * 0.18, decay=0.01, lp=0.9)))


def sc_sounds():
    save("sc_menu_move", mix(tone(0.05, 1150, kind="triangle", vol=0.22, attack=0.0008, decay=0.01),
                             cnz(0.02, vol=0.05, decay=0.004, lp=0.8)))
    save("sc_menu_accept", concat(mix(tone(0.05, 980, kind="triangle", vol=0.22, decay=0.012), cnz(0.02, vol=0.05, decay=0.004, lp=0.8)),
                                  silence(0.03), mallet(midi(84), 0.3, 0.2, decay=0.12)))
    save("sc_menu_back", concat(tone(0.05, 1150, kind="triangle", vol=0.2, decay=0.012), silence(0.03),
                                tone(0.08, 760, kind="triangle", vol=0.2, decay=0.02)))
    save("sc_click", knock())
    save("sc_click_gold", mix(knock(260.0, 0.5), mallet(midi(91), 0.4, 0.12, decay=0.15)))
    # Kaufen: Holzschlag und zwei Marimba-Töne
    save("sc_buy", mix(tone(0.1, 320, 180, kind="sine", vol=0.4, decay=0.03), cnz(0.04, vol=0.18, decay=0.006, lp=0.5),
                       concat(silence(0.03), mallet(midi(76), 0.25, 0.2, decay=0.09)),
                       concat(silence(0.09), mallet(midi(83), 0.4, 0.2, decay=0.14))))
    save("sc_upgrade", mix(*[concat(silence(k * 0.07), mallet(midi(n), 0.6, 0.2, decay=0.2)) for k, n in enumerate((72, 76, 79, 84))],
                           concat(silence(0.28), tone(0.6, midi(96), kind="sine", vol=0.06, attack=0.003, decay=0.2))))
    save("sc_unlock", mix(tone(0.5, midi(91), kind="sine", vol=0.12, attack=0.003, decay=0.16),
                          tone(0.5, midi(98), kind="sine", vol=0.05, attack=0.003, decay=0.1)))
    save("sc_error", concat(tone(0.09, 150, 120, kind="sine", vol=0.4, decay=0.03), silence(0.03),
                            tone(0.11, 120, 95, kind="sine", vol=0.4, decay=0.035)))
    # Goldstein erscheint: leises Funkeln (schnelles hohes Arpeggio)
    sparkle = []
    for k, n in enumerate((88, 92, 95, 100, 104, 100, 107)):
        sparkle.append(concat(silence(k * 0.045), tone(0.35, midi(n), kind="sine", vol=0.09, attack=0.002, decay=0.09)))
    save("sc_gold_appear", mix(*sparkle))
    # Goldstein gefangen: Glockenakkord mit Funkeln
    bells = [concat(silence(k * 0.05), mix(tone(1.3, midi(n), kind="sine", vol=0.16, attack=0.002, decay=0.5),
                                           tone(1.3, midi(n) * 2.76, kind="sine", vol=0.04, attack=0.002, decay=0.15)))
             for k, n in enumerate((79, 83, 86, 91))]
    save("sc_gold", mix(knock(300.0, 0.35), *bells, *[concat(silence(0.25 + k * 0.04), tone(0.25, midi(n), kind="sine", vol=0.05, decay=0.06))
                                                        for k, n in enumerate((98, 103, 107, 110))]))
    save("sc_buff_end", tone(0.5, midi(86), midi(74), kind="sine", vol=0.14, attack=0.005, decay=0.2, curve=0.7))
    # Erfolg: kleine Marimba-Melodie mit Glocke
    jingle = [concat(silence(t), mallet(midi(n), 0.5, 0.18, decay=0.16)) for t, n in ((0.0, 72), (0.09, 76), (0.18, 79), (0.3, 84))]
    save("sc_achievement", mix(*jingle, concat(silence(0.3), tone(1.0, midi(96), kind="sine", vol=0.07, attack=0.003, decay=0.35))))
    # Neues Zeitalter: tiefes Grollen, dann aufsteigende Glocken
    rumble = []
    y = 0.0
    n = int(2.2 * RATE)
    for i in range(n):
        t = i / RATE
        y += (scrng.uniform(-1, 1) - y) * 0.03
        rumble.append(y * min(1.0, t / 0.3) * math.exp(-max(0.0, t - 0.6) / 0.6) * 1.2)
    rise = [concat(silence(0.6 + k * 0.14), mix(tone(1.6, midi(nn), kind="sine", vol=0.14, attack=0.004, decay=0.6),
                                                  tone(1.6, midi(nn) * 2.0, kind="sine", vol=0.03, attack=0.004, decay=0.3)))
            for k, nn in enumerate((60, 67, 72, 76, 79, 84))]
    save("sc_prestige", mix(rumble, tone(1.4, 55, 41, kind="sine", vol=0.35, attack=0.05, decay=0.6), *rise), peak=0.85)
    save("sc_prestige_buy", mix(tone(0.9, midi(81), kind="sine", vol=0.16, attack=0.003, decay=0.3),
                                concat(silence(0.08), tone(0.9, midi(88), kind="sine", vol=0.14, attack=0.003, decay=0.35)),
                                concat(silence(0.08), tone(0.9, midi(88) * 2.76, kind="sine", vol=0.03, attack=0.003, decay=0.12))))
    save("sc_welcome", mix(*[concat(silence(k * 0.11), mallet(midi(nn), 0.8, 0.17, decay=0.3)) for k, nn in enumerate((67, 72, 76, 79, 84))]))


def sc_music():
    """Entspannte Lithophon-Lounge (92 BPM, 16 Takte, ca. 42 s), nahtlos: Ausklänge werden an den Anfang
    gefaltet. Cmaj9 – Am9 – Dm9 – G13sus, Marimba-Begleitung mit Echo, weiche Flächen, runder Bass, leiser
    Shaker; Melodie in der zweiten Hälfte. Läuft im Spiel durchgehend, darum ruhig und ohne Spitzen."""
    bpm = 92
    beat = 60.0 / bpm
    bars = 16
    total = int(bars * 4 * beat * RATE)
    track = [0.0] * total

    def put(sound, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(sound):
            track[(s0 + i) % total] += v * vol

    chords = [(36, [52, 55, 59, 62]), (33, [52, 55, 60, 64]), (38, [53, 57, 60, 64]), (31, [53, 57, 62, 64])] * 4
    bar_len = 4 * beat
    pattern = [(0.0, 0), (0.75, 2), (1.5, 1), (2.0, 3), (2.75, 2), (3.5, 1)]
    for b, (root, ch) in enumerate(chords):
        at = b * bar_len
        for k, n in enumerate(ch[:3]):
            put(mpad(bar_len + 1.6, midi(n), 0.028, att=0.6, rel=1.2, wob_rate=0.18 + k * 0.05), at)
        put(tone(beat * 1.6, midi(root - 12), kind="sine", vol=0.24, attack=0.01, decay=0.7), at)
        put(tone(beat * 1.2, midi(root - 12 + 7), kind="sine", vol=0.16, attack=0.01, decay=0.5), at + 2.5 * beat)
        for pos, idx in pattern:
            note = ch[idx] + 12
            m = mallet(midi(note), 1.0, 0.075, decay=0.25)
            put(m, at + pos * beat)
            put(m, at + pos * beat + beat * 0.75, 0.25)
        for k in range(8):
            put(cnz(0.06, vol=0.03 if k % 2 else 0.018, decay=0.012, lp=0.9), at + k * beat * 0.5 + 0.01)
    mel = [(0, 76, 1.5), (1.5, 74, 0.5), (2, 72, 1), (3, 71, 1), (4, 72, 3), (8, 77, 1.5), (9.5, 76, 0.5), (10, 74, 2),
           (12, 71, 1), (13, 72, 1), (14, 74, 2), (16, 76, 1.5), (17.5, 79, 0.5), (18, 81, 2), (20, 79, 1), (21, 76, 1),
           (22, 77, 2), (24, 76, 1), (25, 74, 1), (26, 72, 2), (28, 71, 2), (30, 72, 2)]
    for pos, n, d in mel:
        put(mallet(midi(n), d * beat + 0.8, 0.1, decay=0.45), (32 + pos) * beat)
        put(mallet(midi(n + 12), d * beat + 0.4, 0.02, decay=0.25), (32 + pos) * beat + beat * 0.5)
    save("music_steinclicker", track, peak=0.55)


# --- Jumpocalypse ----------------------------------------------------------------------------
jprng = random.Random(6660)  # eigener Zufall, damit alle übrigen Klänge bitgleich bleiben


def jnz(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.0005):
    n = int(dur * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        last += (jprng.uniform(-1, 1) - last) * lp
        out.append(last * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def jcrush(data, steps=10):
    """Grobe Auflösung – klingt nach altem, verbeultem Lautsprecher."""
    return [round(v * steps) / steps for v in data]


def jp_sounds():
    # Menüs: rostige Metall-Blips
    save("jp_menu_move", mix(tone(0.04, 740, kind="square", duty=0.25, vol=0.16, decay=0.012),
                             jnz(0.02, vol=0.05, decay=0.004, lp=0.7)))
    save("jp_menu_accept", concat(tone(0.05, midi(69), kind="square", duty=0.25, vol=0.2, decay=0.02),
                                  tone(0.12, midi(76), kind="square", duty=0.25, vol=0.2, decay=0.05)))
    save("jp_menu_back", concat(tone(0.05, midi(72), kind="square", duty=0.25, vol=0.2, decay=0.02),
                                tone(0.1, midi(64), kind="square", duty=0.25, vol=0.2, decay=0.04)))
    save("jp_locked", concat(tone(0.08, 180, kind="square", vol=0.2, decay=0.03), silence(0.02),
                             tone(0.1, 150, kind="square", vol=0.2, decay=0.04)))
    # Bewegung
    save("jp_jump", tone(0.12, 300, 700, kind="square", duty=0.25, vol=0.2, curve=0.55))
    save("jp_double", tone(0.13, 560, 1180, kind="square", duty=0.125, vol=0.18, curve=0.5, vibrato=0.04, vib_rate=35))
    save("jp_land", mix(jnz(0.07, vol=0.3, decay=0.018, lp=0.15), tone(0.06, 110, 70, kind="triangle", vol=0.3, decay=0.02)))
    save("jp_stomp", mix(tone(0.16, 420, 120, kind="square", duty=0.5, vol=0.22, curve=0.7),
                         jnz(0.08, vol=0.3, decay=0.02, lp=0.35), tone(0.12, 900, 1400, kind="square", duty=0.25, vol=0.08)))
    save("jp_spring", tone(0.4, 160, 900, kind="square", duty=0.5, vol=0.2, curve=0.7, vibrato=0.1, vib_rate=16))
    # Schaden
    save("jp_hurt", mix(tone(0.3, 520, 160, kind="saw", vol=0.2, curve=0.6), jnz(0.12, vol=0.25, decay=0.04, lp=0.4),
                        tone(0.3, 260, 80, kind="square", vol=0.12, curve=0.6)))
    save("jp_fog", mix(jnz(0.45, vol=0.35, decay=0.18, lp=0.08), tone(0.35, 300, 180, kind="triangle", vol=0.18, decay=0.15),
                       concat(silence(0.12), jnz(0.18, vol=0.2, decay=0.05, lp=0.2))))   # Husten im Nebel
    save("jp_fall", concat(tone(0.55, 900, 120, kind="square", duty=0.5, vol=0.18, curve=0.5), jnz(0.15, vol=0.3, decay=0.05, lp=0.2)))
    save("jp_respawn", concat(*[tone(0.05, midi(n), kind="triangle", vol=0.3) for n in (64, 67, 71)],
                              tone(0.18, midi(76), kind="triangle", vol=0.3, decay=0.08)))
    save("jp_shield", mix(tone(0.4, 1400, kind="triangle", vol=0.22, decay=0.12), tone(0.4, 2100, kind="sine", vol=0.1, decay=0.08),
                          jnz(0.05, vol=0.25, decay=0.01, lp=0.9)))
    save("jp_death", concat(*[tone(0.11, midi(n), kind="square", duty=0.5, vol=0.2, decay=0.06) for n in (64, 60, 57, 52)],
                            tone(0.5, midi(45), kind="square", duty=0.5, vol=0.2, decay=0.25)))
    # Gegenstände
    save("jp_cap", concat(tone(0.04, midi(86), kind="square", duty=0.25, vol=0.16), tone(0.1, midi(93), kind="square", duty=0.25, vol=0.16, decay=0.04)))
    save("jp_item", concat(*[tone(0.05, midi(n), kind="square", duty=0.25, vol=0.18) for n in (72, 76, 79, 84, 88)],
                           tone(0.2, midi(91), kind="square", duty=0.25, vol=0.18, decay=0.08)))
    save("jp_rocket", mix(jnz(2.6, vol=0.35, decay=1.6, lp=0.3, attack=0.05), tone(2.6, 90, 160, kind="saw", vol=0.12, decay=1.5),
                          tone(0.3, 300, 900, kind="square", duty=0.25, vol=0.15, curve=0.5)))
    save("jp_crate", mix(jnz(0.08, vol=0.3, decay=0.02, lp=0.3), tone(0.1, 220, 160, kind="triangle", vol=0.35, decay=0.03),
                         concat(silence(0.06), tone(0.06, midi(84), kind="square", duty=0.25, vol=0.15), tone(0.12, midi(91), kind="square", duty=0.25, vol=0.15, decay=0.05))))
    save("jp_bump", mix(tone(0.08, 180, 140, kind="triangle", vol=0.4, decay=0.025), jnz(0.04, vol=0.2, decay=0.01, lp=0.3)))
    # Plattformen
    save("jp_crack", jcrush(mix(jnz(0.25, vol=0.4, decay=0.06, lp=0.5), jnz(0.25, vol=0.3, decay=0.03, lp=0.9),
                                concat(silence(0.1), jnz(0.12, vol=0.3, decay=0.03, lp=0.6)))))
    save("jp_crumble", jcrush(mix(jnz(0.7, vol=0.5, decay=0.25, lp=0.12), tone(0.5, 90, 50, kind="triangle", vol=0.3, decay=0.2))))
    save("jp_vine", mix(jnz(0.35, vol=0.25, decay=0.12, lp=0.6, attack=0.04), tone(0.3, 500, 260, kind="sine", vol=0.08, decay=0.1)))
    creak = []
    for i in range(int(0.35 * RATE)):
        t = i / RATE
        f = 180 + 40 * math.sin(t * 23)
        creak.append((1.0 if (t * f) % 1.0 < 0.3 else -0.4) * math.exp(-t / 0.18) * min(1, t / 0.02) * 0.18)
    save("jp_creak", creak)
    # Gegner und Ereignisse
    caw = []
    for k in range(2):
        seg = []
        for i in range(int(0.16 * RATE)):
            t = i / RATE
            f = 820 - 300 * t / 0.16
            seg.append(osc("saw", t * f) * 0.25 * math.sin(math.pi * t / 0.16) + jprng.uniform(-1, 1) * 0.08)
        caw.extend(seg)
        caw.extend(silence(0.06))
    save("jp_caw", caw)
    save("jp_warn", concat(tone(0.08, 990, kind="square", duty=0.5, vol=0.16), silence(0.04), tone(0.08, 990, kind="square", duty=0.5, vol=0.16)))
    save("jp_debris", mix(jnz(0.5, vol=0.35, decay=0.2, lp=0.25, attack=0.08), tone(0.5, 600, 200, kind="sine", vol=0.1, decay=0.3)))
    wind = []
    y = 0.0
    for i in range(int(2.0 * RATE)):
        t = i / RATE
        lp = 0.04 + 0.06 * math.sin(math.pi * t / 2.0)
        y += (jprng.uniform(-1, 1) - y) * lp
        wind.append(y * math.sin(math.pi * t / 2.0) * 1.4)
    save("jp_gust", wind)
    save("jp_blackout", concat(tone(0.7, 220, 40, kind="saw", vol=0.25, curve=0.6), silence(0.05), jnz(0.08, vol=0.3, decay=0.02, lp=0.9)))
    rumble = []
    y = 0.0
    for i in range(int(1.6 * RATE)):
        t = i / RATE
        y += (jprng.uniform(-1, 1) - y) * 0.05
        rumble.append(y * math.exp(-t / 0.6) * 1.4)
    save("jp_thunder", mix(jnz(0.1, vol=0.5, decay=0.03, lp=0.9), rumble), peak=0.85)
    # Fortschritt
    lead = notes([69, 72, 76, 81, 0, 79, 81], 0.09, duty=0.25, vol=0.22, gap=0.01) + tone(0.4, midi(84), kind="square", duty=0.25, vol=0.22, decay=0.2)
    bass = notes([45, 0, 48, 0, 52, 0, 55], 0.09, kind="triangle", vol=0.35) + tone(0.4, midi(57), kind="triangle", vol=0.35, decay=0.25)
    save("jp_milestone", mix(lead, bass))
    save("jp_unlock", mix(concat(*[tone(0.07, midi(n), kind="square", duty=0.125, vol=0.18) for n in (72, 76, 79, 84, 79, 84, 88)],
                                 tone(0.5, midi(91), kind="square", duty=0.125, vol=0.18, decay=0.25)),
                          concat(silence(0.49), tone(0.5, midi(55), kind="triangle", vol=0.35, decay=0.3))))
    save("jp_record", concat(*[tone(0.05, midi(n), kind="square", duty=0.125, vol=0.18) for n in (81, 84, 88, 93, 88, 93, 96)],
                             tone(0.35, midi(100), kind="square", duty=0.125, vol=0.18, decay=0.14)))


def jp_music():
    """Treibende Chiptune-Schleife in a-Moll (150 BPM, 16 Takte, ca. 25,6 s, nahtlos): Am – F – C – G,
    Rechteck-Melodie mit Echo, pulsierender Dreieck-Bass in Achteln, Arpeggio, verrauschtes Schlagzeug."""
    bpm = 150
    eighth = 60 / bpm / 2
    bars = 16
    total = int(bars * 8 * eighth * RATE)
    track = [0.0] * total

    def put(samples, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(samples):
            track[(s0 + i) % total] += v * vol

    roots = [45, 41, 48, 43] * 4
    chords = {45: (57, 60, 64), 41: (53, 57, 60), 48: (55, 60, 64), 43: (55, 59, 62)}
    for b, root in enumerate(roots):
        at = b * 8 * eighth
        for k in range(8):
            n = root - 12 + (12 if k % 2 else 0)
            put(tone(eighth * 0.9, midi(n), kind="triangle", vol=0.3, decay=0.18), at + k * eighth)
        ch = chords[root]
        for k in range(8):
            if b >= 4:
                put(tone(eighth * 0.6, midi(ch[k % 3] + 12), kind="square", duty=0.125, vol=0.04, decay=0.05), at + k * eighth)
        for k in range(8):
            t = at + k * eighth
            if k in (0, 3, 4):
                put(tone(0.12, 150, 42, kind="sine", vol=0.55, decay=0.05, curve=0.4), t)
            if k in (2, 6):
                put(jcrush(jnz(0.15, vol=0.28, decay=0.05, lp=0.55), 8), t)
            put(jnz(0.03, vol=0.07 if k % 2 else 0.1, decay=0.008, lp=1.0), t)
    # Melodie ab Takt 5 (A-Teil), ab Takt 13 höher
    mel = [
        (0, 76, 2), (2, 74, 1), (3, 72, 1), (4, 74, 2), (6, 72, 1), (7, 69, 1),
        (8, 72, 3), (11, 69, 1), (12, 67, 2), (14, 64, 2),
        (16, 67, 2), (18, 69, 1), (19, 72, 1), (20, 74, 2), (22, 76, 2),
        (24, 74, 3), (27, 71, 1), (28, 67, 4),
        (32, 76, 2), (34, 79, 1), (35, 81, 1), (36, 79, 2), (38, 76, 2),
        (40, 77, 3), (43, 76, 1), (44, 72, 2), (46, 69, 2),
        (48, 72, 2), (50, 76, 1), (51, 79, 1), (52, 84, 2), (54, 83, 2),
        (56, 81, 4), (60, 79, 2), (62, 76, 2),
        (64, 81, 2), (66, 84, 1), (67, 83, 1), (68, 81, 2), (70, 79, 2),
        (72, 77, 3), (75, 79, 1), (76, 81, 4),
        (80, 84, 2), (82, 83, 2), (84, 79, 2), (86, 76, 2),
        (88, 74, 3), (91, 76, 1), (92, 69, 4),
    ]
    start = 4 * 8 * eighth
    for pos, n, d in mel:
        t = start + pos * eighth
        snd = tone(d * eighth * 0.95, midi(n), kind="square", duty=0.25, vol=0.13, decay=0.2 + 0.08 * d,
                   vibrato=0.005 if d > 2 else 0.0, vib_rate=6)
        put(snd, t)
        put(snd, t + eighth * 1.5, 0.3)   # Echo
    save("music_jumpocalypse", track, peak=0.8)


# --- Schwimmstein ----------------------------------------------------------------------------
ssrng = random.Random(2412)  # eigener Zufall (eigener Name!), damit alle übrigen Klänge bitgleich bleiben


def snz(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.001):
    """Rauschen mit eigenem Zufall (Schwimmstein)."""
    n = int(dur * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        last += (ssrng.uniform(-1, 1) - last) * lp
        env = min(1.0, t / attack) * math.exp(-t / decay)
        out.append(last * env * vol)
    return out


def plink(freq, dur=0.25, vol=0.3, rise=1.6):
    """Wassertropfen: Sinus mit schnell steigender Tonhöhe."""
    n = int(dur * RATE)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        f = freq * (1.0 + (rise - 1.0) * (1.0 - math.exp(-t / 0.018)))
        ph += f / RATE
        env = min(1.0, t / 0.002) * math.exp(-t / (dur * 0.28))
        out.append(math.sin(2 * math.pi * ph) * env * vol)
    return out


def ssplash(dur, vol, bright=0.5, body=True):
    """Spritzer: gefiltertes Rauschen, dazu ein tiefes Blubb und ein paar Tropfen."""
    parts = [snz(dur, vol=vol, decay=dur * 0.3, lp=0.25 + 0.5 * bright, attack=0.004)]
    offs = [0.0]
    if body:
        parts.append(tone(min(dur, 0.25), 180, 70, kind="sine", vol=vol * 0.7, attack=0.002, decay=0.06))
        offs.append(0.0)
    for k in range(4):
        parts.append(plink(ssrng.uniform(900, 2200), 0.12, vol * 0.18, rise=ssrng.uniform(1.3, 2.0)))
        offs.append(ssrng.uniform(0.05, dur * 0.9))
    return mix(*parts, offsets=offs)


def sbubble_loop(dur, count, vol, fmin=300, fmax=1400):
    """Nahtlose Schleife aus Plätscher-Tropfen."""
    total = int(dur * RATE)
    events = []
    for _ in range(count):
        events.append((plink(ssrng.uniform(fmin, fmax), ssrng.uniform(0.06, 0.18), vol * ssrng.uniform(0.3, 1.0),
                             rise=ssrng.uniform(1.2, 1.9)), ssrng.uniform(0, total)))
    return circular(total, events)


def snoise_loop(dur, lp, vol, mod_rate=0.0, mod_depth=0.0):
    """Nahtloses Rauschen (zweimal gefiltert), wahlweise langsam in der Lautstärke bewegt (ganze Perioden)."""
    total = int(dur * RATE)
    raw = [ssrng.uniform(-1, 1) for _ in range(total)]
    a = periodic_lowpass(raw, lp)
    b = periodic_lowpass(a, min(1.0, lp * 1.5))
    cyc = max(1, round(mod_rate * dur)) if mod_rate > 0 else 0
    out = []
    for i in range(total):
        m = 1.0 - mod_depth * (0.5 + 0.5 * math.sin(2 * math.pi * cyc * i / total)) if cyc else 1.0
        out.append(b[i] * vol * m)
    return out


def engine_loop(fire_hz, dur, bright, uneven=0.0, noise_mix=0.2):
    """Motor als Schleife: Zündstöße mit Resonanz (ganze Zahl von Stößen → nahtlos)."""
    per = RATE / fire_hz
    firings = max(1, round(dur * fire_hz))
    total = int(round(per * firings))
    events = []
    for k in range(firings):
        amp = 1.0 + uneven * math.sin(k * 2.39) * 0.5
        n = int(per * 2.5)
        burst = []
        ph = 0.0
        last = 0.0
        f_res = 140.0 + 260.0 * bright
        for i in range(n):
            t = i / RATE
            env = math.exp(-t / (0.006 + 0.004 * (1 - bright)))
            ph += f_res / RATE
            last += (ssrng.uniform(-1, 1) - last) * (0.2 + 0.4 * bright)
            burst.append((math.sin(2 * math.pi * ph) * 0.7 + last * noise_mix * 3.0) * env * amp)
        events.append((burst, int(k * per)))
    loop = circular(total, events)
    return periodic_lowpass(loop, 0.2 + 0.5 * bright)


def ss_sounds():
    save("ss_menu_move", plink(1500, 0.12, 0.32, rise=1.35))
    save("ss_menu_accept", mix(plink(1100, 0.18, 0.3, rise=1.4), plink(1650, 0.22, 0.26, rise=1.5), offsets=[0.0, 0.07]))
    save("ss_menu_back", plink(1300, 0.16, 0.28, rise=0.72))
    save("ss_paddle", ssplash(0.45, 0.42, bright=0.55))
    creak = []
    ph = 0.0
    n = int(0.22 * RATE)
    for i in range(n):
        t = i / RATE
        f = 320 + 140 * math.sin(t * 40.0)
        ph += f / RATE
        creak.append(osc("saw", ph) * math.sin(math.pi * i / n) * 0.12)
    save("ss_oar", mix(lowpass(creak, 0.3), ssplash(0.6, 0.38, bright=0.4), offsets=[0.0, 0.12]))
    save("ss_splash", ssplash(0.35, 0.5, bright=0.6))
    save("ss_bump", mix(tone(0.3, 95, 55, kind="sine", vol=0.7, attack=0.002, decay=0.09),
                        snz(0.08, vol=0.35, decay=0.012, lp=0.9),
                        tone(0.05, 2400, 1800, kind="triangle", vol=0.15, decay=0.012), offsets=[0.0, 0.0, 0.004]))
    big = mix(snz(1.4, vol=0.55, decay=0.45, lp=0.35, attack=0.01), tone(0.5, 120, 45, kind="sine", vol=0.6, decay=0.18),
              sbubble_loop(1.4, 22, 0.16, 200, 900))
    save("ss_capsize", big)
    sweep = []
    last = 0.0
    n = int(0.6 * RATE)
    for i in range(n):
        k = i / n
        last += (ssrng.uniform(-1, 1) - last) * (0.05 + 0.4 * k)
        sweep.append(last * math.sin(math.pi * k) * 0.5)
    save("ss_upright", mix(sweep, ssplash(0.5, 0.35, bright=0.5), offsets=[0.0, 0.42]))
    whoosh = []
    last = 0.0
    n = int(0.35 * RATE)
    for i in range(n):
        k = i / n
        last += (ssrng.uniform(-1, 1) - last) * (0.08 + 0.25 * math.sin(math.pi * k))
        whoosh.append(last * math.sin(math.pi * k) * 0.45)
    save("ss_tack", mix(whoosh, tone(0.12, 260, 180, kind="triangle", vol=0.35, decay=0.03),
                        tone(0.1, 520, 400, kind="sine", vol=0.15, decay=0.02), offsets=[0.0, 0.3, 0.3]))
    bell = lambda f, v, d: mix(tone(d, f, kind="sine", vol=v, attack=0.002, decay=d * 0.35),
                               tone(d, f * 2.76, kind="sine", vol=v * 0.25, attack=0.002, decay=d * 0.12))
    save("ss_bottle", mix(tone(0.06, 3200, kind="sine", vol=0.25, decay=0.015), bell(1046.5, 0.22, 0.9),
                          bell(1318.5, 0.2, 0.9), bell(1568.0, 0.2, 1.0), bell(2093.0, 0.16, 1.1),
                          offsets=[0.0, 0.05, 0.16, 0.27, 0.38]))
    crackle = []
    n = int(0.6 * RATE)
    for i in range(n):
        v = 0.0
        if ssrng.random() < 0.02:
            v = ssrng.uniform(-1, 1)
        crackle.append(v)
    crackle = lowpass(crackle, 0.5)
    save("ss_paper", mix(crackle, snz(0.6, vol=0.08, decay=0.25, lp=0.6), offsets=[0.0, 0.0]))
    save("ss_chime", mix(bell(2349.3, 0.09, 1.2), bell(2793.8, 0.07, 1.2), bell(3520.0, 0.05, 1.4),
                         offsets=[0.0, 0.11, 0.24]))
    # Schleifen
    lap = sbubble_loop(4.0, 60, 0.22, 250, 1100)
    bed = snoise_loop(4.0, 0.03, 0.25, mod_rate=0.5, mod_depth=0.6)
    save("ss_water_loop", [a + b for a, b in zip(lap, bed)])
    save("ss_rush_loop", snoise_loop(3.0, 0.22, 0.7, mod_rate=1.0, mod_depth=0.25))
    save("ss_outboard_loop", engine_loop(48.0, 1.0, 0.85, uneven=0.15, noise_mix=0.25))
    save("ss_inboard_loop", engine_loop(34.0, 1.0, 0.45, uneven=0.5, noise_mix=0.12))
    jet = engine_loop(40.0, 1.0, 0.6, uneven=0.1, noise_mix=0.15)
    whine_c = round(620.0 * len(jet) / RATE)
    hiss = snoise_loop(len(jet) / RATE, 0.5, 0.25)
    save("ss_jet_loop", [j * 0.7 + 0.12 * math.sin(2 * math.pi * whine_c * i / len(jet)) + hiss[i]
                         for i, j in enumerate(jet)])
    fan_total = RATE
    roar = snoise_loop(1.0, 0.12, 0.6)
    blade_c = 38
    save("ss_fan_loop", [roar[i] * (0.65 + 0.35 * math.sin(2 * math.pi * blade_c * i / fan_total))
                         + 0.18 * math.sin(2 * math.pi * 76 * i / fan_total) for i in range(fan_total)])
    churn_total = 2 * RATE
    churn_events = []
    for k in range(6):
        churn_events.append((ssplash(0.3, 0.25, bright=0.4, body=False), k * churn_total / 6 + ssrng.uniform(-200, 200)))
    churn = circular(churn_total, churn_events)
    tick = [0.0] * churn_total
    for k in range(12):
        s0 = int(k * churn_total / 12)
        for i in range(200):
            tick[(s0 + i) % churn_total] += math.exp(-i / 30.0) * 0.08 * (1 if i % 7 < 3 else -1)
    save("ss_pedal_loop", [a + b for a, b in zip(churn, tick)])
    save("ss_wind_loop", snoise_loop(6.0, 0.02, 0.9, mod_rate=0.34, mod_depth=0.7))
    fall_total = 4 * RATE
    roar_f = snoise_loop(4.0, 0.35, 0.55)
    low_f = snoise_loop(4.0, 0.04, 0.6)
    drops = sbubble_loop(4.0, 140, 0.12, 500, 2400)
    save("ss_waterfall_loop", [roar_f[i] + low_f[i] + drops[i] for i in range(fall_total)])
    amb_total = 12 * RATE
    drone = [0.05 * math.sin(2 * math.pi * round(55 * 12) * i / amb_total) + 0.03 * math.sin(2 * math.pi * round(82.5 * 12) * i / amb_total)
             for i in range(amb_total)]
    air = snoise_loop(12.0, 0.015, 0.25, mod_rate=0.25, mod_depth=0.5)
    events = []
    for k in range(9):
        p = plink(ssrng.uniform(700, 1500), 0.3, 0.12, rise=ssrng.uniform(1.3, 1.8))
        at = ssrng.uniform(0, amb_total)
        events.append((p, at))
        events.append(([v * 0.35 for v in p], at + 0.21 * RATE))
        events.append(([v * 0.15 for v in p], at + 0.42 * RATE))
    drips = circular(amb_total, events)
    save("ss_ambient", [drone[i] + air[i] + drips[i] for i in range(amb_total)], peak=0.6)


def ss_music():
    """Verträumte Hallen-Musik (76 BPM, 16 Takte, ca. 50 s), nahtlos: weiche E-Piano-Akkorde mit Tremolo
    (Dmaj9 – F#m7 – Bm9 – Gmaj7, dann Em9 – A13), Flächen, runder Bass, Glockenspiel-Arpeggio mit Echo,
    Wassertropfen als leise Perkussion, eine einfache Melodie in der zweiten Hälfte. Läuft durchgehend."""
    bpm = 76
    beat = 60.0 / bpm
    bars = 16
    total = int(bars * 4 * beat * RATE)
    track = [0.0] * total

    def put(sound, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(sound):
            track[(s0 + i) % total] += v * vol

    def epiano(freq, dur, vol):
        n = int(dur * RATE)
        out = []
        ph = 0.0
        for i in range(n):
            t = i / RATE
            ph += freq / RATE
            env = min(1.0, t / 0.008) * math.exp(-t / 1.6)
            trem = 1.0 + 0.18 * math.sin(2 * math.pi * 4.2 * t)
            v = math.sin(2 * math.pi * ph) + 0.35 * math.sin(4 * math.pi * ph) * math.exp(-t / 0.25)
            out.append(v * env * vol * trem)
        return out

    prog = [(38, [54, 57, 61, 64]), (42, [54, 57, 61, 64]), (35, [54, 57, 61, 62]), (31, [54, 57, 59, 62]),
            (38, [54, 57, 61, 64]), (42, [52, 57, 61, 64]), (40, [55, 59, 62, 66]), (33, [55, 59, 61, 66])] * 2
    bar_len = 4 * beat
    arp = [0, 2, 1, 3, 2, 1, 3, 2]
    for b, (root, ch) in enumerate(prog):
        at = b * bar_len
        for k, n in enumerate(ch):
            put(epiano(midi(n), bar_len * 0.9, 0.05), at + k * 0.012)
            put(epiano(midi(n), bar_len * 0.5, 0.025), at + 2.5 * beat + k * 0.01)
        put(mpad(bar_len + 1.5, midi(ch[0] - 12), 0.022, att=0.9, rel=1.4, wob_rate=0.15), at)
        put(mpad(bar_len + 1.5, midi(ch[2]), 0.016, att=1.1, rel=1.4, wob_rate=0.21), at)
        put(tone(beat * 1.8, midi(root - 12), kind="sine", vol=0.2, attack=0.02, decay=0.9), at)
        put(tone(beat * 1.2, midi(root - 12 + 7), kind="sine", vol=0.12, attack=0.02, decay=0.6), at + 2.0 * beat)
        for k, idx in enumerate(arp):
            note = ch[idx] + 24
            m = mallet(midi(note), 0.9, 0.035, decay=0.28)
            put(m, at + k * beat * 0.5)
            put(m, at + k * beat * 0.5 + beat * 0.75, 0.3)
        put(plink(ssrng.uniform(1200, 1800), 0.2, 0.05, rise=1.5), at + ssrng.choice([1.5, 2.25, 3.5]) * beat)
    mel = [(0, 73, 2), (2, 76, 1), (3, 74, 1), (4, 73, 3), (8, 71, 2), (10, 73, 1), (11, 74, 1), (12, 69, 4),
           (16, 73, 2), (18, 78, 2), (20, 76, 2), (22, 74, 2), (24, 73, 1.5), (25.5, 71, 0.5), (26, 69, 2), (28, 71, 4)]
    for pos, n, d in mel:
        put(mallet(midi(n), d * beat + 1.0, 0.075, decay=0.6), (32 + pos) * beat)
        put(epiano(midi(n), d * beat + 0.5, 0.03), (32 + pos) * beat)
    save("music_schwimmstein", track, peak=0.55)


atrng = random.Random(2027)  # eigener Zufall, damit alle übrigen Klänge bitgleich bleiben


def anz(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.0005, hp=0.0):
    n = int(dur * RATE)
    out = []
    last = 0.0
    prev = 0.0
    for i in range(n):
        t = i / RATE
        last += (atrng.uniform(-1, 1) - last) * lp
        v = last
        if hp > 0.0:
            v = last - prev * hp
            prev = last
        out.append(v * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def atbell(freq, dur, vol, decay=0.6):
    n = int(dur * RATE)
    out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.003) * math.exp(-t / decay)
        v = math.sin(2 * math.pi * freq * t) + 0.35 * math.sin(2 * math.pi * freq * 2.76 * t) * math.exp(-t / (decay * 0.3))
        out.append(v * env * vol)
    return out


def apulse(freq, dur, vol, duty=0.25, vib=0.012, att=0.01, rel=0.08):
    """16-Bit-Melodiestimme: Pulswelle mit verzögertem Vibrato und weicher Hülle."""
    n = int(dur * RATE)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        f = freq * (1.0 + vib * min(1.0, max(0.0, t - 0.15) * 4.0) * math.sin(2 * math.pi * 5.5 * t))
        ph += f / RATE
        p = ph % 1.0
        v = (1.0 if p < duty else -1.0) * 0.6 + math.sin(2 * math.pi * ph) * 0.4
        env = min(1.0, t / att) * min(1.0, (dur - t) / rel) * (0.75 + 0.25 * math.exp(-t * 3.0))
        out.append(v * env * vol)
    return out


def aflute(freq, dur, vol):
    n = int(dur * RATE)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        f = freq * (1.0 + 0.008 * min(1.0, t * 3.0) * math.sin(2 * math.pi * 5.0 * t))
        ph += f / RATE
        v = math.sin(2 * math.pi * ph) + 0.18 * math.sin(4 * math.pi * ph) + atrng.uniform(-0.04, 0.04)
        env = min(1.0, t / 0.05) * min(1.0, (dur - t) / 0.12)
        out.append(v * env * vol)
    return out


def astr(freq, dur, vol, att=0.25, rel=0.4):
    """Streicherfläche: zwei leicht verstimmte Sägezähne, geglättet."""
    n = int(dur * RATE)
    out = []
    p1 = p2 = 0.0
    lp = 0.0
    for i in range(n):
        t = i / RATE
        p1 += freq * 1.003 / RATE
        p2 += freq * 0.997 / RATE
        raw = ((p1 % 1.0) * 2 - 1) + ((p2 % 1.0) * 2 - 1)
        lp += (raw - lp) * 0.12
        env = min(1.0, t / att) * min(1.0, max(0.0, dur - t) / rel)
        out.append(lp * env * vol * 0.5)
    return out


def abass(freq, dur, vol, decay=0.35):
    n = int(dur * RATE)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        ph += freq / RATE
        p = ph % 1.0
        v = 4.0 * p - 1.0 if p < 0.5 else 3.0 - 4.0 * p
        env = min(1.0, t / 0.004) * (0.35 + 0.65 * math.exp(-t / decay)) * min(1.0, (dur - t) / 0.03)
        out.append(v * env * vol)
    return out


def aharp(freq, dur, vol, decay=0.5):
    n = int(dur * RATE)
    out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.002) * math.exp(-t / decay)
        v = math.sin(2 * math.pi * freq * t) + 0.4 * math.sin(4 * math.pi * freq * t) * math.exp(-t / 0.12) \
            + 0.15 * math.sin(6 * math.pi * freq * t) * math.exp(-t / 0.06)
        out.append(v * env * vol)
    return out


def akick(vol=0.5):
    return tone(0.16, 140, 45, kind="sine", vol=vol, decay=0.07, curve=0.4)


def asnare(vol=0.3):
    return mix(anz(0.16, vol=vol, decay=0.05, lp=0.55), tone(0.08, 220, 160, kind="triangle", vol=vol * 0.6, decay=0.03))


def ahat(vol=0.08):
    return anz(0.05, vol=vol, decay=0.012, lp=0.95, hp=0.9)


def at_sounds():
    # Menüs: weiche 16-Bit-Blips
    save("at_menu_move", tone(0.045, 1180, kind="square", duty=0.25, vol=0.13, decay=0.015))
    save("at_menu_accept", concat(tone(0.05, midi(76), kind="square", duty=0.25, vol=0.16, decay=0.02),
                                  tone(0.13, midi(83), kind="square", duty=0.25, vol=0.16, decay=0.05)))
    save("at_menu_back", concat(tone(0.05, midi(79), kind="square", duty=0.25, vol=0.16, decay=0.02),
                                tone(0.1, midi(72), kind="square", duty=0.25, vol=0.16, decay=0.04)))
    save("at_text_next", tone(0.05, 900, 1300, kind="triangle", vol=0.18, decay=0.02))
    save("at_error", concat(tone(0.08, 160, kind="square", vol=0.16, decay=0.04), silence(0.03),
                            tone(0.1, 140, kind="square", vol=0.16, decay=0.05)))
    # Kampf
    sw = []
    for i in range(int(0.2 * RATE)):
        t = i / RATE
        sw.append(math.sin(2 * math.pi * (300 + 1600 * t) * t) * 0.08 * math.sin(math.pi * t / 0.2))
    save("at_sword", mix(anz(0.2, vol=0.38, decay=0.07, lp=0.35, attack=0.03), sw))
    save("at_bow", mix(tone(0.25, 420, 260, kind="triangle", vol=0.3, decay=0.09, vibrato=0.03, vib_rate=40),
                       anz(0.14, vol=0.25, decay=0.03, lp=0.6)))
    save("at_hit", mix(tone(0.12, 520, 180, kind="square", duty=0.5, vol=0.18, curve=0.6), anz(0.06, vol=0.25, decay=0.015, lp=0.5)))
    save("at_kill", concat(mix(anz(0.18, vol=0.3, decay=0.06, lp=0.3), tone(0.1, 300, 90, kind="square", vol=0.15)),
                           *[tone(0.04, midi(n), kind="square", duty=0.125, vol=0.12, decay=0.02) for n in (84, 79, 76)]))
    save("at_hurt", mix(tone(0.32, 700, 180, kind="saw", vol=0.22, curve=0.5), anz(0.12, vol=0.25, decay=0.04, lp=0.4),
                        tone(0.3, 350, 90, kind="square", vol=0.12, curve=0.5)))
    save("at_tink", mix(atbell(2400, 0.25, 0.25, decay=0.06), atbell(3300, 0.2, 0.12, decay=0.04)))
    save("at_boss_hit", mix(akick(0.7), anz(0.3, vol=0.4, decay=0.09, lp=0.25), tone(0.3, 200, 60, kind="saw", vol=0.2, curve=0.5)))
    boom = mix(anz(2.4, vol=0.6, decay=0.9, lp=0.08, attack=0.01), tone(2.0, 90, 30, kind="sine", vol=0.4, decay=0.8),
               concat(silence(0.3), anz(1.2, vol=0.3, decay=0.4, lp=0.2)), concat(silence(0.7), anz(1.0, vol=0.25, decay=0.3, lp=0.3)))
    save("at_boss_die", boom)
    save("at_orb", mix(atbell(1800, 0.4, 0.2, decay=0.12), atbell(2600, 0.4, 0.15, decay=0.1), anz(0.2, vol=0.25, decay=0.05, lp=0.9)))
    # Zauber
    save("at_stone", mix(anz(0.16, vol=0.3, decay=0.05, lp=0.3, attack=0.02), tone(0.12, 240, 140, kind="triangle", vol=0.25, decay=0.05)))
    save("at_block", mix(anz(0.4, vol=0.4, decay=0.14, lp=0.1, attack=0.02), tone(0.3, 110, 60, kind="sine", vol=0.4, decay=0.12),
                         concat(silence(0.16), akick(0.4))))
    shim = []
    for k, f in enumerate((660, 880, 1100, 1320, 1760)):
        shim = mix(shim, concat(silence(k * 0.05), atbell(f, 0.5, 0.12, decay=0.25)))
    save("at_skin", mix(shim, anz(0.35, vol=0.1, decay=0.15, lp=0.05)))
    save("at_skin_end", concat(*[atbell(f, 0.12, 0.1, decay=0.08) for f in (1320, 990, 660)]))
    save("at_quake", mix(anz(1.2, vol=0.6, decay=0.45, lp=0.05, attack=0.02), tone(1.0, 70, 35, kind="sine", vol=0.5, decay=0.4),
                         concat(silence(0.1), anz(0.6, vol=0.3, decay=0.2, lp=0.2))))
    # Aufsammeln und Funde
    save("at_heart", concat(atbell(midi(84), 0.08, 0.2, decay=0.06), atbell(midi(91), 0.3, 0.2, decay=0.15)))
    save("at_crystal", concat(atbell(midi(88), 0.06, 0.16, decay=0.05), atbell(midi(95), 0.3, 0.16, decay=0.15)))
    save("at_kiesel", concat(tone(0.04, midi(81), kind="square", duty=0.25, vol=0.14), tone(0.12, midi(88), kind="square", duty=0.25, vol=0.14, decay=0.05)))
    save("at_potion", concat(*[tone(0.05, f, f * 1.4, kind="sine", vol=0.25, decay=0.04) for f in (300, 380, 460, 560, 680)],
                             atbell(midi(84), 0.4, 0.2, decay=0.2)))
    save("at_buy", concat(atbell(midi(79), 0.08, 0.2, decay=0.05), atbell(midi(84), 0.08, 0.2, decay=0.05), atbell(midi(88), 0.4, 0.22, decay=0.2)))
    # Fanfare für Gegenstände (eigene Melodie)
    fan = []
    seq = [(67, 0.0, 0.14), (71, 0.14, 0.14), (74, 0.28, 0.14), (79, 0.42, 0.7)]
    for n, at, d in seq:
        fan = mix(fan, concat(silence(at), apulse(midi(n), d + 0.1, 0.2, duty=0.5)))
    fan = mix(fan, concat(silence(0.42), astr(midi(55), 1.0, 0.25)), concat(silence(0.42), astr(midi(59), 1.0, 0.2)),
              concat(silence(0.42), astr(midi(62), 1.0, 0.2)), concat(silence(0.42), atbell(midi(91), 0.8, 0.12, decay=0.4)))
    save("at_item", fan)
    # Rätsel gelöst (eigene Tonfolge)
    sec = []
    for k, n in enumerate((72, 76, 79, 83, 86, 91)):
        sec = mix(sec, concat(silence(k * 0.09), atbell(midi(n), 0.5, 0.16, decay=0.3)))
    save("at_secret", mix(sec, concat(silence(0.45), astr(midi(60), 0.9, 0.18)), concat(silence(0.45), astr(midi(67), 0.9, 0.15))))
    save("at_chest", mix(anz(0.3, vol=0.25, decay=0.1, lp=0.15, attack=0.02),
                         concat(silence(0.05), tone(0.2, 180, 120, kind="triangle", vol=0.3, decay=0.08))))
    # Welt
    save("at_door", mix(akick(0.5), anz(0.25, vol=0.3, decay=0.08, lp=0.2), concat(silence(0.06), tone(0.2, 160, 110, kind="saw", vol=0.08, decay=0.08))))
    save("at_unlock", concat(mix(atbell(1800, 0.06, 0.2, decay=0.03), anz(0.04, vol=0.3, decay=0.01, lp=0.9)), silence(0.04),
                             mix(atbell(1400, 0.08, 0.2, decay=0.04), anz(0.05, vol=0.3, decay=0.01, lp=0.8)), akick(0.35)))
    save("at_stairs", concat(*[concat(mix(anz(0.06, vol=0.3, decay=0.015, lp=0.3), tone(0.05, f, kind="triangle", vol=0.2, decay=0.02)),
                                      silence(0.07)) for f in (220, 196, 175, 156)]))
    save("at_switch", mix(concat(anz(0.05, vol=0.35, decay=0.012, lp=0.5), akick(0.3)), concat(silence(0.05), tone(0.15, midi(79), kind="square", duty=0.25, vol=0.1, decay=0.06))))
    save("at_push", mix(anz(0.3, vol=0.35, decay=0.15, lp=0.08, attack=0.05), tone(0.25, 90, 70, kind="sine", vol=0.25, decay=0.1)))
    save("at_rubble", mix(anz(0.5, vol=0.45, decay=0.16, lp=0.18), concat(silence(0.08), anz(0.3, vol=0.3, decay=0.08, lp=0.4)),
                          tone(0.3, 100, 50, kind="sine", vol=0.3, decay=0.1)))
    save("at_bush", mix(anz(0.22, vol=0.35, decay=0.07, lp=0.7, attack=0.01, hp=0.6), concat(silence(0.05), anz(0.12, vol=0.2, decay=0.04, lp=0.8, hp=0.5))))
    save("at_pot", mix(anz(0.3, vol=0.4, decay=0.08, lp=0.7), atbell(2100, 0.2, 0.12, decay=0.05),
                       concat(silence(0.05), atbell(2700, 0.15, 0.08, decay=0.04)), concat(silence(0.1), atbell(1700, 0.15, 0.08, decay=0.04))))
    zz = []
    for i in range(int(0.35 * RATE)):
        t = i / RATE
        v = (1.0 if math.sin(2 * math.pi * 110 * t) > 0 else -1.0) * (0.5 + 0.5 * atrng.uniform(-1, 1))
        zz.append(v * 0.18 * math.exp(-t / 0.15) * (0.6 + 0.4 * math.sin(2 * math.pi * 31 * t)))
    save("at_zap", mix(zz, anz(0.3, vol=0.2, decay=0.08, lp=0.9, hp=0.7)))
    save("at_laser_shot", tone(0.18, 1500, 300, kind="square", duty=0.25, vol=0.14, curve=0.5))
    save("at_spit", mix(tone(0.1, 300, 700, kind="sine", vol=0.3, decay=0.05), anz(0.05, vol=0.15, decay=0.01, lp=0.5)))
    save("at_eye_open", mix(astr(midi(40), 1.0, 0.3, att=0.3, rel=0.5), astr(midi(46), 1.0, 0.22, att=0.3, rel=0.5),
                            concat(silence(0.3), atbell(midi(76), 0.6, 0.1, decay=0.3))))
    save("at_crystal_on", mix(atbell(midi(84), 0.5, 0.2, decay=0.25), atbell(midi(91), 0.5, 0.12, decay=0.2)))
    save("at_crystal_off", concat(atbell(midi(79), 0.1, 0.12, decay=0.06), atbell(midi(72), 0.2, 0.1, decay=0.1)))
    save("at_fall", concat(tone(0.5, 1200, 200, kind="triangle", vol=0.22, curve=0.6), anz(0.12, vol=0.2, decay=0.04, lp=0.3)))
    go = []
    for k, (n, d) in enumerate(((71, 0.3), (69, 0.3), (67, 0.3), (64, 0.9))):
        go = mix(go, concat(silence(k * 0.3), apulse(midi(n), d, 0.18, duty=0.5)))
    go = mix(go, astr(midi(52), 1.8, 0.2), astr(midi(55), 1.8, 0.16))
    save("at_gameover", go)


def at_song(name, bpm, prog, mel, lead="pulse", bass="eighth", drums="march", pad=True, arp=None, peak=0.55,
            lead_vol=0.12, echo=0.0):
    """Ein Musikstück aus Akkordfolge (je Takt: Grundton, Akkordtöne) und Melodie ((Schlag, Ton, Länge) in Schlägen)."""
    beat = 60.0 / bpm
    bar = 4 * beat
    total = int(len(prog) * bar * RATE)
    track = [0.0] * total

    def put(sound, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(sound):
            track[(s0 + i) % total] += v * vol

    for b, (root, ch) in enumerate(prog):
        at = b * bar
        if pad:
            for n in ch:
                put(astr(midi(n), bar + 0.3, 0.05, att=0.3, rel=0.4), at)
        if bass == "eighth":
            for k in range(8):
                n = root if k % 4 != 2 else root + 7
                put(abass(midi(n), beat * 0.45, 0.24, decay=0.12), at + k * beat * 0.5)
        elif bass == "half":
            put(abass(midi(root), beat * 1.9, 0.26, decay=0.6), at)
            put(abass(midi(root + 7), beat * 1.9, 0.2, decay=0.6), at + 2 * beat)
        elif bass == "pulse":
            for k in range(16):
                put(abass(midi(root), beat * 0.2, 0.2 if k % 4 else 0.26, decay=0.05), at + k * beat * 0.25)
        elif bass == "ostinato":
            pat = [0, 0, 12, 0, 3, 0, 7, 5]
            for k in range(8):
                put(abass(midi(root + pat[k]), beat * 0.42, 0.26, decay=0.1), at + k * beat * 0.5)
        if arp:
            kind, step, octv = arp
            steps = int(4 / step)
            seq = ch + [ch[1], ch[2]] if len(ch) >= 3 else ch
            for k in range(steps):
                n = seq[k % len(seq)] + octv
                if kind == "harp":
                    put(aharp(midi(n), beat * 1.5, 0.07, decay=0.45), at + k * step * beat)
                elif kind == "bell":
                    put(atbell(midi(n), beat * 1.6, 0.05, decay=0.5), at + k * step * beat)
                else:
                    put(apulse(midi(n), step * beat * 0.9, 0.035, duty=0.125, vib=0.0, att=0.003, rel=0.02), at + k * step * beat)
        if drums == "march":
            for k in range(4):
                put(akick(0.32) if k % 2 == 0 else asnare(0.2), at + k * beat)
            for k in range(8):
                put(ahat(0.06 if k % 2 else 0.09), at + k * beat * 0.5)
            if b % 8 == 7:
                for k in range(4):
                    put(asnare(0.12), at + 3 * beat + k * beat * 0.25)
        elif drums == "drive":
            for k in range(8):
                if k % 4 == 0 or k == 3:
                    put(akick(0.4), at + k * beat * 0.5)
                if k % 4 == 2:
                    put(asnare(0.26), at + k * beat * 0.5)
                put(ahat(0.08), at + k * beat * 0.5)
        elif drums == "soft":
            put(akick(0.18), at)
            put(akick(0.12), at + 2.5 * beat)
            for k in range(4):
                put(ahat(0.04), at + k * beat + beat * 0.5)
    for pos, n, d in mel:
        dur = d * beat
        if lead == "pulse":
            snd = apulse(midi(n), dur * 0.95, lead_vol, duty=0.25)
        elif lead == "flute":
            snd = aflute(midi(n), dur * 0.95, lead_vol)
        elif lead == "bell":
            snd = mix(atbell(midi(n), dur + 0.6, lead_vol, decay=0.7), aflute(midi(n), dur * 0.9, lead_vol * 0.4))
        else:
            snd = apulse(midi(n), dur * 0.95, lead_vol, duty=0.5)
        put(snd, pos * beat)
        if echo > 0.0:
            put(snd, pos * beat + beat * 0.75, echo)
    save(name, track, peak=peak)


def _mel(bars):
    """Melodie aus Takten von (Ton, Länge)-Paaren → (Schlag, Ton, Länge); Ton 0 = Pause."""
    out = []
    for b, notes in enumerate(bars):
        pos = b * 4.0
        for n, d in notes:
            if n:
                out.append((pos, n, d))
            pos += d
    return out


def at_music():
    # Oberwelt: D-Dur, heldenhaft
    D, Bm, G, A, Fsm, Em = (50, [62, 66, 69]), (47, [62, 66, 71]), (43, [62, 67, 71]), (45, [61, 64, 69]), (42, [61, 66, 69]), (40, [62, 67, 71])
    prog = [D, D, G, A, Bm, G, A, A, D, Fsm, G, D, Em, A, D, A]
    mel = _mel([
        [(74, 1.5), (69, 0.5), (74, 1), (76, 1)], [(78, 2), (76, 1), (74, 1)],
        [(74, 1.5), (71, 0.5), (74, 1), (79, 1)], [(78, 2), (76, 2)],
        [(74, 1), (73, 1), (71, 1), (73, 1)], [(74, 1.5), (79, 0.5), (78, 1), (74, 1)],
        [(76, 3), (69, 1)], [(73, 2), (76, 2)],
        [(74, 1.5), (69, 0.5), (74, 1), (78, 1)], [(81, 2), (78, 1), (76, 1)],
        [(79, 1.5), (78, 0.5), (76, 1), (74, 1)], [(78, 2), (74, 2)],
        [(76, 1), (79, 1), (83, 1), (81, 1)], [(79, 1), (78, 1), (76, 2)],
        [(74, 3), (73, 1)], [(76, 2), (69, 2)],
    ])
    at_song("music_athena", 132, prog, mel, lead="pulse", bass="eighth", drums="march", arp=("pulse", 0.5, 12), lead_vol=0.13)
    # Dorf: F-Dur, ruhig
    F, Am, Bb, C, Dm, Gm = (41, [65, 69, 72]), (45, [64, 69, 72]), (46, [65, 70, 74]), (48, [64, 67, 72]), (50, [65, 69, 74]), (43, [62, 67, 70])
    prog = [F, Am, Bb, C, F, Dm, Gm, C, Bb, C, Am, Dm, Gm, C, F, F]
    mel = _mel([
        [(77, 2), (76, 1), (74, 1)], [(72, 3), (69, 1)], [(70, 1.5), (72, 0.5), (74, 1), (77, 1)], [(76, 4)],
        [(77, 2), (79, 1), (81, 1)], [(81, 2), (77, 2)], [(79, 1.5), (77, 0.5), (74, 2)], [(76, 3), (0, 1)],
        [(74, 1), (77, 1), (82, 2)], [(81, 2), (79, 2)], [(76, 1.5), (77, 0.5), (81, 2)], [(77, 4)],
        [(79, 1), (77, 1), (74, 1), (70, 1)], [(72, 2), (76, 2)], [(77, 4)], [(0, 4)],
    ])
    at_song("music_athena_dorf", 92, prog, mel, lead="flute", bass="half", drums="none", arp=("harp", 0.5, 0), lead_vol=0.1)
    # Wurzeltempel: a-Moll, geheimnisvoll
    Am2, F2, G2, Em2, Dm2, E2 = (45, [57, 60, 64]), (41, [57, 60, 65]), (43, [55, 59, 62]), (40, [55, 59, 64]), (38, [57, 62, 65]), (40, [56, 59, 64])
    prog = [Am2, F2, G2, Em2, Am2, Dm2, E2, E2, Am2, F2, Dm2, E2, F2, G2, E2, E2]
    mel = _mel([
        [(76, 3), (0, 1)], [(77, 2), (76, 1), (72, 1)], [(74, 4)], [(71, 3), (0, 1)],
        [(72, 1), (74, 1), (76, 2)], [(77, 2), (74, 2)], [(76, 2), (75, 1), (76, 1)], [(71, 4)],
        [(81, 3), (79, 1)], [(77, 3), (76, 1)], [(74, 2), (77, 2)], [(76, 4)],
        [(72, 2), (74, 1), (76, 1)], [(74, 2), (71, 2)], [(68, 2), (71, 2)], [(76, 4)],
    ])
    at_song("music_athena_tempel", 84, prog, mel, lead="bell", bass="half", drums="soft", arp=("harp", 1.0, 12),
            lead_vol=0.09, echo=0.35)
    # Athenas Turm: e-Moll, Synthesizer
    Em3, C3, D3, Bm3, Am3, B3 = (40, [64, 67, 71]), (36, [64, 67, 72]), (38, [62, 66, 69]), (35, [62, 66, 71]), (45, [64, 69, 72]), (47, [63, 66, 71])
    prog = [Em3, C3, D3, Bm3, Em3, C3, Am3, B3, Em3, C3, D3, Bm3, C3, D3, B3, B3]
    mel = _mel([
        [(76, 2), (79, 1), (83, 1)], [(84, 3), (83, 1)], [(81, 2), (78, 2)], [(79, 4)],
        [(76, 2), (79, 1), (83, 1)], [(84, 2), (88, 2)], [(86, 2), (84, 1), (81, 1)], [(83, 4)],
        [(88, 2), (86, 1), (83, 1)], [(84, 3), (79, 1)], [(81, 2), (86, 2)], [(83, 4)],
        [(84, 2), (83, 1), (79, 1)], [(81, 2), (78, 2)], [(75, 2), (78, 2)], [(83, 4)],
    ])
    at_song("music_athena_turm", 120, prog, mel, lead="square", bass="pulse", drums="drive", arp=("pulse", 0.25, 12),
            lead_vol=0.08, echo=0.3, pad=True)
    # Bosskampf: c-Moll, treibend
    Cm, Ab, Bb4, G4, Fm = (36, [60, 63, 67]), (44, [60, 63, 68]), (46, [62, 65, 70]), (43, [62, 67, 71]), (41, [60, 65, 68])
    prog = [Cm, Cm, Ab, Bb4, Cm, Fm, G4, G4, Ab, Bb4, Cm, Cm, Fm, Ab, G4, G4]
    mel = _mel([
        [(72, 1), (75, 1), (79, 2)], [(78, 1), (79, 1), (75, 2)], [(72, 2), (80, 2)], [(79, 4)],
        [(72, 1), (75, 1), (79, 1), (84, 1)], [(80, 2), (77, 2)], [(79, 2), (74, 1), (71, 1)], [(74, 4)],
        [(75, 1), (77, 1), (80, 2)], [(82, 2), (77, 2)], [(79, 1), (75, 1), (72, 2)], [(84, 4)],
        [(80, 1), (77, 1), (72, 2)], [(75, 2), (80, 2)], [(79, 2), (83, 2)], [(86, 4)],
    ])
    at_song("music_athena_boss", 150, prog, mel, lead="pulse", bass="ostinato", drums="drive", arp=None, lead_vol=0.12)
    # Athenas Thema: G-Dur, warm
    G5, Dfs, Em5, C5, Bm5, D5 = (43, [62, 67, 71]), (42, [62, 66, 69]), (40, [64, 67, 71]), (36, [64, 67, 72]), (47, [62, 66, 71]), (38, [62, 66, 69])
    prog = [G5, Dfs, Em5, C5, G5, Bm5, C5, D5, Em5, C5, G5, D5, C5, D5, G5, G5]
    mel = _mel([
        [(74, 3), (71, 1)], [(74, 2), (78, 2)], [(79, 3), (76, 1)], [(72, 4)],
        [(74, 2), (79, 1), (81, 1)], [(83, 2), (78, 2)], [(76, 1.5), (79, 0.5), (84, 2)], [(81, 4)],
        [(79, 2), (83, 2)], [(84, 3), (83, 1)], [(81, 1), (79, 1), (74, 2)], [(78, 4)],
        [(76, 2), (79, 1), (84, 1)], [(83, 2), (81, 2)], [(79, 4)], [(0, 4)],
    ])
    at_song("music_athena_finale", 76, prog, mel, lead="flute", bass="half", drums="none", arp=("bell", 0.5, 12),
            lead_vol=0.1, peak=0.5)


# --- Pokestein (DS-Stil: Rechteck-Blips, Glocken, kleine Fanfaren) ----------------------------------------------------

psrng = random.Random(1996)  # eigener Zufall (eigener Name!), damit alle übrigen Klänge bitgleich bleiben


def psnz(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.0005, hp=0.0):
    n = int(dur * RATE)
    out = []
    last = 0.0
    prev = 0.0
    for i in range(n):
        t = i / RATE
        last += (psrng.uniform(-1, 1) - last) * lp
        v = last
        if hp > 0.0:
            v = last - prev * hp
            prev = last
        out.append(v * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def psq(freq, dur, vol=0.25, duty=0.5, decay=None, f1=None):
    return tone(dur, freq, f1, kind="square", duty=duty, vol=vol, decay=decay)


def psjingle(seq, step, vol=0.22, duty=0.25, bell=True):
    """Kurze Melodie (MIDI, Länge in Schritten) mit Glocke darunter."""
    parts = []
    at = 0.0
    for n, d in seq:
        if n:
            snd = psq(midi(n), d * step * 0.95, vol, duty=duty, decay=d * step * 0.8)
            if bell:
                snd = mix(snd, atbell(midi(n + 12), d * step + 0.3, vol * 0.5, decay=0.35))
            parts.append((snd, at))
        at += d * step
    return mix(*[p for p, _ in parts], offsets=[o for _, o in parts])


def ps_cry(base, shape, dur, vol=0.32):
    """Wesensruf: Rechteck mit Tonhöhenkurve und Flattern."""
    n = int(dur * RATE)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        k = i / n
        f = base * shape(k) * (1.0 + 0.05 * math.sin(2 * math.pi * 28 * t))
        ph += f / RATE
        p = ph % 1.0
        v = (1.0 if p < 0.3 else -1.0) * 0.6 + ((p * 2) - 1) * 0.4
        env = min(1.0, t / 0.01) * min(1.0, (dur - t) / 0.06)
        out.append(v * env * vol)
    return lowpass(out, 0.5)


def ps_sounds():
    save("ps_menu_move", psq(1320, 0.035, 0.18, duty=0.25, decay=0.02))
    save("ps_menu_accept", concat(psq(988, 0.04, 0.2, duty=0.25, decay=0.03), psq(1480, 0.07, 0.2, duty=0.25, decay=0.05)))
    save("ps_menu_back", concat(psq(1175, 0.04, 0.18, duty=0.25, decay=0.03), psq(784, 0.07, 0.18, duty=0.25, decay=0.05)))
    save("ps_text", psq(1760, 0.018, 0.1, duty=0.125, decay=0.01))
    save("ps_start", psjingle([(72, 1), (76, 1), (79, 1), (84, 3)], 0.08))
    save("ps_bump", tone(0.09, 160, 90, kind="triangle", vol=0.4, decay=0.05))
    save("ps_door", mix(psnz(0.25, 0.25, 0.08, lp=0.2), tone(0.2, 300, 520, kind="triangle", vol=0.15, decay=0.1)))
    save("ps_stairs", concat(*[mix(tone(0.07, 220 - k * 25, 120, kind="triangle", vol=0.3, decay=0.03), psnz(0.07, 0.15, 0.02, lp=0.4)) for k in range(4)]))
    save("ps_jump", tone(0.16, 420, 900, kind="square", duty=0.25, vol=0.2, decay=0.12))
    save("ps_splash", mix(psnz(0.4, 0.45, 0.12, lp=0.6), psnz(0.4, 0.2, 0.25, lp=0.15)))
    save("ps_smash", mix(psnz(0.45, 0.6, 0.1, lp=0.7), tone(0.3, 120, 50, kind="sine", vol=0.5, decay=0.1),
                        psnz(0.5, 0.25, 0.2, lp=0.25), offsets=[0, 0, 0.05]))
    save("ps_dig", concat(*[psnz(0.12, 0.35, 0.05, lp=0.3) + silence(0.05) for _ in range(3)]))
    save("ps_push", mix(psnz(0.5, 0.3, 0.3, lp=0.1), tone(0.5, 70, 55, kind="triangle", vol=0.25, decay=0.3)))
    save("ps_lava", mix(psnz(0.9, 0.4, 0.4, lp=0.8, hp=0.6), *[tone(0.08, 200 + k * 60, 90, kind="sine", vol=0.25, decay=0.04) for k in range(5)],
                        offsets=[0] + [0.1 + k * 0.13 for k in range(5)]))
    save("ps_rumble", mix(psnz(1.6, 0.6, 0.8, lp=0.04, attack=0.2), tone(1.6, 48, 40, kind="sine", vol=0.4, decay=0.9)))
    save("ps_switch", mix(atbell(1568, 0.5, 0.3, 0.25), atbell(2093, 0.5, 0.2, 0.2), offsets=[0, 0.06]))
    save("ps_glyph", mix(atbell(midi(72), 1.2, 0.25, 0.6), atbell(midi(76), 1.2, 0.2, 0.6), atbell(midi(79), 1.2, 0.2, 0.6), offsets=[0, 0.08, 0.16]))
    save("ps_item", psjingle([(76, 1), (79, 1), (84, 2)], 0.09))
    save("ps_fanfare", psjingle([(72, 1), (72, 1), (72, 1), (76, 3), (74, 1), (77, 1), (76, 1), (79, 4)], 0.1))
    save("ps_heal", psjingle([(72, 1), (76, 1), (79, 1), (84, 1), (79, 1), (84, 3)], 0.12, vol=0.18, duty=0.5))
    save("ps_heal_short", concat(*[atbell(midi(n), 0.12, 0.2, 0.1) for n in (79, 84, 88)]))
    save("ps_alert", concat(psq(1568, 0.06, 0.22, duty=0.25), psq(2093, 0.12, 0.22, duty=0.25, decay=0.08)))
    save("ps_encounter", mix(tone(0.7, 200, 1600, kind="square", duty=0.25, vol=0.15, decay=0.6, curve=0.6),
                            tone(0.7, 300, 2400, kind="square", duty=0.125, vol=0.08, decay=0.6, curve=0.6), psnz(0.7, 0.1, 0.3, lp=0.9, hp=0.8)))
    save("ps_appear", mix(*[atbell(midi(84 + k * 3), 0.4, 0.12, 0.2) for k in range(5)], offsets=[k * 0.04 for k in range(5)]))
    save("ps_send", mix(psnz(0.25, 0.3, 0.06, lp=0.8), tone(0.18, 300, 1200, kind="square", duty=0.25, vol=0.15, decay=0.1)))
    save("ps_recall", tone(0.3, 1400, 200, kind="square", duty=0.25, vol=0.15, decay=0.2))
    save("ps_throw", mix(psnz(0.3, 0.3, 0.12, lp=0.5, hp=0.4), tone(0.3, 600, 300, kind="triangle", vol=0.15, decay=0.2)))
    save("ps_wackel", concat(tone(0.06, 500, 380, kind="triangle", vol=0.3, decay=0.03), silence(0.06), tone(0.06, 460, 340, kind="triangle", vol=0.25, decay=0.03)))
    save("ps_gefangen", concat(tone(0.05, 900, 600, kind="triangle", vol=0.35, decay=0.02), silence(0.12),
                              psjingle([(79, 1), (83, 1), (86, 1), (91, 3)], 0.08)))
    save("ps_bann", mix(*[atbell(midi(n), 0.6, 0.15, 0.3) for n in (84, 88, 91, 96)], offsets=[0, 0.05, 0.1, 0.15]))
    save("ps_hit", mix(psnz(0.15, 0.5, 0.04, lp=0.6), tone(0.12, 180, 70, kind="square", duty=0.5, vol=0.25, decay=0.05)))
    save("ps_hit_super", mix(psnz(0.25, 0.6, 0.07, lp=0.75), tone(0.2, 260, 60, kind="square", duty=0.5, vol=0.3, decay=0.08),
                            psnz(0.25, 0.3, 0.06, lp=0.3), offsets=[0, 0, 0.07]))
    save("ps_hit_weak", mix(psnz(0.1, 0.3, 0.03, lp=0.3), tone(0.08, 140, 90, kind="triangle", vol=0.2, decay=0.04)))
    save("ps_faint", tone(0.6, 700, 90, kind="square", duty=0.25, vol=0.2, decay=0.4, curve=0.7))
    save("ps_exp", concat(*[psq(1000 + k * 120, 0.03, 0.08, duty=0.25, decay=0.02) for k in range(10)]))
    save("ps_levelup", psjingle([(72, 1), (76, 1), (79, 1), (84, 1), (0, 1), (79, 1), (84, 3)], 0.08))
    save("ps_stat_up", concat(*[psq(midi(72 + k * 2), 0.05, 0.14, duty=0.25, decay=0.04) for k in range(6)]))
    save("ps_stat_down", concat(*[psq(midi(84 - k * 2), 0.05, 0.14, duty=0.25, decay=0.04) for k in range(6)]))
    save("ps_status", mix(tone(0.4, 300, 260, kind="square", duty=0.5, vol=0.14, decay=0.3, vibrato=0.08, vib_rate=18), psnz(0.4, 0.08, 0.2, lp=0.5)))
    save("ps_run", concat(*[psnz(0.06, 0.3, 0.02, lp=0.5) + silence(0.07) for _ in range(4)]))
    save("ps_sieg", psjingle([(76, 1), (76, 1), (76, 1), (72, 1), (76, 2), (79, 4), (67, 4)], 0.1, vol=0.2))
    save("ps_kasse", concat(atbell(2637, 0.08, 0.25, 0.05), atbell(3136, 0.3, 0.25, 0.15)))
    save("ps_tafel", mix(*[astr(midi(n), 2.0, 0.15, att=0.4, rel=1.0) for n in (57, 64, 69, 72)],
                         *[atbell(midi(n), 1.5, 0.12, 0.7) for n in (81, 84, 88)], offsets=[0, 0, 0, 0, 0.3, 0.6, 0.9]))
    save("ps_evo_start", mix(tone(2.4, 200, 1200, kind="square", duty=0.25, vol=0.08, decay=3.0, vibrato=0.03, vib_rate=8),
                            *[atbell(midi(72 + k * 2), 0.5, 0.08, 0.3) for k in range(10)], offsets=[0] + [k * 0.22 for k in range(10)]))
    save("ps_evo_done", psjingle([(72, 1), (76, 1), (79, 1), (84, 2), (83, 1), (84, 4)], 0.1))
    save("ps_fx_glut", mix(psnz(0.5, 0.45, 0.2, lp=0.5), *[psnz(0.03, 0.4, 0.01, lp=0.9) for _ in range(6)],
                          offsets=[0] + [psrng.uniform(0.02, 0.4) for _ in range(6)]))
    save("ps_fx_flut", mix(psnz(0.5, 0.35, 0.2, lp=0.25), *[tone(0.07, 300 + k * 90, 700 + k * 90, kind="sine", vol=0.2, decay=0.04) for k in range(5)],
                          offsets=[0] + [0.05 + k * 0.07 for k in range(5)]))
    save("ps_fx_blitz", mix(psnz(0.35, 0.5, 0.12, lp=1.0, hp=0.7), tone(0.35, 1800, 300, kind="square", duty=0.125, vol=0.15, decay=0.15, vibrato=0.2, vib_rate=40)))
    save("ps_fx_flora", concat(*[psnz(0.07, 0.3, 0.03, lp=0.7, hp=0.5) for _ in range(5)]))
    save("ps_fx_magie", mix(*[atbell(midi(84 + (k * 5) % 12), 0.4, 0.12, 0.2) for k in range(6)], offsets=[k * 0.05 for k in range(6)]))
    save("ps_fx_wind", lowpass(psnz(0.5, 0.5, 0.25, lp=0.9, attack=0.1), 0.3))
    save("ps_fx_schlag", mix(psnz(0.1, 0.5, 0.03, lp=0.6), tone(0.1, 130, 60, kind="sine", vol=0.4, decay=0.05)))
    cries = [
        (520, lambda k: 1.0 + 0.6 * k, 0.32),
        (300, lambda k: 1.3 - 0.5 * k, 0.45),
        (700, lambda k: 1.0 + 0.4 * math.sin(k * 6.0), 0.35),
        (200, lambda k: 1.0 + 0.3 * math.sin(k * 3.0) - 0.3 * k, 0.6),
        (900, lambda k: 1.2 - 0.6 * k * k, 0.28),
        (420, lambda k: 0.8 + 0.8 * abs(math.sin(k * 4.0)), 0.5),
    ]
    for i, (b, sh, d) in enumerate(cries):
        save("ps_ruf_%d" % (i + 1), ps_cry(b, sh, d))


def ps_music():
    atrng.seed(1996)  # die Instrumente teilen sich Athenas Rauschen; neu setzen, damit Pokestein für sich gleich bleibt
    C, Am, F, G, Dm, Em, E = (36, [60, 64, 67]), (45, [60, 64, 69]), (41, [60, 65, 69]), (43, [59, 62, 67]), (38, [62, 65, 69]), (40, [59, 64, 67]), (40, [59, 64, 68])
    # Titel: feierlich in C-Dur
    prog = [C, Am, F, G, C, Em, F, G, Am, F, C, G, F, G, C, C]
    mel = _mel([
        [(72, 2), (79, 2)], [(76, 3), (72, 1)], [(77, 2), (81, 1), (79, 1)], [(79, 4)],
        [(72, 1.5), (74, 0.5), (76, 1), (79, 1)], [(83, 2), (79, 2)], [(81, 1), (79, 1), (77, 1), (76, 1)], [(74, 4)],
        [(76, 2), (81, 2)], [(84, 3), (81, 1)], [(79, 1), (76, 1), (79, 1), (84, 1)], [(83, 4)],
        [(81, 1.5), (79, 0.5), (77, 2)], [(79, 1), (81, 1), (83, 2)], [(84, 4)], [(0, 4)],
    ])
    at_song("music_pokestein_titel", 96, prog, mel, lead="pulse", bass="half", drums="soft", arp=("bell", 0.5, 12), lead_vol=0.12)
    # Ort: gemütlich in F-Dur
    Fm2, Bb, C2, Dm2, Gm = (41, [65, 69, 72]), (46, [65, 70, 74]), (48, [64, 67, 72]), (50, [65, 69, 74]), (43, [62, 67, 70])
    prog = [Fm2, Dm2, Bb, C2, Fm2, Dm2, Gm, C2, Bb, C2, Fm2, Dm2, Gm, C2, Fm2, Fm2]
    mel = _mel([
        [(72, 1), (74, 1), (77, 2)], [(81, 2), (77, 2)], [(79, 1), (77, 1), (74, 1), (77, 1)], [(76, 4)],
        [(72, 1), (74, 1), (77, 2)], [(81, 1), (82, 1), (81, 2)], [(79, 1.5), (77, 0.5), (74, 2)], [(72, 4)],
        [(74, 2), (77, 2)], [(76, 1), (77, 1), (79, 2)], [(81, 1), (79, 1), (77, 2)], [(74, 4)],
        [(79, 1), (77, 1), (74, 1), (70, 1)], [(72, 2), (76, 2)], [(77, 4)], [(0, 4)],
    ])
    at_song("music_pokestein_ort", 104, prog, mel, lead="flute", bass="half", drums="soft", arp=("harp", 0.5, 0), lead_vol=0.11)
    # Route: unternehmungslustig in G-Dur
    G3, Em3, C3, D3, Bm3, Am3 = (43, [62, 67, 71]), (40, [64, 67, 71]), (36, [64, 67, 72]), (38, [62, 66, 69]), (47, [62, 66, 71]), (45, [64, 69, 72])
    prog = [G3, Em3, C3, D3, G3, Bm3, C3, D3, Em3, C3, G3, D3, C3, D3, G3, D3]
    mel = _mel([
        [(74, 1), (79, 1), (83, 1.5), (81, 0.5)], [(79, 2), (76, 2)], [(76, 1), (79, 1), (84, 1.5), (83, 0.5)], [(81, 4)],
        [(74, 1), (79, 1), (83, 1.5), (86, 0.5)], [(83, 2), (78, 2)], [(79, 1), (81, 1), (83, 1), (84, 1)], [(81, 4)],
        [(83, 1.5), (81, 0.5), (79, 2)], [(84, 1.5), (83, 0.5), (81, 2)], [(79, 1), (83, 1), (86, 2)], [(81, 4)],
        [(84, 1), (83, 1), (81, 1), (79, 1)], [(78, 2), (81, 2)], [(79, 3), (0, 1)], [(74, 2), (78, 2)],
    ])
    at_song("music_pokestein_route", 126, prog, mel, lead="pulse", bass="eighth", drums="march", arp=("pulse", 0.5, 12), lead_vol=0.12)
    # Nacht: ruhig in a-Moll
    Am4, F4, C4, G4, Dm4, E4 = (45, [60, 64, 69]), (41, [60, 65, 69]), (36, [60, 64, 67]), (43, [59, 62, 67]), (38, [62, 65, 69]), (40, [59, 64, 68])
    prog = [Am4, F4, C4, G4, Am4, Dm4, E4, E4, F4, G4, Am4, Am4, Dm4, F4, E4, E4]
    mel = _mel([
        [(76, 3), (72, 1)], [(77, 2), (76, 2)], [(72, 3), (67, 1)], [(71, 4)],
        [(72, 2), (76, 2)], [(77, 2), (74, 2)], [(71, 2), (68, 2)], [(76, 4)],
        [(77, 2), (81, 2)], [(79, 2), (74, 2)], [(76, 3), (72, 1)], [(69, 4)],
        [(74, 2), (77, 2)], [(76, 2), (72, 2)], [(71, 2), (74, 2)], [(76, 4)],
    ])
    at_song("music_pokestein_nacht", 80, prog, mel, lead="bell", bass="half", drums="none", arp=("harp", 1.0, 12), lead_vol=0.09, echo=0.3)
    # Höhle: tropfend in d-Moll
    Dm5, Bb5, A5, Gm5, C5 = (38, [57, 62, 65]), (46, [58, 62, 65]), (45, [57, 61, 64]), (43, [55, 58, 62]), (36, [55, 60, 64])
    prog = [Dm5, Dm5, Bb5, A5, Dm5, Gm5, A5, A5, Bb5, C5, Dm5, Dm5, Gm5, Bb5, A5, A5]
    mel = _mel([
        [(74, 2), (0, 1), (77, 1)], [(76, 2), (74, 2)], [(70, 3), (72, 1)], [(73, 4)],
        [(74, 1), (76, 1), (77, 2)], [(79, 2), (77, 1), (74, 1)], [(76, 3), (0, 1)], [(73, 4)],
        [(77, 2), (81, 2)], [(79, 2), (76, 2)], [(77, 3), (74, 1)], [(74, 4)],
        [(70, 2), (74, 2)], [(77, 2), (74, 2)], [(73, 2), (76, 2)], [(69, 4)],
    ])
    at_song("music_pokestein_hoehle", 88, prog, mel, lead="bell", bass="half", drums="soft", arp=("harp", 1.0, 0), lead_vol=0.08, echo=0.4)
    # Fundstätte: uralt und geheimnisvoll in e-Moll
    Em6, C6, D6, Bm6, Am6, B6 = (40, [55, 59, 64]), (36, [55, 60, 64]), (38, [57, 62, 66]), (35, [54, 59, 62]), (45, [57, 60, 64]), (47, [54, 59, 63])
    prog = [Em6, C6, D6, Bm6, Em6, Am6, B6, B6, C6, D6, Em6, Em6, Am6, C6, B6, B6]
    mel = _mel([
        [(76, 4)], [(79, 2), (76, 2)], [(74, 3), (78, 1)], [(71, 4)],
        [(76, 2), (79, 2)], [(81, 2), (76, 2)], [(75, 2), (78, 2)], [(71, 4)],
        [(79, 3), (76, 1)], [(78, 3), (74, 1)], [(76, 2), (71, 2)], [(64, 4)],
        [(72, 2), (76, 2)], [(79, 2), (76, 2)], [(75, 2), (71, 2)], [(76, 4)],
    ])
    at_song("music_pokestein_fundstaette", 72, prog, mel, lead="flute", bass="half", drums="none", arp=("bell", 1.0, 12), lead_vol=0.09, echo=0.35)
    # Rasthaus: warm in C-Dur
    prog = [C, F, G, C, Am, Dm, G, G, F, G, Em, Am, Dm, G, C, C]
    mel = _mel([
        [(76, 1), (77, 1), (79, 2)], [(81, 2), (77, 2)], [(79, 1), (77, 1), (74, 2)], [(72, 4)],
        [(76, 1), (77, 1), (79, 2)], [(81, 1), (79, 1), (77, 2)], [(74, 2), (79, 2)], [(79, 4)],
        [(81, 2), (77, 2)], [(79, 2), (74, 2)], [(76, 2), (79, 2)], [(81, 4)],
        [(77, 1), (76, 1), (74, 2)], [(71, 2), (74, 2)], [(72, 4)], [(0, 4)],
    ])
    at_song("music_pokestein_rast", 92, prog, mel, lead="bell", bass="half", drums="soft", arp=("harp", 0.5, 0), lead_vol=0.09)
    # Kampf gegen wilde Wesen: treibend in a-Moll
    prog = [Am4, Am4, F4, G4, Am4, Am4, Dm4, E4, F4, G4, Am4, F4, Dm4, E4, Am4, E4]
    mel = _mel([
        [(69, 0.5), (72, 0.5), (76, 1), (74, 1), (72, 1)], [(76, 1), (77, 1), (76, 2)], [(72, 1), (77, 1), (81, 2)], [(79, 4)],
        [(69, 0.5), (72, 0.5), (76, 1), (79, 1), (81, 1)], [(84, 2), (81, 2)], [(77, 1), (76, 1), (74, 2)], [(76, 4)],
        [(77, 1), (81, 1), (84, 2)], [(83, 2), (79, 2)], [(81, 1), (76, 1), (72, 2)], [(77, 4)],
        [(74, 1), (77, 1), (81, 2)], [(80, 2), (76, 2)], [(81, 2), (76, 2)], [(80, 4)],
    ])
    at_song("music_pokestein_kampf", 150, prog, mel, lead="pulse", bass="ostinato", drums="drive", arp=("pulse", 0.25, 12), lead_vol=0.11)
    # Trainerkampf: heldenhaft in d-Moll
    Dm7, Bb7, C7, A7, Gm7, F7 = (38, [62, 65, 69]), (46, [62, 65, 70]), (48, [64, 67, 72]), (45, [61, 64, 69]), (43, [62, 67, 70]), (41, [60, 65, 69])
    prog = [Dm7, Bb7, C7, A7, Dm7, Gm7, A7, A7, Bb7, C7, F7, Dm7, Gm7, Bb7, A7, A7]
    mel = _mel([
        [(74, 1), (77, 1), (81, 2)], [(82, 1), (81, 1), (77, 2)], [(79, 1), (76, 1), (72, 2)], [(73, 4)],
        [(74, 1), (77, 1), (81, 1), (86, 1)], [(82, 2), (79, 2)], [(81, 2), (76, 1), (73, 1)], [(76, 4)],
        [(77, 1), (79, 1), (82, 2)], [(84, 2), (79, 2)], [(81, 1), (77, 1), (72, 2)], [(74, 4)],
        [(79, 1), (82, 1), (86, 2)], [(84, 1), (82, 1), (77, 2)], [(81, 2), (85, 2)], [(88, 4)],
    ])
    at_song("music_pokestein_trainer", 160, prog, mel, lead="square", bass="ostinato", drums="drive", arp=("pulse", 0.25, 12), lead_vol=0.09)
    # Wächter: gewaltig in c-Moll
    Cm8, Ab8, Bb8, G8, Fm8 = (36, [60, 63, 67]), (44, [60, 63, 68]), (46, [62, 65, 70]), (43, [59, 62, 67]), (41, [60, 65, 68])
    prog = [Cm8, Cm8, Ab8, G8, Cm8, Fm8, G8, G8, Ab8, Bb8, Cm8, Cm8, Fm8, Ab8, G8, G8]
    mel = _mel([
        [(72, 2), (75, 1), (79, 1)], [(84, 2), (82, 1), (79, 1)], [(80, 2), (77, 2)], [(79, 4)],
        [(72, 1), (75, 1), (79, 1), (84, 1)], [(80, 2), (84, 2)], [(83, 2), (79, 1), (74, 1)], [(79, 4)],
        [(80, 1), (84, 1), (87, 2)], [(86, 2), (82, 2)], [(84, 1), (79, 1), (75, 2)], [(72, 4)],
        [(77, 1), (80, 1), (84, 2)], [(87, 2), (84, 2)], [(83, 2), (86, 2)], [(91, 4)],
    ])
    at_song("music_pokestein_waechter", 138, prog, mel, lead="pulse", bass="pulse", drums="drive", arp=("bell", 0.5, 12), lead_vol=0.12)


# --- Orbitwerk -------------------------------------------------------------------------------
owrng = random.Random(1957)  # eigener Zufall (eigener Name!), damit alle übrigen Klänge bitgleich bleiben


def ownz(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.0005):
    n = int(dur * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        last += (owrng.uniform(-1, 1) - last) * lp
        out.append(last * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def owbell(freq, dur, vol, decay=0.5):
    """Weiche Glocke (Sinus mit leisem, schnell abklingendem Oberton)."""
    return mix(tone(dur, freq, kind="sine", vol=vol, attack=0.003, decay=decay),
               tone(dur, freq * 2.0, kind="sine", vol=vol * 0.25, attack=0.003, decay=decay * 0.4),
               tone(dur, freq * 3.01, kind="sine", vol=vol * 0.08, attack=0.002, decay=decay * 0.2))


def owblip(freq, dur=0.06, vol=0.2, duty=0.25):
    """Runder Vektor-Blip: Rechteck mit Sinus darunter, kurz."""
    return mix(tone(dur, freq, kind="square", duty=duty, vol=vol * 0.35, attack=0.001, decay=dur * 0.35),
               tone(dur, freq, kind="sine", vol=vol, attack=0.001, decay=dur * 0.4))


def owroar(dur, vol, rise=0.25, hold=0.4, fall=0.8, lp1=0.08, lp2=0.015):
    """Raketenfauchen: zwei gefilterte Rauschanteile mit Hüllkurve."""
    out = []
    y1 = y2 = 0.0
    n = int(dur * RATE)
    for i in range(n):
        t = i / RATE
        w = owrng.uniform(-1, 1)
        y1 += (w - y1) * lp1
        y2 += (w - y2) * lp2
        env = min(1.0, t / rise) * math.exp(-max(0.0, t - hold) / fall)
        out.append((y1 * 0.5 + y2 * 1.6) * env * vol)
    return out


def ow_sounds():
    save("ow_menu_move", owblip(1318.5, 0.05, 0.18))
    save("ow_menu_accept", concat(owblip(1046.5, 0.05, 0.2), silence(0.02), owblip(1568.0, 0.12, 0.2)))
    save("ow_menu_back", concat(owblip(1318.5, 0.05, 0.18), silence(0.02), owblip(880.0, 0.1, 0.18)))
    save("ow_error", concat(tone(0.08, 220, kind="square", duty=0.5, vol=0.1, decay=0.05), silence(0.03),
                            tone(0.12, 185, kind="square", duty=0.5, vol=0.1, decay=0.06)))
    # Körperwechsel: kurzer Wusch (Rauschen, das hell wird) mit Sinus-Gleiten
    save("ow_body", mix(ownz(0.22, vol=0.18, decay=0.09, lp=0.25, attack=0.04),
                        tone(0.2, 600, 1200, kind="sine", vol=0.08, attack=0.01, decay=0.08, curve=0.6)))
    save("ow_zoom", mix(tone(0.32, 300, 900, kind="sine", vol=0.12, attack=0.02, decay=0.15, curve=0.5),
                        tone(0.32, 450, 1350, kind="triangle", vol=0.04, attack=0.02, decay=0.12, curve=0.5)))
    # Bauen: Servo-Surren, dann Andock-Klonk mit hellem Signal
    servo = tone(0.09, 520, 980, kind="square", duty=0.3, vol=0.05, decay=0.06, curve=0.6)
    dock = mix(tone(0.18, 170, 90, kind="sine", vol=0.5, decay=0.05, curve=0.5),
               ownz(0.07, vol=0.2, decay=0.015, lp=0.35),
               concat(silence(0.05), owblip(1760.0, 0.1, 0.1)))
    save("ow_build", concat(servo, dock))
    # Ausbau: aufsteigender Zweiklang
    save("ow_upgrade", mix(owblip(880.0, 0.08, 0.16), concat(silence(0.06), owblip(1318.5, 0.14, 0.16))))
    save("ow_demolish", mix(tone(0.3, 700, 160, kind="square", duty=0.25, vol=0.06, decay=0.15, curve=0.7),
                            ownz(0.3, vol=0.3, decay=0.08, lp=0.35),
                            concat(silence(0.1), tone(0.12, 130, 70, kind="sine", vol=0.35, decay=0.04))))
    # Start: Zündung, Fauchen, Ausklang
    save("ow_launch", mix(tone(0.1, 90, 60, kind="sine", vol=0.4, decay=0.05), owroar(2.4, 0.55, rise=0.15, hold=0.5, fall=0.6)),
         peak=0.8)
    save("ow_cargo", mix(tone(0.06, 900, kind="triangle", vol=0.12, decay=0.02), tone(0.09, 300, 220, kind="sine", vol=0.2, decay=0.03)))
    # Sonde angekommen: Funkpiepser, dann drei Glocken
    pings = mix(tone(0.12, 2400.0, kind="sine", vol=0.12, attack=0.003, decay=None),
                concat(silence(0.18), tone(0.12, 2400.0, kind="sine", vol=0.12, attack=0.003, decay=None)))
    bells = [concat(silence(0.42 + k * 0.12), owbell(midi(n), 1.2, 0.14, decay=0.45)) for k, n in enumerate((74, 81, 86))]
    save("ow_probe", mix(pings, *bells))
    # Mission erfüllt: kleine Fanfare aus Blips und Glocke
    fan = [concat(silence(k * 0.09), owblip(midi(n), 0.12, 0.16)) for k, n in enumerate((74, 78, 81, 86))]
    save("ow_mission", mix(*fan, concat(silence(0.36), owbell(midi(90), 1.4, 0.13, decay=0.5)),
                           concat(silence(0.36), tone(1.2, midi(62), kind="sine", vol=0.16, attack=0.01, decay=0.6))))
    # Station in Betrieb: tiefer Akkord, der aufgeht
    save("ow_station", mix(*[concat(silence(k * 0.15), mix(tone(1.8, midi(n), kind="sine", vol=0.12, attack=0.06, decay=0.8),
                                                          tone(1.8, midi(n) * 2.0, kind="triangle", vol=0.03, attack=0.06, decay=0.5)))
                             for k, n in enumerate((50, 57, 62, 66, 69))]))
    save("ow_milestone", mix(owblip(midi(86), 0.1, 0.14), concat(silence(0.08), owblip(midi(93), 0.1, 0.14)),
                             concat(silence(0.16), owbell(midi(98), 0.8, 0.08, decay=0.3))))
    # Segment gesetzt: kurzes Laserzirpen
    save("ow_segment", mix(tone(0.14, 2600, 900, kind="square", duty=0.2, vol=0.05, decay=0.06, curve=0.5),
                           tone(0.14, 1800, 700, kind="sine", vol=0.1, decay=0.06, curve=0.5)))
    # Sphäre geschlossen: langer, heller Akkord mit Glockenregen
    chord = [tone(4.0, midi(n), kind="sine", vol=0.1, attack=0.4, decay=2.2) for n in (50, 57, 62, 66, 69, 74)]
    rain = [concat(silence(0.3 + k * 0.11), owbell(midi(n), 1.6, 0.09, decay=0.6))
            for k, n in enumerate((81, 86, 90, 93, 98, 102, 105, 98, 102, 110))]
    save("ow_dyson", mix(*chord, *rain), peak=0.8)
    # Neues Sonnensystem: Wusch in die Tiefe, dann aufsteigende Glocken
    sweep = mix(ownz(1.2, vol=0.25, decay=0.5, lp=0.05, attack=0.2), tone(1.2, 1200, 120, kind="sine", vol=0.1, attack=0.05, decay=0.6, curve=0.6))
    rise = [concat(silence(0.8 + k * 0.13), owbell(midi(n), 1.5, 0.13, decay=0.55)) for k, n in enumerate((62, 69, 74, 78, 81, 86))]
    save("ow_prestige", mix(sweep, *rise), peak=0.85)
    save("ow_tech", mix(owbell(midi(81), 0.9, 0.14, decay=0.3), concat(silence(0.08), owbell(midi(88), 0.9, 0.12, decay=0.35))))
    save("ow_welcome", mix(*[concat(silence(k * 0.12), owbell(midi(n), 0.9, 0.13, decay=0.35)) for k, n in enumerate((62, 66, 69, 74, 78))]))


def ow_music():
    """Weite Synthesizer-Schleife (96 BPM, 24 Takte, 60 s), nahtlos: Ausklänge werden an den Anfang gefaltet.
    Dm9 – B♭maj7 – Fmaj7 – C(add9) und eine zweite Folge Gm9 – Dm9 – B♭maj7 – A7sus; Echo-Arpeggio aus
    Rechteck (12,5 %) und Dreieck in Sechzehnteln, weiche Flächen, runder Bass, leiser Shaker; ab Takt 9 eine
    ruhige Melodie. Kein Schlagzeug außer dem Shaker – läuft im Spiel stundenlang."""
    bpm = 96
    beat = 60.0 / bpm
    bars = 24
    total = int(bars * 4 * beat * RATE)
    track = [0.0] * total

    def put(sound, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(sound):
            track[(s0 + i) % total] += v * vol

    prog_a = [(38, [50, 57, 60, 64]), (34, [50, 53, 57, 62]), (41, [53, 57, 60, 64]), (36, [50, 55, 60, 62])]
    prog_b = [(43, [50, 55, 58, 62]), (38, [50, 57, 60, 64]), (34, [50, 53, 57, 62]), (33, [52, 55, 57, 62])]
    chords = prog_a * 2 + prog_b + prog_a * 2 + prog_b
    bar_len = 4 * beat
    six = beat / 4.0
    arp_shape = [0, 1, 2, 3, 2, 1, 2, 3]
    for b, (root, ch) in enumerate(chords):
        at = b * bar_len
        for k, n in enumerate(ch[:3]):
            put(mpad(bar_len + 1.8, midi(n), 0.032, att=0.8, rel=1.4, wob_rate=0.12 + k * 0.05), at)
        put(tone(bar_len * 0.95, midi(root - 12), kind="sine", vol=0.22, attack=0.05, decay=1.6), at)
        put(tone(beat * 0.9, midi(root), kind="triangle", vol=0.06, attack=0.01, decay=0.4), at + 2.5 * beat)
        for k in range(16):
            idx = arp_shape[k % 8]
            note = ch[idx] + (12 if k >= 8 else 24)
            vol = 0.05 if k % 4 == 0 else 0.035
            blip = mix(tone(0.22, midi(note), kind="square", duty=0.125, vol=vol * 0.45, attack=0.002, decay=0.07),
                       tone(0.22, midi(note), kind="triangle", vol=vol, attack=0.002, decay=0.09))
            put(blip, at + k * six)
            put(blip, at + k * six + beat * 0.75, 0.3)
        for k in range(8):
            put(ownz(0.05, vol=0.022 if k % 2 else 0.012, decay=0.01, lp=0.9), at + k * beat * 0.5 + 0.005)
    # Melodie (Takte 9–16 und 17–24), Dreieck mit leichtem Vibrato und Echo
    mel = [(0, 69, 2), (2, 72, 1), (3, 74, 1), (4, 76, 3), (7, 74, 1), (8, 72, 2), (10, 69, 2), (12, 67, 4),
           (16, 69, 2), (18, 72, 2), (20, 74, 2), (22, 77, 2), (24, 76, 4), (28, 72, 4),
           (32, 70, 2), (34, 74, 2), (36, 77, 3), (39, 76, 1), (40, 74, 4), (44, 69, 4),
           (48, 70, 2), (50, 72, 2), (52, 74, 4), (56, 73, 4), (60, 69, 4)]
    for pos, n, d in mel:
        note = tone(d * beat * 0.95, midi(n), kind="triangle", vol=0.075, attack=0.06, decay=d * beat * 0.7,
                    vibrato=0.004, vib_rate=4.8)
        put(note, (32 + pos) * beat)
        put(note, (32 + pos) * beat + beat * 0.75, 0.3)
    save("music_orbitwerk", track, peak=0.55)


# --- Stonecart ------------------------------------------------------------------------------
skrng = random.Random(7741)  # eigener Zufall (eigener Name!), damit alle übrigen Klänge bitgleich bleiben


def sknz(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.0005, hp=0.0):
    """Rauschen mit eigenem Zufall (Stonecart); hp > 0 macht es zischender."""
    n = int(dur * RATE)
    out = []
    last = 0.0
    prev = 0.0
    for i in range(n):
        t = i / RATE
        last += (skrng.uniform(-1, 1) - last) * lp
        v = last
        if hp > 0.0:
            v = last - prev * hp
            prev = last
        out.append(v * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def skblip(freq, dur=0.06, vol=0.2, duty=0.25, f1=None):
    """Handheld-Blip: Rechteck mit Dreieck darunter."""
    return mix(tone(dur, freq, f1, kind="square", duty=duty, vol=vol * 0.45, attack=0.001, decay=dur * 0.45),
               tone(dur, freq, f1, kind="triangle", vol=vol, attack=0.001, decay=dur * 0.5))


def skbell(freq, dur, vol, decay=0.4):
    return mix(tone(dur, freq, kind="sine", vol=vol, attack=0.002, decay=decay),
               tone(dur, freq * 2.0, kind="sine", vol=vol * 0.3, attack=0.002, decay=decay * 0.4),
               tone(dur, freq * 3.0, kind="triangle", vol=vol * 0.08, attack=0.002, decay=decay * 0.2))


def skjingle(seq, step, vol=0.18, last=0.4, duty=0.25):
    """Kleine Tonfolge (MIDI), letzter Ton länger mit Glocke."""
    parts = [skblip(midi(n), step, vol, duty) for n in seq[:-1]]
    tail = mix(skblip(midi(seq[-1]), last, vol, duty), skbell(midi(seq[-1] + 12), last + 0.3, vol * 0.5, decay=last * 0.6))
    return concat(*parts, tail)


def sk_kart_engine(fire_hz, dur, bright):
    """Kart-Motor als nahtlose Schleife: knatternde Zündstöße (Zweitakter) mit Resonanz."""
    per = RATE / fire_hz
    firings = max(1, round(dur * fire_hz))
    total = int(round(per * firings))
    events = []
    for k in range(firings):
        amp = 1.0 + 0.25 * math.sin(k * 2.39) + 0.15 * math.sin(k * 0.77)
        n = int(per * 2.2)
        burst = []
        ph = 0.0
        last = 0.0
        f_res = 180.0 + 420.0 * bright
        for i in range(n):
            t = i / RATE
            env = math.exp(-t / (0.0045 + 0.004 * (1 - bright)))
            ph += f_res / RATE
            last += (skrng.uniform(-1, 1) - last) * (0.25 + 0.45 * bright)
            burst.append((math.sin(2 * math.pi * ph) * 0.6 + (2.0 * (ph % 1.0) - 1.0) * 0.3 + last * 0.7) * env * amp)
        events.append((burst, int(k * per)))
    loop = circular(total, events)
    return periodic_lowpass(loop, 0.25 + 0.5 * bright)


def sk_squeal_loop(dur):
    """Driftquietschen als Schleife: zwei Töne mit Schwebung (ganze Perioden) und gefiltertes Rauschen."""
    n = int(dur * RATE)
    out = [0.0] * n
    f_a = round(980 * dur) / dur
    f_b = round(1130 * dur) / dur
    lfo = round(7 * dur) / dur
    for i in range(n):
        t = i / RATE
        wob = 1.0 + 0.012 * math.sin(2 * math.pi * lfo * t)
        out[i] = (math.sin(2 * math.pi * f_a * t * wob) * 0.18 + math.sin(2 * math.pi * f_b * t) * 0.1) * (0.75 + 0.25 * math.sin(2 * math.pi * lfo * t))
    nz = [0.0] * n
    y = 0.0
    for rnd in range(2):
        for i in range(n):
            y += (skrng.uniform(-1, 1) - y) * 0.35
            if rnd == 1:
                nz[i] = y * 0.25
    return [a + b for a, b in zip(out, nz)]


def sk_voice(dur, f0, f1, vowels, vol=0.3, vib=0.02):
    """Kleine Stimme (Formantsynthese): Grundton gleitet f0 → f1, Vokale werden überblendet."""
    formants = {"a": (800, 1200, 2500), "e": (500, 1900, 2600), "i": (300, 2300, 3000), "o": (500, 900, 2400),
                "u": (330, 800, 2300)}
    n = int(dur * RATE)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        k = i / max(1, n - 1)
        f = (f0 + (f1 - f0) * k) * (1.0 + vib * math.sin(2 * math.pi * 6.0 * t))
        ph += f / RATE
        pos = k * (len(vowels) - 1)
        ia = int(pos)
        ib = min(ia + 1, len(vowels) - 1)
        w = pos - ia
        fa = formants[vowels[ia]]
        fb = formants[vowels[ib]]
        fm = [fa[j] + (fb[j] - fa[j]) * w for j in range(3)]
        v = 0.0
        for h in range(1, 24):
            hf = h * f
            if hf > 4500:
                break
            g = 0.0
            for j, (fc, bw) in enumerate(zip(fm, (90.0, 120.0, 200.0))):
                g += (1.0, 0.5, 0.2)[j] * math.exp(-((hf - fc) / bw) ** 2)
            v += math.sin(2 * math.pi * ph * h) * g
        env = min(1.0, t / 0.02) * min(1.0, (dur - t) / 0.06)
        out.append(v * env * vol * 0.4)
    return out


def sk_sounds():
    # Menüs: helle Handheld-Blips
    save("sk_menu_move", skblip(1396.9, 0.045, 0.17))
    save("sk_menu_ok", concat(skblip(midi(79), 0.05, 0.19), skblip(midi(86), 0.11, 0.19)))
    save("sk_menu_back", concat(skblip(midi(81), 0.05, 0.17), skblip(midi(74), 0.09, 0.17)))
    save("sk_roulette", skblip(1760.0, 0.03, 0.14, duty=0.5))
    save("sk_item", mix(skblip(midi(88), 0.08, 0.15), concat(silence(0.06), skbell(midi(95), 0.4, 0.12, decay=0.15))))
    # Stimmen
    save("sk_voice_yes", concat(sk_voice(0.14, 240, 300, "ea", 0.32), sk_voice(0.34, 330, 380, "uu", 0.3, vib=0.03)))
    save("sk_voice_hit", sk_voice(0.32, 360, 200, "au", 0.32, vib=0.01))
    # Motoren und Quietschen (Schleifen)
    save("sk_engine_low", sk_kart_engine(46.0, 1.0, 0.25), peak=0.7)
    save("sk_engine_high", sk_kart_engine(92.0, 1.0, 0.7), peak=0.7)
    save("sk_drift_loop", sk_squeal_loop(1.0), peak=0.6)
    # Start
    save("sk_count", mix(tone(0.32, midi(69), kind="square", duty=0.5, vol=0.16, decay=0.18),
                         tone(0.32, midi(81), kind="triangle", vol=0.16, decay=0.2)))
    save("sk_go", mix(tone(0.8, midi(81), kind="square", duty=0.5, vol=0.16, decay=0.45),
                      tone(0.8, midi(93), kind="triangle", vol=0.18, decay=0.5)))
    save("sk_stall", concat(mix(tone(0.25, 90, 40, kind="saw", vol=0.25, decay=0.12), sknz(0.25, vol=0.2, decay=0.1, lp=0.2)),
                            mix(tone(0.12, 70, 50, kind="saw", vol=0.15, decay=0.05), sknz(0.12, vol=0.15, decay=0.05, lp=0.15)),
                            sknz(0.3, vol=0.12, decay=0.15, lp=0.08)))
    # Fahren
    save("sk_boost", mix(sknz(0.7, vol=0.3, decay=0.28, lp=0.18, attack=0.02),
                         tone(0.6, 300, 900, kind="saw", vol=0.07, attack=0.01, decay=0.25, curve=0.5),
                         tone(0.5, 600, 1500, kind="sine", vol=0.08, decay=0.2, curve=0.5)))
    save("sk_hop", mix(tone(0.09, 260, 520, kind="triangle", vol=0.25, decay=0.04, curve=0.5), sknz(0.05, vol=0.08, decay=0.02, lp=0.4)))
    save("sk_land", mix(tone(0.12, 130, 60, kind="sine", vol=0.4, decay=0.04), sknz(0.1, vol=0.18, decay=0.03, lp=0.2)))
    save("sk_spark", mix(sknz(0.16, vol=0.14, decay=0.05, lp=0.9, hp=0.8), tone(0.12, 2400, 3000, kind="sine", vol=0.06, decay=0.05)))
    save("sk_spark_red", mix(sknz(0.22, vol=0.18, decay=0.07, lp=0.9, hp=0.7), skblip(midi(96), 0.1, 0.09),
                             concat(silence(0.07), skblip(midi(100), 0.12, 0.09))))
    save("sk_wall", mix(tone(0.18, 180, 70, kind="square", duty=0.4, vol=0.18, decay=0.05), sknz(0.16, vol=0.3, decay=0.04, lp=0.35)))
    save("sk_bump", mix(tone(0.12, 150, 90, kind="sine", vol=0.35, decay=0.04), sknz(0.08, vol=0.15, decay=0.02, lp=0.3)))
    save("sk_fall", concat(tone(0.7, 900, 180, kind="square", duty=0.25, vol=0.1, decay=0.5, curve=0.7), sknz(0.3, vol=0.2, decay=0.12, lp=0.2)))
    save("sk_respawn", mix(*[concat(silence(k * 0.08), skblip(midi(n), 0.1, 0.12)) for k, n in enumerate((72, 76, 79, 84))]))
    save("sk_coin", concat(skblip(midi(88), 0.05, 0.15, duty=0.25), skbell(midi(95), 0.25, 0.12, decay=0.08)))
    save("sk_box", mix(sknz(0.12, vol=0.25, decay=0.04, lp=0.7, hp=0.5), skbell(midi(91), 0.3, 0.12, decay=0.1),
                       concat(silence(0.04), skbell(midi(98), 0.3, 0.1, decay=0.1))))
    # Treffer
    save("sk_hit", mix(tone(0.25, 500, 120, kind="square", duty=0.5, vol=0.12, decay=0.12, curve=0.6),
                       sknz(0.25, vol=0.35, decay=0.07, lp=0.4), tone(0.2, 120, 60, kind="sine", vol=0.4, decay=0.06)))
    save("sk_squash", concat(tone(0.12, 400, 120, kind="square", duty=0.3, vol=0.16, decay=0.06, curve=0.5),
                             tone(0.1, 200, 300, kind="triangle", vol=0.12, decay=0.05)))
    save("sk_freeze", mix(*[concat(silence(k * 0.05), skbell(midi(n), 0.5, 0.1, decay=0.25)) for k, n in enumerate((96, 101, 100, 105))],
                          sknz(0.4, vol=0.08, decay=0.2, lp=0.9, hp=0.8)))
    save("sk_explode", mix(sknz(1.0, vol=0.6, decay=0.3, lp=0.12), sknz(0.3, vol=0.3, decay=0.06, lp=0.5),
                           tone(0.5, 90, 35, kind="sine", vol=0.6, decay=0.2, curve=0.5)), peak=0.85)
    save("sk_crash", mix(sknz(0.5, vol=0.4, decay=0.15, lp=0.25), tone(0.3, 110, 60, kind="sine", vol=0.4, decay=0.1),
                         concat(silence(0.08), sknz(0.3, vol=0.2, decay=0.08, lp=0.5))))
    save("sk_pop", mix(tone(0.08, 900, 300, kind="sine", vol=0.3, decay=0.03), sknz(0.05, vol=0.15, decay=0.015, lp=0.8)))
    save("sk_bounce", tone(0.06, 700, 500, kind="triangle", vol=0.2, decay=0.02))
    # Items
    save("sk_use", mix(skblip(midi(84), 0.07, 0.12), concat(silence(0.05), skblip(midi(91), 0.1, 0.12))))
    save("sk_throw", mix(sknz(0.25, vol=0.22, decay=0.08, lp=0.3, attack=0.03), tone(0.2, 500, 900, kind="sine", vol=0.08, decay=0.08)))
    save("sk_hold", tone(0.08, 400, 600, kind="triangle", vol=0.15, decay=0.03))
    save("sk_lightning", mix(sknz(1.2, vol=0.5, decay=0.4, lp=0.6), sknz(1.2, vol=0.3, decay=0.6, lp=0.05),
                             tone(0.6, 1800, 200, kind="saw", vol=0.08, decay=0.2, curve=0.4),
                             concat(silence(0.25), tone(0.6, 400, 150, kind="square", duty=0.5, vol=0.08, decay=0.3))), peak=0.85)
    save("sk_ink", mix(*[concat(silence(k * 0.07), tone(0.12, 200 + k * 40, 90, kind="sine", vol=0.3, decay=0.05)) for k in range(4)],
                       sknz(0.4, vol=0.15, decay=0.12, lp=0.15)))
    save("sk_steal", mix(tone(0.5, 600, 1400, kind="sine", vol=0.12, decay=0.25, vibrato=0.04, vib_rate=9),
                         tone(0.5, 300, 700, kind="triangle", vol=0.1, decay=0.25, vibrato=0.04, vib_rate=9)))
    save("sk_swap", mix(tone(0.4, 300, 1200, kind="sine", vol=0.14, decay=0.2, curve=0.5),
                        concat(silence(0.2), tone(0.4, 1200, 300, kind="sine", vol=0.14, decay=0.2, curve=0.5)),
                        concat(silence(0.25), skbell(midi(88), 0.5, 0.1, decay=0.2))))
    save("sk_quake_warn", concat(*[mix(tone(0.12, 220, kind="square", duty=0.5, vol=0.1, decay=0.06), tone(0.12, 330, kind="square", duty=0.5, vol=0.06, decay=0.06), silence(0.18)) for _ in range(3)]))
    save("sk_quake", mix(sknz(1.4, vol=0.6, decay=0.5, lp=0.04), tone(1.2, 60, 35, kind="sine", vol=0.55, decay=0.5),
                         sknz(0.4, vol=0.25, decay=0.1, lp=0.3)), peak=0.85)
    save("sk_horn", mix(tone(0.5, 330, 300, kind="saw", vol=0.16, decay=0.3, vibrato=0.01, vib_rate=12),
                        tone(0.5, 415, 380, kind="saw", vol=0.12, decay=0.3), tone(0.5, 660, kind="square", duty=0.3, vol=0.04, decay=0.25)))
    save("sk_whip", mix(sknz(0.18, vol=0.3, decay=0.05, lp=0.6, attack=0.04), tone(0.1, 1500, 600, kind="sine", vol=0.08, decay=0.04)))
    save("sk_bite", concat(tone(0.06, 400, 200, kind="square", duty=0.5, vol=0.15, decay=0.02), tone(0.08, 300, 150, kind="square", duty=0.5, vol=0.15, decay=0.03)))
    save("sk_storm", mix(sknz(1.6, vol=0.4, decay=0.9, lp=0.05, attack=0.3), sknz(1.6, vol=0.12, decay=0.6, lp=0.5, attack=0.2),
                         tone(1.4, 300, 500, kind="sine", vol=0.04, decay=0.7)))
    save("sk_crystal", mix(*[concat(silence(k * 0.14), tone(0.14, 1046.5 if k % 2 == 0 else 1396.9, kind="square", duty=0.25, vol=0.1, decay=0.08))
                             for k in range(8)], tone(1.2, 200, 800, kind="saw", vol=0.04, decay=0.8)))
    save("sk_heart", mix(skbell(midi(84), 0.5, 0.12, decay=0.2), concat(silence(0.08), skbell(midi(91), 0.5, 0.1, decay=0.2))))
    save("sk_zap", mix(tone(0.15, 2000, 400, kind="square", duty=0.2, vol=0.08, decay=0.06, curve=0.5), sknz(0.1, vol=0.12, decay=0.03, lp=0.9, hp=0.7)))
    # Runden und Ziel
    save("sk_lap", skjingle([79, 84, 88], 0.08, 0.17, 0.3))
    save("sk_final_lap", mix(skjingle([72, 76, 79, 84, 79, 84, 88, 91], 0.085, 0.17, 0.5),
                             concat(*[tone(0.17, midi(n), kind="triangle", vol=0.28, decay=0.1) for n in (48, 48, 52, 52)],
                                    tone(0.5, midi(55), kind="triangle", vol=0.28, decay=0.25))))
    lead = concat(*[skblip(midi(n), 0.12, 0.17) for n in (72, 76, 79, 84, 79, 84)], skblip(midi(88), 0.8, 0.17))
    bass = concat(*[tone(0.24, midi(n), kind="triangle", vol=0.3, decay=0.15) for n in (48, 55, 52)], tone(0.8, midi(48), kind="triangle", vol=0.3, decay=0.4))
    save("sk_finish", mix(lead, bass, concat(silence(0.72), skbell(midi(96), 1.2, 0.1, decay=0.5)),
                          concat(silence(0.72), sknz(0.6, vol=0.06, decay=0.3, lp=0.9, hp=0.8))))


def sk_kick(vol=0.45):
    return tone(0.15, 150, 45, kind="sine", vol=vol, decay=0.06, curve=0.4)


def sk_snare(vol=0.25):
    return mix(sknz(0.14, vol=vol, decay=0.045, lp=0.6), tone(0.07, 230, 170, kind="triangle", vol=vol * 0.5, decay=0.025))


def sk_hat(vol=0.07):
    return sknz(0.04, vol=vol, decay=0.01, lp=0.95, hp=0.9)


def sk_song(name, bpm, prog, mel, lead="pulse", bass="drive", drums="drive", arp=None, echo=0.25, lead_vol=0.11, peak=0.55,
            pad_vol=0.03, swing=0.0):
    """Renn-Musik: Akkordfolge (je Takt Grundton + Akkordtöne), Melodie (Schlag, Ton, Länge), Bass, Schlagzeug,
    Arpeggio, Flächen. Ausklänge werden an den Anfang gefaltet → nahtlose Schleife."""
    beat = 60.0 / bpm
    bar = 4 * beat
    total = int(len(prog) * bar * RATE)
    track = [0.0] * total

    def put(sound, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(sound):
            track[(s0 + i) % total] += v * vol

    for b, (root, ch) in enumerate(prog):
        at = b * bar
        for n in ch[:3]:
            put(tone(bar, midi(n), kind="triangle", vol=pad_vol, attack=0.08, decay=bar * 0.8), at)
            put(tone(bar, midi(n) * 1.003, kind="square", duty=0.125, vol=pad_vol * 0.25, attack=0.08, decay=bar * 0.6), at)
        if bass == "drive":
            for k in range(8):
                n = root if k % 2 == 0 else root + 12
                put(tone(beat * 0.45, midi(n), kind="triangle", vol=0.3, attack=0.004, decay=0.12), at + k * beat * 0.5)
        elif bass == "gallop":
            for k in range(4):
                for j, off in enumerate((0.0, 0.5, 0.75)):
                    n = root + (7 if (k == 3 and j == 2) else 0)
                    put(tone(beat * 0.22, midi(n), kind="triangle", vol=0.3, attack=0.003, decay=0.08), at + (k + off) * beat)
        elif bass == "synth":
            pat = [0, 0, 12, 0, 7, 0, 12, 10]
            for k in range(8):
                put(mix(tone(beat * 0.42, midi(root + pat[k]), kind="saw", vol=0.1, attack=0.003, decay=0.1),
                        tone(beat * 0.42, midi(root + pat[k]), kind="triangle", vol=0.2, attack=0.003, decay=0.12)), at + k * beat * 0.5)
        elif bass == "walk":
            for k in range(4):
                n = [root, root + 4, root + 7, root + 9][k]
                put(tone(beat * 0.9, midi(n), kind="triangle", vol=0.28, attack=0.005, decay=0.3), at + k * beat)
        if arp:
            step, octv = arp
            steps = int(4 / step)
            seq = list(ch) + [ch[1], ch[2]]
            for k in range(steps):
                n = seq[k % len(seq)] + octv
                put(skblip(midi(n), step * beat * 0.9, 0.05, duty=0.125), at + k * step * beat)
                put(skblip(midi(n), step * beat * 0.9, 0.05, duty=0.125), at + k * step * beat + beat * 0.75, 0.25)
        if drums == "drive":
            for k in range(8):
                t = at + k * beat * 0.5 + (swing * beat * 0.5 if k % 2 else 0.0)
                if k in (0, 3, 4):
                    put(sk_kick(0.42), t)
                if k in (2, 6):
                    put(sk_snare(0.24), t)
                put(sk_hat(0.07 if k % 2 else 0.09), t)
            if b % 4 == 3:
                for k in range(4):
                    put(sk_snare(0.12 + k * 0.03), at + 3 * beat + k * beat * 0.25)
        elif drums == "fast":
            for k in range(16):
                t = at + k * beat * 0.25
                if k % 4 == 0:
                    put(sk_kick(0.42), t)
                if k % 8 == 4:
                    put(sk_snare(0.26), t)
                put(sk_hat(0.05 if k % 2 else 0.08), t)
        elif drums == "soft":
            put(sk_kick(0.25), at)
            put(sk_kick(0.18), at + 2.0 * beat)
            for k in range(4):
                put(sk_hat(0.04), at + k * beat + beat * 0.5)
    for pos, n, d in mel:
        dur = d * beat
        if lead == "pulse":
            snd = mix(tone(dur * 0.95, midi(n), kind="square", duty=0.25, vol=lead_vol * 0.6, attack=0.005, decay=dur * 0.9 + 0.05,
                           vibrato=0.006 if d >= 1 else 0.0, vib_rate=5.5),
                      tone(dur * 0.95, midi(n), kind="triangle", vol=lead_vol * 0.6, attack=0.005, decay=dur * 0.9 + 0.05))
        elif lead == "twang":
            snd = mix(tone(dur * 0.95, midi(n), kind="saw", vol=lead_vol * 0.4, attack=0.002, decay=min(0.35, dur * 0.6)),
                      tone(dur * 0.95, midi(n), kind="triangle", vol=lead_vol * 0.7, attack=0.002, decay=min(0.5, dur * 0.8),
                           vibrato=0.008, vib_rate=6.0))
        elif lead == "bell":
            snd = mix(skbell(midi(n), dur + 0.5, lead_vol, decay=0.5), tone(dur * 0.9, midi(n), kind="triangle", vol=lead_vol * 0.4, decay=dur))
        else:
            snd = mix(tone(dur * 0.95, midi(n), kind="saw", vol=lead_vol * 0.35, attack=0.01, decay=dur * 0.9 + 0.05),
                      tone(dur * 0.95, midi(n) * 1.005, kind="square", duty=0.5, vol=lead_vol * 0.35, attack=0.01, decay=dur * 0.9 + 0.05))
        put(snd, pos * beat)
        if echo > 0.0:
            put(snd, pos * beat + beat * 0.75, echo)
    save(name, track, peak=peak)


def sk_music():
    C = (48, [60, 64, 67]); Am = (45, [57, 60, 64]); F = (41, [57, 60, 65]); G = (43, [55, 59, 62])
    Dm = (38, [57, 62, 65]); Em = (40, [55, 59, 64]); E = (40, [56, 59, 64]); Bb = (46, [58, 62, 65])
    D = (38, [54, 57, 62]); A = (45, [57, 61, 64]); Gm = (43, [55, 58, 62]); Eb = (39, [55, 58, 63])
    # Titel: Kiesel-Cup-Thema, C-Dur, 140 BPM
    sk_song("music_stonecart_titel", 140, [C, Am, F, G, C, Am, F, G, F, G, Em, Am, F, G, C, G],
            _mel([[(72, 1), (76, 1), (79, 1.5), (76, 0.5)], [(81, 2), (79, 1), (76, 1)], [(77, 1), (76, 1), (74, 1), (72, 1)],
                  [(74, 3), (0, 1)], [(72, 1), (76, 1), (79, 1.5), (84, 0.5)], [(84, 2), (81, 1), (79, 1)],
                  [(81, 1), (79, 1), (77, 1), (76, 1)], [(79, 3), (0, 1)], [(77, 1.5), (76, 0.5), (74, 1), (72, 1)],
                  [(74, 1.5), (76, 0.5), (77, 1), (79, 1)], [(79, 1), (76, 1), (71, 1), (76, 1)], [(76, 2), (72, 2)],
                  [(77, 1), (81, 1), (84, 1), (81, 1)], [(79, 1), (83, 1), (86, 1), (83, 1)], [(84, 3), (0, 1)], [(79, 2), (83, 2)]]),
            arp=(0.5, 12))
    # Kieselwiesen: sonnig, F-Dur, 150 BPM
    Fj = (41, [57, 60, 64]); Bbj = (46, [57, 62, 65]); Gm7 = (43, [58, 62, 65]); C7 = (48, [58, 64, 67])
    sk_song("music_stonecart_wiesen", 150, [Fj, Bbj, Gm7, C7, Fj, Bbj, Gm7, C7, Dm, Bbj, Gm7, C7, Fj, Bbj, C7, Fj],
            _mel([[(77, 0.5), (79, 0.5), (81, 1), (84, 1), (81, 1)], [(82, 1.5), (81, 0.5), (79, 2)], [(79, 0.5), (81, 0.5), (82, 1), (79, 1), (77, 1)],
                  [(76, 2), (72, 2)], [(77, 0.5), (79, 0.5), (81, 1), (84, 1), (86, 1)], [(86, 1.5), (84, 0.5), (82, 2)],
                  [(82, 1), (81, 1), (79, 1), (77, 1)], [(79, 3), (0, 1)], [(81, 1), (77, 1), (74, 1), (77, 1)],
                  [(82, 1), (79, 1), (74, 1), (79, 1)], [(79, 1), (82, 1), (86, 1), (84, 1)], [(84, 2), (79, 2)],
                  [(81, 1), (84, 1), (89, 1), (88, 1)], [(86, 1), (84, 1), (82, 1), (81, 1)], [(79, 1), (81, 1), (82, 1), (76, 1)], [(77, 3), (0, 1)]]),
            arp=(0.5, 12), lead="pulse")
    # Rotfels-Schlucht: staubig, e-Moll, 136 BPM, Galopp-Bass, gezupfte Melodie
    sk_song("music_stonecart_schlucht", 136, [Em, Em, (36, [55, 60, 64]), (38, [54, 57, 62]), Em, Em, (36, [55, 60, 64]), E,
                                              Am, Em, (36, [55, 60, 64]), (47, [54, 59, 63]), Am, Em, (47, [54, 59, 63]), Em],
            _mel([[(64, 1), (67, 0.5), (71, 1.5), (69, 1)], [(67, 1), (66, 1), (64, 2)], [(67, 1), (72, 1), (71, 1), (69, 1)],
                  [(66, 3), (0, 1)], [(64, 1), (67, 0.5), (71, 1.5), (76, 1)], [(74, 1), (71, 1), (67, 2)],
                  [(72, 1), (71, 1), (69, 1), (67, 1)], [(68, 3), (0, 1)], [(69, 1.5), (72, 0.5), (76, 2)], [(71, 1), (67, 1), (64, 2)],
                  [(67, 1), (69, 1), (72, 1), (71, 1)], [(71, 2), (66, 2)], [(76, 1.5), (74, 0.5), (72, 1), (69, 1)],
                  [(71, 1), (67, 1), (64, 1), (67, 1)], [(66, 1), (69, 1), (71, 1), (75, 1)], [(76, 3), (0, 1)]]),
            lead="twang", bass="gallop", echo=0.3)
    # Rankenstadt: treibend, a-Moll, 152 BPM, Synth-Bass
    sk_song("music_stonecart_stadt", 152, [Am, Am, F, G, Am, Am, F, E, F, G, Em, Am, F, G, E, E],
            _mel([[(69, 0.5), (72, 0.5), (76, 1), (74, 0.5), (72, 0.5), (71, 1)], [(72, 1), (69, 1), (64, 2)],
                  [(65, 0.5), (69, 0.5), (72, 1), (74, 1), (72, 1)], [(71, 2), (67, 2)], [(69, 0.5), (72, 0.5), (76, 1), (79, 1), (76, 1)],
                  [(77, 1), (76, 1), (74, 1), (72, 1)], [(72, 1), (74, 1), (76, 1), (77, 1)], [(76, 3), (0, 1)],
                  [(77, 1), (76, 0.5), (74, 0.5), (72, 2)], [(74, 1), (72, 0.5), (71, 0.5), (67, 2)], [(71, 1), (72, 1), (74, 1), (76, 1)],
                  [(76, 2), (69, 2)], [(81, 1), (79, 1), (77, 1), (76, 1)], [(74, 1), (76, 1), (77, 1), (79, 1)],
                  [(80, 2), (76, 2)], [(71, 1), (74, 1), (76, 1), (80, 1)]]),
            lead="saw", bass="synth", arp=(0.25, 12), echo=0.2, lead_vol=0.1)
    # Sternenbahn: schwebender Synthesizer, d-Moll, 128 BPM
    sk_song("music_stonecart_sterne", 128, [Dm, Bb, F, (36, [55, 60, 64]), Dm, Bb, F, A, Gm, Dm, Bb, A, Gm, Dm, A, Dm],
            _mel([[(74, 2), (77, 1), (76, 1)], [(74, 2), (70, 2)], [(72, 1.5), (74, 0.5), (77, 2)], [(76, 4)],
                  [(74, 2), (77, 1), (81, 1)], [(82, 2), (81, 1), (77, 1)], [(79, 1), (77, 1), (76, 1), (74, 1)], [(73, 4)],
                  [(74, 1), (79, 1), (82, 2)], [(81, 1), (77, 1), (74, 2)], [(77, 1), (74, 1), (70, 2)], [(73, 2), (76, 2)],
                  [(79, 1), (82, 1), (86, 2)], [(84, 1), (81, 1), (77, 2)], [(76, 1), (79, 1), (81, 1), (85, 1)], [(86, 4)]]),
            lead="pulse", bass="drive", arp=(0.25, 12), echo=0.35, pad_vol=0.04)
    # Glitzerstern: schnell und hell, C-Dur, 172 BPM, 8 Takte
    sk_song("music_stonecart_stern", 172, [C, F, C, G, C, F, G, C],
            _mel([[(72, 0.5), (74, 0.5), (76, 0.5), (79, 0.5), (84, 1), (79, 1)], [(81, 0.5), (79, 0.5), (77, 0.5), (76, 0.5), (77, 2)],
                  [(76, 0.5), (77, 0.5), (79, 0.5), (84, 0.5), (88, 1), (84, 1)], [(86, 0.5), (84, 0.5), (83, 0.5), (81, 0.5), (79, 2)],
                  [(72, 0.5), (74, 0.5), (76, 0.5), (79, 0.5), (84, 1), (88, 1)], [(89, 0.5), (88, 0.5), (86, 0.5), (84, 0.5), (81, 2)],
                  [(83, 0.5), (84, 0.5), (86, 0.5), (88, 0.5), (91, 2)], [(96, 2), (0, 2)]]),
            lead="pulse", drums="fast", arp=(0.25, 12), echo=0.15, lead_vol=0.1)
    # Ergebnis: entspannt, G-Dur, 112 BPM
    sk_song("music_stonecart_ziel", 112, [G, (40, [55, 59, 64]), (36, [55, 60, 64]), D, G, (40, [55, 59, 64]), (36, [55, 60, 64]), D],
            _mel([[(71, 1), (74, 1), (79, 2)], [(78, 1), (76, 1), (74, 2)], [(72, 1), (76, 1), (79, 1), (76, 1)], [(74, 3), (0, 1)],
                  [(71, 1), (74, 1), (79, 1.5), (81, 0.5)], [(83, 1), (81, 1), (79, 2)], [(76, 1), (79, 1), (81, 1), (79, 1)], [(78, 3), (0, 1)]]),
            lead="bell", bass="walk", drums="soft", echo=0.2, lead_vol=0.1)
    # Siegerehrung: Fanfare, B-Dur, 100 BPM
    Bb2 = (46, [58, 62, 65]); Eb2 = (39, [58, 63, 67]); F2 = (41, [57, 60, 65])
    sk_song("music_stonecart_pokal", 100, [Bb2, Eb2, Bb2, F2, Bb2, Eb2, F2, Bb2],
            _mel([[(70, 0.5), (74, 0.5), (77, 2), (74, 1)], [(75, 1), (79, 1), (82, 2)], [(81, 1), (79, 1), (77, 1), (74, 1)],
                  [(77, 3), (0, 1)], [(70, 0.5), (74, 0.5), (77, 2), (82, 1)], [(84, 1.5), (82, 0.5), (79, 2)],
                  [(81, 1), (82, 1), (84, 1), (81, 1)], [(82, 3), (0, 1)]]),
            lead="pulse", bass="walk", drums="drive", arp=(0.5, 12), echo=0.25, lead_vol=0.12)


# --- Goldgestein ------------------------------------------------------------------------------------

ggrng = random.Random(1207)  # eigener Zufall (eigener Name!), damit alle übrigen Klänge bitgleich bleiben


def ggnz(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.0005, hp=0.0):
    """Rauschen mit eigenem Zufall; lp < 1 dumpfer, hp > 0 nimmt Tiefen weg."""
    n = int(dur * RATE)
    out = []
    last = 0.0
    low = 0.0
    for i in range(n):
        t = i / RATE
        last += (ggrng.uniform(-1, 1) - last) * lp
        v = last
        if hp > 0.0:
            low += (v - low) * hp
            v -= low
        env = min(1.0, t / attack) * math.exp(-t / decay)
        out.append(v * env * vol)
    return out


def ggloop_noise(total, lp):
    return periodic_lowpass([ggrng.uniform(-1, 1) for _ in range(total)], lp)


def ggpluck(freq, dur, vol, damp=0.996, bright=0.6):
    """Gezupfte Saite (Karplus-Strong) mit eigenem Zufall."""
    period = max(2, int(RATE / freq))
    buf = [ggrng.uniform(-1, 1) for _ in range(period)]
    out = []
    idx = 0
    last = 0.0
    for i in range(int(dur * RATE)):
        v = buf[idx]
        nxt = buf[(idx + 1) % period]
        buf[idx] = (v + nxt) * 0.5 * damp
        idx = (idx + 1) % period
        last += (v - last) * bright
        out.append(last * vol * min(1.0, i / 40.0))
    return out


def gg_diesel(firing_hz, firings, rough):
    """Vierzylinder-Baumaschinendiesel als nahtlose Schleife: dumpfe Verbrennungsstöße, Nageln, Ansaugen."""
    per = int(round(RATE / firing_hz))
    total = per * firings
    amps = [1.0, 0.92, 1.05, 0.95]
    events = []
    for k in range(firings):
        cyl = k % 4
        n = int(per * 2.4)
        burst = []
        ph = 0.0
        last = 0.0
        for i in range(n):
            t = i / RATE
            env = math.exp(-t / 0.0075)
            ph += 160.0 * (1.0 - 0.3 * min(1.0, t * 50)) / RATE
            last += (ggrng.uniform(-1, 1) - last) * 0.2
            knock = math.exp(-t / 0.0012) * ggrng.uniform(-1, 1) * rough
            burst.append((math.sin(2 * math.pi * ph) * 0.85 + last * 0.5 + knock) * env * amps[cyl])
        events.append((burst, k * per + ggrng.randint(-3, 3)))
    loop = circular(total, events)
    for i in range(total):
        t = i / RATE
        loop[i] += 0.18 * math.sin(2 * math.pi * firing_hz * 0.5 * t) + 0.1 * math.sin(2 * math.pi * firing_hz * t)
    return periodic_lowpass(loop, 0.18)


def gg_sounds():
    # Menü: Konsolen-Klicks mit leichtem Metallklang (wie ein Werkzeugkasten)
    save("gg_menu_move", mix(tone(0.05, 1760, 1500, kind="sine", vol=0.22, decay=0.012),
                             ggnz(0.03, vol=0.12, decay=0.004, lp=0.8, hp=0.3)))
    save("gg_menu_ok", mix(tone(0.07, 988, kind="sine", vol=0.25, decay=0.03),
                           concat(silence(0.05), tone(0.16, 1480, kind="sine", vol=0.22, decay=0.06)),
                           concat(silence(0.05), tone(0.2, 2960, kind="sine", vol=0.05, decay=0.05))))
    save("gg_menu_back", mix(tone(0.09, 880, 620, kind="sine", vol=0.24, decay=0.03),
                             ggnz(0.04, vol=0.1, decay=0.006, lp=0.5)))
    # Diesel (Schleife): Leerlauf ca. 900/min, Tonhöhe folgt der Drehzahl im Spiel
    save("gg_diesel", gg_diesel(30.0, 30, 0.18), peak=0.8)
    # Hydraulik (Schleife): Pumpenpfeifen mit Strömungsrauschen
    total = int(1.0 * RATE)
    hiss = ggloop_noise(total, 0.35)
    loop = []
    for i in range(total):
        t = i / RATE
        w = (math.sin(2 * math.pi * 330 * t) * 0.5 + math.sin(2 * math.pi * 660 * t) * 0.22
             + math.sin(2 * math.pi * 1320 * t) * 0.08) * (0.8 + 0.2 * math.sin(2 * math.pi * 9 * t))
        loop.append(w * 0.6 + hiss[i] * 0.35)
    save("gg_hydraulik", loop, peak=0.7)
    # Kette (Schleife): Kettenglieder klacken über die Rollen, dumpfes Rumpeln
    total = int(1.2 * RATE)
    events = []
    for k in range(16):
        clank = mix(tone(0.05, ggrng.uniform(1700, 2300), kind="triangle", vol=0.18, decay=0.008),
                    ggnz(0.04, vol=0.3, decay=0.006, lp=0.6))
        events.append((clank, k * total / 16 + ggrng.uniform(-200, 200)))
    loop = circular(total, events)
    rumble = ggloop_noise(total, 0.04)
    save("gg_kette", [a + b * 0.9 for a, b in zip(loop, rumble)], peak=0.7)
    # Schaben (Schleife): Kies an Stahl
    total = int(1.0 * RATE)
    events = []
    for k in range(40):
        events.append((ggnz(ggrng.uniform(0.02, 0.06), vol=ggrng.uniform(0.15, 0.35), decay=0.01,
                            lp=ggrng.uniform(0.3, 0.9), hp=0.1), ggrng.uniform(0, total)))
    loop = circular(total, events)
    bed = ggloop_noise(total, 0.12)
    save("gg_schaben", [a + b * 0.4 for a, b in zip(loop, bed)], peak=0.7)
    # Schüttgut fällt: prasselnde Steine, dumpfes Aufschlagen
    pour = []
    events = []
    for k in range(60):
        at = ggrng.uniform(0, 0.8) ** 1.4 * RATE
        events.append((ggnz(ggrng.uniform(0.02, 0.07), vol=ggrng.uniform(0.15, 0.4), decay=0.012, lp=ggrng.uniform(0.2, 0.7)), at))
    n = int(1.1 * RATE)
    pour = [0.0] * n
    for smp, at in events:
        s0 = int(at)
        for i, v in enumerate(smp):
            if s0 + i < n:
                pour[s0 + i] += v
    thud = mix(tone(0.3, 80, 45, kind="sine", vol=0.5, decay=0.08), ggnz(0.25, vol=0.3, decay=0.06, lp=0.08))
    save("gg_schuett", mix(pour, thud), peak=0.8)
    # Waschanlage (Schleife): Rüttelsieb, rauschendes Wasser, Motorbrummen
    total = int(2.0 * RATE)
    water = ggloop_noise(total, 0.5)
    rush = ggloop_noise(total, 0.06)
    events = []
    for k in range(int(2.0 * 25)):
        events.append((ggnz(0.03, vol=0.25, decay=0.006, lp=0.5), k * total / 50))
    shake = circular(total, events)
    loop = []
    for i in range(total):
        t = i / RATE
        hum = math.sin(2 * math.pi * 50 * t) * 0.18 + math.sin(2 * math.pi * 100 * t) * 0.08
        loop.append(water[i] * 0.35 + rush[i] * 0.9 + shake[i] + hum)
    save("gg_anlage", loop, peak=0.7)
    # Rückfahrwarner, Hupe
    save("gg_piep", tone(0.28, 1180, kind="square", duty=0.5, vol=0.2, attack=0.004, decay=None), peak=0.6)
    horn = mix(tone(0.7, 311, kind="saw", vol=0.3, attack=0.02, decay=2.0), tone(0.7, 392, kind="saw", vol=0.25, attack=0.02, decay=2.0))
    save("gg_hupe", lowpass([v * (1.0 if i < int(0.6 * RATE) else max(0.0, 1.0 - (i - 0.6 * RATE) / (0.1 * RATE))) for i, v in enumerate(horn)], 0.35))
    # Kasse: Glocke und Schublade
    save("gg_kasse", mix(tone(0.6, 2093, kind="sine", vol=0.3, decay=0.25), tone(0.6, 4186, kind="sine", vol=0.08, decay=0.15),
                         concat(silence(0.12), ggnz(0.18, vol=0.4, decay=0.05, lp=0.3)),
                         concat(silence(0.12), tone(0.15, 140, 90, kind="triangle", vol=0.4, decay=0.05))))
    # Kauf: zwei aufsteigende Töne, Werkstatt-Klang
    save("gg_kauf", concat(tone(0.1, 659, kind="triangle", vol=0.28, decay=0.05), tone(0.24, 988, kind="triangle", vol=0.3, decay=0.1)))
    # Alarm: Wechselton
    alarm = []
    for k in range(4):
        alarm.extend(tone(0.16, 880 if k % 2 == 0 else 660, kind="square", duty=0.3, vol=0.18, attack=0.005, decay=None))
    save("gg_alarm", lowpass(alarm, 0.4), peak=0.6)
    # Stoß, Fels
    save("gg_stoss", mix(tone(0.3, 110, 50, kind="sine", vol=0.6, decay=0.07), ggnz(0.2, vol=0.5, decay=0.04, lp=0.15)))
    save("gg_fels", mix(tone(0.25, 1240, 1180, kind="triangle", vol=0.25, decay=0.05), tone(0.3, 2650, kind="sine", vol=0.1, decay=0.04),
                        ggnz(0.08, vol=0.4, decay=0.01, lp=0.7)))
    # Gold in den Tresor: funkelndes Arpeggio
    save("gg_gold", mix(*[concat(silence(0.07 * k), tone(0.5, midi(n), kind="sine", vol=0.18, decay=0.18))
                          for k, n in enumerate([76, 79, 84, 88, 91])]))


def gg_song(name, bpm, chords, mel, bars, lead_vol=0.09, shuffle=0.0, harmonica=True):
    """Schleife im Stil einer Folk-/Country-Ballade: Wechselbass, gezupfte Gitarre, Shaker, Melodie (Mundharmonika
    aus Rechteck + Tiefpass mit Vibrato, oder Dreieck)."""
    beat = 60 / bpm
    total = int(bars * 4 * beat * RATE)
    events = []
    for b in range(bars):
        root, ch = chords[b % len(chords)]
        at = b * 4 * beat
        events.append((ggpluck(midi(root), 1.6, 0.3, 0.997, 0.5), at * RATE))
        events.append((ggpluck(midi(root + 7 - 12 if root + 7 > 45 else root + 7), 1.4, 0.24, 0.997, 0.5), (at + 2 * beat) * RATE))
        for k in range(8):
            sw = shuffle * beat / 2 if k % 2 == 1 else 0.0
            idx = [0, 2, 1, 3, 0, 2, 1, 3][k]
            events.append((ggpluck(midi(ch[idx]), 1.1, 0.13 if k % 2 == 0 else 0.1, 0.995, 0.7), (at + k * beat / 2 + sw) * RATE))
            events.append((ggnz(0.05, vol=0.045 if k % 2 == 0 else 0.03, decay=0.012, lp=0.9, hp=0.3), (at + k * beat / 2 + sw) * RATE))
    for pos, note, dur in mel:
        if note == 0:
            continue
        if harmonica:
            t = tone(dur * beat * 0.97, midi(note), kind="square", duty=0.35, vol=lead_vol, attack=0.03, decay=0.9,
                     vibrato=0.008, vib_rate=5.5)
            t = lowpass(t, 0.18)
        else:
            t = tone(dur * beat * 0.97, midi(note), kind="triangle", vol=lead_vol * 1.2, attack=0.02, decay=0.7,
                     vibrato=0.005, vib_rate=5.0)
        events.append((t, pos * beat * RATE))
    save(name, circular(total, events), peak=0.6)


def _ggmel(bars):
    """Takte als Listen von (Note, Schläge) → (Position in Schlägen, Note, Dauer)."""
    out = []
    pos = 0.0
    for bar in bars:
        p = pos
        for note, d in bar:
            out.append((p, note, d))
            p += d
        pos += 4.0
    return out


def gg_music():
    G = (43, [55, 59, 62, 67]); C = (36, [48, 55, 60, 64]); D = (38, [50, 54, 57, 62]); Em = (40, [52, 55, 59, 64])
    A = (45, [57, 61, 64, 69]); Bm = (47, [59, 62, 66, 71]); Am = (45, [57, 60, 64, 69])
    # Titel: Goldgräber-Thema in G-Dur, 96 BPM, Mundharmonika
    gg_song("music_goldgestein_titel", 96, [G, G, C, G, Em, C, D, D, G, G, C, G, C, D, G, G],
            _ggmel([[(67, 1), (71, 1), (74, 2)], [(72, 1), (71, 1), (67, 2)], [(69, 1), (72, 1), (76, 1.5), (74, 0.5)],
                    [(71, 3), (0, 1)], [(67, 1), (71, 1), (76, 2)], [(74, 1), (72, 1), (69, 2)], [(66, 1), (69, 1), (72, 1), (69, 1)],
                    [(74, 3), (0, 1)], [(79, 1.5), (78, 0.5), (76, 1), (74, 1)], [(71, 2), (67, 2)], [(72, 1), (74, 1), (76, 1), (72, 1)],
                    [(71, 3), (0, 1)], [(69, 1), (72, 1), (76, 1), (74, 1)], [(72, 1), (69, 1), (66, 2)], [(67, 4)], [(0, 4)]]),
            16, lead_vol=0.1, shuffle=0.15)
    # Arbeit: ruhige Schleife in D-Dur, 84 BPM, Gitarre und leise Melodie (Dreieck) – unaufdringlich für lange Schichten
    gg_song("music_goldgestein", 84, [D, D, G, D, Bm, G, A, A, D, Bm, G, D, Em, A, D, D, G, G, D, D, Em, G, A, A],
            _ggmel([[(0, 4)], [(0, 4)], [(0, 4)], [(0, 4)], [(66, 1), (69, 1), (74, 2)], [(71, 1), (67, 1), (71, 2)],
                    [(69, 1), (73, 1), (76, 2)], [(73, 3), (0, 1)], [(74, 1.5), (76, 0.5), (78, 2)], [(74, 1), (71, 1), (66, 2)],
                    [(67, 1), (71, 1), (74, 1), (71, 1)], [(69, 3), (0, 1)], [(67, 1), (71, 1), (76, 2)], [(73, 1), (69, 1), (64, 2)],
                    [(66, 4)], [(0, 4)], [(0, 4)], [(0, 4)], [(69, 1), (74, 1), (78, 2)], [(76, 1), (74, 1), (69, 2)],
                    [(71, 1), (74, 1), (79, 1), (76, 1)], [(74, 1), (71, 1), (67, 2)], [(69, 1), (73, 1), (76, 1), (73, 1)], [(69, 4)]]),
            24, lead_vol=0.075, shuffle=0.1, harmonica=False)


sgrng = random.Random(4711)  # eigener Zufall (eigener Name!), damit alle übrigen Klänge bitgleich bleiben


def sgnz(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.0005, lp2=None):
    """Rauschen mit eigenem Zufall; lp < 1 macht es dumpfer, lp2 filtert ein zweites Mal."""
    n = int(dur * RATE)
    out = []
    a = b = 0.0
    for i in range(n):
        t = i / RATE
        a += (sgrng.uniform(-1, 1) - a) * lp
        b += (a - b) * (lp2 if lp2 else 1.0)
        out.append(b * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def sgbell(freq, dur, vol, decay=0.6):
    """Glocke mit leicht unharmonischen Obertönen (wie ein angeschlagener Stein)."""
    return mix(tone(dur, freq, kind="sine", vol=vol, attack=0.002, decay=decay),
               tone(dur, freq * 2.76, kind="sine", vol=vol * 0.22, attack=0.002, decay=decay * 0.35),
               tone(dur, freq * 5.4, kind="sine", vol=vol * 0.08, attack=0.001, decay=decay * 0.15))


def sgrumble(dur, vol, rise=0.1, fall=0.8, lp=0.02):
    """Tiefes Grollen: stark gefiltertes Rauschen mit Hüllkurve."""
    n = int(dur * RATE)
    out = []
    a = b = 0.0
    for i in range(n):
        t = i / RATE
        a += (sgrng.uniform(-1, 1) - a) * lp
        b += (a - b) * lp
        env = min(1.0, t / rise) * math.exp(-max(0.0, t - rise) / fall)
        out.append(b * env * vol * 9.0)
    return out


def sgpluck(freq, dur, vol):
    """Gezupfte Saite (Harfe): Dreieck mit schnellem Abklingen und weichem Oberton."""
    return mix(tone(dur, freq, kind="triangle", vol=vol, attack=0.002, decay=dur * 0.3),
               tone(dur, freq * 2.0, kind="sine", vol=vol * 0.25, attack=0.002, decay=dur * 0.12))


def sg_sounds():
    # Menüs: Kieselklicken mit hellem Glöckchen
    save("sg_menu_move", mix(tone(0.06, 980, kind="sine", vol=0.22, decay=0.015), sgnz(0.03, vol=0.08, decay=0.006, lp=0.6)))
    save("sg_menu_accept", mix(sgbell(midi(81), 0.5, 0.16, 0.18), concat(silence(0.06), sgbell(midi(88), 0.5, 0.14, 0.2))))
    save("sg_menu_back", mix(sgbell(midi(81), 0.4, 0.14, 0.12), concat(silence(0.05), sgbell(midi(74), 0.4, 0.13, 0.15))))
    save("sg_error", concat(tone(0.09, 196, kind="square", duty=0.4, vol=0.09, decay=0.05), silence(0.03),
                            tone(0.13, 165, kind="square", duty=0.4, vol=0.09, decay=0.06)))
    # Gelände malen: weiches Erdrieseln
    save("sg_paint", mix(sgnz(0.22, vol=0.25, decay=0.08, lp=0.18, attack=0.02), tone(0.2, 110, 80, kind="sine", vol=0.1, decay=0.08)))
    # Volk setzen: tiefer Schöpfungs-Gong
    save("sg_place", mix(tone(2.2, 55, kind="sine", vol=0.42, attack=0.01, decay=0.9), sgbell(midi(57), 2.2, 0.2, 0.9),
                         sgbell(midi(64), 2.2, 0.12, 0.8), sgrumble(1.2, 0.2, 0.05, 0.4)), peak=0.85)
    save("sg_city", mix(*[concat(silence(k * 0.09), sgbell(midi(n), 0.8, 0.12, 0.3)) for k, n in enumerate((76, 81, 84))]))
    save("sg_tech", mix(*[concat(silence(k * 0.08), sgbell(midi(n), 1.0, 0.12, 0.35)) for k, n in enumerate((69, 74, 78, 81, 86))]))
    # Krieg: Kriegshorn und Trommeln
    horn = mix(tone(1.3, 98, 104, kind="square", duty=0.3, vol=0.12, attack=0.12, decay=0.9, vibrato=0.01, vib_rate=5.0),
               tone(1.3, 147, 156, kind="square", duty=0.3, vol=0.06, attack=0.14, decay=0.8, vibrato=0.01, vib_rate=5.2))
    drums = mix(*[concat(silence(0.15 + k * 0.28), tone(0.3, 70, 45, kind="sine", vol=0.4, decay=0.12),
                         ) for k in range(4)])
    save("sg_war", mix(lowpass(horn, 0.25), drums), peak=0.85)
    save("sg_peace", mix(*[tone(2.0, midi(n), kind="sine", vol=0.1, attack=0.15, decay=0.9) for n in (62, 66, 69, 74)],
                         concat(silence(0.3), sgbell(midi(86), 1.4, 0.1, 0.5))))
    fan = [concat(silence(k * 0.1), lowpass(tone(0.22, midi(n), kind="square", duty=0.35, vol=0.12, attack=0.01, decay=0.15), 0.3))
           for k, n in enumerate((62, 66, 69, 74))]
    save("sg_capture", mix(*fan, concat(silence(0.42), tone(0.6, midi(74), kind="sine", vol=0.15, decay=0.3))))
    save("sg_fall", mix(tone(2.0, 220, 70, kind="sine", vol=0.25, attack=0.02, decay=0.8, curve=0.7), sgrumble(1.8, 0.25, 0.1, 0.7)))
    # Kampf
    save("sg_boom", mix(tone(0.5, 90, 40, kind="sine", vol=0.5, decay=0.15), sgnz(0.6, vol=0.5, decay=0.14, lp=0.25, lp2=0.5)), peak=0.8)
    save("sg_shot_0", mix(sgnz(0.08, vol=0.4, decay=0.018, lp=0.7), tone(0.05, 500, 200, kind="square", duty=0.3, vol=0.06, decay=0.015)))
    save("sg_shot_1", mix(tone(0.3, 110, 50, kind="sine", vol=0.45, decay=0.09), sgnz(0.35, vol=0.35, decay=0.07, lp=0.3)))
    save("sg_shot_2", mix(sgnz(0.4, vol=0.3, decay=0.14, lp=0.12, attack=0.04), tone(0.35, 300, 900, kind="sine", vol=0.05, decay=0.15)))
    save("sg_shot_3", mix(sgnz(0.18, vol=0.3, decay=0.05, lp=0.35, attack=0.01), tone(0.15, 140, 90, kind="sine", vol=0.25, decay=0.05)))
    save("sg_unload", concat(tone(0.12, 160, 90, kind="sine", vol=0.3, decay=0.05), sgnz(0.25, vol=0.2, decay=0.08, lp=0.4)))
    # Götterwerkzeuge
    crack = sgnz(0.25, vol=0.7, decay=0.05, lp=0.9)
    save("sg_thunder", mix(crack, sgrumble(2.4, 0.5, 0.08, 0.9)), peak=0.85)
    save("sg_quake", mix(sgrumble(3.0, 0.7, 0.4, 1.0, lp=0.012), tone(2.8, 38, 30, kind="sine", vol=0.25, attack=0.3, decay=1.2)), peak=0.85)
    save("sg_meteor_fall", mix(sgnz(1.3, vol=0.35, decay=4.0, lp=0.06, attack=1.1), tone(1.3, 1400, 300, kind="sine", vol=0.06, attack=0.6, decay=2.0, curve=0.6)))
    save("sg_meteor_hit", mix(tone(1.4, 60, 28, kind="sine", vol=0.6, decay=0.5), sgnz(1.8, vol=0.6, decay=0.35, lp=0.2, lp2=0.4),
                              sgrumble(2.6, 0.5, 0.1, 1.0)), peak=0.9)
    shimmer = [concat(silence(k * 0.07), sgbell(midi(n), 1.2, 0.09, 0.45)) for k, n in enumerate((74, 78, 81, 86, 90, 93, 98))]
    save("sg_bless", mix(*shimmer, tone(2.0, midi(62), kind="sine", vol=0.12, attack=0.3, decay=0.9)))
    save("sg_curse", mix(tone(2.2, 73, kind="square", duty=0.2, vol=0.06, attack=0.3, decay=0.9, vibrato=0.03, vib_rate=3.0),
                         tone(2.2, 77.8, kind="sine", vol=0.18, attack=0.3, decay=0.9, vibrato=0.02, vib_rate=2.2),
                         sgnz(1.6, vol=0.12, decay=0.6, lp=0.05, attack=0.4)))


def sg_music():
    """Ruhige, weite Schleife für das Zusehen (72 BPM, 24 Takte, 80 s), nahtlos: Ausklänge werden an den Anfang
    gefaltet. D-Dorisch: Dm – C – Bb – C, dann F – C – Gm – A(sus); Streicherflächen, gezupfte Harfe in Achteln,
    tiefer Grundton, weiche Pauke alle zwei Takte, ab Takt 9 eine Flötenmelodie mit Vibrato und Echo."""
    bpm = 72
    beat = 60.0 / bpm
    bars = 24
    total = int(bars * 4 * beat * RATE)
    track = [0.0] * total

    def put(sound, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(sound):
            track[(s0 + i) % total] += v * vol

    prog_a = [(38, [50, 53, 57, 62]), (36, [48, 52, 55, 60]), (34, [50, 53, 58, 62]), (36, [48, 52, 55, 64])]
    prog_b = [(41, [53, 57, 60, 65]), (36, [52, 55, 60, 64]), (43, [50, 55, 58, 62]), (33, [52, 57, 61, 64])]
    chords = prog_a * 2 + prog_b + prog_a + prog_b + prog_a
    bar_len = 4 * beat
    eighth = beat / 2.0
    arp = [0, 1, 2, 3, 2, 1, 2, 1]
    for b, (root, ch) in enumerate(chords):
        at = b * bar_len
        for k, n in enumerate(ch[:3]):
            put(mpad(bar_len + 2.0, midi(n), 0.03, att=1.0, rel=1.6, wob_rate=0.1 + k * 0.04), at)
        put(tone(bar_len * 0.98, midi(root - 12), kind="sine", vol=0.2, attack=0.08, decay=2.2), at)
        if b % 2 == 0:
            put(mix(tone(0.9, 62, 52, kind="sine", vol=0.22, decay=0.3), sgnz(0.4, vol=0.04, decay=0.1, lp=0.08)), at)
        for k in range(8):
            note = ch[arp[k]] + 12
            put(sgpluck(midi(note), 0.9, 0.05 if k % 4 == 0 else 0.035), at + k * eighth)
    # Flötenmelodie in den Takten 9–24 (Position in Vierteln ab Takt 9, Ton, Länge in Vierteln)
    mel = [(0, 74, 3), (3, 76, 1), (4, 77, 2), (6, 76, 2), (8, 74, 4), (12, 72, 2), (14, 69, 2),
           (16, 70, 3), (19, 72, 1), (20, 74, 4), (24, 72, 2), (26, 70, 2), (28, 69, 4),
           (32, 77, 3), (35, 79, 1), (36, 81, 4), (40, 79, 2), (42, 77, 2), (44, 76, 4),
           (48, 77, 2), (50, 76, 2), (52, 74, 2), (54, 72, 2), (56, 73, 4), (60, 74, 4)]
    for pos, n, d in mel:
        note = tone(d * beat * 0.97, midi(n), kind="sine", vol=0.07, attack=0.08, decay=d * beat * 0.8,
                    vibrato=0.005, vib_rate=5.0)
        breath = sgnz(d * beat * 0.5, vol=0.006, decay=d * beat * 0.4, lp=0.5, attack=0.05)
        put(mix(note, breath), (32 + pos) * beat)
        put(note, (32 + pos) * beat + beat * 0.75, 0.28)
    save("music_steingott", track, peak=0.55)


# --- Schlidderstein ---------------------------------------------------------------------------------

slrng = random.Random(8686)  # eigener Zufall (eigener Name!), damit alle übrigen Klänge bitgleich bleiben

SL_REF_LOW = 2000.0    # Drehzahlen der Motorschleifen, siehe sl_audio.gd
SL_REF_HIGH = 5000.0


def slnz(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.0005, hp=0.0):
    """Rauschen mit eigenem Zufall (Schlidderstein); hp > 0 macht es zischender."""
    n = int(dur * RATE)
    out = []
    last = prev = 0.0
    for i in range(n):
        t = i / RATE
        last += (slrng.uniform(-1, 1) - last) * lp
        v = last - prev * hp
        prev = last
        out.append(v * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def slbell(freq, dur, vol, decay=0.4):
    return mix(tone(dur, freq, kind="sine", vol=vol, attack=0.002, decay=decay),
               tone(dur, freq * 2.01, kind="sine", vol=vol * 0.35, attack=0.002, decay=decay * 0.5),
               tone(dur, freq * 3.02, kind="sine", vol=vol * 0.14, attack=0.002, decay=decay * 0.3))


def slstab(notes, dur, vol, decay=0.18):
    """Kurzer, heller Synth-Akkord im Stil der 2000er."""
    parts = []
    for n in notes:
        for det in (0.994, 1.0, 1.007):
            parts.append(tone(dur, midi(n) * det, kind="saw", vol=vol / len(notes) * 0.5, attack=0.003, decay=decay))
    return mix(*parts)


def slloop_noise(dur, lp, vol, hp=0.0, mod=0.0, mod_hz=0.0):
    """Nahtloses gefiltertes Rauschen (zwei Durchläufe über dasselbe Rauschen, damit das Filter einschwingt)."""
    n = int(dur * RATE)
    raw = [slrng.uniform(-1, 1) for _ in range(n)]
    out = [0.0] * n
    y = prev = 0.0
    cyc = round(mod_hz * dur)
    for rnd in range(2):
        for i in range(n):
            y += (raw[i] - y) * lp
            v = y - prev * hp
            prev = y
            if rnd == 1:
                out[i] = v * vol * (1.0 + mod * math.sin(2 * math.pi * cyc * i / n))
    return out


def sl_engine(rpm, pulses, res, bright, noise=0.3, sub=0.0, knock=0.0, cycles=None):
    """Motor als nahtlose Schleife. pulses = Zündungen je Arbeitsspiel (Zeitanteil 0–1, Stärke), res = zwei
    Resonanzen des Auspuffs in Hz, bright 0–1, sub = Anteil des tiefen Grundtons."""
    cyc = 120.0 / rpm * RATE
    cycles = cycles or max(4, round(0.75 * RATE / cyc))
    total = int(round(cyc * cycles))
    per = cyc / len(pulses)
    events = []
    for c in range(cycles):
        wob = 1.0 + 0.05 * math.sin(2 * math.pi * c * 3 / cycles) + slrng.uniform(-0.04, 0.04)
        for at, amp in pulses:
            n = int(per * 2.6)
            burst = []
            last = 0.0
            tau = 0.0042 + 0.0035 * (1.0 - bright)
            for i in range(n):
                t = i / RATE
                last += (slrng.uniform(-1, 1) - last) * (0.2 + 0.5 * bright)
                env = math.exp(-t / tau) * min(1.0, t / 0.0004)
                v = math.sin(2 * math.pi * res[0] * t) * 0.8 + math.sin(2 * math.pi * res[1] * t) * (0.25 + 0.4 * bright) + last * noise
                if knock:
                    v += math.sin(2 * math.pi * 1750 * t) * knock * math.exp(-t / 0.0016)
                burst.append(v * env * amp * wob)
            events.append((burst, int((c + at) * cyc)))
    loop = circular(total, events)
    if sub:
        k = len(pulses) * cycles
        for i in range(total):
            ph = 2 * math.pi * i / total
            loop[i] += math.sin(ph * k) * sub + math.sin(ph * k / 2 if k % 2 == 0 else ph * k) * sub * 0.6
    return periodic_lowpass(loop, 0.28 + 0.5 * bright)


def sl_squeal(dur, tones, breath, rough):
    """Reifenquietschen: mehrere eng benachbarte Töne, die sich reiben, dazu gefiltertes Rauschen (nahtlos)."""
    n = int(dur * RATE)
    out = slloop_noise(dur, 0.42, breath, hp=0.75)
    for f, v, lfo in tones:
        k = round(f * dur)
        l = max(1, round(lfo * dur))
        l2 = max(1, round(lfo * 2.7 * dur))
        for i in range(n):
            u = 2 * math.pi * i / n
            ph = k * u + rough * math.sin(l * u) + rough * 0.5 * math.sin(l2 * u + 1.0)
            out[i] += (math.sin(ph) + 0.3 * math.sin(2 * ph) + 0.12 * math.sin(3 * ph)) * v * (0.7 + 0.3 * math.sin(l2 * u))
    return out


def sl_sounds():
    even = lambda n, var=0.0: [(k / n, 1.0 + var * math.sin(k * 2.4 + 0.6)) for k in range(n)]
    v8 = [(0.0, 1.15), (0.118, 0.8), (0.25, 1.0), (0.385, 0.72), (0.5, 1.2), (0.632, 0.85), (0.75, 0.7), (0.878, 1.0)]
    engines = {
        "r4": dict(pulses=even(4, 0.12), res=(210, 620), bright=0.45, noise=0.35),
        "t4": dict(pulses=even(4, 0.08), res=(165, 480), bright=0.38, noise=0.5, sub=0.12),
        "di": dict(pulses=even(4, 0.25), res=(120, 340), bright=0.25, noise=0.5, sub=0.15, knock=0.8),
        "i3": dict(pulses=even(3, 0.15), res=(260, 760), bright=0.55, noise=0.35),
        "wk": dict(pulses=even(4, 0.45), res=(290, 910), bright=0.75, noise=0.6),
        "r6": dict(pulses=even(6, 0.06), res=(230, 700), bright=0.5, noise=0.25, sub=0.1),
        "v8": dict(pulses=v8, res=(105, 310), bright=0.32, noise=0.45, sub=0.22),
        "t6": dict(pulses=even(6, 0.1), res=(180, 540), bright=0.45, noise=0.5, sub=0.18),
    }
    for name, e in engines.items():
        save(f"sl_motor_{name}_tief", sl_engine(SL_REF_LOW, **e), peak=0.7)
        hi = dict(e)
        hi["bright"] = min(0.9, e["bright"] + 0.18)
        hi["res"] = (e["res"][0] * 1.35, e["res"][1] * 1.3)
        save(f"sl_motor_{name}_hoch", sl_engine(SL_REF_HIGH, **hi), peak=0.7)
    # Schleifen
    save("sl_reifen_a", sl_squeal(1.6, [(742, 0.2, 5), (806, 0.16, 7), (1130, 0.07, 9)], 0.22, 1.5), peak=0.6)
    save("sl_reifen_b", sl_squeal(1.3, [(980, 0.2, 6), (1045, 0.15, 8), (1490, 0.05, 11)], 0.16, 1.2), peak=0.55)
    grit = slloop_noise(1.4, 0.3, 0.5, hp=0.5, mod=0.25, mod_hz=9)
    for _ in range(170):
        at = slrng.randrange(len(grit))
        for i, v in enumerate(slnz(0.012, vol=slrng.uniform(0.3, 1.0), decay=0.003, lp=0.8, hp=0.6)):
            grit[(at + i) % len(grit)] += v
    save("sl_schotter", grit, peak=0.6)
    save("sl_wind", slloop_noise(2.4, 0.06, 1.0, mod=0.25, mod_hz=1.2), peak=0.5)
    n = int(1.0 * RATE)
    save("sl_turbo", [math.sin(2 * math.pi * 2900 * i / RATE + 0.6 * math.sin(2 * math.pi * 6 * i / RATE)) * 0.3 + a
                      for i, a in zip(range(n), slloop_noise(1.0, 0.7, 0.16, hp=0.9))], peak=0.4)
    save("sl_schleifen", [a * (0.7 + 0.3 * math.sin(2 * math.pi * 23 * i / RATE)) + math.sin(2 * math.pi * 1310 * i / RATE + 2 * math.sin(2 * math.pi * 17 * i / RATE)) * 0.08
                          for i, a in enumerate(slloop_noise(1.0, 0.5, 0.5, hp=0.7))], peak=0.55)
    # Antrieb
    save("sl_abblasen", mix(slnz(0.5, vol=0.5, decay=0.12, lp=0.75, attack=0.01, hp=0.9), concat([0.0] * int(0.05 * RATE), slnz(0.3, vol=0.25, decay=0.05, lp=0.6, hp=0.8)),
                            tone(0.35, 2600, 1300, kind="sine", vol=0.07, decay=0.12)), peak=0.5)
    pop = lambda v: mix(slnz(0.12, vol=v, decay=0.018, lp=0.5), tone(0.12, 190, 70, kind="sine", vol=v, decay=0.03))
    save("sl_knall", mix(pop(0.7), concat([0.0] * int(0.075 * RATE), pop(0.45)), concat([0.0] * int(0.13 * RATE), pop(0.3))), peak=0.65)
    save("sl_begrenzer", mix(slnz(0.05, vol=0.4, decay=0.012, lp=0.6), tone(0.05, 320, 180, kind="saw", vol=0.3, decay=0.02)), peak=0.5)
    save("sl_schalten", mix(slnz(0.03, vol=0.5, decay=0.005, lp=0.7), tone(0.08, 420, 260, kind="triangle", vol=0.3, decay=0.02),
                            concat([0.0] * int(0.05 * RATE), mix(slnz(0.04, vol=0.6, decay=0.008, lp=0.55), tone(0.06, 210, 130, kind="sine", vol=0.4, decay=0.02)))), peak=0.55)
    crank = []
    for k in range(6):
        crank = concat(crank, mix(tone(0.13, 95 + k * 3, 130 + k * 3, kind="saw", vol=0.25, attack=0.01, decay=0.09), slnz(0.13, vol=0.2, decay=0.06, lp=0.3)))
    save("sl_anlasser", crank, peak=0.5)
    save("sl_abwuergen", concat(*[mix(tone(0.09 + k * 0.03, 85 - k * 14, 50 - k * 7, kind="saw", vol=0.35 - k * 0.07, decay=0.07), slnz(0.09, vol=0.25, decay=0.03, lp=0.2)) for k in range(4)]), peak=0.55)
    save("sl_handbremse", concat(*[mix(slnz(0.026, vol=0.4 + k * 0.06, decay=0.004, lp=0.8, hp=0.5), tone(0.026, 900 + k * 90, 700, kind="triangle", vol=0.2, decay=0.006)) for k in range(5)]), peak=0.45)
    # Aufprall
    save("sl_aufprall_leicht", mix(slnz(0.18, vol=0.5, decay=0.035, lp=0.25), tone(0.18, 160, 70, kind="sine", vol=0.6, decay=0.05)), peak=0.6)
    save("sl_aufprall_schwer", mix(slnz(0.6, vol=0.8, decay=0.09, lp=0.35), tone(0.5, 120, 38, kind="sine", vol=0.9, decay=0.13),
                                   slbell(311, 0.4, 0.12, 0.08), slbell(523, 0.35, 0.08, 0.06), concat([0.0] * int(0.12 * RATE), slnz(0.4, vol=0.2, decay=0.12, lp=0.8, hp=0.7))), peak=0.8)
    save("sl_planke", mix(slbell(440, 0.6, 0.25, 0.16), slbell(617, 0.5, 0.2, 0.12), slbell(1180, 0.3, 0.1, 0.06), slnz(0.1, vol=0.3, decay=0.02, lp=0.7)), peak=0.55)
    save("sl_wasser", mix(slnz(1.1, vol=0.6, decay=0.28, lp=0.35, attack=0.02), tone(0.5, 240, 60, kind="sine", vol=0.4, decay=0.15), slnz(0.8, vol=0.25, decay=0.3, lp=0.85, hp=0.7, attack=0.08)), peak=0.65)
    # Wertung
    save("sl_drift", mix(slnz(0.22, vol=0.3, decay=0.08, lp=0.5, attack=0.03, hp=0.4), slstab([69, 76], 0.2, 0.25, 0.08)), peak=0.4)
    save("sl_wechsel", concat(slstab([69, 73, 76], 0.08, 0.35, 0.06), slstab([74, 78, 81], 0.3, 0.4, 0.12)), peak=0.5)
    save("sl_stufe", mix(slbell(midi(81), 0.35, 0.3, 0.12), tone(0.2, midi(69), midi(81), kind="square", duty=0.25, vol=0.1, decay=0.07)), peak=0.45)
    cash = [0.0] * int(0.05 * RATE)
    save("sl_gut", mix(concat(*[slbell(midi(n), 0.07, 0.3, 0.1) for n in (74, 78, 81)], slbell(midi(86), 0.8, 0.4, 0.3)),
                       concat(cash, slstab([62, 69, 74, 78], 0.7, 0.35, 0.3))), peak=0.6)
    save("sl_verloren", concat(slstab([57, 60, 63], 0.16, 0.4, 0.1), slstab([55, 58, 61], 0.16, 0.4, 0.1), mix(slstab([50, 53, 56], 0.6, 0.45, 0.25), tone(0.6, 98, 60, kind="sine", vol=0.3, decay=0.2))), peak=0.55)
    # Aufgaben
    save("sl_start", concat(*[mix(tone(0.09, midi(n), kind="square", duty=0.25, vol=0.2, decay=0.05), slbell(midi(n), 0.09, 0.2, 0.08)) for n in (69, 69)], slstab([69, 76, 81], 0.5, 0.4, 0.2)), peak=0.55)
    save("sl_tor", mix(slbell(midi(83), 0.4, 0.35, 0.14), slbell(midi(88), 0.4, 0.2, 0.16), slnz(0.08, vol=0.15, decay=0.03, lp=0.8, hp=0.8)), peak=0.5)
    save("sl_tor_fehl", concat(tone(0.1, 220, 190, kind="square", duty=0.3, vol=0.2, decay=0.07), tone(0.22, 165, 130, kind="square", duty=0.3, vol=0.2, decay=0.1)), peak=0.4)
    save("sl_abbruch", concat(slstab([64, 67], 0.12, 0.3, 0.08), slstab([60, 63], 0.35, 0.3, 0.15)), peak=0.45)
    save("sl_medaille_1", concat(slstab([60, 64, 67], 0.14, 0.4, 0.1), slstab([64, 67, 72], 0.6, 0.45, 0.25)), peak=0.55)
    save("sl_medaille_2", concat(slstab([60, 64, 67], 0.12, 0.4, 0.1), slstab([62, 67, 71], 0.12, 0.4, 0.1), mix(slstab([64, 72, 76], 0.8, 0.45, 0.3), slbell(midi(88), 0.8, 0.2, 0.3))), peak=0.6)
    save("sl_medaille_3", concat(slstab([60, 64, 67], 0.12, 0.4, 0.1), slstab([60, 64, 67], 0.06, 0.4, 0.05), slstab([65, 69, 72], 0.14, 0.4, 0.1), slstab([67, 71, 74], 0.14, 0.4, 0.1),
                                 mix(slstab([72, 76, 79, 84], 1.3, 0.55, 0.5), *[concat([0.0] * int(k * 0.07 * RATE), slbell(midi(84 + d), 0.8, 0.14, 0.3)) for k, d in enumerate((0, 4, 7, 12, 16))])), peak=0.65)
    save("sl_stein", mix(*[concat([0.0] * int(k * 0.06 * RATE), slbell(midi(n), 0.7, 0.24, 0.25)) for k, n in enumerate((76, 80, 83, 88, 92))]), peak=0.5)
    save("sl_neu", mix(concat(slstab([62, 66, 69], 0.1, 0.4, 0.08), slstab([62, 66, 69], 0.1, 0.4, 0.08), slstab([67, 71, 74], 0.7, 0.5, 0.3)),
                       concat([0.0] * int(0.2 * RATE), slbell(midi(91), 0.8, 0.2, 0.3))), peak=0.6)
    # Menüs: Schraubenschlüssel-Klicks mit Synth-Tupfer
    save("sl_menu_move", mix(slnz(0.02, vol=0.3, decay=0.004, lp=0.8, hp=0.5), tone(0.05, 1240, 1180, kind="triangle", vol=0.2, decay=0.014)), peak=0.35)
    save("sl_menu_ok", mix(slnz(0.03, vol=0.3, decay=0.005, lp=0.7), concat(tone(0.05, midi(76), kind="square", duty=0.25, vol=0.14, decay=0.04), slstab([76, 83], 0.16, 0.3, 0.07))), peak=0.45)
    save("sl_menu_back", mix(slnz(0.03, vol=0.3, decay=0.005, lp=0.5), concat(tone(0.05, midi(71), kind="square", duty=0.25, vol=0.14, decay=0.04), tone(0.1, midi(64), kind="square", duty=0.25, vol=0.14, decay=0.05))), peak=0.4)


def sl_kick(vol=0.5):
    return mix(tone(0.17, 170, 46, kind="sine", vol=vol, attack=0.001, decay=0.07, curve=0.35), slnz(0.012, vol=vol * 0.4, decay=0.003, lp=0.7))


def sl_snare(vol=0.3):
    return mix(slnz(0.17, vol=vol, decay=0.05, lp=0.7, hp=0.3), tone(0.09, 240, 170, kind="triangle", vol=vol * 0.6, decay=0.03))


def sl_hat(vol=0.07, open_=False):
    return slnz(0.14 if open_ else 0.035, vol=vol, decay=0.045 if open_ else 0.009, lp=0.95, hp=0.95)


def sl_lead(freq, dur, vol, kind):
    d = dur * 0.94
    if kind == "euro":      # dreifach verstimmte Sägezähne mit etwas Vibrato
        return mix(*[tone(d, freq * det, kind="saw", vol=vol * 0.3, attack=0.006, decay=dur + 0.12, vibrato=0.006 if dur > 0.3 else 0.0, vib_rate=6.0)
                     for det in (0.993, 1.0, 1.007)], tone(d, freq * 2, kind="square", duty=0.25, vol=vol * 0.1, attack=0.004, decay=dur * 0.7 + 0.05))
    if kind == "rock":      # angezerrte Quinte
        raw = mix(tone(d, freq, kind="saw", vol=1.0, attack=0.004, decay=dur + 0.25, vibrato=0.007 if dur > 0.3 else 0.0, vib_rate=5.5),
                  tone(d, freq * 1.5, kind="saw", vol=0.35, attack=0.004, decay=dur + 0.1))
        out = []
        y = 0.0
        for v in raw:
            y += (math.tanh(v * 2.6) - y) * 0.42
            out.append(y * vol * 0.75)
        return out
    if kind == "keys":      # weiches E-Piano
        return mix(tone(d + 0.3, freq, kind="sine", vol=vol, attack=0.004, decay=0.45), tone(d + 0.2, freq * 2, kind="sine", vol=vol * 0.35, attack=0.002, decay=0.15),
                   tone(d + 0.1, freq * 3.99, kind="sine", vol=vol * 0.12, attack=0.001, decay=0.05))
    return mix(tone(d, freq, kind="square", duty=0.3, vol=vol * 0.45, attack=0.005, decay=dur + 0.1, vibrato=0.005 if dur > 0.3 else 0.0, vib_rate=5.0),
               tone(d, freq, kind="triangle", vol=vol * 0.7, attack=0.005, decay=dur + 0.1))


def sl_song(name, bpm, prog, mel, lead="euro", bass="octave", drums="euro", stabs="off", lead_vol=0.12, pad=0.03, echo=0.25, arp=False, peak=0.55):
    """Ein Stück als nahtlose Schleife: Akkordfolge (je Takt Grundton und Akkord), Melodie (Schlag, Ton, Länge),
    Bass, Schlagzeug, Akkordstöße, Flächen. Ausklänge laufen in den Anfang."""
    beat = 60.0 / bpm
    bar = 4 * beat
    total = int(len(prog) * bar * RATE)
    track = [0.0] * total
    cache = {}

    def put(sound, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(sound):
            track[(s0 + i) % total] += v * vol

    def hit(key, fn):
        if key not in cache:
            cache[key] = fn()
        return cache[key]

    for b, (root, ch) in enumerate(prog):
        at = b * bar
        if pad:
            put(hit(("pad", tuple(ch)), lambda: mix(*[tone(bar * 1.02, midi(n) * det, kind="saw", vol=pad * 0.35, attack=0.12, decay=bar) for n in ch for det in (0.996, 1.004)],
                                                    *[tone(bar * 1.02, midi(n), kind="triangle", vol=pad, attack=0.12, decay=bar) for n in ch])), at)
        steps = {"octave": [(k * 0.5, 0 if k % 2 == 0 else 12, 0.42) for k in range(8)],
                 "eighth": [(k * 0.5, 0, 0.44) for k in range(8)],
                 "break": [(0, 0, 0.7), (0.75, 0, 0.3), (1.5, 12, 0.3), (2.25, 0, 0.6), (3.0, 7, 0.4), (3.5, 10, 0.4)],
                 "soft": [(0, 0, 1.4), (1.5, 0, 0.4), (2, 7, 0.9), (3.25, 12, 0.6)]}[bass]
        for t, off, ln in steps:
            put(hit(("b", root + off, ln), lambda: mix(tone(ln * beat, midi(root + off), kind="saw", vol=0.13 if bass != "soft" else 0.04, attack=0.003, decay=0.16 if bass != "soft" else 0.4),
                                                       tone(ln * beat, midi(root + off), kind="triangle", vol=0.27, attack=0.003, decay=0.2 if bass != "soft" else 0.5))), at + t * beat)
        if stabs == "off":
            for k in range(4):
                put(hit(("s", tuple(ch)), lambda: slstab([n + 12 for n in ch], 0.2 * beat + 0.08, 0.16, 0.07)), at + (k + 0.5) * beat)
        elif stabs == "sync":
            for t in (0.0, 0.75, 1.5, 2.75):
                put(hit(("s", tuple(ch)), lambda: slstab([n + 12 for n in ch], 0.25, 0.15, 0.08)), at + t * beat)
        elif stabs == "chug":
            for k in range(8):
                put(hit(("c", root, k % 4 == 0), lambda: sl_lead(midi(root + 12), 0.4 * beat, 0.12 if k % 4 == 0 else 0.08, "rock")), at + k * 0.5 * beat)
        if arp:
            seq = list(ch) + [ch[0] + 12, ch[2], ch[1]]
            for k in range(16):
                n = seq[k % len(seq)] + 12
                put(hit(("a", n), lambda: tone(0.2 * beat, midi(n), kind="square", duty=0.2, vol=0.035, attack=0.002, decay=0.06)), at + k * 0.25 * beat)
        kick = hit("kick", sl_kick)
        snare = hit("snare", sl_snare)
        hat = hit("hat", sl_hat)
        ohat = hit("ohat", lambda: sl_hat(0.07, True))
        if drums == "euro":
            for k in range(4):
                put(kick, at + k * beat)
                put(ohat, at + (k + 0.5) * beat)
                put(hat, at + (k + 0.25) * beat, 0.6)
                put(hat, at + (k + 0.75) * beat, 0.6)
                if k % 2 == 1:
                    put(snare, at + k * beat)
        elif drums == "break":
            for t in (0.0, 0.75, 2.5):
                put(kick, at + t * beat)
            for t, v in ((1.0, 1.0), (1.75, 0.3), (2.25, 0.35), (3.0, 1.0), (3.75, 0.45 if b % 2 else 0.0)):
                put(snare, at + t * beat, v)
            for k in range(8):
                put(hat, at + k * 0.5 * beat, 1.1 if k % 2 == 0 else 0.7)
        elif drums == "rock":
            for t in (0.0, 1.5, 2.0):
                put(kick, at + t * beat)
            for t in (1.0, 3.0):
                put(snare, at + t * beat, 1.1)
            for k in range(8):
                put(hat, at + k * 0.5 * beat, 1.2)
        elif drums == "soft":
            put(kick, at, 0.55)
            put(kick, at + 2.5 * beat, 0.4)
            for t in (1.0, 3.0):
                put(snare, at + t * beat, 0.35)
            for k in range(8):
                put(hat, at + (k * 0.5 + (0.08 if k % 2 else 0.0)) * beat, 0.6)
        if drums != "soft" and b % 8 == 7:
            for k in range(6):
                put(snare, at + (2.5 + k * 0.25) * beat, 0.35 + k * 0.1)
    for pos, n, d in mel:
        snd = sl_lead(midi(n), d * beat, lead_vol, lead)
        put(snd, pos * beat)
        if echo:
            put(snd, (pos + 0.75) * beat, echo)
            put(snd, (pos + 1.5) * beat, echo * 0.4)
    save(name, track, peak=peak)


def sl_mel(text):
    """Melodie aus Text: „ton:länge“ je Note (MIDI), „-:länge“ = Pause; „|“ nur zur Gliederung."""
    out = []
    pos = 0.0
    for tok in text.replace("|", " ").split():
        n, d = tok.split(":")
        if n != "-":
            out.append((pos, int(n), float(d)))
        pos += float(d)
    return out


def sl_music():
    Am = (33, [57, 60, 64]); F = (29, [57, 60, 65]); G = (31, [55, 59, 62]); Em = (28, [55, 59, 64]); C = (36, [55, 60, 64])
    Dm = (38, [57, 62, 65]); E = (28, [56, 59, 64]); Bb = (34, [58, 62, 65]); Gm = (31, [55, 58, 62]); A = (33, [57, 61, 64])
    D = (38, [57, 62, 66]); Bm = (35, [59, 62, 66]); Fsm = (30, [57, 61, 66]); Cm = (36, [55, 60, 63]); Ab = (32, [56, 60, 63]); Eb = (39, [55, 58, 63])
    Fm = (29, [56, 60, 65]); Fj = (29, [57, 60, 64]); Cj = (36, [55, 59, 64]); Dm7 = (38, [57, 60, 65]); Am7 = (33, [55, 60, 64]); G6 = (31, [55, 59, 64])
    # Titel: Eurobeat in a-Moll, 150 BPM
    sl_song("music_schlidderstein_titel", 150, [Am, F, G, Em, Am, F, G, E, F, G, Am, Am, F, G, E, E],
            sl_mel("69:.5 72:.5 76:1 74:.5 72:.5 74:1 | 72:1 69:.5 65:.5 69:2 | 71:.5 74:.5 79:1 77:.5 76:.5 74:1 | 71:3 -:1 |"
                   "69:.5 72:.5 76:1 74:.5 72:.5 76:1 | 77:1.5 76:.5 72:2 | 74:.5 76:.5 77:1 79:1 77:1 | 76:3 -:1 |"
                   "81:1 79:.5 77:.5 76:1 77:1 | 79:1 77:.5 76:.5 74:1 76:1 | 76:1.5 72:.5 69:2 | -:2 72:.5 74:.5 76:1 |"
                   "81:1 84:1 81:.5 79:.5 77:1 | 79:1 83:1 79:.5 77:.5 74:1 | 76:2 80:2 | 83:1.5 80:.5 76:2"))
    # Kieselring: schneller Eurobeat in d-Moll, 156 BPM
    sl_song("music_schlidderstein_ring", 156, [Dm, Bb, C, A, Dm, Bb, C, Dm, Gm, C, F, Bb, Gm, A, Dm, Dm, Bb, C, Dm, Dm, Bb, C, A, A],
            sl_mel("74:.5 77:.5 81:1 79:.5 77:.5 76:.5 74:.5 | 77:1.5 74:.5 70:2 | 72:.5 76:.5 79:1 77:.5 76:.5 72:1 | 73:2 76:2 |"
                   "74:.5 77:.5 81:1 82:.5 81:.5 79:.5 77:.5 | 82:1.5 81:.5 77:2 | 79:.5 77:.5 76:1 72:.5 76:.5 79:1 | 74:3 -:1 |"
                   "79:1 82:1 81:.5 79:.5 77:1 | 76:1 79:1 77:.5 76:.5 74:1 | 72:1 77:1 81:1.5 77:.5 | 74:4 |"
                   "79:.5 82:.5 86:1 84:.5 82:.5 81:1 | 81:1 79:.5 77:.5 76:1 73:1 | 74:2 -:.5 74:.5 77:.5 81:.5 | 86:2 -:2 |"
                   "86:1 82:1 77:1 82:1 | 84:1 79:1 76:1 79:1 | 81:1.5 77:.5 74:2 | 81:.5 77:.5 74:.5 77:.5 81:2 |"
                   "86:1 82:1 84:.5 82:.5 77:1 | 84:1 79:1 82:.5 79:.5 76:1 | 81:2 85:2 | 88:2 85:1 81:1"), lead_vol=0.115)
    # Mondpass: Eurobeat in h-Moll, 160 BPM, funkelndes Arpeggio
    sl_song("music_schlidderstein_pass", 160, [Bm, G, A, Fsm, Bm, G, A, Bm, G, A, D, Bm, G, A, Fsm, Fsm, Bm, D, G, A, Bm, D, G, A],
            sl_mel("71:.5 74:.5 78:1.5 76:.5 74:1 | 74:1 71:1 67:2 | 73:.5 76:.5 81:1.5 79:.5 76:1 | 78:3 -:1 |"
                   "78:.5 81:.5 83:1.5 81:.5 78:1 | 79:1 78:1 74:2 | 76:.5 78:.5 79:1 76:1 73:1 | 71:3 -:1 |"
                   "74:1 79:1 83:1 81:1 | 81:1 78:.5 76:.5 73:2 | 78:1.5 81:.5 86:2 | 85:1 83:1 78:2 |"
                   "79:1 83:1 86:1 83:1 | 85:1 81:1 76:1 81:1 | 82:2 78:2 | 85:1 82:1 78:2 |"
                   "83:1.5 86:.5 90:2 | 88:1 86:1 81:2 | 83:.5 81:.5 79:1 83:1 86:1 | 85:3 -:1 |"
                   "83:1.5 86:.5 90:2 | 93:1 90:1 86:2 | 88:.5 86:.5 83:1 79:1 83:1 | 85:2 81:2"), arp=True, lead_vol=0.11, stabs="off")
    # Hafenbecken: Breakbeat in c-Moll, 140 BPM
    sl_song("music_schlidderstein_hafen", 140, [Cm, Cm, Ab, Bb, Cm, Cm, Ab, G, Fm, Fm, Cm, Cm, Ab, Bb, Cm, Cm],
            sl_mel("72:.75 75:.75 79:.5 -:1 77:.5 75:.5 | 72:1.5 70:.5 67:2 | 68:.75 72:.75 75:.5 -:1 77:1 | 74:1.5 70:.5 74:2 |"
                   "72:.75 75:.75 79:.5 -:1 82:.5 79:.5 | 84:1.5 82:.5 79:2 | 80:.75 79:.75 75:.5 72:2 | 71:2 74:2 |"
                   "77:1.5 80:.5 84:2 | 82:.5 80:.5 77:1 -:2 | 79:1.5 75:.5 72:2 | 70:.5 72:.5 75:1 -:2 |"
                   "80:1 75:1 80:.5 82:.5 84:1 | 82:1 77:1 74:2 | 84:.75 79:.75 75:.5 72:2 | -:4"), lead="puls", bass="break", drums="break", stabs="sync", pad=0.035, echo=0.35, lead_vol=0.13)
    # Steinbruch: rockiger Synthesizer in e-Moll, 138 BPM
    sl_song("music_schlidderstein_bruch", 138, [Em, Em, C, D, Em, Em, C, (35, [54, 59, 63]), Am, Am, Em, Em, C, D, Em, Em],
            sl_mel("76:1 74:.5 71:.5 67:1 71:1 | 69:.5 71:.5 69:.5 67:.5 64:2 | 72:1 71:.5 67:.5 64:1 67:1 | 66:1.5 69:.5 74:2 |"
                   "76:1 79:.5 76:.5 74:1 71:1 | 74:.5 76:.5 74:.5 71:.5 67:2 | 72:1 76:1 79:1 76:1 | 75:2 78:2 |"
                   "81:1.5 79:.5 76:1 72:1 | 76:.5 74:.5 72:1 69:2 | 79:1.5 76:.5 71:2 | 74:.5 71:.5 69:1 67:2 |"
                   "72:.5 74:.5 76:1 79:1 76:1 | 78:1 74:1 81:1 78:1 | 76:3 -:1 | -:4"), lead="rock", bass="eighth", drums="rock", stabs="chug", pad=0.02, echo=0.15, lead_vol=0.12)
    # Freie Fahrt 1: Küstenstraße am Nachmittag, F-Dur, 108 BPM
    sl_song("music_schlidderstein_insel_1", 108, [Fj, Cj, Dm7, Am7, Bb, F, Gm, C, Fj, Cj, Dm7, Am7, Bb, C, F, F],
            sl_mel("81:1.5 79:.5 76:2 | 79:1.5 76:.5 71:2 | 77:1 76:.5 74:.5 72:2 | 76:3 -:1 | 74:1 77:1 82:1.5 81:.5 | 81:2 77:2 | 79:1 77:.5 74:.5 70:2 | 72:3 -:1 |"
                   "84:1.5 81:.5 76:2 | 83:1.5 79:.5 76:2 | 81:1 79:.5 77:.5 72:2 | 79:3 -:1 | 77:1 74:1 70:1 74:1 | 76:1 79:1 82:2 | 81:4 | -:4"),
            lead="keys", bass="soft", drums="soft", stabs="", pad=0.05, echo=0.35, lead_vol=0.16, peak=0.5)
    # Freie Fahrt 2: Abendfahrt, a-Moll, 100 BPM, Arpeggio
    sl_song("music_schlidderstein_insel_2", 100, [Am7, Fj, C, G6, Am7, Fj, C, G6, Dm7, Am7, Fj, G6],
            sl_mel("-:1 76:1 79:1 81:1 | 81:2 76:2 | -:1 79:1 76:1 72:1 | 74:4 | -:1 76:1 79:1 84:1 | 83:1.5 81:.5 76:2 | 79:2 76:1 74:1 | 71:4 |"
                   "77:1.5 76:.5 74:2 | 76:1.5 74:.5 72:2 | 72:1 74:1 76:1 81:1 | 79:4"),
            lead="puls", bass="soft", drums="soft", stabs="", pad=0.055, echo=0.4, arp=True, lead_vol=0.1, peak=0.5)
    # Garage: lässig in G-Dur, 96 BPM
    sl_song("music_schlidderstein_garage", 96, [G6, Em, C, D, G6, Em, Am7, D],
            sl_mel("-:.5 71:.5 74:1 76:.5 74:.5 71:1 | 67:1.5 69:.5 71:2 | -:.5 72:.5 76:1 79:.5 76:.5 72:1 | 74:3 -:1 |"
                   "-:.5 71:.5 74:1 79:.5 78:.5 74:1 | 76:1.5 74:.5 71:2 | 72:1 71:.5 69:.5 67:1 64:1 | 66:2 69:2"),
            lead="keys", bass="soft", drums="soft", stabs="sync", pad=0.035, echo=0.25, lead_vol=0.15, peak=0.5)


# --- Kehrwerk -------------------------------------------------------------------------------
kwrng = random.Random(29017)  # eigener Zufall, damit alle übrigen Klänge bitgleich bleiben


def kwnz(dur, vol=0.4, decay=0.05, lp=1.0, attack=0.001):
    out = []
    last = 0.0
    for i in range(int(dur * RATE)):
        t = i / RATE
        last += (kwrng.uniform(-1, 1) - last) * lp
        out.append(last * min(1.0, t / attack) * math.exp(-t / decay) * vol)
    return out


def kwmarimba(freq, dur=0.5, vol=0.2):
    """Holzstab: Grundton und ein kurzer hoher Teilton."""
    return mix(tone(dur, freq, kind="sine", vol=vol, attack=0.002, decay=dur * 0.28),
               tone(dur * 0.3, freq * 3.93, kind="sine", vol=vol * 0.28, attack=0.001, decay=0.025))


def kwpluck(freq, dur, vol):
    """Gezupfte Saite: gefilterte Verzögerungsschleife mit Rauschanstoß."""
    n = max(2, int(RATE / freq))
    buf = lowpass([kwrng.uniform(-1, 1) for _ in range(n)], 0.45)
    out = []
    for i in range(int(dur * RATE)):
        v = buf[i % n]
        out.append(v * vol)
        buf[i % n] = (v + buf[(i + 1) % n]) * 0.4975
    fade = min(len(out), int(0.02 * RATE))
    for i in range(fade):
        out[-1 - i] *= i / fade
    return out


def kwrun(notes, step, dur=0.5, vol=0.16):
    return mix(*[kwmarimba(midi(n), dur, vol) for n in notes], offsets=[i * step for i in range(len(notes))])


def kw_sounds():
    save("kw_move", mix(kwmarimba(1174.7, 0.08, 0.16), kwnz(0.02, 0.08, 0.005)))
    save("kw_accept", kwrun((79, 86), 0.05, 0.22, 0.2))
    save("kw_back", kwrun((81, 74), 0.05, 0.2, 0.18))
    save("kw_error", concat(kwmarimba(196.0, 0.11, 0.3), kwmarimba(174.6, 0.2, 0.3)))
    save("kw_page", mix(kwnz(0.16, 0.3, 0.05, 0.5, 0.03), kwnz(0.05, 0.12, 0.01), offsets=[0.0, 0.1]))
    save("kw_buy", mix(kwrun((74, 79), 0.06, 0.3, 0.18), kwnz(0.05, 0.12, 0.012, 0.6)))
    save("kw_cash", mix(kwnz(0.05, 0.2, 0.01), tone(0.6, 2093.0, kind="sine", vol=0.14, attack=0.001, decay=0.16),
                        tone(0.6, 2637.0, kind="sine", vol=0.12, attack=0.001, decay=0.2), offsets=[0.0, 0.04, 0.09]))
    save("kw_clean", mix(kwnz(0.13, 0.35, 0.05, 0.35, 0.03), kwnz(0.12, 0.28, 0.04, 0.5, 0.02),
                         tone(0.12, 1760.0, 2349.0, kind="sine", vol=0.07, decay=0.05), offsets=[0.0, 0.1, 0.2]))
    save("kw_unload", mix(*[mix(kwnz(0.06, 0.25, 0.015, 0.4), tone(0.1, f, f * 0.9, kind="triangle", vol=0.14, decay=0.03))
                            for f in (420, 310, 520, 260)], offsets=[0.0, 0.05, 0.12, 0.17]))
    save("kw_hire", kwrun((67, 71, 74, 79, 83), 0.075, 0.5, 0.17))
    save("kw_build", mix(*[mix(kwnz(0.05, 0.3, 0.01, 0.5), tone(0.12, 760, 640, kind="triangle", vol=0.2, decay=0.03))
                           for _ in range(3)], kwmarimba(midi(86), 0.5, 0.2), offsets=[0.0, 0.13, 0.26, 0.4]))
    save("kw_repair", mix(*[kwnz(0.04, 0.22, 0.012) for _ in range(5)], kwrun((79, 86), 0.08, 0.4, 0.18),
                          offsets=[0.0, 0.05, 0.1, 0.15, 0.2, 0.3]))
    save("kw_breakdown", mix(tone(0.5, 420, 90, kind="square", duty=0.3, vol=0.14, decay=0.3, vibrato=0.08, vib_rate=18),
                             kwnz(0.6, 0.3, 0.25, 0.2, 0.05), tone(0.25, 180, 110, kind="triangle", vol=0.25, decay=0.1),
                             offsets=[0.0, 0.25, 0.5]))
    save("kw_flag", mix(kwnz(0.12, 0.25, 0.04, 0.4, 0.02), kwmarimba(midi(84), 0.2, 0.2), offsets=[0.0, 0.07]))
    save("kw_level", kwrun((76, 79, 83, 88), 0.07, 0.5, 0.16))
    save("kw_find", kwrun((81, 85, 88, 93, 97), 0.06, 0.8, 0.13))
    save("kw_contract", kwrun((74, 78, 81, 78, 86), 0.08, 0.6, 0.17))
    save("kw_letter", mix(kwnz(0.15, 0.2, 0.05, 0.5, 0.03), kwrun((67, 74, 79, 83, 86), 0.1, 0.8, 0.17), offsets=[0.0, 0.12]))
    save("kw_project", mix(kwrun((67, 71, 74, 79), 0.11, 0.8, 0.18), *[kwpluck(midi(n), 1.8, 0.35) for n in (55, 62, 67, 71, 79)],
                           offsets=[0.0] + [0.46 + k * 0.025 for k in range(5)]))
    save("kw_morning", mix(*[tone(1.4, midi(n), kind="sine", vol=0.15, attack=0.003, decay=0.4) for n in (79, 83, 86, 91)],
                           offsets=[0.0, 0.16, 0.32, 0.56]))
    save("kw_evening", mix(*[kwpluck(midi(n), 1.8, 0.4) for n in (52, 59, 64, 67, 71)], offsets=[k * 0.12 for k in range(5)]))
    save("kw_party", mix(kwrun((67, 71, 74, 79, 74, 79, 83, 86), 0.11, 0.8, 0.17), *[kwpluck(midi(n), 2.4, 0.35) for n in (55, 62, 67, 74, 83)],
                         offsets=[0.0] + [0.95 + k * 0.03 for k in range(5)]))


def kw_song(name, bpm, chords, mel, evening=False):
    """Schleife: Bass und gezupfte Akkorde im Bossa-Rhythmus, Besen, Melodie auf Marimba (abends Glocke mit Echo).
    chords: je Takt (Bass, Akkordtöne); mel: Text aus „Note:Schläge“, „-“ ist Pause."""
    beat = 60.0 / bpm
    total = int(len(chords) * 4 * beat * RATE)
    track = [0.0] * total
    cache = {}

    def put(sound, at, vol=1.0):
        s0 = int(at * RATE)
        for i, v in enumerate(sound):
            track[(s0 + i) % total] += v * vol

    def pluck(n, dur):
        if (n, dur) not in cache:
            cache[(n, dur)] = kwpluck(midi(n), dur, 0.2)
        return cache[(n, dur)]

    hits = (0.0, 2.0) if evening else (0.0, 1.5, 2.5, 3.5)
    for b, (root, ch) in enumerate(chords):
        at = b * 4 * beat
        for pos, n in ((0.0, root), (1.5, root + 7), (2.0, root + 7), (3.5, root)):
            if evening and pos in (1.5, 3.5):
                continue
            put(tone(beat * 1.3, midi(n), kind="triangle", vol=0.17, attack=0.006, decay=0.3), at + pos * beat)
        for h in hits:
            for k, n in enumerate(ch):
                put(pluck(n, 1.0 if not evening else 2.0), at + h * beat + k * (0.05 if evening else 0.012), 0.55)
        if evening:
            for n in ch[:3]:
                put(tone(4 * beat, midi(n), kind="sine", vol=0.03, attack=0.6, decay=2.5), at)
        for k in range(8):
            if not evening or k % 2 == 0:
                put(kwnz(0.09, 0.05 if k % 2 else 0.03, 0.03, 0.6, 0.012), at + k * 0.5 * beat)
        if not evening:
            for pos in (1.0, 2.5, 3.0) if b % 2 else (0.0, 1.5, 3.0):
                put(kwmarimba(1567.0, 0.05, 0.035), at + pos * beat)
    pos = 0.0
    for word in mel.split():
        n, d = word.split(":")
        d = float(d)
        if n != "-":
            f = midi(int(n))
            snd = tone(d * beat + 0.6, f, kind="sine", vol=0.13, attack=0.004, decay=0.55) if evening else kwmarimba(f, 0.7, 0.2)
            put(snd, pos * beat)
            put(snd, (pos + 0.75) * beat, 0.35 if evening else 0.16)
        pos += d
    assert abs(pos - len(chords) * 4) < 1e-6, (name, pos)
    save(name, track, peak=0.5)


def kw_music():
    G, Em, Am, D = (43, (59, 62, 66, 69)), (40, (59, 62, 64, 67)), (45, (60, 64, 67, 71)), (38, (60, 64, 66, 69))
    C, Bm, Cm, A7 = (48, (59, 64, 67, 71)), (47, (57, 62, 66, 69)), (48, (60, 63, 67, 70)), (45, (61, 64, 67, 71))
    a = ("74:1 -:.5 71:.5 69:1 71:1 | 67:1.5 64:.5 -:2 | 72:1 -:.5 71:.5 69:.5 67:.5 64:1 | 66:1.5 69:.5 -:2 |"
         "74:1 -:.5 78:.5 76:1 74:1 | 71:1.5 67:.5 -:1 69:1 | 72:.5 71:.5 69:1 67:1 66:1 | 67:2 -:2 |")
    b = ("76:1.5 79:.5 78:1 76:1 | 74:1.5 71:.5 -:2 | 76:1 75:.5 76:.5 79:1 72:1 | 74:3 -:1 |"
         "76:1.5 79:.5 83:1 79:1 | 79:1 75:1 72:1 -:1 | 73:.5 76:.5 79:1 78:1 76:1 | 74:1 72:.5 69:.5 66:2 |")
    kw_song("music_kehrwerk", 116, [G, Em, Am, D, G, Em, Am, D] * 2 + [C, Bm, Am, D, C, Cm, A7, D],
            (a + a.replace("67:2 -:2 |", "67:1 71:.5 74:.5 79:2 |") + b).replace("|", " "))
    kw_song("music_kehrwerk_abend", 84, [Em, C, G, D, Em, C, Am, Bm],
            ("71:2 76:1 78:1 | 79:3 76:1 | 74:2 71:1 69:1 | 66:4 | 71:2 74:1 76:1 | 72:3 71:1 | 69:2 72:1 76:1 | 74:3 -:1").replace("|", " "), evening=True)


if __name__ == "__main__":
    print(f"-> {OUT}")
    hub_sounds()
    bl_menu_sounds()
    bl_game_sounds()
    bl_music()
    hub_music()
    gc_sounds()
    gc_music()
    tr_sounds()
    tr_music()
    ww_sounds()
    ww_music()
    aa_sounds()
    aa_music()
    sf_sounds()
    sf_music()
    pe_sounds()
    pe_music()
    cs_sounds()
    cs_music()
    mw_sounds()
    mw_music()
    sc_sounds()
    sc_music()
    jp_sounds()
    jp_music()
    ss_sounds()
    ss_music()
    at_sounds()
    at_music()
    ps_sounds()
    ps_music()
    ow_sounds()
    ow_music()
    sk_sounds()
    sk_music()
    gg_sounds()
    gg_music()
    sg_sounds()
    sg_music()
    sl_sounds()
    sl_music()
    kw_sounds()
    kw_music()
