"""Liest die Masse der Fahrzeuge aus gg_defs.gd, damit Modell und Fahrphysik dieselben Zahlen haben.
Vektoren kommen als (x, vorn, oben) heraus, also in den Achsen des Modellbaukastens."""
import os, re
def _v(x, y, z): return (x, -z, y)
def load():
    src = open(os.path.join(os.path.dirname(__file__), '../../game/games/goldgestein/gg_defs.gd'), encoding='utf-8').read()
    t = src[src.index('const VEHICLES := {') + 18:]; t = re.sub(r'#[^\n]*', '', t[:t.index('\n}\n') + 2])
    return eval(t, {'Vector3': _v})
