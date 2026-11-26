extends Control
## Stonehub-Starter: Update-Logik und Statusanzeige.
## Beschreibung: spezifikation/starter.md (Projekt „Vibedeck“).
##
## Aufruf durch das Skript `stonehub-starter` (Argumente nach `--`):
##   --mode=start                Aufräumen, Update-Check, ggf. Update; schreibt tmp/launch
##   --mode=check                wie start, mit Rückmeldung „aktuell“ / „keine Verbindung“
##   --mode=rollback             Rollback-Meldung; schreibt tmp/launch
##   --mode=post --exit-code=N   (headless) wertet das Spielende aus; schreibt tmp/action
##
## Ergebnisdateien für das Skript:
##   tmp/launch – zu startende Version (leer = nichts startbar)
##   tmp/action – check | rollback | quit:<code>
##
## Nur für Tests: STONEHUB_UPDATE_URL (andere Update-Quelle, erlaubt auch http)
##                STONEHUB_CA_BUNDLE  (andere Zertifikatsdatei)

const API_URL := "https://api.github.com/repos/The-Stonemaster/stonehub/releases/latest"
const SYSTEM_CA_BUNDLE := "/etc/ssl/certs/ca-certificates.crt"
const GAME_EXE := "stonehub.x86_64"
const USER_AGENT := "Stonehub-Starter"

const CHECK_TIMEOUT := 3.0
const SHA_TIMEOUT := 10.0
const STALL_TIMEOUT := 15.0
const NOTICE_TIME := 1.5
const SHORT_NOTICE_TIME := 0.3   # Offline-Hinweis beim Start: kurz, damit der Start ≈ 3,5 s bleibt
const FAIL_NOTICE_TIME := 3.0    # erste Installation nicht möglich

const API_BODY_LIMIT := 1048576
const SHA_BODY_LIMIT := 4096
const LOG_MAX_BYTES := 1048576
const LOG_KEEP := 3
const EXIT_CHECK_UPDATES := 10
const MAX_UNCONFIRMED_STARTS := 2  # so oft darf eine neue Version ohne Hauptmenü enden (z. B. Hänger)
const STATE_SCHEMA := 1
const PERM_EXEC := 0x40            # Ausführrecht für den Besitzer (0100)
const PERM_755 := 0x1ED            # rwxr-xr-x (0755)

const ERR_UPDATE := "Update fehlgeschlagen"
const ERR_SPACE := "Zu wenig Speicherplatz"

enum Check { OK, OFFLINE, NO_RELEASE, FAILED }

const OFFLINE_RESULTS := [
	HTTPRequest.RESULT_CANT_CONNECT,
	HTTPRequest.RESULT_CANT_RESOLVE,
	HTTPRequest.RESULT_CONNECTION_ERROR,
	HTTPRequest.RESULT_NO_RESPONSE,
	HTTPRequest.RESULT_TIMEOUT,
]

var home := ""
var mode := "start"
var exit_code := 0
var api_url := API_URL
var test_source := false
var state := {}
var tls_options: TLSOptions

var status_label: Label
var progress: ProgressBar


func _ready() -> void:
	_parse_args()
	home = _resolve_home()
	if home == "":
		printerr("HOME ist nicht gesetzt – Abbruch")
		get_tree().quit(1)
		return
	var override := OS.get_environment("STONEHUB_UPDATE_URL")
	if override != "":
		api_url = override
		test_source = true
	for sub in ["versions", "tmp", "logs"]:
		DirAccess.make_dir_recursive_absolute(_path(sub))
	_load_state()

	if mode == "post":
		_run_post()
		get_tree().quit(0)
		return

	_rotate_log(_path("logs/starter.log"))
	_rotate_log(_path("logs/stonehub.log"))
	_build_ui()
	await _await_drawn()
	match mode:
		"check":
			await _run_update(true)
		"rollback":
			await _run_rollback()
		_:
			await _run_update(false)


func _draw() -> void:
	StonehubStyle.draw_background(self, size)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.trim_prefix("--mode=")
		elif a.begins_with("--exit-code="):
			var value := a.trim_prefix("--exit-code=")
			exit_code = value.to_int() if value.is_valid_int() else 1


## ~/Stonehub. Leerer String, wenn HOME fehlt oder nicht absolut ist.
func _resolve_home() -> String:
	var user_home := OS.get_environment("HOME").simplify_path()
	if user_home == "" or not user_home.is_absolute_path():
		return ""
	return user_home.path_join("Stonehub")


func _path(rel: String) -> String:
	return home.path_join(rel)


func _starter_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "?"))


# --- Ablauf: Start / manueller Check -----------------------------------------

func _run_update(manual: bool) -> void:
	_cleanup_start()
	_log("INFO", "Start – Starter v%s, Modus %s, installiert: %s" % [_starter_version(), mode, _v(state["current"])])
	await _check_failed_starts()
	_set_status("Suche nach Updates…")

	var info := await _fetch_latest()
	var current: String = state["current"]
	match info["status"]:
		Check.OFFLINE:
			if current == "":
				_log("ERROR", "Erste Installation nicht möglich: keine Verbindung")
				await _notice("Erste Installation braucht eine Internetverbindung", FAIL_NOTICE_TIME)
			elif manual:
				await _notice("Keine Verbindung", NOTICE_TIME)
			else:
				await _notice("Keine Verbindung – starte v%s" % current, SHORT_NOTICE_TIME)
		Check.NO_RELEASE:
			if current == "":
				await _notice("Kein Stonehub-Release gefunden – bitte später erneut starten", FAIL_NOTICE_TIME)
			else:
				await _notice("Update-Prüfung fehlgeschlagen – starte v%s" % current, NOTICE_TIME)
		Check.FAILED:
			if current == "":
				await _notice("Installation fehlgeschlagen – bitte später erneut starten", FAIL_NOTICE_TIME)
			else:
				await _notice("Update-Prüfung fehlgeschlagen – starte v%s" % current, NOTICE_TIME)
		Check.OK:
			var latest: String = info["version"]
			if latest in state["bad_versions"]:
				_log("WARN", "v%s steht auf der Fehlerliste – wird nicht installiert" % latest)
				if manual:
					await _notice("Stonehub ist aktuell (v%s)" % current, NOTICE_TIME)
			elif current == "" or _is_newer(latest, current):
				_log("INFO", "Neue Version gefunden: v%s" % latest)
				var error := await _install(info)
				if error != "":
					if state["current"] == "":
						await _notice(("%s – bitte später erneut starten" % error) if error == ERR_SPACE
								else "Installation fehlgeschlagen – bitte später erneut starten", FAIL_NOTICE_TIME)
					else:
						await _notice("%s – starte v%s" % [error, state["current"]], NOTICE_TIME)
			else:
				_log("INFO", "Keine neue Version (neueste: v%s)" % latest)
				if manual:
					await _notice("Stonehub ist aktuell (v%s)" % current, NOTICE_TIME)

	_finish_launch(state["current"])


func _run_rollback() -> void:
	_cleanup_start()
	await _notice("Neue Version abgestürzt – zurück zu v%s" % state["current"], NOTICE_TIME)
	_finish_launch(state["current"])


## Eine neue Version, die mehrfach ohne Hauptmenü endete (z. B. Hänger, von Steam beendet),
## wird wie ein Absturz behandelt.
func _check_failed_starts() -> void:
	var cur: String = state["current"]
	if cur == "" or state["unconfirmed"] != cur or state["previous"] == "":
		return
	if int(state["attempts"]) < MAX_UNCONFIRMED_STARTS:
		return
	_rollback("hat das Hauptmenü %d-mal nicht erreicht" % int(state["attempts"]))
	await _notice("Neue Version abgestürzt – zurück zu v%s" % state["current"], NOTICE_TIME)


func _finish_launch(version: String) -> void:
	if version != "":
		_make_executable(_path("versions/%s/%s" % [version, GAME_EXE]))
		if state["unconfirmed"] == version:
			state["attempts"] = int(state["attempts"]) + 1
			_save_state()
	if not _write_file(_path("tmp/launch"), version):
		_log("ERROR", "tmp/launch konnte nicht geschrieben werden")
	get_tree().quit(0)


# --- Ablauf: nach Spielende (headless) -----------------------------------------

func _run_post() -> void:
	var current: String = state["current"]
	var was_ready := _read_ready(current)
	if was_ready and current != "" and state["unconfirmed"] == current:
		_confirm(current)

	var action := ""
	if exit_code == EXIT_CHECK_UPDATES:
		_log("INFO", "Update-Suche aus dem Menü angefordert")
		action = "check"
	elif exit_code == 0:
		action = "quit:0"
	elif current != "" and state["unconfirmed"] == current and not was_ready and state["previous"] != "":
		_rollback("ist vor dem Hauptmenü abgestürzt (Code %d)" % exit_code)
		action = "rollback"
	else:
		_log("ERROR", "Stonehub %s mit Code %d beendet" % [_v(current), exit_code])
		action = "quit:%d" % exit_code

	_rm(_path("tmp/ready"))
	if not _write_file(_path("tmp/action"), action):
		_log("ERROR", "tmp/action konnte nicht geschrieben werden")


func _read_ready(current: String) -> bool:
	var file := _path("tmp/ready")
	if not FileAccess.file_exists(file):
		return false
	var content := FileAccess.get_file_as_string(file).strip_edges()
	if content != current:
		_log("WARN", "Bereit-Signal gehört nicht zur aktuellen Version ('%s' statt v%s)" % [content, current])
		return false
	return true


func _confirm(version: String) -> void:
	_log("INFO", "v%s bestätigt (Hauptmenü wurde angezeigt)" % version)
	var old: Array = state["retired"].duplicate()
	state["unconfirmed"] = ""
	state["attempts"] = 0
	state["retired"] = []
	_save_state()
	for v in old:
		_remove_version(v, "ältere Version")


func _rollback(reason: String) -> void:
	var bad: String = state["current"]
	var target: String = state["previous"]
	_log("ERROR", "v%s %s – Rollback auf v%s" % [bad, reason, target])
	if not (bad in state["bad_versions"]):
		state["bad_versions"].append(bad)
	state["current"] = target
	var retired: Array = state["retired"]
	state["previous"] = retired.pop_back() if retired.size() > 0 else ""
	state["unconfirmed"] = ""
	state["attempts"] = 0
	_save_state()
	_remove_version(bad, "fehlerhafte Version")


# --- Update-Check -----------------------------------------------------------

## {status: Check, version, zip_url, sha_url, size}
func _fetch_latest() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var r := await _http_get(api_url, CHECK_TIMEOUT, API_BODY_LIMIT, true)
	var ms := Time.get_ticks_msec() - t0
	if r["result"] != HTTPRequest.RESULT_SUCCESS:
		_log("WARN", "Update-Check fehlgeschlagen nach %d ms: %s" % [ms, _result_text(r["result"])])
		return {"status": Check.OFFLINE if r["result"] in OFFLINE_RESULTS else Check.FAILED}
	if r["code"] == 404:
		_log("WARN", "Update-Check: kein Release vorhanden (HTTP 404)")
		return {"status": Check.NO_RELEASE}
	if r["code"] != 200:
		_log("WARN", "Update-Check: HTTP %d nach %d ms" % [r["code"], ms])
		return {"status": Check.FAILED}
	_log("INFO", "Update-Check: %d ms" % ms)

	var data = JSON.parse_string((r["body"] as PackedByteArray).get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		_log("WARN", "Update-Check: Antwort ist kein gültiges JSON")
		return {"status": Check.FAILED}
	var version := str(data.get("tag_name", "")).strip_edges().trim_prefix("v").trim_prefix("V")
	if not _is_valid_version(version):
		_log("WARN", "Update-Check: ungültige Versionsnummer '%s'" % str(data.get("tag_name", "")))
		return {"status": Check.FAILED}

	var zip_name := "stonehub-%s.zip" % version
	var info := {"status": Check.OK, "version": version, "zip_url": "", "sha_url": "", "size": 0}
	var assets = data.get("assets", [])
	if typeof(assets) != TYPE_ARRAY:
		assets = []
	for asset in assets:
		if typeof(asset) != TYPE_DICTIONARY:
			continue
		var name := str(asset.get("name", ""))
		var url := str(asset.get("browser_download_url", ""))
		var uploaded := str(asset.get("state", "uploaded")) == "uploaded"
		if not uploaded or not _url_allowed(url):
			continue
		if name == zip_name:
			info["zip_url"] = url
			var asset_size = asset.get("size", 0)
			info["size"] = maxi(int(asset_size), 0) if typeof(asset_size) in [TYPE_INT, TYPE_FLOAT] else 0
		elif name == zip_name + ".sha256":
			info["sha_url"] = url
	if info["zip_url"] == "" or info["sha_url"] == "":
		_log("WARN", "Release v%s ohne passende Dateien (%s und %s.sha256 nötig)" % [version, zip_name, zip_name])
		return {"status": Check.FAILED}
	return info


func _url_allowed(url: String) -> bool:
	return url.begins_with("https://") or (test_source and url.begins_with("http://"))


func _headers(api: bool) -> PackedStringArray:
	var h := PackedStringArray(["User-Agent: %s/%s" % [USER_AGENT, _starter_version()]])
	if api:
		h.append("Accept: application/vnd.github+json")
	return h


## Zertifikate: bevorzugt die des Systems (werden mit SteamOS aktualisiert), sonst die eingebauten.
func _tls() -> TLSOptions:
	if tls_options != null:
		return tls_options
	tls_options = TLSOptions.client()
	var bundle := OS.get_environment("STONEHUB_CA_BUNDLE")
	if bundle == "":
		bundle = SYSTEM_CA_BUNDLE
	if FileAccess.file_exists(bundle):
		var cert := X509Certificate.new()
		if cert.load(bundle) == OK:
			tls_options = TLSOptions.client(cert)
		else:
			_log("WARN", "Zertifikate aus %s nicht ladbar – nutze eingebaute" % bundle)
	return tls_options


func _http_get(url: String, timeout: float, body_limit: int, api: bool) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = timeout
	http.body_size_limit = body_limit
	http.set_tls_options(_tls())
	add_child(http)
	if http.request(url, _headers(api)) != OK:
		http.queue_free()
		return {"result": HTTPRequest.RESULT_REQUEST_FAILED, "code": 0, "body": PackedByteArray()}
	var r: Array = await http.request_completed
	http.queue_free()
	return {"result": r[0], "code": r[1], "body": r[3]}


func _result_text(result: int) -> String:
	match result:
		HTTPRequest.RESULT_CANT_CONNECT: return "keine Verbindung"
		HTTPRequest.RESULT_CANT_RESOLVE: return "Adresse nicht auflösbar"
		HTTPRequest.RESULT_CONNECTION_ERROR: return "Verbindungsfehler"
		HTTPRequest.RESULT_NO_RESPONSE: return "keine Antwort"
		HTTPRequest.RESULT_TIMEOUT: return "Zeitüberschreitung"
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: return "TLS-Fehler (Zertifikat/Uhrzeit?)"
		HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED: return "Antwort zu groß"
		HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED: return "zu viele Weiterleitungen"
		HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN, HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
			return "Datei nicht schreibbar"
	return "Fehler %d" % result


# --- Installation -----------------------------------------------------------

## Leerer String bei Erfolg, sonst ERR_UPDATE / ERR_SPACE.
func _install(info: Dictionary) -> String:
	var version: String = info["version"]
	var total: int = info["size"]
	var protected: Array = [state["current"], state["previous"]] + state["retired"]
	if version in protected:
		_log("ERROR", "v%s ist bereits als installiert eingetragen – Update übersprungen" % version)
		return ERR_UPDATE

	var dir := DirAccess.open(home)
	if dir == null:
		_log("ERROR", "%s nicht lesbar" % home)
		return ERR_UPDATE
	var free := dir.get_space_left()
	var needed := maxi(total, 1) * 3
	if free < needed:
		_log("WARN", "Zu wenig Speicherplatz: frei %d MB, benötigt %d MB" % [free / 1048576, needed / 1048576])
		return ERR_SPACE

	var expected := await _fetch_sha(info["sha_url"])
	if expected == "":
		return ERR_UPDATE

	var part := _path("tmp/download.part")
	var t0 := Time.get_ticks_msec()
	if not await _download(info["zip_url"], part, total, version):
		_rm(part)
		return ERR_UPDATE
	_log("INFO", "Download v%s: %d KB in %.1f s" % [version, _file_size(part) / 1024, (Time.get_ticks_msec() - t0) / 1000.0])

	var actual := FileAccess.get_sha256(part)
	if actual != expected:
		_log("ERROR", "Prüfsumme falsch (erwartet %s, erhalten %s)" % [expected, actual])
		_rm(part)
		return ERR_UPDATE
	_log("INFO", "Prüfsumme ok")

	_set_status("Installiere…")
	_set_progress(-1.0)
	await _await_drawn()
	var staging := _path("versions/%s.tmp" % version)
	var target := _path("versions/" + version)
	_rm(staging)
	var extracted := _extract(part, staging, version)
	_rm(part)
	if not extracted:
		_rm(staging)
		return ERR_UPDATE
	_rm(target)
	if DirAccess.rename_absolute(staging, target) != OK:
		_log("ERROR", "Umbenennen nach versions/%s fehlgeschlagen" % version)
		_rm(staging)
		return ERR_UPDATE
	_apply_install(version)
	_log("INFO", "v%s installiert" % version)
	return ""


## Zustand nach erfolgreicher Installation. „previous“ ist immer eine bestätigte Version.
func _apply_install(version: String) -> void:
	var current: String = state["current"]
	var unproven := ""
	if current != "":
		if state["unconfirmed"] == current:
			unproven = current  # nie bestätigt – kein Rückfallziel, wird ersetzt
		else:
			if state["previous"] != "":
				state["retired"].append(state["previous"])
			state["previous"] = current
	state["current"] = version
	state["unconfirmed"] = version
	state["attempts"] = 0
	state["bad_versions"] = state["bad_versions"].filter(func(b): return _is_newer(b, version))
	_save_state()
	if unproven != "":
		_remove_version(unproven, "nie bestätigt, durch v%s ersetzt" % version)


func _fetch_sha(url: String) -> String:
	var r := await _http_get(url, SHA_TIMEOUT, SHA_BODY_LIMIT, false)
	if r["result"] != HTTPRequest.RESULT_SUCCESS or r["code"] != 200:
		_log("WARN", "Prüfsummen-Datei nicht ladbar (%s, HTTP %d)" % [_result_text(r["result"]), r["code"]])
		return ""
	var text := (r["body"] as PackedByteArray).get_string_from_utf8().strip_edges()
	var parts := text.replace("\t", " ").replace("\n", " ").split(" ", false)
	var sha := parts[0].to_lower() if parts.size() > 0 else ""
	if sha.length() != 64 or not sha.is_valid_hex_number(false):
		_log("WARN", "Prüfsummen-Datei ungültig")
		return ""
	return sha


func _download(url: String, dest: String, total: int, version: String) -> bool:
	var http := HTTPRequest.new()
	http.download_file = dest
	http.use_threads = true
	http.accept_gzip = false
	http.download_chunk_size = 1048576
	http.body_size_limit = total + 1048576 if total > 0 else 2147483648
	http.set_tls_options(_tls())
	add_child(http)
	var done := [false]
	var outcome := [HTTPRequest.RESULT_REQUEST_FAILED, 0]
	http.request_completed.connect(func(result: int, code: int, _h, _b):
		outcome[0] = result
		outcome[1] = code
		done[0] = true)
	if http.request(url, _headers(false)) != OK:
		_log("WARN", "Download konnte nicht starten")
		http.queue_free()
		return false
	var last_bytes := -1
	var last_change := Time.get_ticks_msec()
	while not done[0]:
		await get_tree().create_timer(0.2).timeout
		var bytes := http.get_downloaded_bytes()
		if bytes != last_bytes:
			last_bytes = bytes
			last_change = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - last_change > STALL_TIMEOUT * 1000:
			_log("WARN", "Download abgebrochen: %d s keine Daten" % int(STALL_TIMEOUT))
			http.cancel_request()
			http.queue_free()
			return false
		var size_total := http.get_body_size()
		if size_total <= 0:
			size_total = total
		var ratio := clampf(float(bytes) / size_total, 0.0, 1.0) if size_total > 0 else 0.0
		_set_status("Lade v%s … %d %%" % [version, int(ratio * 100)])
		_set_progress(ratio)
	http.queue_free()
	if outcome[0] != HTTPRequest.RESULT_SUCCESS or outcome[1] != 200:
		_log("WARN", "Download fehlgeschlagen (%s, HTTP %d)" % [_result_text(outcome[0]), outcome[1]])
		return false
	return true


func _extract(zip_path: String, dest: String, version: String) -> bool:
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		_log("ERROR", "ZIP lässt sich nicht öffnen")
		return false
	var files := zip.get_files()
	if not files.has(GAME_EXE) or not files.has("VERSION"):
		_log("ERROR", "Paket unvollständig (%s und VERSION nötig)" % GAME_EXE)
		zip.close()
		return false
	var pkg_version := zip.read_file("VERSION").get_string_from_utf8().strip_edges()
	if pkg_version != version:
		_log("ERROR", "Paket enthält v%s, Release heißt v%s – nicht installiert" % [pkg_version, version])
		zip.close()
		return false
	DirAccess.make_dir_recursive_absolute(dest)
	for entry in files:
		if entry == "" or entry.begins_with("/") or entry.contains("\\") or ".." in entry.split("/"):
			_log("ERROR", "Ungültiger Pfad im Paket: %s" % entry)
			zip.close()
			return false
		var out := dest.path_join(entry)
		if entry.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(out)
			continue
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f == null:
			_log("ERROR", "Datei nicht schreibbar: %s" % entry)
			zip.close()
			return false
		var ok := f.store_buffer(zip.read_file(entry))
		f.close()
		if not ok:
			_log("ERROR", "Schreiben fehlgeschlagen (Speicher voll?): %s" % entry)
			zip.close()
			return false
		if entry.ends_with(".x86_64") or entry.ends_with(".sh"):
			_make_executable(out)
	zip.close()
	return true


func _make_executable(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var perms := FileAccess.get_unix_permissions(path)
	if perms & PERM_EXEC == 0:
		if FileAccess.set_unix_permissions(path, perms | PERM_755) == OK:
			_log("INFO", "Ausführrecht gesetzt: %s" % path.trim_prefix(home + "/"))
		else:
			_log("ERROR", "Ausführrecht nicht setzbar: %s" % path)


# --- Aufräumen ----------------------------------------------------------------

func _cleanup_start() -> void:
	var tmp := _path("tmp")
	var leftovers := DirAccess.get_files_at(tmp).size() + DirAccess.get_directories_at(tmp).size()
	_rm(tmp)  # komplett, inkl. versteckter Dateien
	DirAccess.make_dir_recursive_absolute(tmp)
	if leftovers > 0:
		_log("INFO", "Cleanup: %d Reste in tmp/ gelöscht" % leftovers)
	_rm(_path("state.json.tmp"))

	var keep: Array = [state["current"], state["previous"]] + state["retired"]
	var versions := _path("versions")
	for d in DirAccess.get_directories_at(versions):
		if not (d in keep):
			_remove_version(d, "unvollständig" if d.ends_with(".tmp") else "nicht mehr benötigt")
	for f in DirAccess.get_files_at(versions):
		_remove_version(f, "keine Version")


func _remove_version(name: String, reason: String) -> void:
	if name == "" or name.contains("/"):
		return
	var p := _path("versions/" + name)
	if _exists(p):
		_rm(p)
		_log("INFO", "Cleanup: versions/%s gelöscht (%s)" % [name, reason])


## Löscht Dateien/Ordner ausschließlich innerhalb von ~/Stonehub. `rm -rf` folgt keinen
## Symlinks: ein Link wird entfernt, sein Ziel bleibt unangetastet.
func _rm(path: String) -> void:
	var p := path.simplify_path()
	if not p.begins_with(home + "/"):
		_log("ERROR", "Löschen außerhalb von %s verweigert: %s" % [home, p])
		return
	if not _exists(p):
		return
	var out := []
	if OS.execute("rm", ["-rf", "--", p], out, true) != 0:
		_log("WARN", "Löschen fehlgeschlagen: %s %s" % [p, "".join(out).strip_edges()])


func _exists(p: String) -> bool:
	if FileAccess.file_exists(p) or DirAccess.dir_exists_absolute(p):
		return true
	var parent := DirAccess.open(p.get_base_dir())
	return parent != null and parent.is_link(p)  # auch Links, deren Ziel fehlt


# --- Zustand (state.json) -------------------------------------------------------

func _default_state() -> Dictionary:
	return {"schema": STATE_SCHEMA, "current": "", "previous": "", "unconfirmed": "",
			"attempts": 0, "retired": [], "bad_versions": []}


func _load_state() -> void:
	state = _default_state()
	var file := _path("state.json")
	if not FileAccess.file_exists(file):
		_recover_state("state.json fehlt")
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(file))
	if typeof(data) != TYPE_DICTIONARY:
		_recover_state("state.json unlesbar")
		return
	for k in ["current", "previous", "unconfirmed"]:
		state[k] = _clean_version(data.get(k, ""))
	var attempts = data.get("attempts", 0)
	state["attempts"] = maxi(int(attempts), 0) if typeof(attempts) in [TYPE_INT, TYPE_FLOAT] else 0
	for k in ["retired", "bad_versions"]:
		var list: Array = []
		var raw = data.get(k, [])
		if typeof(raw) == TYPE_ARRAY:
			for v in raw:
				var c := _clean_version(v)
				if c != "" and not (c in list):
					list.append(c)
		state[k] = list
	_normalize_state()


## Macht den Zustand widerspruchsfrei und passend zu den vorhandenen Ordnern.
func _normalize_state() -> void:
	var changed := false
	for k in ["current", "previous"]:
		if state[k] != "" and not _version_installed(state[k]):
			_log("WARN", "versions/%s fehlt oder ist unvollständig – Eintrag '%s' entfernt" % [state[k], k])
			state[k] = ""
			changed = true
	if state["previous"] != "" and state["previous"] == state["current"]:
		state["previous"] = ""
		changed = true
	var retired: Array = state["retired"].filter(func(v):
		return _version_installed(v) and v != state["current"] and v != state["previous"])
	if retired.size() != state["retired"].size():
		state["retired"] = retired
		changed = true
	if state["current"] == "":
		if state["previous"] == "":
			if not _installed_versions().is_empty():
				_recover_state("Zustand ohne gültige Version")
			elif changed:
				_save_state()
			return
		state["current"] = state["previous"]
		state["previous"] = state["retired"].pop_back() if state["retired"].size() > 0 else ""
		state["unconfirmed"] = ""
		changed = true
	if state["unconfirmed"] != "" and state["unconfirmed"] != state["current"]:
		state["unconfirmed"] = ""
		changed = true
	if state["unconfirmed"] == "" and int(state["attempts"]) != 0:
		state["attempts"] = 0
		changed = true
	if changed:
		_save_state()


## Baut den Zustand aus versions/ neu auf: neueste = aktuell (unbestätigt), zweitneueste = vorherig.
func _recover_state(reason: String) -> void:
	state = _default_state()
	var found := _installed_versions()
	if found.is_empty():
		if reason != "state.json fehlt":
			_log("WARN", "%s – keine installierte Version gefunden" % reason)
		return
	state["current"] = found[0]
	if found.size() > 1:
		state["previous"] = found[1]
		state["unconfirmed"] = found[0]
	_log("WARN", "%s – Zustand aus versions/ wiederhergestellt (aktuell v%s, vorherig %s)"
			% [reason, found[0], ("v" + found[1]) if found.size() > 1 else "keine"])
	_save_state()


func _installed_versions() -> Array:
	var list: Array = []
	for d in DirAccess.get_directories_at(_path("versions")):
		if _is_valid_version(d) and _version_installed(d):
			list.append(d)
	list.sort_custom(func(a, b): return _is_newer(a, b))
	return list


func _version_installed(v: String) -> bool:
	return _is_valid_version(v) and FileAccess.file_exists(_path("versions/%s/%s" % [v, GAME_EXE]))


func _clean_version(v) -> String:
	if typeof(v) != TYPE_STRING:
		return ""
	var s := (v as String).strip_edges()
	return s if _is_valid_version(s) else ""


## Atomar: erst state.json.tmp schreiben, nur bei Erfolg umbenennen.
func _save_state() -> bool:
	var file := _path("state.json")
	var tmp := file + ".tmp"
	if not _write_file(tmp, JSON.stringify(state, "\t") + "\n"):
		_log("ERROR", "state.json konnte nicht geschrieben werden (Speicher voll?)")
		_rm(tmp)
		return false
	if DirAccess.rename_absolute(tmp, file) != OK:
		_log("ERROR", "state.json konnte nicht ersetzt werden")
		return false
	return true


# --- Hilfsfunktionen ------------------------------------------------------------

func _is_valid_version(v: String) -> bool:
	var parts := v.split(".")
	if parts.size() != 3:
		return false
	for p in parts:
		if p == "" or p.length() > 6 or not p.is_valid_int() or p.begins_with("-") or p.begins_with("+"):
			return false
	return true


## true, wenn a neuer als b ist (SemVer, numerisch).
func _is_newer(a: String, b: String) -> bool:
	if not _is_valid_version(a):
		return false
	if not _is_valid_version(b):
		return true
	var pa := a.split(".")
	var pb := b.split(".")
	for i in 3:
		if pa[i].to_int() != pb[i].to_int():
			return pa[i].to_int() > pb[i].to_int()
	return false


func _v(version: String) -> String:
	return ("v" + version) if version != "" else "keine"


func _file_size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f else 0


func _write_file(path: String, text: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(text)
	f.flush()
	ok = ok and f.get_error() == OK
	f.close()
	return ok


func _log(level: String, msg: String) -> void:
	var path := _path("logs/starter.log")
	var f: FileAccess
	if FileAccess.file_exists(path):
		f = FileAccess.open(path, FileAccess.READ_WRITE)
		if f:
			f.seek_end()
	else:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_line("%s [%s] %s" % [Time.get_datetime_string_from_system(false, true), level, msg])
	f.close()


func _rotate_log(path: String) -> void:
	if _file_size(path) <= LOG_MAX_BYTES:
		return
	_rm("%s.%d" % [path, LOG_KEEP])
	for i in range(LOG_KEEP - 1, 0, -1):
		var src := "%s.%d" % [path, i]
		if FileAccess.file_exists(src):
			DirAccess.rename_absolute(src, "%s.%d" % [path, i + 1])
	DirAccess.rename_absolute(path, path + ".1")


# --- Statusanzeige ------------------------------------------------------------

func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 30)
	center.add_child(box)

	var title := StonehubStyle.make_title("STONEHUB", 64)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	status_label = StonehubStyle.make_label("", 28)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(1000, 0)
	box.add_child(status_label)

	progress = StonehubStyle.make_progress_bar()
	progress.custom_minimum_size = Vector2(560, 12)
	progress.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	progress.modulate.a = 0.0  # unsichtbar, behält aber seinen Platz (kein Springen des Texts)
	box.add_child(progress)


func _set_status(text: String) -> void:
	if status_label:
		status_label.text = text


## ratio 0..1 zeigt den Balken, < 0 blendet ihn aus.
func _set_progress(ratio: float) -> void:
	if progress == null:
		return
	progress.modulate.a = 1.0 if ratio >= 0.0 else 0.0
	if ratio >= 0.0:
		progress.value = ratio


func _notice(text: String, seconds: float) -> void:
	_set_status(text)
	_set_progress(-1.0)
	await get_tree().create_timer(seconds).timeout


## Wartet, bis das aktuelle Bild sicher gezeichnet ist (funktioniert auch ohne Bildschirm).
func _await_drawn() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
