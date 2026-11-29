class_name WWRecipes
extends RefCounted
## Rezepte (Rezeptliste wie in Konsolenfassungen klassischer Würfel-Sandboxspiele) und der Ofen.
##
## Ein Rezept: {out, n, ins: [[Gegenstand oder #Gruppe, Anzahl], …], station: "" | "werkbank", cat}
## Ohne Station geht es überall (wie das kleine 2×2-Raster), sonst nur an einer Werkbank.

const SMELT_TIME := 5.0        ## Sekunden je Gegenstand im Ofen
const CATS := ["Grundlagen", "Werkzeuge", "Blöcke", "Essen", "Deko"]

const GROUPS := {
	"#bretter": ["eichenbretter", "birkenbretter", "tannenbretter"],
	"#stamm": ["eichenstamm", "birkenstamm", "tannenstamm"],
}
const GROUP_NAMES := {"#bretter": "Bretter (beliebig)", "#stamm": "Stamm (beliebig)"}

## Ofen: Zutat → Ergebnis
const SMELT := {
	"eisenerz": "eisenbarren", "golderz": "goldbarren", "sand": "glas", "pflasterstein": "stein",
	"ton": "ziegel", "rohes_hammelfleisch": "hammelbraten", "rohes_rindfleisch": "steak",
	"rohes_haehnchen": "brathaehnchen", "rohes_schweinefleisch": "schweinebraten", "ei": "spiegelei",
	"eichenstamm": "kohle", "birkenstamm": "kohle", "tannenstamm": "kohle", "tonblock": "ziegelblock",
}

static var list: Array[Dictionary] = []


static func init() -> void:
	if not list.is_empty():
		return
	WWItems.init()
	# Grundlagen (überall)
	_r("eichenbretter", 4, [["eichenstamm", 1]], "", "Grundlagen")
	_r("birkenbretter", 4, [["birkenstamm", 1]], "", "Grundlagen")
	_r("tannenbretter", 4, [["tannenstamm", 1]], "", "Grundlagen")
	_r("stock", 4, [["#bretter", 2]], "", "Grundlagen")
	_r("werkbank", 1, [["#bretter", 4]], "", "Grundlagen")
	_r("fackel", 4, [["kohle", 1], ["stock", 1]], "", "Grundlagen")
	_r("farbstoff_rot", 2, [["mohn", 1]], "", "Grundlagen")
	_r("farbstoff_gelb", 2, [["loewenzahn", 1]], "", "Grundlagen")
	_r("farbstoff_blau", 2, [["kornblume", 1]], "", "Grundlagen")
	# Werkzeuge (Werkbank)
	var mats := [["holz", "#bretter"], ["stein", "pflasterstein"], ["eisen", "eisenbarren"], ["kristall", "kristall"]]
	for m in mats:
		_r(m[0] + "_spitzhacke", 1, [[m[1], 3], ["stock", 2]], "werkbank", "Werkzeuge")
		_r(m[0] + "_axt", 1, [[m[1], 3], ["stock", 2]], "werkbank", "Werkzeuge")
		_r(m[0] + "_schaufel", 1, [[m[1], 1], ["stock", 2]], "werkbank", "Werkzeuge")
		_r(m[0] + "_hacke", 1, [[m[1], 2], ["stock", 2]], "werkbank", "Werkzeuge")
	_r("schere", 1, [["eisenbarren", 2]], "werkbank", "Werkzeuge")
	_r("eimer", 1, [["eisenbarren", 3]], "werkbank", "Werkzeuge")
	# Blöcke
	_r("ofen", 1, [["pflasterstein", 8]], "werkbank", "Blöcke")
	_r("truhe", 1, [["#bretter", 8]], "werkbank", "Blöcke")
	_r("steinziegel", 4, [["stein", 4]], "werkbank", "Blöcke")
	_r("ziegelblock", 1, [["ziegel", 4]], "werkbank", "Blöcke")
	_r("sandstein", 1, [["sand", 4]], "werkbank", "Blöcke")
	_r("tonblock", 1, [["ton", 4]], "werkbank", "Blöcke")
	_r("heuballen", 1, [["weizen", 9]], "werkbank", "Blöcke")
	_r("weizen", 9, [["heuballen", 1]], "werkbank", "Blöcke")
	_r("eisenblock", 1, [["eisenbarren", 9]], "werkbank", "Blöcke")
	_r("eisenbarren", 9, [["eisenblock", 1]], "werkbank", "Blöcke")
	_r("goldblock", 1, [["goldbarren", 9]], "werkbank", "Blöcke")
	_r("goldbarren", 9, [["goldblock", 1]], "werkbank", "Blöcke")
	_r("kristallblock", 1, [["kristall", 9]], "werkbank", "Blöcke")
	_r("kristall", 9, [["kristallblock", 1]], "werkbank", "Blöcke")
	_r("kohleblock", 1, [["kohle", 9]], "werkbank", "Blöcke")
	_r("kohle", 9, [["kohleblock", 1]], "werkbank", "Blöcke")
	# Essen
	_r("brot", 1, [["weizen", 3]], "werkbank", "Essen")
	# Deko
	_r("wolle_rot", 1, [["wolle_weiss", 1], ["farbstoff_rot", 1]], "", "Deko")
	_r("wolle_gelb", 1, [["wolle_weiss", 1], ["farbstoff_gelb", 1]], "", "Deko")
	_r("wolle_blau", 1, [["wolle_weiss", 1], ["farbstoff_blau", 1]], "", "Deko")


static func _r(out: String, n: int, ins: Array, station: String, cat: String) -> void:
	list.append({"out": out, "n": n, "ins": ins, "station": station, "cat": cat})


static func in_cat(cat: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in list:
		if r["cat"] == cat:
			out.append(r)
	return out


static func ingredient_name(id: String) -> String:
	return GROUP_NAMES[id] if GROUPS.has(id) else WWItems.name_of(id)


static func have(inv: WWItems.Inv, id: String) -> int:
	if GROUPS.has(id):
		var n := 0
		for m: String in GROUPS[id]:
			n += inv.count(m)
		return n
	return inv.count(id)


## Fehlt eine Zutat? Station: "" (überall) oder "werkbank".
static func can_craft(r: Dictionary, inv: WWItems.Inv, at_workbench: bool) -> bool:
	if r["station"] == "werkbank" and not at_workbench:
		return false
	for ing in r["ins"]:
		if have(inv, ing[0]) < int(ing[1]):
			return false
	return true


## Stellt einmal her. Gibt zurück, wie viel nicht ins Inventar passte (fällt dann vor die Füße).
static func craft(r: Dictionary, inv: WWItems.Inv, at_workbench: bool) -> int:
	if not can_craft(r, inv, at_workbench):
		return -1
	for ing in r["ins"]:
		var need := int(ing[1])
		if GROUPS.has(ing[0]):
			for m: String in GROUPS[ing[0]]:
				need -= inv.remove(m, need)
				if need <= 0:
					break
		else:
			inv.remove(ing[0], need)
	return inv.add(r["out"], int(r["n"]))


# --- Ofen -------------------------------------------------------------------------------------

## Neuer Ofen-Zustand: Plätze 0 Zutat, 1 Brennstoff, 2 Ergebnis
static func new_furnace() -> Dictionary:
	return {"art": "ofen", "inv": WWItems.Inv.new(3).to_array(), "brennt": 0.0, "brenn_max": 0.0, "fortschritt": 0.0}


static func fuel_of(id: String) -> float:
	return float(WWItems.def(id).get("fuel", 0.0)) if id != "" else 0.0


static func smelt_result(id: String) -> String:
	return SMELT.get(id, "")


## Ein Ofen-Schritt (dt Sekunden). Gibt true zurück, wenn der Ofen brennt.
static func furnace_tick(be: Dictionary, dt: float) -> bool:
	var inv := WWItems.Inv.new(3)
	inv.from_array(be.get("inv", []))
	var burn := float(be.get("brennt", 0.0))
	var prog := float(be.get("fortschritt", 0.0))
	var src := inv.ids[0] if not inv.is_empty(0) else ""
	var result := smelt_result(src)
	var out_ok := result != "" and (inv.is_empty(2) or (inv.ids[2] == result and inv.counts[2] < WWItems.stack_of(result)))
	if burn <= 0.0 and out_ok and not inv.is_empty(1) and fuel_of(inv.ids[1]) > 0.0:
		burn = fuel_of(inv.ids[1])
		be["brenn_max"] = burn
		if inv.ids[1] == "wassereimer" or inv.ids[1] == "milcheimer":
			inv.set_slot(1, "eimer", 1)
		else:
			inv.take_one(1)
	var lit := burn > 0.0
	if lit:
		burn = maxf(0.0, burn - dt)
		if out_ok:
			prog += dt
			if prog >= SMELT_TIME:
				prog = 0.0
				inv.take_one(0)
				if inv.is_empty(2):
					inv.set_slot(2, result, 1)
				else:
					inv.counts[2] += 1
		else:
			prog = 0.0
	else:
		prog = maxf(0.0, prog - dt * 2.0)
	be["inv"] = inv.to_array()
	be["brennt"] = burn
	be["fortschritt"] = prog
	return lit
