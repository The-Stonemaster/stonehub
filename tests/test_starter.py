#!/usr/bin/env python3
"""Abnahme- und Randfalltests für den Stonehub-Starter (spezifikation/starter.md).

Läuft ohne Bildschirm: Starter-Oberfläche und Spiel laufen mit --headless,
GitHub wird durch lokale Test-Server ersetzt (HTTP und HTTPS mit eigener Test-CA).

Voraussetzung: tools/build.sh all wurde ausgeführt.
Aufruf:        python3 tests/test_starter.py
"""
import hashlib
import http.server
import json
import os
import shutil
import signal
import socket
import socketserver
import ssl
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
CANARY = WORK / "canary"
RESULTS = []
GOOD_KEY = "github_pat_" + "a" * 40
OTHER_KEY = "github_pat_" + "b" * 40  # gültig, aber ohne Zugriff auf das Repository
OLD_KEY = "github_pat_" + "c" * 40    # abgelaufen
KEY_EXPIRES = ["2099-01-31 12:00:00 UTC"]
STORE_BASE = [""]
STORE_AUTH = []


# --- Test-Server (ersetzen GitHub) --------------------------------------------

class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **kw):
        super().__init__(*a, directory=str(SERVE), **kw)

    def log_message(self, *a):
        pass

    def do_GET(self):
        if self.path.startswith("/api/"):  # privates Repository: nur mit gültigem Schlüssel, Dateien per Weiterleitung
            auth = self.headers.get("Authorization", "")
            if auth != f"Bearer {GOOD_KEY}":
                self.send_error({"": 404, f"Bearer {OTHER_KEY}": 404}.get(auth, 401))
                return
            self.send_response(302 if self.path.startswith("/api/assets/") else 200)
            self.send_header("GitHub-Authentication-Token-Expiration", KEY_EXPIRES[0])
            if self.path.startswith("/api/assets/"):
                self.send_header("Location", f"{STORE_BASE[0]}/store/{self.path[12:]}")
                self.end_headers()
                return
            data = (SERVE / self.path[5:]).read_bytes()
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        if self.headers.get("Authorization") == f"Bearer {OLD_KEY}":  # GitHub lehnt auch bei öffentlichen Repos ab
            self.send_error(401)
            return
        if self.path.startswith("/store/"):  # Download-Server: der Schlüssel darf hier nie ankommen
            STORE_AUTH.append(self.headers.get("Authorization"))
            self.path = self.path[6:]
        if self.path.startswith("/r/"):  # Weiterleitung wie bei GitHub-Release-Dateien
            self.send_response(302)
            self.send_header("Location", "/" + self.path[3:])
            self.end_headers()
            return
        if self.path.startswith("/hang/"):  # liefert 45 % und bleibt dann stehen
            data = (SERVE / self.path[6:]).read_bytes()
            self.send_response(200)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data[: int(len(data) * 0.45)])
            self.wfile.flush()
            time.sleep(40)
            return
        super().do_GET()


class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def start_server(context=None):
    srv = Server(("127.0.0.1", 0), Handler)
    if context:
        srv.socket = context.wrap_socket(srv.socket, server_side=True)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv


def silent_server():
    """Nimmt Verbindungen an, antwortet aber nie (für das 3-s-Zeitlimit)."""
    s = socket.socket()
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(("127.0.0.1", 0))
    s.listen(20)
    held = []

    def loop():
        while True:
            try:
                held.append(s.accept()[0])
            except OSError:
                return
    threading.Thread(target=loop, daemon=True).start()
    return s


def make_test_ca():
    d = WORK / "tls"
    d.mkdir()
    run = lambda *a: subprocess.run(a, cwd=d, check=True, capture_output=True)
    run("openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", "ca.key", "-out", "ca.pem",
        "-days", "2", "-subj", "/CN=Stonehub Test CA",
        "-addext", "basicConstraints=critical,CA:TRUE", "-addext", "keyUsage=critical,keyCertSign,cRLSign")
    run("openssl", "req", "-newkey", "rsa:2048", "-nodes", "-keyout", "srv.key", "-out", "srv.csr",
        "-subj", "/CN=127.0.0.1")
    (d / "ext.cnf").write_text("subjectAltName=IP:127.0.0.1,DNS:localhost\nbasicConstraints=CA:FALSE\n"
                               "keyUsage=digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\n")
    run("openssl", "x509", "-req", "-in", "srv.csr", "-CA", "ca.pem", "-CAkey", "ca.key", "-CAcreateserial",
        "-out", "srv.pem", "-days", "2", "-extfile", "ext.cnf")
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(d / "srv.pem", d / "srv.key")
    return d / "ca.pem", ctx


HTTP = start_server()
BASE = f"http://127.0.0.1:{HTTP.server_address[1]}"
STORE_BASE[0] = BASE


# --- Fake-Releases ------------------------------------------------------------

def game_script(kind, version):
    real = f'"{REAL_GAME}" --headless --quit-after 60'
    marker = WORK / f"exit10-{version}.done"
    return "#!/bin/bash\n" + {
        "ok": f"exec {real}\n",
        "crash": "exit 3\n",
        "exit0": "exit 0\n",
        "hang": "sleep 60\n",
        "exit10once": f'if [ ! -f "{marker}" ]; then touch "{marker}"; {real}; exit 10; fi\nexec {real}\n',
        "exit10always": f'"{REAL_GAME}" --headless --quit-after 5\nexit 10\n',
        "spam": f"head -c 3000000 /dev/zero | tr '\\0' 'x'\necho\nexec {real}\n",
    }[kind]


def publish(version, kind="ok", base=None, redirect=True, hang=False, bad_sha=False, size=None,
            zip_state="uploaded", with_sha=True, pkg_version=None, name="latest.json"):
    api = f"{base or BASE}/api/assets/"
    base = base or BASE
    zip_name = f"stonehub-{version}.zip"
    with zipfile.ZipFile(SERVE / zip_name, "w") as z:
        z.writestr("stonehub.x86_64", game_script(kind, version))
        z.writestr("VERSION", (pkg_version or version) + "\n")
        z.writestr("LICENSE-GODOT.txt", "test\n")
    data = (SERVE / zip_name).read_bytes()
    sha = "0" * 64 if bad_sha else hashlib.sha256(data).hexdigest()
    (SERVE / (zip_name + ".sha256")).write_text(f"{sha}  {zip_name}\n")
    prefix = "/hang/" if hang else ("/r/" if redirect else "/")
    assets = [{"name": zip_name, "browser_download_url": f"{base}{prefix}{zip_name}",
               "url": api + zip_name, "size": size if size is not None else len(data), "state": zip_state}]
    if with_sha:
        assets.append({"name": zip_name + ".sha256", "size": 100, "state": "uploaded", "url": f"{api}{zip_name}.sha256",
                       "browser_download_url": f"{base}{'/r/' if redirect else '/'}{zip_name}.sha256"})
    (SERVE / name).write_text(json.dumps({"tag_name": f"v{version}", "assets": assets}))


# --- Hilfen -------------------------------------------------------------------

def env(url=None, extra=None):
    e = dict(os.environ, HOME=str(HOME), STONEHUB_UPDATE_URL=url or f"{BASE}/latest.json")
    e.pop("STONEHUB_CA_BUNDLE", None)
    e.update(extra or {})
    return e


def run_starter(url=None, timeout=180, extra=None):
    t0 = time.time()
    p = subprocess.run(["bash", str(SH / "stonehub-starter")], env=env(url, extra), timeout=timeout,
                       capture_output=True, text=True)
    return p.returncode, time.time() - t0


def start_bg(url=None):
    return subprocess.Popen(["bash", str(SH / "stonehub-starter")], env=env(url), start_new_session=True,
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def log_text():
    p = SH / "logs" / "starter.log"
    return p.read_text(errors="replace") if p.exists() else ""


def wait_for_log(text, count, timeout=30):
    end = time.time() + timeout
    while time.time() < end:
        if log_text().count(text) >= count:
            return True
        time.sleep(0.1)
    return False


def state():
    return json.loads((SH / "state.json").read_text())


def versions():
    return sorted(p.name for p in (SH / "versions").iterdir())


def check(name, cond, detail=""):
    RESULTS.append((name, bool(cond)))
    print(("  OK      " if cond else "  FEHLER  ") + name + (f"  ({detail})" if detail and not cond else ""))


def canary_ok():
    return (CANARY / "inner" / "wichtig.txt").exists()


# --- Tests --------------------------------------------------------------------

def main():
    print(f"Arbeitsordner: {WORK}")
    CANARY.joinpath("inner").mkdir(parents=True)
    (CANARY / "inner" / "wichtig.txt").write_text("darf nie gelöscht werden")
    HOME.mkdir()

    print("\nInstallationsdatei")
    broken = WORK / "broken.sh"
    broken.write_bytes(INSTALLER.read_bytes()[:-5000])
    p = subprocess.run(["bash", str(broken)], env=env(), capture_output=True, text=True, stdin=subprocess.DEVNULL)
    check("Beschädigte Datei wird erkannt", p.returncode != 0 and "beschädigt" in p.stdout, p.stdout[-300:])
    check("…und installiert nichts", not (SH / "starter-ui.x86_64").exists())
    p = subprocess.run(["bash", str(INSTALLER)], env=env(extra={"SUDO_USER": "deck"}), capture_output=True,
                       text=True, stdin=subprocess.DEVNULL)
    check("Start mit sudo wird abgelehnt", p.returncode != 0 and "sudo" in p.stdout)
    p = subprocess.run(["bash", str(INSTALLER)], env=env(), capture_output=True, text=True, stdin=subprocess.DEVNULL)
    check("Installation läuft durch", p.returncode == 0, p.stdout[-300:] + p.stderr[-300:])
    check("Dateien vorhanden und ausführbar",
          all(os.access(SH / f, os.X_OK) for f in ["starter-ui.x86_64", "stonehub-starter"])
          and (SH / "STARTER_VERSION").exists() and (SH / "LICENSE-GODOT.txt").exists())
    check("Startmenü-Eintrag für den Update-Schlüssel",
          "--mode=key" in (HOME / ".local/share/applications/stonehub-schluessel.desktop").read_text())
    check("Kein Rest vom Entpacken", not list((SH / "tmp").glob("install.*")))

    # Oberfläche ohne Bildschirm laufen lassen
    real_ui = SH / "starter-ui.real"
    shutil.move(SH / "starter-ui.x86_64", real_ui)
    (SH / "starter-ui.x86_64").write_text(f'#!/bin/bash\nexec "{real_ui}" --headless "$@"\n')
    os.chmod(SH / "starter-ui.x86_64", 0o755)

    save = HOME / ".local" / "share" / "stonehub" / "spielstand.txt"
    save.parent.mkdir(parents=True)
    save.write_text("Spielstand")

    print("\nErste Installation – Fehlerfälle")
    code, _ = run_starter(url=f"{BASE}/fehlt.json")
    check("Kein Release (HTTP 404) -> sauberer Abbruch", code == 1 and "kein Release vorhanden" in log_text())
    code, _ = run_starter(url="http://127.0.0.1:1/latest.json")
    check("Offline -> sauberer Abbruch", code == 1 and "keine Verbindung" in log_text())
    publish("0.1.0", with_sha=False)
    code, _ = run_starter()
    check("Release ohne .sha256 -> nicht installiert", code == 1 and "ohne passende Dateien" in log_text())

    print("\nTest 1: Erste Installation (mit Weiterleitung wie bei GitHub)")
    publish("0.1.0")
    code, _ = run_starter()
    s = state()
    check("v0.1.0 installiert und gestartet", code == 0 and s["current"] == "0.1.0", str(s))
    check("Nach dem Hauptmenü bestätigt", s["unconfirmed"] == "" and "v0.1.0 bestätigt" in log_text(), str(s))

    print("\nTest 2: Keine neue Version")
    code, _ = run_starter()
    check("Erkannt und gestartet", code == 0 and "Keine neue Version" in log_text())

    print("\nTest 1/7: Updates, Bestätigung, höchstens 2 Versionen")
    publish("0.2.0")
    run_starter()
    s = state()
    check("v0.2.0 aktuell, v0.1.0 als Rückfall", s["current"] == "0.2.0" and s["previous"] == "0.1.0", str(s))
    publish("0.3.0")
    run_starter()
    check("Nach 3 Versionen genau 2 Ordner", versions() == ["0.2.0", "0.3.0"], str(versions()))

    print("\nTest 6: Absturz vor dem Hauptmenü")
    publish("0.4.0", kind="crash")
    code, _ = run_starter()
    s = state()
    check("Rollback auf v0.3.0, Rückfall v0.2.0 wiederhergestellt",
          s["current"] == "0.3.0" and s["previous"] == "0.2.0", str(s))
    check("v0.4.0 auf Fehlerliste und gelöscht", "0.4.0" in s["bad_versions"] and "0.4.0" not in versions())
    check("Danach normal beendet", code == 0, f"code={code}")
    run_starter()
    check("Fehlerhafte Version wird nicht erneut installiert",
          state()["current"] == "0.3.0" and "steht auf der Fehlerliste" in log_text())

    print("\nRandfall: neue Version hängt und wird zweimal von Steam beendet")
    publish("0.5.0", kind="hang")
    for attempt in (1, 2):
        proc = start_bg()
        started = wait_for_log("Starte Stonehub v0.5.0", attempt)
        os.killpg(proc.pid, signal.SIGKILL)
        proc.wait()
        check(f"Versuch {attempt}: v0.5.0 gestartet und abgeschossen", started)
    code, _ = run_starter()
    s = state()
    check("Beim nächsten Start Rollback auf v0.3.0", s["current"] == "0.3.0" and "0.5.0" in s["bad_versions"], str(s))
    check("Grund protokolliert", "Hauptmenü 2-mal nicht erreicht" in log_text())
    check("Danach normal beendet", code == 0)

    print("\nTest 5 + Paketprüfungen")
    publish("0.6.0", bad_sha=True)
    run_starter()
    check("Falsche Prüfsumme -> nicht installiert", state()["current"] == "0.3.0" and "Prüfsumme falsch" in log_text())
    check("Kein Download-Rest", not list((SH / "tmp").glob("download*")))
    publish("0.6.1", pkg_version="9.9.9")
    run_starter()
    check("Paket mit falscher VERSION -> nicht installiert",
          state()["current"] == "0.3.0" and "Release heißt v0.6.1" in log_text())
    check("…und kein halber Ordner", not any(v.startswith("0.6.1") for v in versions()), str(versions()))
    publish("0.6.2", zip_state="new")
    run_starter()
    check("Noch nicht fertig hochgeladene Datei -> ignoriert", state()["current"] == "0.3.0")
    publish("0.6.3", size=10**15)
    run_starter()
    check("Zu wenig Speicherplatz -> nicht installiert",
          state()["current"] == "0.3.0" and "Zu wenig Speicherplatz" in log_text())

    print("\nTest 3: Offline-Start und Zeitlimit")
    code, dt = run_starter(url="http://127.0.0.1:1/latest.json")
    check("Offline: installierte Version startet", code == 0 and state()["current"] == "0.3.0")
    silent = silent_server()
    t0 = time.time()
    code, dt = run_starter(url=f"http://127.0.0.1:{silent.getsockname()[1]}/latest.json")
    lines = [l for l in log_text().splitlines() if "Update-Check fehlgeschlagen nach" in l]
    ms = int(lines[-1].split("nach ")[1].split(" ms")[0]) if lines else -1
    check("Server antwortet nicht: Abbruch nach 3 s", 2900 <= ms <= 3500, f"{ms} ms")
    check("…und Spiel startet trotzdem", code == 0)
    silent.close()

    print("\nTest 4: Download bleibt hängen + Aufräumen")
    publish("0.7.0", hang=True)
    run_starter()
    check("Abbruch nach 15 s ohne Daten, alte Version läuft",
          state()["current"] == "0.3.0" and "15 s keine Daten" in log_text())
    (SH / "tmp" / "download.part").write_bytes(b"rest")
    (SH / "tmp" / ".versteckt").write_text("x")
    os.symlink(CANARY, SH / "tmp" / "link-in-tmp")
    os.symlink(CANARY, SH / "versions" / "9.9.9")
    publish("0.3.0")
    run_starter()
    left = sorted(p.name for p in (SH / "tmp").iterdir())
    check("tmp/ aufgeräumt (auch versteckte Dateien und Links)", set(left) <= {"launch", "action"}, str(left))
    check("Fremder Link in versions/ entfernt", not os.path.lexists(SH / "versions" / "9.9.9"))
    check("Ziel der Links unangetastet", canary_ok())

    print("\nRandfall: unbestätigte Version wird durch neuere ersetzt")
    publish("0.8.0", kind="exit0")
    run_starter()
    s = state()
    check("v0.8.0 installiert, aber unbestätigt", s["current"] == "0.8.0" and s["unconfirmed"] == "0.8.0", str(s))
    publish("0.9.0")
    run_starter()
    s = state()
    check("v0.8.0 gelöscht, Rückfall bleibt die bewährte v0.3.0",
          s["current"] == "0.9.0" and s["previous"] == "0.3.0" and "0.8.0" not in versions(), str(s))

    print("\nTest 9: „Jetzt nach Updates suchen“")
    publish("0.10.0", kind="exit10once")
    run_starter()
    log = log_text()
    check("Exit-Code 10 erkannt, Update-Suche, Neustart",
          "Update-Suche aus dem Menü angefordert" in log and log.count("Starte Stonehub v0.10.0") >= 2)

    print("\nTest 8: Logs bleiben klein")
    publish("0.11.0", kind="spam")
    run_starter()
    glog = SH / "logs" / "stonehub.log"
    check("Spiel-Log trotz 3 MB Ausgabe ≤ 1 MB", glog.stat().st_size <= 1_048_576 + 200, str(glog.stat().st_size))
    check("Kürzung im Log vermerkt", "Log-Limit erreicht" in glog.read_text(errors="replace"))
    check("Spiel lief trotzdem normal", state()["current"] == "0.11.0" and state()["unconfirmed"] == "")
    run_starter()
    check("Spiel-Log beim nächsten Start rotiert", (SH / "logs" / "stonehub.log.1").exists())
    with open(SH / "logs" / "starter.log", "a") as f:
        f.write("x" * 1_500_000 + "\n")
    run_starter()
    sizes = {p.name: p.stat().st_size for p in (SH / "logs").iterdir()}
    check("starter.log rotiert, aktuelle Datei klein",
          sizes.get("starter.log", 0) < 1_048_576 and "starter.log.1" in sizes, str(sizes))
    for _ in range(4):
        with open(SH / "logs" / "starter.log", "a") as f:
            f.write("x" * 1_100_000 + "\n")
        run_starter()
    names = sorted(p.name for p in (SH / "logs").iterdir() if p.name.startswith("starter.log"))
    check("Höchstens 3 alte starter.log-Dateien", names == ["starter.log", "starter.log.1", "starter.log.2",
                                                            "starter.log.3"], str(names))

    print("\nRandfall: state.json kaputt / Rechte fehlen / Oberfläche fehlt")
    before = versions()
    (SH / "state.json").write_text("{kaputt")
    code, _ = run_starter()
    s = state()
    check("Zustand aus versions/ wiederhergestellt (neueste = aktuell, zweitneueste = Rückfall)",
          s["current"] == before[-1] and s["previous"] == before[-2], f"{before} -> {s}")
    check("Dabei keine Version gelöscht", versions() == before, f"{before} -> {versions()}")
    check("Spiel lief und hat bestätigt", code == 0 and s["unconfirmed"] == "")
    os.chmod(SH / "versions" / "0.11.0" / "stonehub.x86_64", 0o644)
    code, _ = run_starter()
    check("Fehlendes Ausführrecht wird repariert", code == 0 and "Ausführrecht gesetzt" in log_text())
    shutil.move(SH / "starter-ui.x86_64", SH / "ui.bak")
    code, _ = run_starter()
    check("Oberfläche fehlt -> Spiel startet trotzdem", code == 0 and "ohne Update-Prüfung" in log_text())
    shutil.move(SH / "ui.bak", SH / "starter-ui.x86_64")

    print("\nRandfall: Doppelstart")
    first = start_bg()
    wait_for_log("Start – Starter", log_text().count("Start – Starter") + 1)
    t0 = time.time()
    code, dt = run_starter()
    first.wait(timeout=60)
    check("Zweiter Start bricht sofort ab", code == 0 and dt < 2 and "läuft bereits" in log_text(), f"{dt:.1f} s")

    print("\nRandfall: Endlosschleife")
    publish("0.12.0", kind="exit10always")
    code, _ = run_starter(timeout=300)
    check("Nach 20 Durchläufen Abbruch", code == 1 and "Zu viele Neustarts" in log_text(), f"code={code}")

    publish("0.12.1")
    run_starter()

    print("\nPrivates Repository mit Update-Schlüssel")
    key_file = SH / "schluessel"
    private = f"{BASE}/api/latest.json"
    publish("0.12.2")
    code, _ = run_starter(url=private)
    check("Ohne Schlüssel: kein Update, Spiel startet trotzdem",
          code == 0 and state()["current"] == "0.12.1" and "Updates brauchen einen Schlüssel" in log_text())
    key_file.write_text(OLD_KEY + "\n")
    code, _ = run_starter(url=private)
    check("Abgelaufener Schlüssel: Hinweis, Spiel startet trotzdem",
          code == 0 and state()["current"] == "0.12.1" and "abgelaufen oder ungültig" in log_text())
    key_file.write_text(OTHER_KEY + "\n")
    code, _ = run_starter(url=private)
    check("Schlüssel für ein anderes Repository: eigener Hinweis", code == 0 and "nicht lesen" in log_text())
    key_file.write_text("kaputt\r\nX-Injected: 1\n")
    code, _ = run_starter(url=private)
    check("Unbrauchbare Schlüsseldatei stört nicht", code == 0 and state()["current"] == "0.12.1")
    key_file.write_text(OLD_KEY + "\n")
    run_starter()
    check("Öffentliches Repository: abgelaufener Schlüssel stört nicht", state()["current"] == "0.12.2")
    publish("0.12.3")
    key_file.write_text(GOOD_KEY + "\n")
    run_starter(url=private)
    check("Gültiger Schlüssel: Update installiert", state()["current"] == "0.12.3", state()["current"])
    check("Schlüssel geht nie an den Download-Server", STORE_AUTH == [None, None], str(STORE_AUTH))
    check("Keine Erinnerung, solange er lange gilt", "läuft am" not in log_text())
    KEY_EXPIRES[0] = time.strftime("%Y-%m-%d %H:%M:%S UTC", time.gmtime(time.time() + 5 * 86400))
    code, _ = run_starter(url=private)
    check("Erinnerung kurz vor dem Ablauf", code == 0 and "Der Update-Schlüssel läuft am" in log_text())
    check("Schlüssel steht nie im Log", not any(k in log_text() for k in (GOOD_KEY, OTHER_KEY, OLD_KEY)))
    key_file.unlink()

    print("\nHTTPS mit Zertifikatsprüfung")
    ca, ctx = make_test_ca()
    https = start_server(ctx)
    hbase = f"https://127.0.0.1:{https.server_address[1]}"
    publish("0.13.0", base=hbase, name="tls.json")
    run_starter(url=f"{hbase}/tls.json")
    check("Unbekanntes Zertifikat wird abgelehnt",
          state()["current"] == "0.12.3" and "TLS-Fehler" in log_text(), state()["current"])
    run_starter(url=f"{hbase}/tls.json", extra={"STONEHUB_CA_BUNDLE": str(ca)})
    check("Mit passender CA: Update über HTTPS installiert", state()["current"] == "0.13.0", state()["current"])

    print("\nAllgemein")
    check("Spielstand nie angefasst", save.read_text() == "Spielstand")
    check("Dateien außerhalb von ~/Stonehub nie angefasst", canary_ok())
    vers = versions()
    check("Höchstens 2 Versionen nach Bestätigung", len(vers) <= 2, str(vers))
    before_state = (SH / "state.json").read_text()
    p = subprocess.run(["bash", str(INSTALLER)], env=env(), capture_output=True, text=True, stdin=subprocess.DEVNULL)
    check("Erneute Installation behält Versionen und Zustand",
          p.returncode == 0 and versions() == vers and (SH / "state.json").read_text() == before_state)

    failed = [r for r in RESULTS if not r[1]]
    print(f"\n{len(RESULTS) - len(failed)}/{len(RESULTS)} Prüfungen bestanden")
    if failed:
        print("Log-Auszug:\n" + log_text()[-4000:])
    HTTP.shutdown()
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
