class_name SKHazards
extends RefCounted
## Bewegte Gefahren je Strecke (Logik): Schafe auf der Weide, Staubteufel im Canyon, Trümmerregen auf der
## Hochstraße (mit Warnschatten), Asteroiden im All. Die Grafik liest pos/kind aus `items`.

var race: SKRace
var kind := ""
var items: Array[Dictionary] = []   ## {pos, s, d, phase, speed, r, state, t}
var rng := RandomNumberGenerator.new()
var _next := 3.0


func setup(r: SKRace) -> void:
	race = r
	var def: Dictionary = r.track.def.get("hazards", {})
	if def.is_empty():
		return
	kind = str(def["kind"])
	var m := r.track.main()
	rng.seed = hash(r.track.id) + 17
	var s0 := m.s_of_u(float(def["u0"]))
	var s1 := m.s_of_u(float(def["u1"]))
	var span := m.s_delta(s0, s1)
	if span < 0.0:
		span += m.length
	var n := int(def["count"])
	for i in n:
		var s := m.wrap_s(s0 + span * (i + 0.5) / n)
		var h := {"s": s, "d": 0.0, "phase": rng.randf() * TAU, "speed": rng.randf_range(0.8, 1.2), "r": 1.0,
			"state": "", "t": 0.0, "pos": m.point(s, 0.0), "s0": s0, "span": span}
		match kind:
			"schafe":
				h["r"] = 0.9
			"staubteufel":
				h["r"] = 1.6
			"asteroiden":
				h["r"] = 2.0
			"truemmer":
				h["state"] = "wait"
				h["t"] = rng.randf_range(1.0, 4.0)
				h["r"] = 2.6
		items.append(h)


func step(dt: float) -> void:
	if kind == "":
		return
	var m := race.track.main()
	var t := race.time
	for h in items:
		var s := float(h["s"])
		var e := m.edge_at(s, 1) - 1.5
		match kind:
			"schafe":
				# trotten quer über die Weide, bleiben am Rand kurz stehen
				var ph := float(h["phase"]) + t * 0.22 * float(h["speed"])
				var x := sin(ph)
				x = clampf(x * 1.25, -1.0, 1.0)
				h["d"] = x * e
				h["pos"] = m.point(s, float(h["d"]), 0.0)
				h["dir"] = signf(cos(ph))
			"staubteufel":
				var ph2 := float(h["phase"]) + t * 0.35 * float(h["speed"])
				h["d"] = sin(ph2) * (e - 1.0)
				var s2 := m.wrap_s(s + sin(ph2 * 0.5) * 14.0)
				h["pos"] = m.point(s2, float(h["d"]), 0.0)
			"asteroiden":
				var ph3 := fmod(float(h["phase"]) + t * 0.16 * float(h["speed"]), 1.0)
				var d := lerpf(-e - 26.0, e + 26.0, ph3)
				if int(float(h["phase"]) * 10.0) % 2 == 0:
					d = -d
				h["d"] = d
				h["pos"] = m.point(s, d, 1.6 + sin(t * 2.0 + float(h["phase"])) * 0.4)
			"truemmer":
				h["t"] = float(h["t"]) - dt
				if h["state"] == "wait" and float(h["t"]) <= 0.0:
					# Stelle in der Nähe des Spielers bzw. eines Karts im Abschnitt
					var s_pick := m.wrap_s(float(h["s0"]) + rng.randf() * float(h["span"]))
					for k in race.karts:
						if m.s_in(k.main_s, float(h["s0"]), m.wrap_s(float(h["s0"]) + float(h["span"]))) and rng.randf() < 0.5:
							s_pick = m.wrap_s(k.main_s + 22.0 + k.speed * 0.8)
							break
					h["s"] = s_pick
					h["d"] = rng.randf_range(-m.hw_at(s_pick) * 0.8, m.hw_at(s_pick) * 0.8)
					h["pos"] = m.point(s_pick, float(h["d"]), 0.0)
					h["state"] = "warn"
					h["t"] = 1.3
					race.events.append({"type": "debris_warn", "pos": h["pos"]})
				elif h["state"] == "warn" and float(h["t"]) <= 0.0:
					h["state"] = "impact"
					h["t"] = 0.5
					race.events.append({"type": "debris", "pos": h["pos"]})
					for k in race.karts:
						if k.pos.distance_to(h["pos"]) < float(h["r"]) + 0.8 and k.respawn_t <= 0.0:
							if k.apply_hit(SKKart.St.TUMBLE):
								SKItems.drop_item(race, k)
				elif h["state"] == "impact" and float(h["t"]) <= 0.0:
					h["state"] = "wait"
					h["t"] = rng.randf_range(1.5, 3.5)
				continue
		# Berührung
		var hp: Vector3 = h["pos"]
		for k in race.karts:
			if k.respawn_t > 0.0 or k.ghost_t > 0.0:
				continue
			var rel := k.pos - hp
			if Vector2(rel.x, rel.z).length() < float(h["r"]) + 0.8 and absf(rel.y) < 3.0:
				var eff := SKKart.St.SPIN
				if kind == "asteroiden":
					eff = SKKart.St.TUMBLE
				if k.invincible():
					continue
				if k.apply_hit(eff):
					SKItems.drop_item(race, k)
					if kind == "staubteufel":
						k.vel += Vector3.UP * 5.0
						k.on_ground = false
					race.events.append({"type": "hazard_hit", "kart": k, "pos": k.pos, "kind": kind})
