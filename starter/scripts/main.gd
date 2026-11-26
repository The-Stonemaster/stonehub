extends Control
## Stonehub-Starter: Update-Logik und Statusanzeige.
## Vollständige Beschreibung: spezifikation/starter.md (Projekt „Vibedeck“).
##
## Wird vom Shell-Skript `stonehub-starter` in einem dieser Modi aufgerufen
## (Argumente nach `--`):
##   --mode=start      Cleanup, Update-Check, ggf. Update, schreibt tmp/launch
##   --mode=check      wie start, aber mit Meldung „aktuell“ / „keine Verbindung“ (Menüpunkt)
##   --mode=rollback   zeigt die Rollback-Meldung, schreibt tmp/launch
##   --mode=post --exit-code=N   (headless) wertet das Spielende aus, schreibt tmp/action
##
## Ergebnisdateien für das Skript:
##   tmp/launch  – Versionsnummer, die gestartet werden soll (leer = nichts startbar)
##   tmp/action  – check | rollback | quit:<code>

const API_URL := "https://api.github.com/repos/The-Stonemaster/stonehub/releases/latest"
const CHECK_TIMEOUT := 3.0
const SHA_TIMEOUT := 10.0
const STALL_TIMEOUT := 15.0
const NOTICE_TIME := 1.5
const OFFLINE_NOTICE_TIME := 0.3  # kurz, damit der Offline-Start ≈ 3,5 s bleibt
const LOG_MAX_BYTES := 1024 * 1024
const LOG_KEEP := 3
const GAME_EXE := "stonehub.x86_64"
const EXIT_CHECK_UPDATES := 10
const USER_AGENT := "Stonehub-Starter/1.0"

var home := ""
var mode := "start"
var exit_code := 0
var api_url := API_URL
var state := {}

var status_label: Label
var progress_bg: Panel
var progress_fill: ColorRect
var progress_text: Label


func _ready() -> void:
	_parse_args()
	home = OS.get_environment("STONEHUB_HOME")
	if home == "":
		home = OS.get_environment("HOME").path_join("Stonehub")
	var override := OS.get_environment("STONEHUB_UPDATE_URL")  # nur für Tests
	if override != "":
		api_url = override
	for sub in ["versions", "tmp", "logs"]:
		DirAccess.make_dir_recursive_absolute(home.path_join(sub))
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


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.trim_prefix("--mode=")
		elif a.begins_with("--exit-code="):
			exit_code = int(a.trim_prefix("--exit-code="))


func _path(rel: String) -> String:
	return home.path_join(rel)


# --- Ablauf: Start / manueller Check ----------------------------------------

func _run_update(manual: bool) -> void:
	_cleanup_start()
	var current: String = state["current"]
	_log("INFO", "Start (Modus %s), installiert: %s" % [mode, current if current != "" else "keine"])
	_set_status("Suche nach Updates…")

	var t0 := Time.get_ticks_msec()
	var info := await _fetch_latest()
	_log("INFO", "Update-Check: %d ms" % (Time.get_ticks_msec() - t0))

	if info.is_empty():
		if current == "":
			_log("ERROR", "Erste Installation ohne Verbindung nicht möglich")
			await _notice("Erste Installation braucht eine Internetverbindung", 3.0)
			_finish_launch("")
			return
		if manual:
			await _notice("Keine Verbindung", NOTICE_TIME)
		else:
			await _notice("Keine Verbindung – starte v%s" % current, OFFLINE_NOTICE_TIME)
	else:
		var latest: String = info["version"]
		if latest in state["bad_versions"]:
			_log("WARN", "v%s steht auf der Fehlerliste – wird nicht installiert" % latest)
			if manual:
				await _notice("Stonehub ist aktuell (v%s)" % current, NOTICE_TIME)
		elif current == "" or _is_newer(latest, current):
			_log("INFO", "Neue Version gefunden: v%s" % latest)
			await _install(info)
		else:
			_log("INFO", "Keine neue Version (neueste: v%s)" % latest)
			if manual:
				await _notice("Stonehub ist aktuell (v%s)" % current, NOTICE_TIME)

	if state["current"] == "":
		await _notice("Erste Installation fehlgeschlagen – bitte später erneut starten", 3.0)
	_finish_launch(state["current"])


func _run_rollback() -> void:
	await _notice("Neue Version abgestürzt – zurück zu v%s" % state["current"], NOTICE_TIME)
	_cleanup_start()
	_finish_launch(state["current"])


func _finish_launch(version: String) -> void:
	_write_file(_path("tmp/launch"), version)
	get_tree().quit(0)


# --- Ablauf: nach Spielende (headless) ---------------------------------------

func _run_post() -> void:
	var ready_file := _path("tmp/ready")
	var was_ready := FileAccess.file_exists(ready_file)
	var current: String = state["current"]

	if was_ready and state["unconfirmed"] != "":
		_log("INFO", "v%s bestätigt (Hauptmenü wurde angezeigt)" % state["unconfirmed"])
		state["unconfirmed"] = ""
		for old in state["retired"]:
			_remove_version(old, "ältere Version")
		state["retired"] = []
		_save_state()

	var action := ""
	if exit_code == EXIT_CHECK_UPDATES:
		_log("INFO", "Update-Suche aus dem Menü angefordert")
		action = "check"
	elif exit_code == 0:
		action = "quit:0"
	elif state["unconfirmed"] != "" and not was_ready and state["previous"] != "":
		var bad := current
		_log("ERROR", "v%s ist vor dem Hauptmenü abgestürzt (Code %d) – Rollback auf v%s" % [bad, exit_code, state["previous"]])
		state["bad_versions"].append(bad)
		state["current"] = state["previous"]
		var retired: Array = state["retired"]
		state["previous"] = retired.pop_back() if retired.size() > 0 else ""
		state["unconfirmed"] = ""
		_save_state()
		_remove_version(bad, "fehlerhafte Version")
		action = "rollback"
	else:
		_log("ERROR", "Stonehub v%s mit Code %d beendet" % [current, exit_code])
		action = "quit:%d" % exit_code

	DirAccess.remove_absolute(ready_file)
	_write_file(_path("tmp/action"), action)


# --- Update-Check -----------------------------------------------------------

## Liefert {version, zip_url, sha_url, size} oder {} bei Fehler/Timeout.
func _fetch_latest() -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = CHECK_TIMEOUT
	add_child(http)
	var err := http.request(api_url, _headers(true))
	if err != OK:
		_log("WARN", "Update-Check konnte nicht starten (Fehler %d)" % err)
		http.queue_free()
		return {}
	var res: Array = await http.request_completed
	http.queue_free()
	var result: int = res[0]
	var code: int = res[1]
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_log("WARN", "Update-Check fehlgeschlagen (Ergebnis %d, HTTP %d)" % [result, code])
		return {}
	var data = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY or not data.has("tag_name"):
		_log("WARN", "Update-Check: unerwartete Antwort")
		return {}
	var version := str(data["tag_name"]).trim_prefix("v")
	if not _is_valid_version(version):
		_log("WARN", "Update-Check: ungültige Versionsnummer '%s'" % version)
		return {}
	var zip_name := "stonehub-%s.zip" % version
	var info := {"version": version, "zip_url": "", "sha_url": "", "size": 0}
	for asset in data.get("assets", []):
		if asset.get("name") == zip_name:
			info["zip_url"] = asset.get("browser_download_url", "")
			info["size"] = int(asset.get("size", 0))
		elif asset.get("name") == zip_name + ".sha256":
			info["sha_url"] = asset.get("browser_download_url", "")
	if info["zip_url"] == "" or info["sha_url"] == "":
		_log("WARN", "Release v%s ohne passende Dateien (%s + .sha256)" % [version, zip_name])
		return {}
	return info


func _headers(api: bool) -> PackedStringArray:
	var h := PackedStringArray(["User-Agent: " + USER_AGENT])
	if api:
		h.append("Accept: application/vnd.github+json")
	return h


# --- Installation -----------------------------------------------------------

func _install(info: Dictionary) -> void:
	var version: String = info["version"]
	var current: String = state["current"]
	var fallback := "starte v%s" % current if current != "" else "kein Start möglich"

	var free := DirAccess.open(home).get_space_left()
	var needed: int = info["size"] * 3
	if free < needed:
		_log("WARN", "Zu wenig Speicherplatz: frei %d MB, benötigt %d MB" % [free / 1048576, needed / 1048576])
		await _notice("Zu wenig Speicherplatz – " + fallback, NOTICE_TIME)
		return

	var expected := await _fetch_sha(info["sha_url"])
	if expected == "":
		await _notice("Update fehlgeschlagen – " + fallback, NOTICE_TIME)
		return

	var part := _path("tmp/download.part")
	var t0 := Time.get_ticks_msec()
	if not await _download(info["zip_url"], part, info["size"], version):
		DirAccess.remove_absolute(part)
		await _notice("Update fehlgeschlagen – " + fallback, NOTICE_TIME)
		return
	var bytes := FileAccess.open(part, FileAccess.READ).get_length()
	_log("INFO", "Download v%s: %d KB in %d ms" % [version, bytes / 1024, Time.get_ticks_msec() - t0])

	var actual := FileAccess.get_sha256(part)
	if actual != expected:
		_log("ERROR", "Prüfsumme falsch (erwartet %s, erhalten %s)" % [expected, actual])
		DirAccess.remove_absolute(part)
		await _notice("Update fehlgeschlagen – " + fallback, NOTICE_TIME)
		return
	_log("INFO", "Prüfsumme ok")

	_set_status("Installiere…")
	_set_progress(-1.0)
	await _await_drawn()
	var staging := _path("versions/%s.tmp" % version)
	var target := _path("versions/" + version)
	_remove_dir(staging)
	if not _extract(part, staging):
		_remove_dir(staging)
		DirAccess.remove_absolute(part)
		await _notice("Update fehlgeschlagen – " + fallback, NOTICE_TIME)
		return
	DirAccess.remove_absolute(part)
	_remove_dir(target)
	if DirAccess.rename_absolute(staging, target) != OK:
		_log("ERROR", "Umbenennen nach %s fehlgeschlagen" % target)
		_remove_dir(staging)
		await _notice("Update fehlgeschlagen – " + fallback, NOTICE_TIME)
		return

	if current != "":
		if state["previous"] != "":
			state["retired"].append(state["previous"])
		state["previous"] = current
		state["unconfirmed"] = version
	state["current"] = version
	_save_state()
	_log("INFO", "v%s installiert" % version)


func _fetch_sha(url: String) -> String:
	var http := HTTPRequest.new()
	http.timeout = SHA_TIMEOUT
	add_child(http)
	if http.request(url, _headers(false)) != OK:
		http.queue_free()
		return ""
	var res: Array = await http.request_completed
	http.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		_log("WARN", "Prüfsummen-Datei nicht ladbar (Ergebnis %d, HTTP %d)" % [res[0], res[1]])
		return ""
	var text := (res[3] as PackedByteArray).get_string_from_utf8().strip_edges()
	var sha := text.split(" ", false)[0].to_lower() if text != "" else ""
	if sha.length() != 64:
		_log("WARN", "Prüfsummen-Datei ungültig")
		return ""
	return sha


func _download(url: String, dest: String, total: int, version: String) -> bool:
	var http := HTTPRequest.new()
	http.download_file = dest
	http.use_threads = true
	add_child(http)
	var done := [false]
	var outcome := [0, 0]
	http.request_completed.connect(func(result, code, _h, _b):
		outcome[0] = result
		outcome[1] = code
		done[0] = true)
	if http.request(url, _headers(false)) != OK:
		http.queue_free()
		return false
	var last_bytes := -1
	var last_change := Time.get_ticks_msec()
	while not done[0]:
		await get_tree().create_timer(0.2).timeout
		var now_bytes := http.get_downloaded_bytes()
		if now_bytes != last_bytes:
			last_bytes = now_bytes
			last_change = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - last_change > STALL_TIMEOUT * 1000:
			_log("WARN", "Download abgebrochen: %d s keine Daten" % int(STALL_TIMEOUT))
			http.cancel_request()
			http.queue_free()
			return false
		var size_total := http.get_body_size()
		if size_total <= 0:
			size_total = total
		var ratio := clampf(float(now_bytes) / size_total, 0.0, 1.0) if size_total > 0 else 0.0
		_set_status("Lade v%s … %d %%" % [version, int(ratio * 100)])
		_set_progress(ratio)
	http.queue_free()
	if outcome[0] != HTTPRequest.RESULT_SUCCESS or outcome[1] != 200:
		_log("WARN", "Download fehlgeschlagen (Ergebnis %d, HTTP %d)" % [outcome[0], outcome[1]])
		return false
	return true


func _extract(zip_path: String, dest: String) -> bool:
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		_log("ERROR", "ZIP lässt sich nicht öffnen")
		return false
	DirAccess.make_dir_recursive_absolute(dest)
	for entry in zip.get_files():
		if entry.begins_with("/") or ".." in entry.split("/"):
			_log("ERROR", "Ungültiger Pfad im ZIP: %s" % entry)
			zip.close()
			return false
		var out := dest.path_join(entry)
		if entry.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(out)
			continue
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f == null:
			_log("ERROR", "Datei nicht schreibbar: %s" % out)
			zip.close()
			return false
		f.store_buffer(zip.read_file(entry))
		f.close()
		if entry.ends_with(".x86_64") or entry.ends_with(".sh"):
			OS.execute("chmod", ["+x", out])
	zip.close()
	if not FileAccess.file_exists(dest.path_join(GAME_EXE)):
		_log("ERROR", "Paket enthält kein %s" % GAME_EXE)
		return false
	return true


# --- Cleanup ----------------------------------------------------------------

func _cleanup_start() -> void:
	var tmp := _path("tmp")
	var removed := 0
	for f in DirAccess.get_files_at(tmp):
		DirAccess.remove_absolute(tmp.path_join(f))
		removed += 1
	for d in DirAccess.get_directories_at(tmp):
		_remove_dir(tmp.path_join(d))
		removed += 1
	if removed > 0:
		_log("INFO", "Cleanup: %d Reste in tmp/ gelöscht" % removed)

	var keep: Array = [state["current"], state["previous"]]
	keep.append_array(state["retired"])  # bleiben bis zur Bestätigung der neuen Version
	for d in DirAccess.get_directories_at(_path("versions")):
		if d.ends_with(".tmp") or not (d in keep):
			_remove_version(d, "nicht mehr benötigt")


func _remove_version(version: String, reason: String) -> void:
	if version == "":
		return
	var dir := _path("versions/" + version)
	if DirAccess.dir_exists_absolute(dir):
		_remove_dir(dir)
		_log("INFO", "Cleanup: versions/%s gelöscht (%s)" % [version, reason])


func _remove_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	for d in DirAccess.get_directories_at(path):
		_remove_dir(path.path_join(d))
	DirAccess.remove_absolute(path)


# --- Zustand (state.json) ---------------------------------------------------

func _load_state() -> void:
	state = {"current": "", "previous": "", "unconfirmed": "", "retired": [], "bad_versions": []}
	var file := _path("state.json")
	if not FileAccess.file_exists(file):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(file))
	if typeof(data) != TYPE_DICTIONARY:
		_log("ERROR", "state.json unlesbar – starte mit leerem Zustand")
		return
	for k in state.keys():
		if data.has(k) and typeof(data[k]) == typeof(state[k]):
			state[k] = data[k]
	# Nur Versionen merken, deren Ordner es noch gibt.
	for k in ["current", "previous"]:
		if state[k] != "" and not DirAccess.dir_exists_absolute(_path("versions/" + state[k])):
			_log("WARN", "versions/%s fehlt – Eintrag '%s' entfernt" % [state[k], k])
			state[k] = ""
	if state["current"] == "" and state["previous"] != "":
		state["current"] = state["previous"]
		state["previous"] = ""


## Atomar: erst in state.json.tmp schreiben, dann umbenennen.
func _save_state() -> void:
	var file := _path("state.json")
	_write_file(file + ".tmp", JSON.stringify(state, "\t"))
	DirAccess.rename_absolute(file + ".tmp", file)


# --- Hilfsfunktionen --------------------------------------------------------

func _is_valid_version(v: String) -> bool:
	var parts := v.split(".")
	if parts.size() != 3:
		return false
	for p in parts:
		if not p.is_valid_int():
			return false
	return true


func _is_newer(a: String, b: String) -> bool:
	if not _is_valid_version(b):
		return true
	var pa := a.split(".")
	var pb := b.split(".")
	for i in 3:
		if int(pa[i]) != int(pb[i]):
			return int(pa[i]) > int(pb[i])
	return false


func _write_file(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()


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
	var t := Time.get_datetime_string_from_system(false, true)
	f.store_line("%s [%s] %s" % [t, level, msg])
	f.close()


func _rotate_log(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() <= LOG_MAX_BYTES:
		return
	f.close()
	DirAccess.remove_absolute("%s.%d" % [path, LOG_KEEP])
	for i in range(LOG_KEEP - 1, 0, -1):
		var src := "%s.%d" % [path, i]
		if FileAccess.file_exists(src):
			DirAccess.rename_absolute(src, "%s.%d" % [path, i + 1])
	DirAccess.rename_absolute(path, path + ".1")


# --- Statusanzeige ----------------------------------------------------------

func _build_ui() -> void:
	var title := StonehubStyle.make_title("STONEHUB", 64)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	add_child(title)
	title.size = Vector2(800, 90)
	title.position = Vector2(240, 250)

	status_label = StonehubStyle.make_label("", 28)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(status_label)
	status_label.size = Vector2(1000, 44)
	status_label.position = Vector2(140, 400)

	progress_bg = StonehubStyle.make_panel()
	add_child(progress_bg)
	progress_bg.size = Vector2(560, 12)
	progress_bg.position = Vector2(360, 470)
	progress_fill = ColorRect.new()
	progress_fill.color = StonehubStyle.ACCENT
	progress_bg.add_child(progress_fill)
	progress_fill.position = Vector2(2, 2)
	progress_fill.size = Vector2(0, 8)
	progress_bg.visible = false


func _set_status(text: String) -> void:
	if status_label:
		status_label.text = text


## ratio 0..1 zeigt den Balken, < 0 blendet ihn aus.
func _set_progress(ratio: float) -> void:
	if progress_bg == null:
		return
	progress_bg.visible = ratio >= 0.0
	if ratio >= 0.0:
		progress_fill.size.x = (progress_bg.size.x - 4) * ratio


func _notice(text: String, seconds: float) -> void:
	_set_status(text)
	_set_progress(-1.0)
	await get_tree().create_timer(seconds).timeout


## Wartet, bis das aktuelle Bild sicher gezeichnet ist (funktioniert auch ohne Bildschirm).
func _await_drawn() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
