class_name AACharms
extends RefCounted
## Glücksbringer von Alge Alge Alge: Katalog und Auswertung der Wirkungen.
##
## Arten:
##   passiv  wirkt, solange er auf einem Platz liegt (nicht in der Ablage)
##   aktiv   hat Ladungen; „Aktivieren“ verbraucht eine Ladung. Ausgerüstete aktive Glücksbringer laden am
##           Rundenende wieder auf (laden je „alle“ Runden, bis zur Höchstzahl). „einmalig“: verschwindet
##           nach dem Aktivieren
##   sofort  wirkt beim Kauf und braucht keinen Platz
##
## Wirkungen passiv (fx): wert {Symbol: +n} · gewicht {Symbol: +n} · faktor {Muster oder Gruppe: +n} ·
##   glueck n · glueck_chance [Prozent, n] · funken ×n (Funkenflug häufiger) · gold ×n · ticket ×n · zinsen Prozent
##   · viele_muster [ab n Mustern, ×m]
##   · spins +n je Runde · trost [Prozent, n]: Spin ohne Muster zahlt mit dieser Chance n × Einsatz
## Wirkungen aktiv (use): glueck n (nächster Spin) · mal ×n (nächster Spin) · ohne [Symbole] (nächster Spin) ·
##   spins +n (sofort, diese Runde)
## Wirkungen sofort (use): aufladen (alle ausgerüsteten aktiven voll)
##
## IDs ändern nie ihre Bedeutung (Spielstände).

const RARITY_NAMES := ["Gewöhnlich", "Selten", "Rar"]
const RARITY_WEIGHT := [10, 5, 2]
const RARITY_COLORS := [Color8(170, 210, 255), Color8(255, 150, 240), Color8(255, 214, 90)]

const LIST := [
	# --- Symbolwerte ---
	{"id": "kirschlolli", "name": "Kirschlolli", "rar": 0, "preis": 2, "art": "passiv",
		"fx": {"wert": {"kirsche": 1}}, "text": "Kirschen +1 Wert"},
	{"id": "brausepulver", "name": "Brausepulver", "rar": 0, "preis": 2, "art": "passiv",
		"fx": {"wert": {"zitrone": 1}}, "text": "Zitronen +1 Wert"},
	{"id": "traubenzucker", "name": "Traubenzucker", "rar": 0, "preis": 3, "art": "passiv",
		"fx": {"wert": {"traube": 2}}, "text": "Trauben +2 Wert"},
	{"id": "kaugummi", "name": "Melonen-Kaugummi", "rar": 0, "preis": 3, "art": "passiv",
		"fx": {"wert": {"melone": 2}}, "text": "Melonen +2 Wert"},
	{"id": "fahrradklingel", "name": "Fahrradklingel", "rar": 1, "preis": 4, "art": "passiv",
		"fx": {"wert": {"glocke": 4}}, "text": "Glocken +4 Wert"},
	{"id": "kronkorken", "name": "Kronkorken", "rar": 0, "preis": 3, "art": "passiv",
		"fx": {"wert": {"bar": 5}}, "text": "BARs +5 Wert"},
	{"id": "anstecker", "name": "Sieben-Anstecker", "rar": 1, "preis": 4, "art": "passiv",
		"fx": {"wert": {"sieben": 6}}, "text": "Siebenen +6 Wert"},
	{"id": "aquarium", "name": "Aquarium", "rar": 1, "preis": 4, "art": "passiv",
		"fx": {"wert": {"alge": 10}}, "text": "Algen +10 Wert"},
	{"id": "obstsalat", "name": "Obstsalat", "rar": 1, "preis": 5, "art": "passiv",
		"fx": {"wert": {"kirsche": 1, "zitrone": 1, "traube": 1, "melone": 1}}, "text": "Alle Früchte +1 Wert"},
	# --- Häufigkeit ---
	{"id": "fruchtgummi", "name": "Fruchtgummi", "rar": 0, "preis": 2, "art": "passiv",
		"fx": {"gewicht": {"kirsche": 8, "zitrone": 8}}, "text": "Kirschen und Zitronen erscheinen häufiger (+8)"},
	{"id": "magnet", "name": "Hufeisenmagnet", "rar": 1, "preis": 4, "art": "passiv",
		"fx": {"gewicht": {"sieben": 10}}, "text": "Siebenen erscheinen häufiger (+10)"},
	{"id": "giesskanne", "name": "Gießkanne", "rar": 1, "preis": 4, "art": "passiv",
		"fx": {"gewicht": {"alge": 10}}, "text": "Algen erscheinen häufiger (+10)"},
	# --- Muster ---
	{"id": "lineal", "name": "Lineal", "rar": 0, "preis": 3, "art": "passiv",
		"fx": {"faktor": {"reihe": 1}}, "text": "Dreier, Vierer und Fünfer +1 Faktor"},
	{"id": "bauklotz", "name": "Bauklötze", "rar": 0, "preis": 3, "art": "passiv",
		"fx": {"faktor": {"saeule": 2}}, "text": "Säulen +2 Faktor"},
	{"id": "skateboard", "name": "Skateboard", "rar": 0, "preis": 3, "art": "passiv",
		"fx": {"faktor": {"schraege": 2}}, "text": "Schrägen +2 Faktor"},
	{"id": "blitz", "name": "Blitz-Sticker", "rar": 1, "preis": 4, "art": "passiv",
		"fx": {"faktor": {"zickzack": 4}}, "text": "Zickzack +4 Faktor"},
	{"id": "fernglas", "name": "Fernglas", "rar": 2, "preis": 6, "art": "passiv",
		"fx": {"faktor": {"auge": 10, "jackpot": 20}}, "text": "Auge +10 und Jackpot +20 Faktor"},
	# --- Glück ---
	{"id": "hufeisen", "name": "Hufeisen", "rar": 1, "preis": 4, "art": "passiv",
		"fx": {"funken": 2}, "text": "Funkenflug doppelt so oft (16 % statt 8 %)"},
	{"id": "kleeblatt", "name": "Kleeblatt", "rar": 2, "preis": 6, "art": "passiv",
		"fx": {"glueck": 2}, "text": "+2 Glück bei jedem Spin"},
	{"id": "marienkaefer", "name": "Marienkäfer", "rar": 1, "preis": 4, "art": "passiv",
		"fx": {"glueck_chance": [20, 3]}, "text": "20 % Chance je Spin auf +3 Glück"},
	# --- Aufkleber ---
	{"id": "goldfolie", "name": "Goldfolie", "rar": 1, "preis": 4, "art": "passiv",
		"fx": {"gold": 2}, "text": "Goldene Symbole doppelt so häufig"},
	{"id": "stempelkarte", "name": "Stempelkarte", "rar": 0, "preis": 3, "art": "passiv",
		"fx": {"ticket": 2}, "text": "Ticket-Symbole doppelt so häufig"},
	# --- Münzen, Spins ---
	{"id": "sparschwein", "name": "Sparschwein", "rar": 1, "preis": 5, "art": "passiv",
		"fx": {"zinsen": 3}, "text": "Am Rundenende +3 % deiner Münzen"},
	{"id": "winkekatze", "name": "Winkekatze", "rar": 2, "preis": 6, "art": "passiv",
		"fx": {"viele_muster": [3, 2]}, "text": "Spins mit 3 oder mehr Mustern zahlen doppelt"},
	{"id": "freilos", "name": "Freilos", "rar": 2, "preis": 6, "art": "passiv",
		"fx": {"spins": 2}, "text": "Jede Runde +2 Spins"},
	{"id": "glueckspilz", "name": "Glückspilz", "rar": 0, "preis": 2, "art": "passiv",
		"fx": {"trost": [50, 1]}, "text": "Spin ohne Muster: 50 % Chance auf 1 × Einsatz"},
	# --- Aktiv ---
	{"id": "wuerfelbecher", "name": "Würfelbecher", "rar": 1, "preis": 4, "art": "aktiv", "ladungen": 2,
		"laden": 1, "alle": 1, "use": {"glueck": 6}, "text": "Aktivieren: nächster Spin +6 Glück"},
	{"id": "taschenrechner", "name": "Taschenrechner", "rar": 1, "preis": 5, "art": "aktiv", "ladungen": 1,
		"laden": 1, "alle": 1, "use": {"mal": 3}, "text": "Aktivieren: nächster Spin zahlt dreifach"},
	{"id": "klapphandy", "name": "Klapphandy", "rar": 2, "preis": 6, "art": "aktiv", "ladungen": 1,
		"laden": 1, "alle": 2, "use": {"spins": 3}, "text": "Aktivieren: diese Runde +3 Spins (lädt alle 2 Runden)"},
	{"id": "radiergummi", "name": "Radiergummi", "rar": 1, "preis": 4, "art": "aktiv", "ladungen": 2,
		"laden": 1, "alle": 1, "use": {"ohne": ["kirsche", "zitrone"]},
		"text": "Aktivieren: nächster Spin ohne Kirschen und Zitronen"},
	{"id": "glueckskeks", "name": "Glückskeks", "rar": 2, "preis": 7, "art": "aktiv", "ladungen": 1,
		"laden": 0, "alle": 1, "einmalig": true, "use": {"glueck": 15},
		"text": "Aktivieren (einmalig): nächster Spin +15 Glück – Jackpot!"},
	# --- Sofort ---
	{"id": "batterie", "name": "Batterie", "rar": 0, "preis": 2, "art": "sofort", "use": {"aufladen": true},
		"text": "Sofort: lädt alle ausgerüsteten aktiven Glücksbringer voll auf"},
]

static var _by_id := {}


static func _index() -> void:
	if _by_id.is_empty():
		for i in LIST.size():
			_by_id[LIST[i]["id"]] = i


static func has(id: String) -> bool:
	_index()
	return _by_id.has(id)


static func def(id: String) -> Dictionary:
	_index()
	return LIST[_by_id[id]] if _by_id.has(id) else {}


static func icon_index(id: String) -> int:
	_index()
	return int(_by_id.get(id, -1))


static func all_ids() -> Array:
	var out := []
	for d: Dictionary in LIST:
		out.append(d["id"])
	return out


static func is_active(id: String) -> bool:
	return str(def(id).get("art", "")) == "aktiv"


static func is_instant(id: String) -> bool:
	return str(def(id).get("art", "")) == "sofort"


static func price(id: String) -> int:
	return int(def(id).get("preis", 0))


## Verkaufspreis: halber Preis (abgerundet), mindestens 1 Ticket. Unbekannte Glücksbringer: 0.
static func sell_price(id: String) -> int:
	if not has(id):
		return 0
	return maxi(1, price(id) / 2)


static func max_charges(id: String) -> int:
	return int(def(id).get("ladungen", 0))


static func display_name(id: String) -> String:
	return str(def(id).get("name", "Unbekannter Glücksbringer"))


static func text(id: String) -> String:
	return str(def(id).get("text", "Aus einer neueren Version – hier ohne Wirkung"))


static func kind_label(id: String) -> String:
	match str(def(id).get("art", "")):
		"aktiv":
			return "Aktiv"
		"sofort":
			return "Sofort"
		"passiv":
			return "Passiv"
	return "?"


# --- Wirkungen zusammenfassen ----------------------------------------------------------------------

## Leere Wirkungen (nichts ausgerüstet).
static func empty_mods() -> Dictionary:
	var zero := PackedInt32Array()
	zero.resize(AASym.COUNT)
	return {"wert": zero.duplicate(), "gewicht": zero.duplicate(), "faktor": {}, "glueck": 0, "glueck_chance": [],
		"funken": 1, "gold": 1, "ticket": 1, "zinsen": 0, "viele_muster": [], "spins": 0, "trost": []}


## Fasst die passiven Wirkungen der ausgerüsteten Glücksbringer zusammen (IDs, unbekannte werden übergangen).
static func build_mods(ids: Array) -> Dictionary:
	var m := empty_mods()
	for id in ids:
		if typeof(id) != TYPE_STRING or not has(id):
			continue
		var d := def(id)
		if str(d.get("art", "")) != "passiv":
			continue
		var fx: Dictionary = d.get("fx", {})
		for k: String in fx:
			var v = fx[k]
			match k:
				"wert", "gewicht":
					for sym: String in v:
						var si := AASym.index_of(sym)
						if si >= 0:
							m[k][si] += int(v[sym])
				"faktor":
					for p: String in v:
						var targets: Array = AASym.GROUPS.get(p, [p])
						for t: String in targets:
							m["faktor"][t] = int(m["faktor"].get(t, 0)) + int(v[p])
				"glueck", "zinsen", "spins":
					m[k] += int(v)
				"gold", "ticket", "funken":
					m[k] *= int(v)
				"glueck_chance", "viele_muster", "trost":
					m[k].append([int(v[0]), int(v[1])])
	return m
