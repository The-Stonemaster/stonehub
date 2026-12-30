class_name GGPlant
extends RefCounted
## Waschanlage: Aufgabebunker (fängt, was Muldenkipper, Lader und Bagger hineinkippen) → Rüttelrost/Sieb/Trommel
## → Waschrinnen (halten das Gold fest, bis sie voll sind) → Austrag der Waschberge auf die Halde.
## Mengen und Gold gehen nie verloren: Was die Rinne nicht hält, liegt in den Waschbergen (lässt sich erneut
## waschen).
##
## Automatik (Ausbauten, siehe GGDefs.UPGRADES):
##   fuellstand   startet/stoppt nach Füllstand des Bunkers
##   rinnenauto   leert die Rinne von selbst (kurzer Halt), Gold kommt in den Tresor
##   vorrat       Vorratsbunker an der Kippbühne mit Zuteilband zum Aufgabebunker (grossbunker: größer, schneller)
##   haldenband2  langes Haldenband (höhere, entferntere Halde), schwenkband: verteilt über einen Bogen
## Halde zu hoch (erreicht den Abwurf) → Anlage stoppt, bis jemand sie mit Lader oder Raupe abträgt.
##
## Rechnet im festen Takt (step). Die Darstellung (GGSiteArt) liest den Zustand.

signal cleaned(grams: float)
signal state_changed

const CLEAN_TIME := 40.0          ## Rinne von Hand leeren: Anlage steht so lange (s)
const AUTO_CLEAN_TIME := 8.0
const FINES := 0.1                ## Anteil Feinstoff, der mit dem Wasser in den Klärteich geht
const TAILS_CHUNK := 0.012        ## Waschberge fallen in Klumpen vom Band (m³)
const BUNKER_RATE := 30.0         ## Zuteilband Vorratsbunker (m³/h), Großbunker doppelt
const BUNKER_CAP := 40.0
const BIG_BUNKER_CAP := 150.0

var terrain: GGTerrain
var level := 1
var upgrades := {}                ## id → true
var hopper := GGBin.new()
var bunker: GGBin = null
var switch_on := false            ## Schalter (ohne Füllstandsautomatik)
var auto := true                  ## Füllstandsautomatik eingeschaltet (wenn vorhanden)
var running := false              ## läuft gerade (Ergebnis)
var sluice_gold := 0.0            ## Gold in den Rinnen (g)
var cleaning := 0.0               ## Restzeit der Rinnenreinigung (s)
var auto_cleaning := false
var blocked := false              ## Halde reicht bis an den Abwurf
var sluice_full := false
var feed_now := 0.0               ## Durchsatz gerade (m³/h, Anzeige und Ton)
var bunker_feed_now := 0.0
var stacker_angle := 0.0          ## Schwenkband: Winkel (rad) um den Drehpunkt
var _stacker_dir := 1.0
var _tails_vol := 0.0
var _nr_hopper := 0                ## Nummern der Trichter in der Erdphysik
var _nr_bunker := 0
var _tails_gold := 0.0
# Statistik
var washed_total := 0.0           ## gewaschen (m³)
var gold_in_total := 0.0          ## Gold im aufgegebenen Material (g)
var gold_recovered_total := 0.0   ## in der Rinne festgehalten (g)
var tails_total := 0.0


func setup(t: GGTerrain) -> void:
	terrain = t
	_nr_hopper = t.soil.add_bin()
	_nr_bunker = t.soil.add_bin()
	_apply_level()


func has(id: String) -> bool:
	return upgrades.has(id)


func def() -> Dictionary:
	return GGDefs.plant(level)


func rate_m3h() -> float:
	return float(def()["rate"])


func sluice_cap() -> float:
	return float(def()["sluice"])


func recovery() -> float:
	var r := float(def()["recovery"])
	if has("matten"):
		r += 0.05
	if has("goldraum"):
		r += 0.05
	if has("feinrinne"):
		r += 0.04
	return minf(r, 0.97)


## Stufe oder Ausbauten geändert: Bunkergrößen anpassen (Inhalt bleibt).
func _apply_level() -> void:
	var p := GGMap.HOPPER_POS
	var hh := hopper_half()
	hopper.setup("Aufgabebunker", _opening(p, hh), GGMap.PLATFORM_Y + 0.2, 0.6,
		float(def()["hopper"]))
	if has("vorrat"):
		if bunker == null:
			bunker = GGBin.new()
		var b := GGMap.BUNKER_POS
		var half := bunker_half()
		bunker.setup("Vorratsbunker", _opening(b, half),
			GGMap.PLATFORM_Y + 0.2, -0.6, BIG_BUNKER_CAP if has("grossbunker") else BUNKER_CAP)
	state_changed.emit()


## Öffnung samt Rutschblech, das den Spalt zur Anschlagkante schließt (GGSiteArt._chute)
static func _opening(p: Vector3, half: Vector2) -> Rect2:
	var x0 := minf(p.x - half.x, GGMap.PLATFORM.end.x)
	return Rect2(x0, p.z - half.y, p.x + half.x - x0, half.y * 2.0)


## Halbe Öffnung des Vorratsbunkers (x, z)
func bunker_half() -> Vector2:
	return Vector2(2.6, 3.9) if not has("grossbunker") else Vector2(3.4, 5.0)


## Halbe Öffnung des Aufgabebunkers (x, z) je Stufe
func hopper_half() -> Vector2:
	return Vector2(1.7 + (level - 1) * 0.35, 2.2 + (level - 1) * 0.35)


func set_level(lv: int) -> void:
	level = clampi(lv, 1, GGDefs.PLANTS.size())
	_apply_level()


func add_upgrade(id: String) -> void:
	upgrades[id] = true
	_apply_level()


## Vor dem Takt der Erdphysik: Trichter auf den freien Platz einstellen
func open_bins() -> void:
	hopper.open(terrain.soil, _nr_hopper)
	if bunker != null:
		bunker.open(terrain.soil, _nr_bunker)


## Nach dem Takt der Erdphysik: Hineingefallenes übernehmen
func collect() -> void:
	hopper.collect(terrain.soil, _nr_hopper)
	if bunker != null:
		bunker.collect(terrain.soil, _nr_bunker)


## Abwurfpunkt der Waschberge (Welt)
func discharge_point() -> Vector3:
	if has("schwenkband"):
		var piv := GGMap.STACKER_PIVOT
		var tip := GGMap.TAILS_LONG
		var r := Vector2(tip.x - piv.x, tip.z - piv.z).length()
		var a := atan2(tip.z - piv.z, tip.x - piv.x) + stacker_angle
		return Vector3(piv.x + cos(a) * r, tip.y + 0.6, piv.z + sin(a) * r)
	if has("haldenband2"):
		return GGMap.TAILS_LONG
	return GGMap.TAILS_SHORT


## Läuft die Anlage (Schalter bzw. Automatik), unabhängig von Reinigung und Halde?
func wants_run() -> bool:
	if has("fuellstand") and auto:
		return hopper.vol > 0.02
	return switch_on


func start_clean() -> bool:
	if cleaning > 0.0 or sluice_gold < 0.5:
		return false
	cleaning = CLEAN_TIME
	auto_cleaning = false
	state_changed.emit()
	return true


func step(dt: float) -> void:
	# Zuteilband vom Vorratsbunker
	bunker_feed_now = 0.0
	if bunker != null and bunker.vol > 0.0 and hopper.vol < hopper.cap * 0.85:
		var r := BUNKER_RATE * (2.0 if has("grossbunker") else 1.0) / 3600.0
		var got := bunker.take(minf(r * dt, hopper.cap * 0.85 - hopper.vol))
		if float(got[0]) > 0.0:
			hopper.add(float(got[0]), float(got[1]), int(got[2]))
			bunker_feed_now = float(got[0]) / dt * 3600.0
	# Reinigung der Rinnen
	if cleaning > 0.0:
		cleaning -= dt
		running = false
		feed_now = 0.0
		if cleaning <= 0.0:
			cleaning = 0.0
			var g := sluice_gold
			sluice_gold = 0.0
			sluice_full = false
			cleaned.emit(g)
			state_changed.emit()
		return
	if has("rinnenauto") and sluice_gold >= sluice_cap() * 0.85:
		cleaning = AUTO_CLEAN_TIME
		auto_cleaning = true
		state_changed.emit()
		return
	# Halde: reicht sie bis an den Abwurf, steht die Anlage
	var dp := discharge_point()
	var was_blocked := blocked
	blocked = terrain.height_at(dp.x, dp.z) > dp.y - 0.35
	if blocked != was_blocked:
		state_changed.emit()
	var run := wants_run() and not blocked
	if run != running:
		running = run
		state_changed.emit()
	feed_now = 0.0
	if not running:
		return
	if has("schwenkband"):
		stacker_angle += _stacker_dir * 0.05 * dt
		if absf(stacker_angle) > 0.6:
			_stacker_dir = -signf(stacker_angle)
	var r := rate_m3h() / 3600.0
	var t := hopper.take(r * dt)
	var v := float(t[0])
	if v <= 0.0:
		return
	var g := float(t[1])
	feed_now = v / dt * 3600.0
	washed_total += v
	gold_in_total += g
	var rec := g * recovery()
	var space := maxf(0.0, sluice_cap() - sluice_gold)
	if rec > space:
		rec = space
		if not sluice_full:
			sluice_full = true
			state_changed.emit()
	sluice_gold += rec
	gold_recovered_total += rec
	_tails_vol += v * (1.0 - FINES)
	_tails_gold += g - rec
	if _tails_vol >= TAILS_CHUNK:
		var spread := Vector3(randf() - 0.5, 0, randf() - 0.5)
		terrain.soil.spawn(dp + spread * 0.35, Vector3(1.2, -0.4, 0) + spread * 0.6, _tails_vol, _tails_gold, GGDefs.Kind.WASCH, 0.24)
		tails_total += _tails_vol
		_tails_vol = 0.0
		_tails_gold = 0.0


## Kurzbeschreibung des Zustands (Anzeige)
func status_text() -> String:
	if cleaning > 0.0:
		return ("Rinne wird geleert (%d s)" if not auto_cleaning else "Rinnen-Automatik leert (%d s)") % int(ceilf(cleaning))
	if blocked:
		return "Halde zu hoch – abtragen!"
	if running:
		return "Läuft – %s m³/h" % GGDefs.num1(feed_now)
	if wants_run():
		return "Bereit"
	if has("fuellstand") and auto:
		return "Wartet auf Material"
	return "Aus"


func to_dict() -> Dictionary:
	return {
		"stufe": level, "ausbauten": upgrades.keys(), "schalter": switch_on, "automatik": auto,
		"rinne": sluice_gold, "reinigung": cleaning, "auto_reinigung": auto_cleaning,
		"aufgabe": hopper.to_dict(), "vorrat": bunker.to_dict() if bunker != null else {},
		"schwenk": stacker_angle, "rest": [_tails_vol, _tails_gold],
		"stat": [washed_total, gold_in_total, gold_recovered_total, tails_total],
	}


func from_dict(d: Dictionary) -> void:
	level = clampi(int(d.get("stufe", 1)), 1, GGDefs.PLANTS.size())
	upgrades.clear()
	var ups = d.get("ausbauten", [])
	if ups is Array:
		for u in ups:
			if not GGDefs.upgrade(str(u)).is_empty():
				upgrades[str(u)] = true
	_apply_level()
	switch_on = bool(d.get("schalter", false))
	auto = bool(d.get("automatik", true))
	sluice_gold = clampf(float(d.get("rinne", 0.0)), 0.0, sluice_cap())
	cleaning = clampf(float(d.get("reinigung", 0.0)), 0.0, CLEAN_TIME)
	auto_cleaning = bool(d.get("auto_reinigung", false))
	var hd = d.get("aufgabe", {})
	if hd is Dictionary:
		hopper.from_dict(hd)
	var bd = d.get("vorrat", {})
	if bunker != null and bd is Dictionary:
		bunker.from_dict(bd)
	stacker_angle = clampf(float(d.get("schwenk", 0.0)), -0.6, 0.6)
	var rest = d.get("rest", [])
	if rest is Array and rest.size() == 2:
		_tails_vol = maxf(0.0, float(rest[0]))
		_tails_gold = maxf(0.0, float(rest[1]))
	var st = d.get("stat", [])
	if st is Array and st.size() == 4:
		washed_total = maxf(0.0, float(st[0]))
		gold_in_total = maxf(0.0, float(st[1]))
		gold_recovered_total = maxf(0.0, float(st[2]))
		tails_total = maxf(0.0, float(st[3]))


## Gold, das gerade in der Anlage steckt (Bunker, Rinne, Reste) – für die Goldbilanz der Tests.
func gold_inside() -> float:
	return hopper.gold + (bunker.gold if bunker != null else 0.0) + sluice_gold + _tails_gold


func vol_inside() -> float:
	return hopper.vol + (bunker.vol if bunker != null else 0.0) + _tails_vol
