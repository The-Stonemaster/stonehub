class_name MWWorld
extends RefCounted
## Simulation von Mondwerk – ohne Knoten, ohne Bildschirm testbar.
##
## Takt: step(dt) im festen Takt (90 Hz). Bänder, Kreuzungen, Verteiler und Sortierer laufen in jedem
## Takt (flüssige Bewegung ohne eigene Interpolation), Maschinen, Bohrer, Strom, Sonne und Startrampe
## in jedem dritten (30 Hz).
## Bänder werden „von vorne nach hinten“ bewegt (Reihenfolge einmal je Änderung berechnet), damit ein
## Teil, das vorne Platz macht, im selben Takt nachrücken kann.
## Ereignisse für Oberfläche und Ton sammeln sich in events (take_events()).

const W := MWGen.W
const H := MWGen.H
const LOGIC_EVERY := 3

var seed_value := 0
var terrain := PackedByteArray()
var craters: Array[Vector3] = []
var occ := PackedInt32Array()              ## Gebäude-ID je Feld, 0 = frei
var buildings := {}                        ## ID → MWBuilding
var next_building_id := 1
var core: MWBuilding
var pad: MWBuilding

var lager := PackedInt32Array()            ## Vorrat im Landemodul je Rohstoff
var delivered := PackedInt32Array()        ## insgesamt per Band geliefert (Missionen)
var unlocked := {}                         ## Gebäudetyp → true
var mission := 0                           ## aktuelle Mission (MISSIONS.size() = alle erfüllt)
var launches := 0
var sun_t := MWDefs.SUN_START
var sun := 1.0
var play_time := 0.0
var tick := 0
var struct_version := 0            ## steigt bei jeder Änderung an Gebäuden (Darstellung)
var events: Array[Dictionary] = []

var nets: Array[Dictionary] = []           ## je Stromnetz: gen, demand, sat, stored, cap, …
var power_links: Array[PackedVector2Array] = []   ## Leitungen zwischen Masten (Feldmitten)

var _belts_dirty := true
var _power_dirty := true
var _belt_order: Array[MWBuilding] = []
var _logistics: Array[MWBuilding] = []
var _machines: Array[MWBuilding] = []
var _night := false


## Neues Spiel mit eigener Karte.
static func create(seed_v: int) -> MWWorld:
	var w := MWWorld.new()
	w._setup(seed_v)
	var c := w._add("kern", MWGen.CORE_X, MWGen.CORE_Y, 0)
	w.core = c
	for item: int in MWDefs.START_ITEMS:
		w.lager[item] = int(MWDefs.START_ITEMS[item])
	for t in MWDefs.START_UNLOCKED:
		w.unlocked[t] = true
	w.sun = MWDefs.sun_at(w.sun_t)
	return w


func _setup(seed_v: int) -> void:
	seed_value = seed_v
	var g := MWGen.generate(seed_v)
	terrain = g.terrain
	craters = g.craters
	occ.resize(W * H)
	occ.fill(0)
	lager.resize(MWDefs.ITEM_COUNT)
	lager.fill(0)
	delivered.resize(MWDefs.ITEM_COUNT)
	delivered.fill(0)


# --- Abfragen ----------------------------------------------------------------------------

func in_map(tx: int, ty: int) -> bool:
	return tx >= 0 and ty >= 0 and tx < W and ty < H


func terrain_at(tx: int, ty: int) -> int:
	return terrain[ty * W + tx] if in_map(tx, ty) else MWDefs.T_FELS


func building_at(tx: int, ty: int) -> MWBuilding:
	if not in_map(tx, ty):
		return null
	var id := occ[ty * W + tx]
	return buildings.get(id) if id != 0 else null


func take_events() -> Array[Dictionary]:
	var e := events
	events = []
	return e


func is_unlocked(type: String) -> bool:
	return unlocked.has(type)


func unlocked_list() -> Array[String]:
	var out: Array[String] = []
	for t in MWDefs.BUILD_ORDER:
		if unlocked.has(t):
			out.append(t)
	return out


func can_afford(cost: Dictionary, refund: Dictionary = {}) -> bool:
	for item: int in cost:
		if lager[item] + int(refund.get(item, 0)) < int(cost[item]):
			return false
	return true


func rocket_target() -> int:
	return MWDefs.rocket_target(launches)


func items_on_belts() -> int:
	var n := 0
	for b: MWBuilding in buildings.values():
		if b.kind == MWDefs.K_BELT:
			n += b.items.size()
	return n


func count_type(type: String) -> int:
	var n := 0
	for b: MWBuilding in buildings.values():
		if b.type == type:
			n += 1
	return n


func mission_done() -> bool:
	return mission >= MWDefs.MISSIONS.size()


## Fortschritt der aktuellen Mission: [[Beschriftung, ist, soll], …]
func mission_progress() -> Array:
	var out := []
	if mission_done():
		out.append(["Raketenstarts", launches, launches + 1])
		return out
	var goal: Dictionary = MWDefs.MISSIONS[mission]["goal"]
	for k in goal:
		if typeof(k) == TYPE_STRING:
			out.append(["Raketenstarts", launches, int(goal[k])])
		else:
			out.append([MWDefs.ITEM_NAMES[int(k)], delivered[int(k)], int(goal[k])])
	return out


func net_info(net: int) -> Dictionary:
	return nets[net] if net >= 0 and net < nets.size() else {}


# --- Bauen -------------------------------------------------------------------------------

## Prüft, ob gebaut werden darf. Ergebnis: "" = ja, sonst der Grund.
func can_place(type: String, tx: int, ty: int, rot: int) -> String:
	var d := MWDefs.def(type)
	if d.is_empty() or type == "kern":
		return "Unbekanntes Gebäude"
	if not unlocked.has(type):
		return "Noch nicht freigeschaltet"
	var s := int(d["size"])
	var kind := int(d["kind"])
	if tx < 0 or ty < 0 or tx + s > W or ty + s > H:
		return "Außerhalb der Karte"
	var replace := _replace_target(type, tx, ty)
	var ice := 0
	for yy in range(ty, ty + s):
		for xx in range(tx, tx + s):
			var t := terrain[yy * W + xx]
			if t == MWDefs.T_FELS:
				return "Ein Felsbrocken ist im Weg"
			if t == MWDefs.T_HANG and s > 1:
				return "Am Kraterhang gehen nur Bänder, Kreuzungen, Verteiler, Sortierer und Masten"
			if t == MWDefs.T_EIS:
				ice += 1
			var o := occ[yy * W + xx]
			if o != 0 and (replace == null or o != replace.id):
				return "Hier steht schon etwas"
	if type == "bohrer" and ice > 0:
		return "Für Eis braucht es einen Eisbohrer"
	if type == "eisbohrer" and ice == 0:
		return "Der Eisbohrer muss auf Wassereis stehen"
	if kind == MWDefs.K_PAD and pad != null and replace != pad:
		return "Es gibt nur eine Startrampe"
	if replace != null and replace.type == type:
		return ""
	var refund := MWDefs.cost_of(replace.type) if replace != null else {}
	if not can_afford(d["cost"], refund):
		return "Zu wenig im Lager: " + MWDefs.cost_text(d["cost"])
	return ""


## Gebäude, das beim Bauen an dieser Stelle ersetzt wird (gleicher Typ an gleicher Stelle oder
## ein 1×1-Bandteil gegen ein anderes), sonst null.
func _replace_target(type: String, tx: int, ty: int) -> MWBuilding:
	var b := building_at(tx, ty)
	if b == null or b.kind == MWDefs.K_CORE:
		return null
	if b.type == type and b.x == tx and b.y == ty:
		return b
	if MWDefs.size_of(type) == 1 and b.size == 1 and _beltlike(MWDefs.def(type)["kind"]) and _beltlike(b.kind):
		return b
	return null


static func _beltlike(kind: int) -> bool:
	return kind == MWDefs.K_BELT or kind == MWDefs.K_CROSS or kind == MWDefs.K_SPLIT or kind == MWDefs.K_SORTER


## Baut (oder dreht ein gleiches Gebäude an derselben Stelle). Ergebnis: das Gebäude oder null.
func place(type: String, tx: int, ty: int, rot: int) -> MWBuilding:
	var err := can_place(type, tx, ty, rot)
	if err != "":
		events.append({"type": "error", "text": err})
		return null
	var old := _replace_target(type, tx, ty)
	if old != null and old.type == type:
		if old.rot != rot:
			old.rot = rot
			_belts_dirty = true
			events.append({"type": "rotate", "id": old.id})
		return old
	var keep_filter := 0
	if old != null:
		keep_filter = old.filter
		_remove(old)
	var cost: Dictionary = MWDefs.cost_of(type)
	for item: int in cost:
		lager[item] -= int(cost[item])
	var b := _add(type, tx, ty, rot)
	if b.kind == MWDefs.K_SORTER:
		b.filter = keep_filter
	events.append({"type": "build", "id": b.id, "build_type": type})
	return b


func _add(type: String, tx: int, ty: int, rot: int) -> MWBuilding:
	var d := MWDefs.def(type)
	var b := MWBuilding.new()
	b.id = next_building_id
	next_building_id += 1
	b.type = type
	b.kind = int(d["kind"])
	b.size = int(d["size"])
	b.x = tx
	b.y = ty
	b.rot = rot
	b.inbuf.resize(MWDefs.ITEM_COUNT)
	b.inbuf.fill(0)
	if b.kind == MWDefs.K_CROSS:
		b.pass_items = PackedInt32Array([0, 0])
		b.pass_from = PackedInt32Array([0, 0])
		b.pass_t = PackedFloat32Array([0.0, 0.0])
	elif b.kind == MWDefs.K_SPLIT or b.kind == MWDefs.K_SORTER:
		b.pass_items = PackedInt32Array([0])
		b.pass_from = PackedInt32Array([0])
		b.pass_t = PackedFloat32Array([0.0])
	buildings[b.id] = b
	for yy in range(ty, ty + b.size):
		for xx in range(tx, tx + b.size):
			occ[yy * W + xx] = b.id
	_init_terrain_info(b)
	if b.kind == MWDefs.K_PAD:
		pad = b
	struct_version += 1
	_belts_dirty = true
	_power_dirty = true
	return b


## Bohrer: was und wie schnell; Solar: Schatten.
func _init_terrain_info(b: MWBuilding) -> void:
	var ilm := 0
	var ice := 0
	var shade := 0
	for yy in range(b.y, b.y + b.size):
		for xx in range(b.x, b.x + b.size):
			var t := terrain[yy * W + xx]
			if t == MWDefs.T_ILMENIT:
				ilm += 1
			elif t == MWDefs.T_EIS:
				ice += 1
			if t == MWDefs.T_SCHATTEN or t == MWDefs.T_EIS:
				shade += 1
	var tiles := b.size * b.size
	if b.type == "bohrer":
		if ilm > 0:
			b.drill_item = MWDefs.ILMENIT
			b.drill_time = MWDefs.DRILL_ILMENIT * tiles / float(ilm)
		else:
			b.drill_item = MWDefs.REGOLITH
			b.drill_time = MWDefs.DRILL_REGOLITH
	elif b.type == "eisbohrer":
		b.drill_item = MWDefs.EIS if ice > 0 else 0
		b.drill_time = MWDefs.DRILL_EIS * tiles / float(maxi(ice, 1))
	b.sun_factor = 0.0 if shade > 0 else 1.0


## Reißt ab und gibt Kosten und Inhalt ins Lager zurück. Das Landemodul bleibt.
func demolish(tx: int, ty: int) -> bool:
	var b := building_at(tx, ty)
	if b == null or b.kind == MWDefs.K_CORE:
		return false
	_remove(b)
	events.append({"type": "demolish", "build_type": b.type, "x": b.x, "y": b.y, "size": b.size})
	return true


func _remove(b: MWBuilding) -> void:
	var cost: Dictionary = MWDefs.cost_of(b.type)
	for item: int in cost:
		lager[item] += int(cost[item])
	for item in b.items:
		lager[item] += 1
	for item in b.pass_items:
		if item > 0:
			lager[item] += 1
	for i in MWDefs.ITEM_COUNT:
		lager[i] += b.inbuf[i]
	for item in b.outq:
		lager[item] += 1
	if b.kind == MWDefs.K_PAD:
		lager[MWDefs.TREIBSTOFF] += b.fuel if b.pad_state <= 1 else 0
		pad = null
	for yy in range(b.y, b.y + b.size):
		for xx in range(b.x, b.x + b.size):
			occ[yy * W + xx] = 0
	buildings.erase(b.id)
	struct_version += 1
	_belts_dirty = true
	_power_dirty = true


func rotate_at(tx: int, ty: int, dir := 1) -> bool:
	var b := building_at(tx, ty)
	if b == null or b.kind == MWDefs.K_CORE or b.kind == MWDefs.K_PAD:
		return false
	b.rot = posmod(b.rot + dir, 4)
	_belts_dirty = true
	events.append({"type": "rotate", "id": b.id})
	return true


func set_filter(b: MWBuilding, item: int) -> void:
	b.filter = clampi(item, 0, MWDefs.ITEM_COUNT - 1)


# --- Takt --------------------------------------------------------------------------------

func step(dt: float) -> void:
	play_time += dt
	if _belts_dirty:
		_rebuild_belts()
	_step_belts(dt)
	_step_logistics(dt)
	tick += 1
	if tick % LOGIC_EVERY == 0:
		var ldt := dt * LOGIC_EVERY
		_step_sun(ldt)
		if _power_dirty:
			_rebuild_power()
		_step_power(ldt)
		_step_machines(ldt)
		_step_pad(ldt)


func _step_sun(ldt: float) -> void:
	sun_t = fposmod(sun_t + ldt, MWDefs.SUN_CYCLE)
	sun = MWDefs.sun_at(sun_t)
	var night := sun_t >= MWDefs.SUN_NIGHT and sun_t < MWDefs.SUN_DAWN
	if night != _night:
		_night = night
		events.append({"type": "night" if night else "day"})


func is_night() -> bool:
	return sun_t >= MWDefs.SUN_NIGHT and sun_t < MWDefs.SUN_DAWN


## Sekunden bis zur nächsten Mondnacht (bzw. bis zum Ende der laufenden)
func time_to_night() -> float:
	if is_night():
		return MWDefs.SUN_DAWN - sun_t
	return fposmod(MWDefs.SUN_NIGHT - sun_t, MWDefs.SUN_CYCLE)


# --- Bänder ------------------------------------------------------------------------------

func _rebuild_belts() -> void:
	_belts_dirty = false
	struct_version += 1
	_belt_order.clear()
	_logistics.clear()
	_machines.clear()
	var belts: Array[MWBuilding] = []
	for b: MWBuilding in buildings.values():
		match b.kind:
			MWDefs.K_BELT:
				belts.append(b)
			MWDefs.K_CROSS, MWDefs.K_SPLIT, MWDefs.K_SORTER:
				_logistics.append(b)
			MWDefs.K_MACHINE, MWDefs.K_DRILL:
				_machines.append(b)
	# Ziel vor jedem Band, Zubringer je Band
	var feeders := {}
	for b in belts:
		var d := MWDefs.DIRS[b.rot]
		var t := building_at(b.x + d.x, b.y + d.y)
		b.next_id = t.id if t != null else 0
		if t != null and t.kind == MWDefs.K_BELT and t.rot != (b.rot + 2) % 4:
			if not feeders.has(t.id):
				feeders[t.id] = []
			feeders[t.id].append(b)
	# Reihenfolge: zuerst die Bänder am Ende einer Strecke, dann rückwärts ihre Zubringer
	var seen := {}
	var queue: Array[MWBuilding] = []
	for b in belts:
		var t: MWBuilding = buildings.get(b.next_id)
		if t == null or t.kind != MWDefs.K_BELT or t.rot == (b.rot + 2) % 4:
			queue.append(b)
			seen[b.id] = true
	var qi := 0
	while true:
		while qi < queue.size():
			var b := queue[qi]
			qi += 1
			_belt_order.append(b)
			for f: MWBuilding in feeders.get(b.id, []):
				if not seen.has(f.id):
					seen[f.id] = true
					queue.append(f)
		# Kreise ohne Ende: irgendwo anfangen
		var rest: MWBuilding = null
		for b in belts:
			if not seen.has(b.id):
				rest = b
				break
		if rest == null:
			break
		seen[rest.id] = true
		queue.append(rest)
	# Kurven (nur Darstellung): kein Zubringer von hinten, genau einer von der Seite
	for b in belts:
		b.curve = 0
		var back := MWDefs.DIRS[(b.rot + 2) % 4]
		var behind := building_at(b.x + back.x, b.y + back.y)
		if behind != null and _feeds_into(behind, b):
			continue
		var left := MWDefs.DIRS[(b.rot + 3) % 4]
		var right := MWDefs.DIRS[(b.rot + 1) % 4]
		var lb := building_at(b.x + left.x, b.y + left.y)
		var rb := building_at(b.x + right.x, b.y + right.y)
		var lf := lb != null and _feeds_into(lb, b)
		var rf := rb != null and _feeds_into(rb, b)
		if lf and not rf:
			b.curve = 1
		elif rf and not lf:
			b.curve = -1


## Gibt src Teile in das Feld von dst ab? (Band, das hinein zeigt, oder Maschine mit Ausgabe dorthin)
func _feeds_into(src: MWBuilding, dst: MWBuilding) -> bool:
	if src.kind == MWDefs.K_BELT or src.kind == MWDefs.K_MACHINE or src.kind == MWDefs.K_DRILL or src.kind == MWDefs.K_SORTER:
		var d := MWDefs.DIRS[src.rot]
		for k in src.size:
			var p := _front_tile(src, k)
			if dst.contains(p.x, p.y):
				return true
		return false
	if src.kind == MWDefs.K_CROSS or src.kind == MWDefs.K_SPLIT:
		return true
	return false


## k-tes Feld vor der Vorderseite eines Gebäudes
func _front_tile(b: MWBuilding, k: int) -> Vector2i:
	match b.rot:
		0:
			return Vector2i(b.x + b.size, b.y + k)
		1:
			return Vector2i(b.x + k, b.y + b.size)
		2:
			return Vector2i(b.x - 1, b.y + k)
	return Vector2i(b.x + k, b.y - 1)


func _step_belts(dt: float) -> void:
	var move := MWDefs.BELT_SPEED * dt
	var sp := MWDefs.BELT_SPACING
	for b in _belt_order:
		var n := b.items.size()
		if n == 0:
			continue
		var limit := 1.0
		var i := 0
		var np := b.pos[0] + move
		if np >= 1.0:
			if _push_from_belt(b, b.items[0], np - 1.0):
				b.items.remove_at(0)
				b.pos.remove_at(0)
				limit = np - sp
			else:
				# knapp vor dem Rand warten, damit ein Feld höchstens 4 Teile hält
				b.pos[0] = 0.999
				limit = 0.999 - sp
				i = 1
		else:
			b.pos[0] = np
			limit = np - sp
			i = 1
		n = b.items.size()
		while i < n:
			var cur := b.pos[i]
			var q := minf(cur + move, limit)
			if q > cur:
				b.pos[i] = q
			else:
				q = cur
			limit = q - sp
			i += 1


func _push_from_belt(b: MWBuilding, item: int, over: float) -> bool:
	if b.next_id == 0:
		return false
	var t: MWBuilding = buildings.get(b.next_id)
	if t == null:
		return false
	if t.kind == MWDefs.K_BELT:
		if t.rot == (b.rot + 2) % 4:
			return false
		return _belt_insert(t, item, b.rot, over)
	return _accept(t, item, b.rot)


## Legt ein Teil auf ein Band. Von hinten (oder bei Kurven) am hinteren Rand, von der Seite in der Mitte.
func _belt_insert(t: MWBuilding, item: int, dir: int, over := 0.0) -> bool:
	var sp := MWDefs.BELT_SPACING
	var n := t.items.size()
	if dir == t.rot or t.curve != 0:
		if n > 0 and t.pos[n - 1] < sp:
			return false
		var p := minf(over, 0.2)
		if n > 0:
			p = minf(p, t.pos[n - 1] - sp)
		t.items.append(item)
		t.pos.append(maxf(p, 0.0))
		return true
	# von der Seite: Lücke um die Mitte suchen
	var at := 0.5
	var idx := 0
	while idx < n and t.pos[idx] > at:
		idx += 1
	if idx > 0 and t.pos[idx - 1] - at < sp * 0.999:
		return false
	if idx < n and at - t.pos[idx] < sp * 0.999:
		return false
	t.items.insert(idx, item)
	t.pos.insert(idx, at)
	return true


## Nimmt ein Teil an (dir = Bewegungsrichtung des Teils). Bänder gehen über _belt_insert.
func _accept(t: MWBuilding, item: int, dir: int) -> bool:
	match t.kind:
		MWDefs.K_CORE:
			_deliver(item)
			return true
		MWDefs.K_MACHINE:
			var r: Dictionary = MWDefs.B[t.type]["recipe"]
			var need := int(r["in"].get(item, 0))
			if need == 0 or t.inbuf[item] >= need * 2 + 2:
				return false
			t.inbuf[item] += 1
			return true
		MWDefs.K_PAD:
			if item != MWDefs.TREIBSTOFF or t.pad_state != 0 or t.fuel >= rocket_target():
				return false
			t.fuel += 1
			return true
		MWDefs.K_CROSS:
			var axis := dir % 2
			if t.pass_items[axis] != 0:
				return false
			t.pass_items[axis] = item
			t.pass_from[axis] = dir
			t.pass_t[axis] = MWDefs.PASS_TIME
			return true
		MWDefs.K_SPLIT:
			if t.pass_items[0] != 0:
				return false
			t.pass_items[0] = item
			t.pass_from[0] = dir
			t.pass_t[0] = MWDefs.PASS_TIME
			return true
		MWDefs.K_SORTER:
			if dir != t.rot or t.pass_items[0] != 0:
				return false
			t.pass_items[0] = item
			t.pass_from[0] = dir
			t.pass_t[0] = MWDefs.PASS_TIME
			return true
	return false


## Gibt ein Teil von src in das Nachbarfeld in Richtung dir ab.
func _push_dir(src: MWBuilding, item: int, dir: int, tile: Vector2i) -> bool:
	var t := building_at(tile.x, tile.y)
	if t == null or t == src:
		return false
	if t.kind == MWDefs.K_BELT:
		if t.rot == (dir + 2) % 4:
			return false
		return _belt_insert(t, item, dir)
	return _accept(t, item, dir)


func _step_logistics(dt: float) -> void:
	for l in _logistics:
		for s in l.pass_items.size():
			var item := l.pass_items[s]
			if item == 0:
				continue
			l.pass_t[s] -= dt
			if l.pass_t[s] > 0.0:
				continue
			var from := l.pass_from[s]
			var ok := false
			match l.kind:
				MWDefs.K_CROSS:
					var d := MWDefs.DIRS[from]
					ok = _push_dir(l, item, from, Vector2i(l.x + d.x, l.y + d.y))
				MWDefs.K_SPLIT:
					for k in 3:
						var dir := posmod(from - 1 + (l.rr + k) % 3, 4)  # links, geradeaus, rechts
						var d := MWDefs.DIRS[dir]
						if _push_dir(l, item, dir, Vector2i(l.x + d.x, l.y + d.y)):
							l.rr = (l.rr + k + 1) % 3
							ok = true
							break
				MWDefs.K_SORTER:
					if l.filter != 0 and item == l.filter:
						var d := MWDefs.DIRS[l.rot]
						ok = _push_dir(l, item, l.rot, Vector2i(l.x + d.x, l.y + d.y))
					else:
						for k in 2:
							var dir := (l.rot + (1 if (l.rr + k) % 2 == 0 else 3)) % 4
							var d := MWDefs.DIRS[dir]
							if _push_dir(l, item, dir, Vector2i(l.x + d.x, l.y + d.y)):
								l.rr = (l.rr + k + 1) % 2
								ok = true
								break
			if ok:
				l.pass_items[s] = 0
			else:
				l.pass_t[s] = 0.0


# --- Maschinen ---------------------------------------------------------------------------

func _step_machines(ldt: float) -> void:
	for m in _machines:
		if m.outq.size() > 0:
			_machine_output(m)
		var d: Dictionary = MWDefs.B[m.type]
		if not m.crafting:
			if m.kind == MWDefs.K_DRILL:
				if m.drill_item != 0 and m.outq.size() < MWDefs.OUT_CAP:
					m.crafting = true
			else:
				var r: Dictionary = d["recipe"]
				var outs: Array = r["out"]
				if m.outq.size() + outs.size() <= maxi(MWDefs.OUT_CAP, outs.size()) and _has_inputs(m, r["in"]):
					for item: int in r["in"]:
						m.inbuf[item] -= int(r["in"][item])
					m.crafting = true
		m.working = m.crafting
		if not m.crafting:
			continue
		var sat := 0.0
		if m.net >= 0 and m.net < nets.size():
			sat = float(nets[m.net]["sat"])
		m.power_ok = sat
		var time := m.drill_time if m.kind == MWDefs.K_DRILL else float(d["recipe"]["time"])
		m.progress += ldt * sat / time
		if m.progress >= 1.0:
			m.progress = 0.0
			m.crafting = false
			m.produced += 1
			if m.kind == MWDefs.K_DRILL:
				m.outq.append(m.drill_item)
			else:
				for item: int in d["recipe"]["out"]:
					m.outq.append(item)
			_machine_output(m)


func _has_inputs(m: MWBuilding, need: Dictionary) -> bool:
	for item: int in need:
		if m.inbuf[item] < int(need[item]):
			return false
	return true


## Gibt das nächste fertige Teil nach vorne ab (reihum über die Felder der Vorderseite).
func _machine_output(m: MWBuilding) -> void:
	var item := m.outq[0]
	for k in m.size:
		var idx := (m.rr + k) % m.size
		if _push_dir(m, item, m.rot, _front_tile(m, idx)):
			m.outq.remove_at(0)
			m.rr = idx + 1
			return


# --- Strom -------------------------------------------------------------------------------

func _rebuild_power() -> void:
	_power_dirty = false
	nets.clear()
	power_links.clear()
	var nodes: Array[MWBuilding] = []
	for b: MWBuilding in buildings.values():
		b.net = -1
		if b.kind == MWDefs.K_POLE or b.kind == MWDefs.K_CORE:
			nodes.append(b)
	var parent := PackedInt32Array()
	parent.resize(nodes.size())
	for i in nodes.size():
		parent[i] = i
	# Leitungen: nur so viele wie nötig (minimaler Spannbaum je Netz) – gleiche Verbindung, aufgeräumte Kabel
	var edges: Array = []
	for i in nodes.size():
		for j in range(i + 1, nodes.size()):
			var a := nodes[i]
			var c := nodes[j]
			var dist := a.center().distance_to(c.center())
			if dist <= MWDefs.POLE_LINK + (1.0 if c.kind == MWDefs.K_CORE or a.kind == MWDefs.K_CORE else 0.0):
				edges.append([dist, i, j])
	edges.sort_custom(func(e1, e2): return e1[0] < e2[0])
	for e in edges:
		var i: int = e[1]
		var j: int = e[2]
		if _find(parent, i) != _find(parent, j):
			_union(parent, i, j)
			power_links.append(PackedVector2Array([nodes[i].center(), nodes[j].center()]))
	# versorgte Gebäude → Knoten
	var node_of := {}   # Gebäude-ID → Knotenindex (erster)
	for i in nodes.size():
		var n := nodes[i]
		var r := MWDefs.POLE_AREA if n.kind == MWDefs.K_POLE else MWDefs.CORE_AREA
		for yy in range(n.y - r, n.y + n.size + r):
			for xx in range(n.x - r, n.x + n.size + r):
				if not in_map(xx, yy):
					continue
				var id := occ[yy * W + xx]
				if id == 0:
					continue
				var b: MWBuilding = buildings[id]
				if not _uses_power(b):
					continue
				if node_of.has(id):
					_union(parent, int(node_of[id]), i)
				else:
					node_of[id] = i
	var root_net := {}
	for i in nodes.size():
		var r := _find(parent, i)
		if not root_net.has(r):
			root_net[r] = nets.size()
			nets.append({"gen": 0.0, "demand": 0.0, "sat": 1.0, "stored": 0.0, "cap": 0.0, "gen_max": 0.0,
				"consumers": [], "solars": [], "batteries": [], "core": false})
		var net: Dictionary = nets[int(root_net[r])]
		nodes[i].net = int(root_net[r])
		if nodes[i].kind == MWDefs.K_CORE:
			net["core"] = true
	for id in node_of:
		var b: MWBuilding = buildings[id]
		var ni := int(root_net[_find(parent, int(node_of[id]))])
		b.net = ni
		var net: Dictionary = nets[ni]
		match b.kind:
			MWDefs.K_SOLAR:
				net["solars"].append(b)
			MWDefs.K_BATTERY:
				net["batteries"].append(b)
			_:
				net["consumers"].append(b)


static func _uses_power(b: MWBuilding) -> bool:
	return b.kind == MWDefs.K_MACHINE or b.kind == MWDefs.K_DRILL or b.kind == MWDefs.K_SOLAR or b.kind == MWDefs.K_BATTERY


static func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


static func _union(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(parent, a)
	var rb := _find(parent, b)
	if ra != rb:
		parent[rb] = ra


func _step_power(ldt: float) -> void:
	for net in nets:
		var gen := MWDefs.CORE_POWER if net["core"] else 0.0
		var gen_max := gen
		for s: MWBuilding in net["solars"]:
			var g := float(MWDefs.B[s.type]["gen"]) * s.sun_factor
			gen_max += g
			gen += g * sun
		var demand := 0.0
		for c: MWBuilding in net["consumers"]:
			if c.crafting:
				demand += float(MWDefs.B[c.type]["power"])
		var sat := 1.0
		var stored := 0.0
		var cap := 0.0
		var bat_out := 0.0
		var bats: Array = net["batteries"]
		if gen >= demand:
			var surplus := gen - demand
			for bt: MWBuilding in bats:
				var bc := float(MWDefs.B[bt.type]["cap"])
				var room := bc - bt.charge
				var take := minf(minf(surplus, float(MWDefs.B[bt.type]["rate"])) * ldt, room)
				bt.charge += take
				surplus -= take / ldt
		else:
			var deficit := demand - gen
			var avail := 0.0
			for bt: MWBuilding in bats:
				avail += minf(float(MWDefs.B[bt.type]["rate"]), bt.charge / ldt)
			var draw := minf(avail, deficit)
			bat_out = draw
			if avail > 0.0:
				var share := draw / avail
				for bt: MWBuilding in bats:
					bt.charge = maxf(0.0, bt.charge - minf(float(MWDefs.B[bt.type]["rate"]), bt.charge / ldt) * share * ldt)
			sat = clampf((gen + draw) / demand, 0.0, 1.0) if demand > 0.0 else 1.0
		for bt: MWBuilding in bats:
			stored += bt.charge
			cap += float(MWDefs.B[bt.type]["cap"])
		net["gen"] = gen
		net["bat"] = bat_out
		net["gen_max"] = gen_max
		net["demand"] = demand
		net["sat"] = sat
		net["stored"] = stored
		net["cap"] = cap


# --- Startrampe und Missionen --------------------------------------------------------------

func _step_pad(ldt: float) -> void:
	if pad == null:
		return
	match pad.pad_state:
		0:
			if pad.fuel >= rocket_target():
				pad.pad_state = 1
				pad.pad_t = MWDefs.COUNTDOWN
				events.append({"type": "countdown"})
		1:
			pad.pad_t -= ldt
			if pad.pad_t <= 0.0:
				pad.pad_state = 2
				pad.pad_t = MWDefs.LAUNCH_TIME
				launches += 1
				pad.fuel = 0
				events.append({"type": "launch", "n": launches})
				_check_mission()
		2:
			pad.pad_t -= ldt
			if pad.pad_t <= 0.0:
				pad.pad_state = 3
				pad.pad_t = MWDefs.RELOAD_TIME
		3:
			pad.pad_t -= ldt
			if pad.pad_t <= 0.0:
				pad.pad_state = 0
				events.append({"type": "rocket_ready", "target": rocket_target()})


func _deliver(item: int) -> void:
	lager[item] += 1
	delivered[item] += 1
	if not mission_done():
		var goal: Dictionary = MWDefs.MISSIONS[mission]["goal"]
		if goal.has(item):
			_check_mission()


func _check_mission() -> void:
	while not mission_done():
		var m: Dictionary = MWDefs.MISSIONS[mission]
		var goal: Dictionary = m["goal"]
		for k in goal:
			if typeof(k) == TYPE_STRING:
				if launches < int(goal[k]):
					return
			elif delivered[int(k)] < int(goal[k]):
				return
		for t: String in m["unlock"]:
			unlocked[t] = true
		var gift: Dictionary = m["gift"]
		for item: int in gift:
			lager[item] += int(gift[item])
		events.append({"type": "mission", "index": mission, "unlock": m["unlock"], "gift": gift})
		mission += 1
		if mission_done():
			events.append({"type": "complete"})


# --- Zustandstexte -------------------------------------------------------------------------

## Kurzer Zustand für das Info-Fenster: [Text, gut?]
func status(b: MWBuilding) -> Array:
	match b.kind:
		MWDefs.K_CORE:
			return ["Lager und Stromquelle (12 kW)", true]
		MWDefs.K_BELT:
			if b.items.size() >= 4:
				return ["Band voll – vorne geht es nicht weiter", false]
			return ["%d Teile auf dem Feld" % b.items.size(), true]
		MWDefs.K_POLE:
			return ["Netz mit %d Masten" % _poles_in_net(b.net), true]
		MWDefs.K_SOLAR:
			if b.net < 0:
				return ["Nicht angeschlossen – Strommast in die Nähe", false]
			if b.sun_factor <= 0.0:
				return ["Im ewigen Schatten – liefert nichts", false]
			return ["Liefert %.1f kW" % (float(MWDefs.B[b.type]["gen"]) * sun), sun > 0.05]
		MWDefs.K_BATTERY:
			if b.net < 0:
				return ["Nicht angeschlossen – Strommast in die Nähe", false]
			return ["Geladen %d %%" % roundi(b.charge / float(MWDefs.B[b.type]["cap"]) * 100.0), true]
		MWDefs.K_SORTER:
			if b.filter == 0:
				return ["Kein Rohstoff gewählt – alles geht zur Seite", false]
			return ["%s geradeaus, alles andere zur Seite" % MWDefs.ITEM_NAMES[b.filter], true]
		MWDefs.K_CROSS, MWDefs.K_SPLIT:
			return ["Bereit", true]
		MWDefs.K_PAD:
			match b.pad_state:
				1:
					return ["Countdown: %d" % ceili(b.pad_t), true]
				2:
					return ["Start!", true]
				3:
					return ["Neue Rakete wird aufgestellt …", true]
			return ["Treibstoff %d / %d" % [b.fuel, rocket_target()], true]
		MWDefs.K_DRILL, MWDefs.K_MACHINE:
			if b.kind == MWDefs.K_DRILL and b.drill_item == 0:
				return ["Kein Vorkommen darunter", false]
			if b.net < 0:
				return ["Kein Strom – Strommast in die Nähe", false]
			if b.outq.size() >= MWDefs.OUT_CAP:
				return ["Ausgabe voll – vorne nimmt niemand ab", false]
			if b.crafting:
				if b.power_ok < 0.999:
					return ["Zu wenig Strom (%d %%)" % roundi(b.power_ok * 100.0), false]
				return ["Arbeitet", true]
			if b.kind == MWDefs.K_MACHINE:
				var r: Dictionary = MWDefs.B[b.type]["recipe"]
				var missing: Array[String] = []
				for item: int in r["in"]:
					if b.inbuf[item] < int(r["in"][item]):
						missing.append(MWDefs.ITEM_NAMES[item])
				if not missing.is_empty():
					return ["Wartet auf " + " und ".join(missing), false]
				return ["Ausgabe voll – vorne nimmt niemand ab", false]
	return ["", true]


func _poles_in_net(net: int) -> int:
	var n := 0
	for b: MWBuilding in buildings.values():
		if b.kind == MWDefs.K_POLE and b.net == net and net >= 0:
			n += 1
	return n
