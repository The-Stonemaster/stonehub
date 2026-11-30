class_name AASym
extends RefCounted
## Symbole und Muster von Alge Alge Alge (nur Daten und reine Funktionen, keine Zustände).
##
## Walzenfeld: 5 Spalten × 3 Reihen. Zelle i = reihe * 5 + spalte (Reihe 0 oben).
## Symbol-IDs (Index in IDS) und Muster-IDs ändern nie ihre Bedeutung (Spielstände, Glücksbringer).

const COLS := 5
const ROWS := 3
const CELLS := 15

const IDS := ["kirsche", "zitrone", "traube", "melone", "glocke", "bar", "sieben", "alge"]
const NAMES := ["Kirsche", "Zitrone", "Traube", "Melone", "Glocke", "BAR", "Sieben", "Alge"]
const PLURAL := ["Kirschen", "Zitronen", "Trauben", "Melonen", "Glocken", "BARs", "Siebenen", "Algen"]
const VALUE := [1, 1, 2, 2, 3, 4, 5, 8]          ## Grundwert je Symbol (× Musterfaktor × Einsatz)
const WEIGHT := [19, 19, 15, 15, 11, 9, 7, 5]    ## Häufigkeit (Summe 100 → Prozent)
const COUNT := 8

## Aufkleber auf einem Feld: golden (verdoppelt jedes Muster, in dem es liegt) oder Ticket (+1 Ticket,
## wenn es in einem Muster liegt).
const MOD_NONE := 0
const MOD_GOLD := 1
const MOD_TICKET := 2
const GOLD_PCT := 2.0      ## Grundchance je Feld in Prozent
const TICKET_PCT := 3.0
const STICKER_MAX_PCT := 40.0

## Muster in Anzeigereihenfolge: Name, Faktor, Felder (Beschreibung)
const PATTERN_ORDER := ["dreier", "vierer", "fuenfer", "saeule", "schraege", "zickzack", "auge", "jackpot"]
const PATTERNS := {
	"dreier": {"name": "Dreier", "factor": 1, "info": "3 gleiche nebeneinander"},
	"vierer": {"name": "Vierer", "factor": 2, "info": "4 gleiche nebeneinander"},
	"fuenfer": {"name": "Fünfer", "factor": 3, "info": "ganze Reihe"},
	"saeule": {"name": "Säule", "factor": 1, "info": "ganze Spalte"},
	"schraege": {"name": "Schräge", "factor": 1, "info": "3 gleiche schräg"},
	"zickzack": {"name": "Zickzack", "factor": 4, "info": "V oder Λ über alle 5 Walzen"},
	"auge": {"name": "Auge", "factor": 8, "info": "mittlere Reihe + Mitte oben und unten"},
	"jackpot": {"name": "Jackpot", "factor": 20, "info": "alle 15 Felder gleich"},
}
## Gruppen für Glücksbringer („Reihen“ = Dreier, Vierer, Fünfer)
const GROUPS := {"reihe": ["dreier", "vierer", "fuenfer"]}

const SHAPE_V := [0, 6, 12, 8, 4]
const SHAPE_LAMBDA := [10, 6, 2, 8, 14]
const SHAPE_EYE := [1, 2, 3, 5, 6, 7, 8, 9, 11, 12, 13]


static func index_of(id: String) -> int:
	return IDS.find(id)


static func cell(row: int, col: int) -> int:
	return row * COLS + col


static func pattern_name(pid: String) -> String:
	return str(PATTERNS[pid]["name"]) if PATTERNS.has(pid) else pid


static func base_factor(pid: String) -> int:
	return int(PATTERNS[pid]["factor"]) if PATTERNS.has(pid) else 0


## Alle Muster im Feld. Ergebnis: [{"id": Muster, "sym": Symbol, "cells": PackedInt32Array}]
## Muster zählen unabhängig voneinander (eine Säule kann z. B. auch Teil eines Auges sein); nur in einer
## Reihe zählt der längste Lauf (eine volle Reihe ist ein Fünfer, nicht zusätzlich Dreier und Vierer).
static func find_patterns(grid: PackedInt32Array) -> Array:
	var out := []
	for r in ROWS:
		var c := 0
		while c < COLS:
			var s := grid[r * COLS + c]
			var e := c + 1
			while e < COLS and grid[r * COLS + e] == s:
				e += 1
			var n := e - c
			if n >= 3 and s >= 0:
				var cells := PackedInt32Array()
				for k in range(c, e):
					cells.append(r * COLS + k)
				out.append({"id": ["dreier", "vierer", "fuenfer"][n - 3], "sym": s, "cells": cells})
			c = e
	for c in COLS:
		_add_if_same(out, grid, "saeule", [c, COLS + c, 2 * COLS + c])
	for c in range(COLS - 2):
		_add_if_same(out, grid, "schraege", [c, COLS + c + 1, 2 * COLS + c + 2])
		_add_if_same(out, grid, "schraege", [2 * COLS + c, COLS + c + 1, c + 2])
	_add_if_same(out, grid, "zickzack", SHAPE_V)
	_add_if_same(out, grid, "zickzack", SHAPE_LAMBDA)
	_add_if_same(out, grid, "auge", SHAPE_EYE)
	var all := []
	for i in CELLS:
		all.append(i)
	_add_if_same(out, grid, "jackpot", all)
	return out


static func _add_if_same(out: Array, grid: PackedInt32Array, pid: String, cells: Array) -> void:
	var s := grid[cells[0]]
	if s < 0:
		return
	for c: int in cells:
		if grid[c] != s:
			return
	out.append({"id": pid, "sym": s, "cells": PackedInt32Array(cells)})


## Formen, die Glück erzwingen kann – die größte, die ins Glück passt:
##   3: Dreier, Säule oder Schräge · 4: Vierer · 5: Fünfer oder Zickzack · 7: Kreuz (Fünfer in der Mitte
##   + Säule) · 11: Auge · 15: Jackpot. Weniger als 3 Glück bewirkt nichts.
static func luck_shapes(luck: int) -> Array:
	if luck >= 15:
		var all := []
		for i in CELLS:
			all.append(i)
		return [all]
	if luck >= 11:
		return [SHAPE_EYE]
	if luck >= 7:
		var out := []
		for c in [1, 2, 3]:
			out.append([5, 6, 7, 8, 9, c, 10 + c])
		return out
	if luck >= 5:
		return [[0, 1, 2, 3, 4], [5, 6, 7, 8, 9], [10, 11, 12, 13, 14], SHAPE_V, SHAPE_LAMBDA]
	if luck >= 4:
		var out4 := []
		for r in ROWS:
			for c in [0, 1]:
				out4.append([r * COLS + c, r * COLS + c + 1, r * COLS + c + 2, r * COLS + c + 3])
		return out4
	if luck >= 3:
		var out3 := []
		for r in ROWS:
			for c in range(COLS - 2):
				out3.append([r * COLS + c, r * COLS + c + 1, r * COLS + c + 2])
		for c in COLS:
			out3.append([c, COLS + c, 2 * COLS + c])
		for c in range(COLS - 2):
			out3.append([c, COLS + c + 1, 2 * COLS + c + 2])
			out3.append([2 * COLS + c, COLS + c + 1, c + 2])
		return out3
	return []


## Gewichtete Auswahl; weights mit Summe 0 → -1.
static func pick_weighted(rng: RandomNumberGenerator, weights: PackedInt32Array) -> int:
	var total := 0
	for w in weights:
		total += maxi(0, w)
	if total <= 0:
		return -1
	var r := rng.randi_range(0, total - 1)
	for i in weights.size():
		var w := maxi(0, weights[i])
		if r < w:
			return i
		r -= w
	return weights.size() - 1
