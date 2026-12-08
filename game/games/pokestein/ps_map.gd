class_name PSMap
extends RefCounted
## Eine Karte zur Laufzeit: Gelände aus Textzeilen (ein Zeichen je Feld), Objekte aus der Legende,
## Begehbarkeit, Begegnungsarten und die vorbereitete Darstellung.
##
## Darstellung: Der unbewegliche Boden (Materialien, Wände, Kanten, hohes Gras, Blumen, Brücken …) wird beim
## Laden einmal in ein Bild gebacken. Je Bild gezeichnet werden nur Wasser/Lava (darunter), Dinge mit Höhe
## (Bäume, Felsen, Gebäude, Figuren – nach Zeilen sortiert) und veränderliche Felder.

const T := 16

## Gelände: mat ("g" = Boden des Kachelsatzes), block, enc (Begegnungen), deco, Sonderregeln
const TERRAIN := {
	".": {"mat": "g"},
	",": {"mat": "g", "deco": "tall", "enc": "gras"},
	":": {"mat": "g", "deco": "flowers"},
	"=": {"mat": "weg"},
	"s": {"mat": "sand"},
	"P": {"mat": "pflaster"},
	"M": {"mat": "moor", "enc": "gras"},
	"e": {"mat": "schnee"},
	"E": {"mat": "schnee", "deco": "tall_schnee", "enc": "gras"},
	"_": {"mat": "g"},
	"g": {"mat": "g", "enc": "hoehle"},
	"I": {"mat": "eis", "ice": true},
	"w": {"mat": "holz"},
	"q": {"mat": "stein"},
	"r": {"mat": "ruine"},
	"a": {"mat": "asche"},
	"b": {"mat": "wasser", "deco": "bruecke"},
	"~": {"mat": "wasser", "water": true},
	"↑": {"mat": "wasser", "water": true, "current": 0},
	"→": {"mat": "wasser", "water": true, "current": 1},
	"↓": {"mat": "wasser", "water": true, "current": 2},
	"←": {"mat": "wasser", "water": true, "current": 3},
	"L": {"mat": "lava", "block": true, "lava": true},
	"T": {"mat": "g", "tree": true, "block": true},
	"#": {"mat": "g", "wall": true, "block": true},
	"H": {"mat": "g", "wall": true, "climb": true, "block": true},
	"R": {"mat": "g", "deco": "rock:brocken", "block": true},
	"F": {"mat": "g", "deco": "zaun", "block": true},
	"%": {"mat": "g", "deco": "hecke", "block": true},
	"n": {"mat": "g", "deco": "menhir", "tall": true, "block": true},
	"^": {"mat": "g", "deco": "stalagmit", "tall": true, "block": true},
	"k": {"mat": "g", "deco": "kristall", "tall": true, "block": true},
	"X": {"mat": "g", "crack": true, "block": true},
	"O": {"mat": "g", "boulder": true, "block": true},
	"D": {"mat": "g", "dig": true, "block": true},
	"v": {"mat": "g", "ledge": true, "block": true},
	" ": {"mat": "g", "void": true, "block": true},
}

var id := ""
var def := {}
var w := 0
var h := 0
var tileset := "wiese"
var ground_mat := "gras_wiese"
var wall_style := "fels"
var tree_kind := "laub"
var cells := PackedStringArray()      ## ein Zeichen je Feld (Zeile für Zeile)
var objects: Array[Dictionary] = []   ## platzierte Objekte (Kopien der Legende mit x, y)
var buildings: Array[Dictionary] = []
var solid := PackedByteArray()        ## 1 = unbegehbar (Gelände, Gebäude, feste Objekte)
var warps := {}                       ## Vector2i → Objekt
var outdoors := true
var dark := false

# Darstellung
var ground_tex: ImageTexture
var anim_cells: Array = []            ## [x, y, material] Bodenkacheln mit Wasser/Lava als Grund
var tall_items: Array = []            ## je Zeile: Liste [Region, Position]
var tall_grass := PackedByteArray()


func load_def(map_id: String, d: Dictionary, state: Dictionary) -> void:
	id = map_id
	def = d
	tileset = String(d.get("tileset", "wiese"))
	var ts: Dictionary = PSArtTiles.TILESETS.get(tileset, PSArtTiles.TILESETS["wiese"])
	ground_mat = String(d.get("ground", ts["ground"]))
	wall_style = String(d.get("wall", ts["wall"]))
	tree_kind = String(d.get("tree", ts["tree"]))
	outdoors = bool(d.get("outdoors", tileset in ["wiese", "moor", "wald", "kueste", "berg", "schnee", "vulkan"]))
	dark = bool(d.get("dark", false))
	var rows: Array = d["rows"]
	h = rows.size()
	w = 0
	for r: String in rows:
		w = maxi(w, r.length())
	cells.resize(w * h)
	var legend: Dictionary = d.get("legend", {})
	objects.clear()
	buildings.clear()
	warps.clear()
	for y in h:
		var row: String = rows[y]
		for x in w:
			var ch := row[x] if x < row.length() else " "
			if legend.has(ch):
				var o: Dictionary = (legend[ch] as Dictionary).duplicate(true)
				o["x"] = x
				o["y"] = y
				ch = String(o.get("u", _default_under(o)))
				if o.has("b"):
					buildings.append(o)
				else:
					objects.append(o)
			elif not TERRAIN.has(ch):
				push_warning("PSMap %s: unbekanntes Zeichen '%s' bei %d,%d" % [id, ch, x, y])
				ch = "."
			cells[y * w + x] = ch
	# Zustand aus dem Spielstand (zerschlagene Felsen, gegrabene Stellen, mit Felsen gefüllte Lava)
	for key: String in state.get("weg", []):
		var p := key.split(",")
		if p.size() != 2:
			continue
		var xx := int(p[0])
		var yy := int(p[1])
		if not inside(xx, yy):
			continue
		var c := cells[yy * w + xx]
		if c == "L":
			cells[yy * w + xx] = "a"
		elif c == "X" or c == "D" or c == "O":
			cells[yy * w + xx] = floor_char()
	for o in objects:
		if o.has("warp"):
			warps[Vector2i(int(o["x"]), int(o["y"]))] = o
	for b in buildings:
		var bd: Dictionary = PSArtTiles.BUILDINGS[b["b"]]
		var door: Vector2i = bd["door"]
		var dp := Vector2i(int(b["x"]) + door.x, int(b["y"]) + door.y)
		if b.has("to"):
			warps[dp] = {"x": dp.x, "y": dp.y, "warp": b["to"], "door": true, "inst": b.get("inst", ""), "b": b["b"]}
	_compute_solid()


func _default_under(o: Dictionary) -> String:
	if o.has("warp") and String(o.get("look", "")) == "hoehle":
		return "#"
	return String(def.get("floor", "_" if not outdoors else "."))


func floor_char() -> String:
	return String(def.get("floor", "." if outdoors else "_"))


func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h


func ch(x: int, y: int) -> String:
	if not inside(x, y):
		return " "
	return cells[y * w + x]


func info(x: int, y: int) -> Dictionary:
	return TERRAIN.get(ch(x, y), TERRAIN["."])


func set_ch(x: int, y: int, c: String) -> void:
	if inside(x, y):
		cells[y * w + x] = c
		_compute_solid()


func is_wall(x: int, y: int) -> bool:
	if not inside(x, y):
		return true
	var i := info(x, y)
	return i.get("wall", false)


func _compute_solid() -> void:
	solid.resize(w * h)
	for y in h:
		for x in w:
			var i := info(x, y)
			solid[y * w + x] = 1 if i.get("block", false) else 0
	for b in buildings:
		var bd: Dictionary = PSArtTiles.BUILDINGS[b["b"]]
		for yy in int(bd["h"]):
			for xx in int(bd["w"]):
				var px := int(b["x"]) + xx
				var py := int(b["y"]) + yy
				if inside(px, py):
					solid[py * w + px] = 1
		var door: Vector2i = bd["door"]
		var dx := int(b["x"]) + door.x
		var dy := int(b["y"]) + door.y
		if inside(dx, dy) and b.has("to"):
			solid[dy * w + dx] = 0
	for o in objects:
		var x := int(o["x"])
		var y := int(o["y"])
		if not inside(x, y):
			continue
		if o.has("warp"):
			solid[y * w + x] = 0
		elif o.has("deco") or o.has("sign") or o.has("heal") or o.has("pc") or o.has("altar") or o.has("glyph") or o.has("kschalter") or o.has("machine") or o.has("mon") or o.get("solid", false):
			if o.get("flat", false) and not o.get("solid", false) and not o.has("talk"):
				continue
			var fw := int(o.get("fw", 1))
			var fh := int(o.get("fh", 1))
			for yy in range(y - fh + 1, y + 1):
				for xx in range(x, x + fw):
					if inside(xx, yy):
						solid[yy * w + xx] = 1


## Material eines Felds (für die Böden)
func material(x: int, y: int) -> String:
	x = clampi(x, 0, w - 1)
	y = clampi(y, 0, h - 1)
	var i := info(x, y)
	var m := String(i.get("mat", "g"))
	if i.get("void", false):
		return ground_mat
	return ground_mat if m == "g" else m


# --- Darstellung vorbereiten -----------------------------------------------------------------------------

func bake() -> void:
	PSArtTiles.ensure()
	var src := PSArtTiles.img
	var out := Image.create_empty(w * T, h * T, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	anim_cells.clear()
	tall_items.clear()
	tall_items.resize(h + 4)
	for i in tall_items.size():
		tall_items[i] = []
	tall_grass.resize(w * h)
	tall_grass.fill(0)
	# Böden im versetzten Raster: Kachel (i, j) liegt bei (i·16 − 8, j·16 − 8)
	for j in h + 1:
		for i in w + 1:
			var corners := [material(i - 1, j - 1), material(i, j - 1), material(i - 1, j), material(i, j)]
			var mats: Array = []
			for c: String in corners:
				if not mats.has(c):
					mats.append(c)
			mats.sort_custom(func(a: String, b: String) -> bool: return int(PSArtTiles.MATERIALS[a]["rank"]) < int(PSArtTiles.MATERIALS[b]["rank"]))
			var dst := Vector2i(i * T - 8, j * T - 8)
			for k in mats.size():
				var m: String = mats[k]
				var rank := int(PSArtTiles.MATERIALS[m]["rank"])
				var mask := 0
				for c in 4:
					if int(PSArtTiles.MATERIALS[corners[c]]["rank"]) >= rank:
						mask |= 1 << c
				if k == 0:
					mask = 15
				var animated: bool = (PSArtTiles.MATERIALS[m] as Dictionary).has("frames")
				if animated:
					if k == 0:
						anim_cells.append([i, j, m])
					continue
				var v := 0
				if mask == 15:
					v = int(PSArtTiles.hsh(i, j, 99) * 3.0) % 3
				var name := "m:%s:%d:0" % [m, mask] + (":%d" % v if v > 0 else "")
				if k == 1 and String(mats[0]) == "wasser" and mask != 15:
					_blit(out, src, "f:%d" % mask, dst)
				_blit(out, src, name, dst)
	# Felder: Wände, Kanten, Gras, Blumen, Brücken, Strömungen
	for y in h:
		for x in w:
			var i := info(x, y)
			var p := Vector2i(x * T, y * T)
			if i.get("wall", false):
				var mask := 0
				if is_wall(x, y - 1):
					mask |= 1
				if is_wall(x + 1, y):
					mask |= 2
				if is_wall(x, y + 1):
					mask |= 4
				if is_wall(x - 1, y):
					mask |= 8
				_blit(out, src, "w:%s:%d" % [wall_style, mask], p)
				if i.get("climb", false):
					_blit(out, src, "griffe", p)
			var deco := String(i.get("deco", ""))
			match deco:
				"tall":
					var g := tileset if tileset in ["wiese", "moor", "wald", "berg"] else "wiese"
					_blit(out, src, "tall:%s:0" % g, p)
					tall_grass[y * w + x] = 1
				"tall_schnee":
					_blit(out, src, "tall:berg:0", p)
					tall_grass[y * w + x] = 1
				"flowers":
					_blit(out, src, "flowers:%d" % ((x + y) % 2), p)
				"bruecke":
					var vert := material(x - 1, y) == "wasser" and material(x + 1, y) == "wasser"
					_blit(out, src, "bruecke:%d" % (1 if vert else 0), p)
				"zaun":
					var fm := (1 if ch(x - 1, y) == "F" else 0) | (2 if ch(x + 1, y) == "F" else 0)
					_blit(out, src, "zaun:%d" % fm, p)
				"hecke":
					_blit(out, src, "hecke", p)
			if i.has("current"):
				_blit(out, src, "stroemung:%d" % int(i["current"]), p)
			if i.get("ledge", false):
				var lv := 1
				if ch(x - 1, y) != "v":
					lv = 0
				elif ch(x + 1, y) != "v":
					lv = 2
				_blit(out, src, "kante:%d" % lv, p)
			# Dinge mit Höhe → nach Zeile sortiert
			if i.get("tree", false):
				var trunk := 0 if ch(x, y + 1) == "T" else 1
				_add_tall(y, "tree:%s:%d" % [tree_kind, trunk], Vector2(x * T, y * T - 6))
			elif deco == "rock:brocken":
				_add_tall(y, "rock:brocken", Vector2(x * T, y * T))
			elif deco == "menhir":
				_add_tall(y, "menhir", Vector2(x * T, y * T - 10))
			elif deco == "stalagmit":
				_add_tall(y, "stalagmit", Vector2(x * T, y * T - 6))
			elif deco == "kristall":
				var kc := "eis" if tileset == "eis" else ("blau" if (x + y) % 3 == 0 else "lila")
				_add_tall(y, "kristall:" + kc, Vector2(x * T, y * T - 6))
	for b in buildings:
		var bd: Dictionary = PSArtTiles.BUILDINGS[b["b"]]
		var rg := PSArtTiles.r("b:" + String(b["b"]))
		var by := int(b["y"]) + int(bd["h"]) - 1
		_add_tall(by, "b:" + String(b["b"]), Vector2(int(b["x"]) * T, (int(b["y"]) + int(bd["h"])) * T - rg.size.y))
	for o in objects:
		if o.has("deco"):
			var rg2 := PSArtTiles.r(String(o["deco"]))
			var ox := int(o["x"]) * T + int(o.get("dx", 0))
			var oy := (int(o["y"]) + 1) * T - int(rg2.size.y) + int(o.get("dy", 0))
			if o.get("flat", false):
				_blit(out, src, String(o["deco"]), Vector2i(ox, oy))
			else:
				_add_tall(int(o["y"]), String(o["deco"]), Vector2(ox, oy))
		elif o.has("warp"):
			var look := String(o.get("look", ""))
			if look == "" and String(def.get("kind", "")) == "inside":
				look = "i:matte"
			if look != "":
				_blit(out, src, look if look != "hoehle" else "hoehleneingang", Vector2i(int(o["x"]) * T, int(o["y"]) * T))
	ground_tex = ImageTexture.create_from_image(out)


func _blit(out: Image, src: Image, name: String, dst: Vector2i) -> void:
	if not PSArtTiles.has(name):
		return
	var rg := PSArtTiles.r(name)
	out.blend_rect(src, Rect2i(rg.position, rg.size), dst)


func _add_tall(row: int, name: String, pos: Vector2) -> void:
	row = clampi(row, 0, tall_items.size() - 1)
	(tall_items[row] as Array).append([PSArtTiles.r(name), pos])


func is_tall_grass(x: int, y: int) -> bool:
	return inside(x, y) and tall_grass[y * w + x] == 1
