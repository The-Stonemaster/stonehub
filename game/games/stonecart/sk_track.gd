class_name SKTrack
extends RefCounted
## Eine aufgebaute Strecke (ohne Grafik): Welt mit Bändern und Merkmalen, Start, Item-Kisten, Münzen,
## Ideallinie für die KI, Startaufstellung. Grafik: SKTrackView.

var id := ""
var def := {}
var mirror := false
var world := SKWorld.new()
var start_s := 0.0
var box_slots: Array[Vector3] = []     ## (s, d, Reihe) auf der Hauptstrecke
var coin_slots: Array[Vector2] = []    ## (s, d)
var water: Array[Vector2] = []         ## s-Abschnitte mit Wasser unter der Lücke
var line := PackedFloat32Array()       ## Ideallinie: Querlage d je Abtastpunkt der Hauptstrecke
var line_speed := PackedFloat32Array() ## Kurventempo-Grenze je Abtastpunkt (m/s, für die KI)


func build(track_id: String, p_mirror := false) -> void:
	id = track_id
	mirror = p_mirror
	def = SKTracks.get_def(track_id)
	var main := SKPath.new()
	main.name = str(def["name"])
	main.build(def["pts"], true, def.get("zones", []), def.get("defaults", {}), mirror)
	world.add_path(main)
	for f: Dictionary in def.get("features", []):
		var g := f.duplicate()
		g["s0"] = main.s_of_u(float(f["u0"]))
		g["s1"] = main.s_of_u(float(f["u1"]))
		if mirror:
			var d0 := -float(f["d1"])
			var d1 := -float(f["d0"])
			g["d0"] = d0
			g["d1"] = d1
		main.add_feature(g)
	for lg: Array in def.get("low_gravity", []):
		world.low_gravity_zones.append(Vector3(0, main.s_of_u(float(lg[0])), main.s_of_u(float(lg[1]))))
	for w: Array in def.get("water", []):
		water.append(Vector2(main.s_of_u(float(w[0])), main.s_of_u(float(w[1]))))
	world.build_grid()
	start_s = main.s_of_u(float(def.get("start_u", 0.0)))
	# Item-Kisten: je Reihe 4–5 quer über den Asphalt
	var row := 0
	for u in def.get("boxes", []):
		var s := main.s_of_u(float(u))
		var w := main.hw_at(s)
		var count := 5 if w > 9.5 else 4
		for j in count:
			var d := lerpf(-w * 0.72, w * 0.72, float(j) / (count - 1))
			box_slots.append(Vector3(s, d, row))
		row += 1
	for c: Array in def.get("coins", []):
		var s0 := main.s_of_u(float(c[0]))
		var s1 := main.s_of_u(float(c[1]))
		var span := main.s_delta(s0, s1)
		if span < 0.0:
			span += main.length
		var cnt := maxi(3, int(span / 6.0))
		for j in cnt:
			var d := float(c[2]) * (-1.0 if mirror else 1.0)
			coin_slots.append(Vector2(main.wrap_s(s0 + span * j / (cnt - 1)), d))
	_racing_line()


func main() -> SKPath:
	return world.paths[0]


func length() -> float:
	return world.paths[0].length


## Fortschritt ab der Startlinie (0 .. Länge).
func rel_s(s: float) -> float:
	return fposmod(s - start_s, length())


## Startaufstellung: 8 Plätze in zwei versetzten Reihen hinter der Linie. Platz 0 = vorne.
func grid_slot(i: int) -> Vector2:
	var m := main()
	var w := m.hw_at(start_s)
	var row := i
	var side := -1.0 if i % 2 == 0 else 1.0
	var s := start_s - 6.0 - row * 4.2
	return Vector2(m.wrap_s(s), side * w * 0.38)


## Wasser unter der Stelle s (für Spritzer bei einem Sturz)?
func is_water(s: float) -> bool:
	for w in water:
		if main().s_in(s, w.x - 4.0, w.y + 12.0):
			return true
	return false


## Ideallinie: an Kurveninnenseiten schneiden, geglättet; dazu ein Kurventempo je Stelle.
func _racing_line() -> void:
	var m := main()
	var n := m.n
	line.resize(n)
	line_speed.resize(n)
	var raw := PackedFloat32Array()
	raw.resize(n)
	for k in n:
		# Krümmung vorausschauend gemittelt
		var acc := 0.0
		for o in range(-6, 14):
			acc += m.kappa[m._idx(k + o)]
		acc /= 20.0
		var lim := m.hw[k] * 0.62
		raw[k] = clampf(acc * 260.0, -1.0, 1.0) * lim
	# mehrfach glätten
	var cur := raw
	for it in 6:
		var nxt := PackedFloat32Array()
		nxt.resize(n)
		for k in n:
			var a := 0.0
			for o in range(-8, 9):
				a += cur[m._idx(k + o)]
			nxt[k] = a / 17.0
		cur = nxt
	for k in n:
		var lim := m.hw[k] * 0.7
		line[k] = clampf(cur[k], -lim, lim)
		# erreichbares Kurventempo aus der Krümmung in den nächsten 25 m
		var kmax := 0.0
		for o in range(0, 25):
			kmax = maxf(kmax, absf(m.kappa[m._idx(k + o)]))
		line_speed[k] = sqrt(30.0 / maxf(kmax, 0.0005))
	# Lücken und Rampen: geradeaus und mittig
	for k in n:
		if m.no_floor[k] != 0:
			line[k] = 0.0
