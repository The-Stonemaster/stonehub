#!/usr/bin/env python3
"""Abnahmetests für den Stonehub-Starter (spezifikation/starter.md).

Läuft ohne Bildschirm: Starter-Oberfläche und Spiel werden mit --headless gestartet,
GitHub wird durch einen lokalen Test-Server ersetzt (STONEHUB_UPDATE_URL).

Voraussetzung: tools/build.sh all wurde ausgeführt.
Aufruf: python3 tests/test_starter.py
"""
import hashlib
import http.server
import json
import os
import shutil
import socketserver
import subprocess
import tempfile
import threading
import time
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "build"
REAL_GAME = BUILD / "game" / "stonehub.x86_64"
INSTALLER = sorted((BUILD / "release").glob("stonehub-installer-*.sh"))[-1]

WORK = Path(tempfile.mkdtemp(prefix="stonehub-test-"))
SERVE = WORK / "serve"
SERVE.mkdir()
HOME = WORK / "home"
SH = HOME / "Stonehub"
RESULTS = []


# --- Test-Server (ersetzt GitHub) -------------------------------------------

class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **kw):
        super().__init__(*a, directory=str(SERVE), **kw)

    def log_message(self, *a):
        pass

    def do_GET(self):
        if self.path.startswith("/hang/"):  # Download, der nach den Headern stehen bleibt
            self.send_response(200)
            self.send_header("Content-Length", "100000000")
            self.end_headers()
            self.wfile.write(b"x" * 1000)
            self.wfile.flush()
            time.sleep(40)
            return
        super().do_GET()


class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True


server = Server(("127.0.0.1", 0), Handler)
PORT = server.server_address[1]
BASE = f"http://127.0.0.1:{PORT}"
threading.Thread(target=server.serve_forever, daemon=True).start()


def publish(version, kind="ok", size_override=None, hang=False):
    """Legt ein Fake-Release an. kind: ok | crash | exit10once"""
    name = f"stonehub-{version}.zip"
    if kind == "ok":
        exe = f'#!/bin/bash\nexec "{REAL_GAME}" --headless --quit-after 90 "$@"\n'
    elif kind == "crash":
        exe = "#!/bin/bash\nexit 3\n"
    elif kind == "exit10once":
        marker = WORK / "exit10.done"
        exe = (f'#!/bin/bash\nif [ ! -f "{marker}" ]; then touch "{marker}"; '
               f'"{REAL_GAME}" --headless --quit-after 90 "$@"; exit 10; fi\n'
               f'exec "{REAL_GAME}" --headless --quit-after 90 "$@"\n')
    with zipfile.ZipFile(SERVE / name, "w") as z:
        z.writestr("stonehub.x86_64", exe)
        z.writestr("VERSION", version + "\n")
    data = (SERVE / name).read_bytes()
    sha = hashlib.sha256(data).hexdigest()
    if kind == "badsha":
        sha = "0" * 64
    (SERVE / (name + ".sha256")).write_text(f"{sha}  {name}\n")
    zip_url = f"{BASE}/hang/{name}" if hang else f"{BASE}/{name}"
    release = {
        "tag_name": f"v{version}",
        "assets": [
            {"name": name, "browser_download_url": zip_url, "size": size_override or len(data)},
            {"name": name + ".sha256", "browser_download_url": f"{BASE}/{name}.sha256", "size": 100},
        ],
    }
    (SERVE / "latest.json").write_text(json.dumps(release))


def publish_badsha(version):
    publish(version)
    name = f"stonehub-{version}.zip"
    (SERVE / (name + ".sha256")).write_text("0" * 64 + f"  {name}\n")


# --- Hilfen -----------------------------------------------------------------

def run_starter(url=None, timeout=120):
    env = dict(os.environ, HOME=str(HOME), STONEHUB_UPDATE_URL=url or f"{BASE}/latest.json")
    env.pop("STONEHUB_HOME", None)
    t0 = time.time()
    p = subprocess.run(["bash", str(SH / "stonehub-starter")], env=env, timeout=timeout,
                       capture_output=True, text=True)
    return p.returncode, time.time() - t0


def state():
    return json.loads((SH / "state.json").read_text())


def versions():
    return sorted(p.name for p in (SH / "versions").iterdir())


def log_text():
    return (SH / "logs" / "starter.log").read_text()


def check(name, cond, detail=""):
    RESULTS.append((name, bool(cond), detail))
    print(("  OK   " if cond else "  FEHLER ") + name + (f"  ({detail})" if detail else ""))


# --- Tests ------------------------------------------------------------------

def main():
    print(f"Arbeitsordner: {WORK}")

    # Installation über die echte Installationsdatei
    HOME.mkdir()
    p = subprocess.run(["bash", str(INSTALLER)], env=dict(os.environ, HOME=str(HOME)),
                       capture_output=True, text=True, stdin=subprocess.DEVNULL)
    check("Installer läuft durch", p.returncode == 0, p.stderr[-200:])
    check("Installer legt Dateien an",
          all((SH / f).exists() for f in ["starter-ui.x86_64", "stonehub-starter", "STARTER_VERSION"]))
    check("Installer: Dateien ausführbar", os.access(SH / "starter-ui.x86_64", os.X_OK)
          and os.access(SH / "stonehub-starter", os.X_OK))

    # Oberfläche ohne Bildschirm laufen lassen
    real_ui = SH / "starter-ui.real"
    shutil.move(SH / "starter-ui.x86_64", real_ui)
    (SH / "starter-ui.x86_64").write_text(f'#!/bin/bash\nexec "{real_ui}" --headless "$@"\n')
    os.chmod(SH / "starter-ui.x86_64", 0o755)

    print("\nTest: Erste Installation offline")
    code, _ = run_starter(url="http://127.0.0.1:1/latest.json")
    check("Offline ohne Version -> Fehlercode", code != 0, f"code={code}")

    print("\nTest 1: Erste Installation online")
    publish("0.1.0")
    code, dt = run_starter()
    check("Exit-Code 0", code == 0, f"code={code}")
    check("v0.1.0 installiert", state()["current"] == "0.1.0", str(state()))
    check("Spielstart protokolliert", "Starte Stonehub v0.1.0" in log_text())

    print("\nTest 2: Online, keine neue Version")
    code, dt = run_starter()
    check("Keine neue Version erkannt", "Keine neue Version" in log_text())
    check("Exit-Code 0", code == 0)

    print("\nTest 1b/7: Updates 0.2.0 und 0.3.0, Bestätigung, max. 2 Versionen")
    publish("0.2.0")
    run_starter()
    s = state()
    check("v0.2.0 aktuell, v0.1.0 vorherig", s["current"] == "0.2.0" and s["previous"] == "0.1.0", str(s))
    check("v0.2.0 nach Hauptmenü bestätigt", s["unconfirmed"] == "", str(s))
    publish("0.3.0")
    run_starter()
    check("Nach 3 Versionen genau 2 Ordner", versions() == ["0.2.0", "0.3.0"], str(versions()))

    print("\nTest 6: Neue Version stürzt vor dem Hauptmenü ab")
    publish("0.4.0", kind="crash")
    code, _ = run_starter()
    s = state()
    check("Rollback auf v0.3.0", s["current"] == "0.3.0", str(s))
    check("v0.4.0 auf Fehlerliste", "0.4.0" in s["bad_versions"], str(s))
    check("v0.4.0 gelöscht", "0.4.0" not in versions(), str(versions()))
    check("vorherige Version wiederhergestellt", s["previous"] == "0.2.0", str(s))
    check("Rollback protokolliert", "Rollback auf v0.3.0" in log_text())
    check("Nach Rollback normal beendet", code == 0, f"code={code}")
    run_starter()
    check("Fehlerhafte Version wird nicht erneut installiert",
          state()["current"] == "0.3.0" and "Fehlerliste" in log_text())

    print("\nTest 5: Falsche Prüfsumme")
    publish_badsha("0.5.0")
    run_starter()
    check("Keine Installation bei falscher Prüfsumme", state()["current"] == "0.3.0")
    check("Prüfsummenfehler protokolliert", "Prüfsumme falsch" in log_text())
    check("Kein Download-Rest", not any((SH / "tmp").glob("download*")))

    print("\nZu wenig Speicherplatz")
    publish("0.6.0", size_override=10**15)
    run_starter()
    check("Kein Update bei zu wenig Platz", state()["current"] == "0.3.0")
    check("Speicherplatz protokolliert", "Zu wenig Speicherplatz" in log_text())

    print("\nTest 3: Offline-Start")
    code, dt = run_starter(url="http://10.255.255.1/latest.json")
    check("Offline startet installierte Version", code == 0 and state()["current"] == "0.3.0")
    print(f"       (Gesamtdauer inkl. Spiel-Testlauf: {dt:.1f} s)")

    print("\nTest 4: Download bleibt hängen")
    publish("0.7.0", hang=True)
    t0 = time.time()
    run_starter(timeout=180)
    check("Hängender Download abgebrochen, alte Version läuft", state()["current"] == "0.3.0")
    check("Abbruch nach ~15 s protokolliert", "keine Daten" in log_text())
    (SH / "tmp" / "download.part").write_bytes(b"rest")  # simulierter Abbruch-Rest
    publish("0.3.0")
    run_starter()
    check("tmp/ beim nächsten Start aufgeräumt", not (SH / "tmp" / "download.part").exists())

    print("\nTest 9: „Jetzt nach Updates suchen“ (Exit-Code 10)")
    publish("0.8.0", kind="exit10once")
    run_starter()  # installiert 0.8.0, Spiel beendet sich einmal mit 10
    log = log_text()
    check("Update-Suche aus Menü erkannt", "Update-Suche aus dem Menü angefordert" in log)
    check("Danach erneut gestartet", log.count("Starte Stonehub v0.8.0") >= 2)

    print("\nTest 8: Log-Rotation")
    with open(SH / "logs" / "starter.log", "a") as f:
        f.write("x" * 1_500_000 + "\n")
    for _ in range(2):
        run_starter()
    logs = sorted(p.name for p in (SH / "logs").iterdir())
    sizes = {p.name: p.stat().st_size for p in (SH / "logs").iterdir()}
    check("starter.log rotiert", "starter.log.1" in logs, str(logs))
    check("aktuelle Logdatei < 1 MB", sizes["starter.log"] < 1_048_576, str(sizes))

    print("\nTest 10: Spielstände unberührt")
    save = HOME / ".local" / "share" / "stonehub" / "test-save.txt"
    save.parent.mkdir(parents=True, exist_ok=True)
    save.write_text("Spielstand")
    publish("0.9.0", kind="crash")
    run_starter()
    check("Spielstand nach Update + Rollback vorhanden", save.read_text() == "Spielstand")

    failed = [r for r in RESULTS if not r[1]]
    print(f"\n{len(RESULTS) - len(failed)}/{len(RESULTS)} Prüfungen bestanden")
    if failed:
        print("Log-Auszug:\n" + log_text()[-3000:])
    server.shutdown()
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
