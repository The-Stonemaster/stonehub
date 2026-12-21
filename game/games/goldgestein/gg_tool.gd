class_name GGTool
extends RefCounted
## Werkzeug im Boden (Löffel, Schaufel, Schild): Schneide als Reihe von Punkten über die Breite.
## Liegt Boden über der Schneide, wird er abgetragen – in den Löffel (wenn die Öffnung voraus geht und Platz ist)
## oder vor das Werkzeug geschoben (Schild, voller Löffel, Rücken voraus). Der Boden setzt dem Werkzeug einen
## Widerstand entgegen: Härte (N/m²) × eingetauchte Fläche; Fels lässt sich nicht schneiden.
##
## Ergebnis eines Schnitts in den Feldern unten; Volumen und Gold des Abgetragenen stehen in terrain.out_*.

var force := 0.0                 ## Widerstand (N), entgegen der Bewegung
var depth := 0.0                 ## größte Eintauchtiefe der Schneide (m)
var rock := false                ## Fels unter der Schneide
var blocked := 0                 ## Schürffeld ohne Recht (Nummer)
var taken := 0.0                 ## in diesem Schnitt abgetragen (m³)
var pushed := 0.0                ## vor das Werkzeug geschoben (m³)
var hardness_max := 0.0


func reset() -> void:
	force = 0.0
	depth = 0.0
	rock = false
	blocked = 0
	taken = 0.0
	pushed = 0.0
	hardness_max = 0.0


## Schneide entlang edge (Weltpunkte, Abstand seg_w). fill_room: Platz im Löffel (m³), 0 = nichts aufnehmen.
## push_dir: Richtung, in die nicht aufgenommenes Material geschoben wird (waagerecht, Länge egal);
## Vector3.ZERO = nicht schieben (dann wird nur Widerstand berechnet). max_cut: höchstens so tief je Punkt.
## Das Aufgenommene steht danach in t.out_vol / out_gold / out_kv (vorher begin_take aufrufen).
func cut(t: GGTerrain, edge: PackedVector3Array, seg_w: float, fill_room: float, push_dir: Vector3,
		moving: bool, max_cut: float = 0.6) -> void:
	var room := fill_room
	var pd := Vector3(push_dir.x, 0.0, push_dir.z)
	if pd.length_squared() > 1e-6:
		pd = pd.normalized()
	for p in edge:
		var k := t.index_at(p.x, p.z)
		if k < 0:
			continue
		var hk := t.h[k]
		var pen := hk - p.y
		if pen <= 0.0:
			continue
		depth = maxf(depth, pen)
		var hard := t.hardness(k, p.y)
		hardness_max = maxf(hardness_max, hard)
		var pe := minf(pen, max_cut)
		force += hard * pe * seg_w
		if hard >= GGDefs.K_FELS:
			rock = true
		if not moving:
			continue
		# abtragen bis zur Schneide (nie unter den Fels)
		var target := maxf(p.y, hk - max_cut)
		if room > 0.0:
			var before := t.out_vol
			t.take(k, target, room)
			var got := t.out_vol - before
			room -= got
			taken += got
		elif pd != Vector3.ZERO:
			# schieben: entnehmen und einen Punkt voraus ablegen
			var v0 := t.out_vol
			var g0 := t.out_gold
			var kv0 := t.out_kv.duplicate()
			t.take(k, target)
			var dv := t.out_vol - v0
			var dg := t.out_gold - g0
			if dv > 0.0:
				var kind := 0
				var best := -1.0
				for i in 3:
					var d := t.out_kv[i] - kv0[i]
					if d > best:
						best = d
						kind = i
				# zurück aus der Bilanz nehmen (es bleibt im Gelände)
				t.out_vol = v0
				t.out_gold = g0
				t.out_kv = kv0
				var ahead := p + pd * (GGTerrain.RES * 1.2)
				t.deposit_at(ahead.x, ahead.z, dv, dg, kind)
				pushed += dv
		if t.out_blocked != 0:
			blocked = t.out_blocked


## Tragfähigkeit des Bodens für ein Werkzeug (N): x = waagerecht (die Schicht vor der Schneide bis max_cut tief
## durchschneiden), y = nach oben (Schneide eindrücken bzw. Aufliegen; bear: Anteil der Breite, der trägt).
## dir_h: waagerechte Bewegungsrichtung (Einheit) für den Blick voraus, oder 0.
static func limits(t: GGTerrain, edge: PackedVector3Array, seg_w: float, dir_h: Vector3, max_cut: float,
		bear := 0.07, look := 0.35) -> Vector2:
	var lh := 0.0
	var lu := 0.0
	for p in edge:
		var k := t.index_at(p.x, p.z)
		if k < 0:
			continue
		var f := _cut_res(t, k, p.y, max_cut)
		if dir_h != Vector3.ZERO:
			# Boden kurz vor der Schneide (Haufen, Wand): gewachsener Teil hart, lose Schüttung weich
			for d: float in [look, look * 2.0]:
				var q := p + dir_h * d
				var kq := t.index_at(q.x, q.z)
				if kq >= 0:
					f = maxf(f, _cut_res(t, kq, p.y, max_cut))
		lh += f * seg_w
		var pen := t.h[k] - p.y
		if pen > -0.03:
			var hb := t.hardness(k, p.y - 0.02)
			lu += hb * seg_w * (bear + 0.35 * clampf(pen, 0.0, 0.4)) * clampf((pen + 0.03) / 0.05, 0.0, 1.0)
	return Vector2(lh, lu)


## Schneidwiderstand je Meter Breite (N/m) für eine Schneide in Höhe y an Punkt k: gewachsener Boden über der
## Schneide × seine Härte + lose Schüttung darüber × Härte der Schüttung, zusammen höchstens max_cut hoch.
static func _cut_res(t: GGTerrain, k: int, y: float, max_cut: float) -> float:
	var nat_top := t.nat[k]
	var c_nat := clampf(nat_top - y, 0.0, max_cut)
	var c_loose := clampf(t.h[k] - maxf(nat_top, y), 0.0, max_cut - c_nat)
	var f := 0.0
	if c_nat > 0.0:
		f += t.hardness(k, y + 0.01) * c_nat
	if c_loose > 0.0:
		f += GGDefs.K_LOOSE * c_loose
	return f


## Rücken/Boden des Werkzeugs drückt auf den Boden: Kraft nach oben (N) für Punkte unter der Oberfläche.
static func press(t: GGTerrain, pts: PackedVector3Array, seg_w: float, k_press: float) -> float:
	var f := 0.0
	for p in pts:
		var pen := t.height_at(p.x, p.z) - p.y
		if pen > 0.0:
			f += k_press * minf(pen, 0.4) * seg_w
	return f


## Punkte gleichmäßig auf einer Strecke (für Schneiden), Abstand höchstens step.
static func line(a: Vector3, b: Vector3, step: float) -> PackedVector3Array:
	var n := maxi(2, int(ceilf(a.distance_to(b) / step)) + 1)
	var out := PackedVector3Array()
	for i in n:
		out.append(a.lerp(b, float(i) / float(n - 1)))
	return out
