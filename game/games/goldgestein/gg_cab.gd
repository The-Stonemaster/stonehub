class_name GGCab
extends RefCounted
## Führerhäuser von Goldgestein – nicht Low Poly, sondern detailreich, innen und außen:
## Rahmen mit gerundeten Säulen, Dach mit Arbeitsscheinwerfern, Rundumleuchte, Klimagerät und Antenne, getöntes
## Glas, Tür mit Griff, Scheibenwischer, Spiegel, Haltegriffe, Trittstufen. Innen Sitz mit Armlehnen und Kopfstütze,
## Gummimatte, je nach Fahrzeug Joystick-Konsolen, Fahrhebel und Pedale, Lenkrad mit Armaturen und Zeigern,
## Bildschirm mit Anzeigen, Schalterleiste mit leuchtenden Tasten, Feuerlöscher, Radio, Innenlicht.
##
## Ursprung: Mitte des Kabinenbodens; x rechts, y oben, −z vorne. Bewegliche Teile (Joysticks, Lenkrad, Zeiger,
## Rundumleuchte) sind eigene Knoten und stehen im Ergebnis; „eye“ ist der Augpunkt des Fahrers.

const GLOW_GREEN := Color(0.35, 1.0, 0.45, 0.2)
const GLOW_AMBER := Color(1.0, 0.68, 0.18, 0.15)
const GLOW_RED := Color(1.0, 0.25, 0.2, 0.25)
const GLOW_BLUE := Color(0.4, 0.75, 1.0, 0.2)
const GLOW_WHITE := Color(1.0, 0.97, 0.88, 0.1)
## Innenraum und bewegte Teile darin (Joysticks, Hebel, Zeiger, Lenkrad) nur bis zu diesem Abstand zeichnen –
## von weiter weg sind sie durch die Scheiben nicht zu erkennen (spart Zeichenaufrufe bei vielen Maschinen).
const INTERIOR_RANGE := 40.0
const SEAT := Color8(58, 60, 66)
const SEAT_2 := Color8(84, 86, 92)
const PLASTIC := Color8(72, 74, 78)
const PLASTIC_L := Color8(150, 152, 150)
const RUBBER := Color8(30, 30, 32)
const METAL := Color8(160, 164, 168)


## kind: bagger, kipper, lader, raupe. paint: Lackfarbe. Rückgabe: Knoten und Augpunkt.
static func _inside(mi: MeshInstance3D) -> MeshInstance3D:
	mi.visibility_range_end = INTERIOR_RANGE
	return mi


static func build(parent: Node3D, size: Vector3, kind: String, paint: Color, door_left := true) -> Dictionary:
	var root := Node3D.new()
	root.name = "Fuehrerhaus"
	parent.add_child(root)
	var out := {"root": root}
	var ext := GGMesh.new()
	var inn := GGMesh.new()
	var glass := GGMesh.new()
	var w := size.x
	var h := size.y
	var d := size.z
	var hw := w * 0.5
	var hd := d * 0.5
	var sill := h * (0.12 if kind == "bagger" else 0.4)
	var lean := d * 0.06          # A-Säulen oben etwas nach hinten
	var dark := GGMesh.shade(paint, 0.35)
	var frame := Color8(40, 42, 44) if kind != "kipper" else paint
	# --- Rahmen: Säulen (gerundet), Schweller, Dachrahmen
	var post := 0.075
	var corners := [Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd)]
	for i in 4:
		var c: Vector3 = corners[i]
		var top := c + Vector3(0, h, lean if c.z < 0.0 else 0.0)
		ext.capsule(c + Vector3(-signf(c.x) * post * 0.5, 0.02, -signf(c.z) * post * 0.5),
			top + Vector3(-signf(c.x) * post * 0.5, -0.02, -signf(c.z) * post * 0.5), post * 0.55, post * 0.55, frame, 8, 2)
	# Mittelsäule an der Türseite (Tür hinten angeschlagen)
	var door_x := -hw if door_left else hw
	var mid_z := hd - d * 0.42
	ext.capsule(Vector3(door_x, 0.02, mid_z), Vector3(door_x, h - 0.02, mid_z), post * 0.45, post * 0.45, frame, 8, 2)
	# Dach
	ext.rounded_box(Vector3(0, h + 0.05, lean * 0.5), Vector3(w + 0.1, 0.12, d + 0.12 - lean * 0.3), 0.05, paint if kind != "bagger" else GGMesh.shade(paint, 0.95))
	ext.rounded_box(Vector3(0, h + 0.13, lean * 0.5 + 0.05), Vector3(w * 0.82, 0.05, d * 0.7), 0.025, GGMesh.shade(paint, 0.85))
	# Brüstung unten (lackiert) – vorne beim Bagger nur ein schmaler Streifen
	var front_sill := sill if kind != "bagger" else h * 0.08
	ext.rounded_box(Vector3(0, front_sill * 0.5, -hd + 0.03), Vector3(w, front_sill, 0.06), 0.02, paint)
	ext.rounded_box(Vector3(0, sill * 0.5, hd - 0.03), Vector3(w, sill, 0.06), 0.02, paint)
	ext.rounded_box(Vector3(hw - 0.03, sill * 0.5, 0), Vector3(0.06, sill, d), 0.02, paint)
	ext.rounded_box(Vector3(-hw + 0.03, sill * 0.5, 0), Vector3(0.06, sill, d), 0.02, paint)
	ext.rounded_box(Vector3(0, 0.025, 0), Vector3(w + 0.04, 0.05, d + 0.04), 0.02, dark)
	# Regenrinne / Dachkante
	for s: float in [-1.0, 1.0]:
		ext.capsule(Vector3(s * (hw + 0.04), h - 0.01, -hd + lean), Vector3(s * (hw + 0.04), h - 0.01, hd), 0.018, 0.018, METAL, 6, 1)
	# --- Glas
	var g_col := Color(1, 1, 1, 1)
	var fl := Vector3(-hw + post * 0.4, front_sill, -hd + 0.02)
	var fr := Vector3(hw - post * 0.4, front_sill, -hd + 0.02)
	var tl := Vector3(-hw + post * 0.4, h - 0.04, -hd + lean + 0.02)
	var tr := Vector3(hw - post * 0.4, h - 0.04, -hd + lean + 0.02)
	glass.fquad(fl, fr, tr, tl, g_col)
	# Seiten (links Tür + hinteres Feld, rechts durchgehend), hinten
	for s: float in [-1.0, 1.0]:
		var x := s * (hw - 0.015)
		glass.fquad(Vector3(x, sill, -hd + 0.03), Vector3(x, sill, hd - 0.03), Vector3(x, h - 0.04, hd - 0.03),
			Vector3(x, h - 0.04, -hd + lean + 0.03), g_col)
	glass.fquad(Vector3(hw - 0.03, sill, hd - 0.015), Vector3(-hw + 0.03, sill, hd - 0.015), Vector3(-hw + 0.03, h - 0.04, hd - 0.015),
		Vector3(hw - 0.03, h - 0.04, hd - 0.015), g_col)
	# Dachfenster beim Bagger
	if kind == "bagger":
		glass.fquad(Vector3(-hw * 0.6, h + 0.115, -hd * 0.5), Vector3(hw * 0.6, h + 0.115, -hd * 0.5), Vector3(hw * 0.6, h + 0.115, hd * 0.05),
			Vector3(-hw * 0.6, h + 0.115, hd * 0.05), g_col)
	# --- Tür: Rahmen, Griff, Scharniere
	var dz0 := mid_z
	var dz1 := -hd + 0.06
	var dx := door_x + signf(door_x) * 0.012
	for yy: float in [sill + 0.02, h * 0.72]:
		ext.capsule(Vector3(dx, yy, dz1), Vector3(dx, yy, dz0), 0.012, 0.012, frame, 6, 1)
	ext.capsule(Vector3(dx + signf(door_x) * 0.03, sill * 0.85 + 0.25, dz1 + 0.12), Vector3(dx + signf(door_x) * 0.03, sill * 0.85 + 0.25, dz1 + 0.3), 0.018, 0.018, METAL, 6, 2)
	for yy: float in [0.35, h - 0.35]:
		ext.fbox(Vector3(dx, yy, dz0 - 0.02), Vector3(0.04, 0.12, 0.05), METAL)
	# Haltegriff außen, Trittstufen
	var hx := door_x + signf(door_x) * 0.1
	ext.tube(PackedVector3Array([Vector3(hx, 0.25, dz0 + 0.05), Vector3(hx + signf(door_x) * 0.04, 0.6, dz0 + 0.05),
		Vector3(hx + signf(door_x) * 0.04, h * 0.85, dz0 + 0.05), Vector3(hx, h * 0.92, dz0 + 0.05)]), PackedFloat32Array([0.017]),
		PackedColorArray([Color8(230, 230, 228)]), 6, true, true)
	# --- Scheibenwischer
	var wb := Vector3(hw * 0.35, front_sill + 0.03, -hd - 0.01)
	ext.fbox(wb + Vector3(-0.0, 0.02, 0), Vector3(0.04, 0.04, 0.03), RUBBER)
	var wtop := wb + Vector3(-w * 0.32, h * 0.42, lean * 0.5)
	ext.capsule(wb, wtop, 0.012, 0.009, RUBBER, 5, 1)
	ext.capsule(wtop + Vector3(0.05, -0.25, 0.0), wtop + Vector3(-0.05, 0.25, 0.0), 0.01, 0.01, RUBBER, 5, 1)
	# --- Spiegel
	for s: float in [-1.0, 1.0]:
		var base := Vector3(s * (hw + 0.02), h * 0.62, -hd + 0.05)
		var tip := base + Vector3(s * 0.32, 0.08, -0.05)
		ext.capsule(base, tip, 0.015, 0.012, RUBBER, 5, 1)
		ext.rounded_box(tip + Vector3(s * 0.04, -0.06, 0), Vector3(0.05, 0.26, 0.17), 0.02, RUBBER)
		ext.fquad_out(tip + Vector3(s * 0.04, -0.17, -0.07), tip + Vector3(s * 0.04, 0.05, -0.07),
			tip + Vector3(s * 0.04, 0.05, 0.07), tip + Vector3(s * 0.04, -0.17, 0.07), Color(0.75, 0.82, 0.88, 0.75), Vector3(0, 0, 1))
	# --- Dach: Arbeitsscheinwerfer, Rundumleuchte, Klimagerät, Antenne
	for s: float in [-1.0, 1.0]:
		for zz: float in [-hd + lean - 0.02, hd - 0.02]:
			var lp := Vector3(s * hw * 0.62, h + 0.17, zz)
			ext.rounded_box(lp, Vector3(0.16, 0.1, 0.09), 0.025, Color8(34, 34, 36))
			var face := -1.0 if zz < 0.0 else 1.0
			ext.fquad_out(lp + Vector3(-0.065, -0.04, face * 0.047), lp + Vector3(0.065, -0.04, face * 0.047),
				lp + Vector3(0.065, 0.04, face * 0.047), lp + Vector3(-0.065, 0.04, face * 0.047), GLOW_WHITE, Vector3(0, 0, face))
	ext.rounded_box(Vector3(hw * 0.1, h + 0.2, hd * 0.55), Vector3(w * 0.45, 0.12, d * 0.28), 0.03, PLASTIC_L)
	for i in 5:
		ext.fbox(Vector3(hw * 0.1 - w * 0.18 + i * w * 0.09, h + 0.265, hd * 0.55), Vector3(0.03, 0.012, d * 0.22), PLASTIC)
	ext.capsule(Vector3(hw * 0.75, h + 0.15, hd * 0.4), Vector3(hw * 0.78, h + 0.75, hd * 0.42), 0.006, 0.004, RUBBER, 4, 1)
	var beacon := Node3D.new()
	beacon.name = "Rundumleuchte"
	beacon.position = Vector3(-hw * 0.65, h + 0.15, hd * 0.6)
	root.add_child(beacon)
	var bm := GGMesh.new()
	bm.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.07, 0.0), Vector2(0.075, 0.02), Vector2(0.06, 0.1), Vector2(0.035, 0.15), Vector2(0.0, 0.16)]),
		PackedColorArray([Color8(30, 30, 30), Color(1.0, 0.55, 0.05, 0.55), Color(1.0, 0.55, 0.05, 0.4), Color(1.0, 0.6, 0.1, 0.35), Color(1.0, 0.6, 0.1, 0.35)]), Basis.IDENTITY, 12)
	bm.fbox(Vector3(0.03, 0.08, 0), Vector3(0.02, 0.05, 0.05), Color(1.0, 0.95, 0.7, 0.02))
	beacon.add_child(GGArt.instance(bm.commit(), GGArt.lit(0.3, 0.5), false))
	out["beacon"] = beacon
	# --- Innen: Boden, Matte, Wände innen, Himmel
	inn.fbox(Vector3(0, 0.06, 0), Vector3(w - 0.12, 0.02, d - 0.12), RUBBER)
	for i in 7:
		inn.fbox(Vector3(0, 0.075, -hd + 0.18 + i * (d - 0.36) / 6.0), Vector3(w * 0.5, 0.01, 0.025), Color8(42, 42, 44))
	inn.fbox(Vector3(0, h - 0.06, lean * 0.5), Vector3(w - 0.14, 0.03, d - 0.16 - lean * 0.5), PLASTIC_L)
	inn.fbox(Vector3(0, h - 0.085, hd * 0.2), Vector3(0.22, 0.025, 0.12), GLOW_WHITE)
	inn.fbox(Vector3(0, sill * 0.5 + 0.04, hd - 0.08), Vector3(w - 0.16, sill - 0.02, 0.05), PLASTIC)
	for s: float in [-1.0, 1.0]:
		inn.fbox(Vector3(s * (hw - 0.07), sill * 0.5 + 0.04, 0), Vector3(0.05, sill - 0.02, d - 0.18), PLASTIC)
	# Sonnenrollo vorne
	inn.capsule(Vector3(-hw * 0.7, h - 0.11, -hd + lean + 0.06), Vector3(hw * 0.7, h - 0.11, -hd + lean + 0.06), 0.03, 0.03, PLASTIC, 8, 1)
	# --- Sitz
	var seat_z := hd * 0.25 if kind != "kipper" else hd * 0.18
	var seat_x := 0.0 if kind != "kipper" else -hw * 0.18
	var sb := Vector3(seat_x, 0.08, seat_z)
	inn.fcyl(sb + Vector3(0, 0.12, 0), Vector3.UP, 0.07, 0.24, 8, METAL)
	inn.rounded_box(sb + Vector3(0, 0.28, 0), Vector3(0.52, 0.09, 0.5), 0.035, SEAT_2)
	inn.rounded_box(sb + Vector3(0, 0.37, -0.02), Vector3(0.5, 0.1, 0.48), 0.05, SEAT)
	var back_c := sb + Vector3(0, 0.72, 0.22)
	inn.rounded_box(back_c, Vector3(0.5, 0.62, 0.11), 0.05, SEAT, Basis(Vector3.RIGHT, 0.17))
	inn.rounded_box(back_c + Vector3(0, 0.0, 0.065), Vector3(0.44, 0.54, 0.04), 0.02, SEAT_2, Basis(Vector3.RIGHT, 0.17))
	inn.rounded_box(sb + Vector3(0, 1.14, 0.3), Vector3(0.3, 0.17, 0.09), 0.04, SEAT, Basis(Vector3.RIGHT, 0.12))
	for s: float in [-1.0, 1.0]:
		inn.rounded_box(sb + Vector3(s * 0.25, 0.32, 0.0), Vector3(0.05, 0.12, 0.46), 0.02, SEAT_2)
	# Gurt
	inn.capsule(sb + Vector3(-0.22, 0.42, 0.05), sb + Vector3(0.22, 0.42, 0.06), 0.012, 0.012, Color8(160, 60, 30), 4, 1)
	var eye := sb + Vector3(0, 1.12, -0.06)
	out["eye"] = eye
	# --- Bedienelemente je Fahrzeug
	if kind == "bagger" or kind == "raupe" or kind == "lader":
		for s: float in [-1.0, 1.0]:
			if kind == "lader" and s < 0.0:
				continue
			var cb := sb + Vector3(s * 0.38, 0.34, -0.06)
			inn.rounded_box(cb, Vector3(0.2, 0.2, 0.55), 0.04, PLASTIC)
			inn.rounded_box(cb + Vector3(0, 0.12, 0.08), Vector3(0.16, 0.05, 0.26), 0.02, SEAT)
			# kleine Tasten
			for i in 4:
				inn.fbox(cb + Vector3(-0.05 + (i % 2) * 0.1, 0.105, -0.18 + (i / 2) * 0.06), Vector3(0.035, 0.012, 0.035),
					[GLOW_GREEN, GLOW_AMBER, PLASTIC_L, GLOW_BLUE][i])
			var js := Node3D.new()
			js.name = "Joystick_" + ("rechts" if s > 0.0 else "links")
			js.position = cb + Vector3(0, 0.1, -0.16)
			root.add_child(js)
			var jm := GGMesh.new()
			jm.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.045, 0.0), Vector2(0.04, 0.025), Vector2(0.02, 0.05), Vector2(0.012, 0.06)]),
				PackedColorArray([RUBBER]), Basis.IDENTITY, 10, false, false)
			jm.capsule(Vector3(0, 0.03, 0), Vector3(0, 0.13, 0.0), 0.011, 0.011, METAL, 6, 1)
			jm.rounded_box(Vector3(0, 0.2, -0.01), Vector3(0.05, 0.13, 0.06), 0.022, RUBBER, Basis(Vector3.RIGHT, -0.25))
			jm.fbox(Vector3(0, 0.27, -0.025), Vector3(0.02, 0.01, 0.02), GLOW_RED)
			jm.fbox(Vector3(0.024, 0.23, -0.035), Vector3(0.01, 0.018, 0.018), METAL)
			js.add_child(_inside(GGArt.instance(jm.commit(), GGArt.lit(0.55, 0.35), false)))
			out["stick_r" if s > 0.0 else "stick_l"] = js
	if kind == "bagger":
		# Fahrhebel mit Pedalen vorne
		for s: float in [-1.0, 1.0]:
			var lv := Node3D.new()
			lv.name = "Fahrhebel_" + ("rechts" if s > 0.0 else "links")
			lv.position = Vector3(seat_x + s * 0.12, 0.1, -hd + 0.28)
			root.add_child(lv)
			var lm := GGMesh.new()
			lm.capsule(Vector3(0, 0, 0), Vector3(0, 0.55, -0.06), 0.014, 0.014, METAL, 6, 1)
			lm.capsule(Vector3(0, 0.55, -0.06), Vector3(0, 0.6, -0.04), 0.025, 0.025, RUBBER, 6, 2)
			lm.rounded_box(Vector3(0, 0.03, -0.12), Vector3(0.12, 0.03, 0.24), 0.012, RUBBER, Basis(Vector3.RIGHT, 0.35))
			lv.add_child(_inside(GGArt.instance(lm.commit(), GGArt.lit(0.6, 0.3), false)))
			out["travel_r" if s > 0.0 else "travel_l"] = lv
		inn.rounded_box(Vector3(seat_x, 0.12, -hd + 0.18), Vector3(0.5, 0.1, 0.14), 0.03, PLASTIC)
		# Bildschirm an der rechten Säule
		var mon := Vector3(hw - 0.2, h * 0.55, -hd + 0.18)
		inn.rounded_box(mon, Vector3(0.24, 0.17, 0.05), 0.02, PLASTIC)
		inn.capsule(mon + Vector3(0.05, -0.08, 0.02), Vector3(hw - 0.08, h * 0.45, -hd + 0.1), 0.012, 0.012, PLASTIC, 5, 1)
		_screen(inn, mon + Vector3(0, 0, -0.027), Vector2(0.2, 0.13), Basis(Vector3.UP, 0.4))
	if kind == "kipper" or kind == "lader":
		# Armaturenbrett mit Rundinstrumenten, Lenksäule und Lenkrad, Pedale
		var dash_z := -hd + 0.22
		inn.rounded_box(Vector3(0, sill - 0.03, dash_z), Vector3(w - 0.2, 0.16, 0.34), 0.05, PLASTIC)
		inn.rounded_box(Vector3(seat_x, sill + 0.08, dash_z + 0.05), Vector3(0.46, 0.14, 0.12), 0.04, PLASTIC, Basis(Vector3.RIGHT, -0.5))
		var gauges := []
		for gi in 2:
			var gc := Vector3(seat_x - 0.11 + gi * 0.22, sill + 0.11, dash_z + 0.12)
			var gb := Basis(Vector3.RIGHT, -0.5)
			inn.lathe(gc, PackedVector2Array([Vector2(0.075, -0.01), Vector2(0.075, 0.0), Vector2(0.0, 0.0)]),
				PackedColorArray([METAL, Color8(18, 20, 22), Color8(18, 20, 22)]), gb * Basis(Vector3.RIGHT, PI * 0.5), 16, false, false)
			for t in 9:
				var a := deg_to_rad(-120.0 + t * 30.0)
				var p0 := gc + gb * Basis(Vector3.RIGHT, PI * 0.5) * Vector3(sin(a) * 0.06, 0.004, -cos(a) * 0.06)
				inn.fbox(p0, Vector3(0.006, 0.006, 0.006), GLOW_WHITE if t < 7 else GLOW_RED)
			var needle := Node3D.new()
			needle.name = "Zeiger_%d" % gi
			needle.position = gc + gb * Vector3(0, 0, 0.006)
			needle.basis = gb
			root.add_child(needle)
			var nm := GGMesh.new()
			nm.fbox(Vector3(0, 0.025, 0), Vector3(0.006, 0.05, 0.004), Color(1.0, 0.4, 0.1, 0.3))
			nm.fcyl(Vector3.ZERO, Vector3.BACK, 0.01, 0.006, 8, METAL)
			needle.add_child(_inside(GGArt.instance(nm.commit(), GGArt.lit(0.5, 0.4), false)))
			gauges.append(needle)
		out["needles"] = gauges
		# Warnleuchten
		for i in 6:
			inn.fbox(Vector3(seat_x - 0.15 + i * 0.06, sill + 0.025, dash_z + 0.16), Vector3(0.02, 0.012, 0.012),
				[GLOW_GREEN, GLOW_AMBER, GLOW_BLUE, GLOW_GREEN, GLOW_RED, GLOW_AMBER][i])
		var col_base := Vector3(seat_x, sill - 0.12, dash_z + 0.12)
		var wheel_c := Vector3(seat_x, sill + 0.22, dash_z + 0.36)
		inn.capsule(col_base, wheel_c, 0.035, 0.03, PLASTIC, 8, 1)
		var wheel := Node3D.new()
		wheel.name = "Lenkrad"
		wheel.position = wheel_c
		wheel.basis = Basis(Vector3.RIGHT, -0.75)
		root.add_child(wheel)
		var wm := GGMesh.new()
		var ring := PackedVector3Array()
		for i in 25:
			var a := TAU * i / 24.0
			ring.append(Vector3(cos(a) * 0.19, 0, sin(a) * 0.19))
		wm.tube(ring, PackedFloat32Array([0.016]), PackedColorArray([RUBBER]), 7, false, false)
		for a2: float in [PI * 0.5, PI * 1.17, PI * 1.83]:
			wm.capsule(Vector3.ZERO, Vector3(cos(a2) * 0.18, 0, sin(a2) * 0.18), 0.012, 0.012, PLASTIC, 5, 1)
		wm.lathe(Vector3(0, -0.01, 0), PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.045, 0.03), Vector2(0.0, 0.035)]), PackedColorArray([PLASTIC]), Basis.IDENTITY, 12, false, false)
		wm.fbox(Vector3(0, 0.03, 0), Vector3(0.03, 0.008, 0.03), GLOW_AMBER)
		wheel.add_child(_inside(GGArt.instance(wm.commit(), GGArt.lit(0.5, 0.4), false)))
		out["wheel"] = wheel
		for i in 3 if kind == "kipper" else 2:
			inn.rounded_box(Vector3(seat_x - 0.14 + i * 0.14, 0.14, -hd + 0.25), Vector3(0.08, 0.02, 0.16), 0.008, RUBBER, Basis(Vector3.RIGHT, 0.6))
		# Bildschirm in der Mitte (Kamera, Ladung)
		_screen(inn, Vector3(hw * 0.45, sill + 0.14, dash_z + 0.02), Vector2(0.18, 0.12), Basis(Vector3.RIGHT, -0.35))
	if kind == "raupe":
		var mon2 := Vector3(-hw + 0.25, sill + 0.15, -hd + 0.15)
		inn.rounded_box(mon2, Vector3(0.22, 0.16, 0.05), 0.02, PLASTIC)
		_screen(inn, mon2 + Vector3(0, 0, -0.027), Vector2(0.18, 0.12), Basis(Vector3.UP, -0.3))
	# Schalterleiste rechts, Radio, Feuerlöscher, Ablage
	var sw := Vector3(hw - 0.1, sill + 0.02, hd * 0.1)
	inn.rounded_box(sw, Vector3(0.1, 0.08, 0.42), 0.02, PLASTIC)
	for i in 6:
		inn.fbox(sw + Vector3(-0.01, 0.045, -0.17 + i * 0.068), Vector3(0.05, 0.014, 0.035),
			[GLOW_GREEN, PLASTIC_L, GLOW_AMBER, PLASTIC_L, GLOW_BLUE, GLOW_RED][i])
	var radio := Vector3(0, h - 0.18, hd - 0.15)
	inn.rounded_box(radio, Vector3(0.3, 0.09, 0.12), 0.015, PLASTIC)
	inn.fbox(radio + Vector3(-0.04, 0.0, -0.062), Vector3(0.14, 0.035, 0.005), GLOW_AMBER)
	for i in 2:
		inn.fcyl(radio + Vector3(0.09 + i * 0.03 - 0.015, 0, -0.065), Vector3.FORWARD, 0.012, 0.015, 8, METAL)
	var fe := Vector3(-hw + 0.16, 0.12, hd - 0.16)
	inn.capsule(fe, fe + Vector3(0, 0.36, 0), 0.055, 0.05, Color8(200, 30, 25), 10, 3)
	inn.fcyl(fe + Vector3(0, 0.44, 0), Vector3.UP, 0.02, 0.06, 6, Color8(30, 30, 30))
	inn.tube(PackedVector3Array([fe + Vector3(0.03, 0.46, 0), fe + Vector3(0.08, 0.4, 0.01), fe + Vector3(0.07, 0.15, 0.02)]),
		PackedFloat32Array([0.008]), PackedColorArray([RUBBER]), 5, false, true)
	inn.rounded_box(Vector3(hw * 0.3, sill - 0.02, hd - 0.15), Vector3(w * 0.4, 0.12, 0.14), 0.02, PLASTIC)
	# Lüftungsdüsen
	for i in 3:
		inn.fbox(Vector3(-hw * 0.5 + i * hw * 0.5, h - 0.12, hd - 0.1), Vector3(0.1, 0.04, 0.02), Color8(20, 20, 22))
	# --- Zusammensetzen
	var ext_mi := GGArt.instance(ext.commit(), GGArt.paint())
	ext_mi.name = "Kabine_aussen"
	root.add_child(ext_mi)
	var in_mi := _inside(GGArt.instance(inn.commit(), GGArt.interior(), false))
	in_mi.name = "Kabine_innen"
	root.add_child(in_mi)
	var gl := GGArt.instance(glass.commit(), GGArt.glass(), false)
	gl.name = "Glas"
	root.add_child(gl)
	out["glass"] = gl
	out["interior"] = in_mi
	return out


## Bildschirm mit leuchtenden Anzeigen (Balken, Kreis, Text-Andeutung).
static func _screen(m: GGMesh, c: Vector3, size: Vector2, b: Basis) -> void:
	var n := b * Vector3(0, 0, -1)
	var hx := b * Vector3(size.x * 0.5, 0, 0)
	var hy := b * Vector3(0, size.y * 0.5, 0)
	m.fquad_out(c - hx - hy, c + hx - hy, c + hx + hy, c - hx + hy, Color(0.05, 0.12, 0.16, 0.35), n)
	var o := c + n * 0.002
	# Balken
	for i in 4:
		var bx := o - hx * 0.8 + hx * (0.18 + i * 0.12) - hy * 0.7
		var hgt: float = [0.6, 0.85, 0.4, 0.7][i]
		m.fquad_out(bx - hx * 0.04, bx + hx * 0.04, bx + hx * 0.04 + hy * hgt, bx - hx * 0.04 + hy * hgt,
			[GLOW_GREEN, GLOW_GREEN, GLOW_AMBER, GLOW_BLUE][i], n)
	# Kreis-Anzeige
	var cc := o + hx * 0.45 + hy * 0.05
	for i in 10:
		var a0 := PI * 0.75 + i * PI * 0.15
		var p0 := cc + (b * Vector3(cos(a0), sin(a0), 0)) * size.y * 0.32
		m.fbox(p0, Vector3(0.008, 0.008, 0.002), GLOW_GREEN if i < 7 else GLOW_RED)
	m.fquad_out(o - hx * 0.85 + hy * 0.75, o - hx * 0.1 + hy * 0.75, o - hx * 0.1 + hy * 0.85, o - hx * 0.85 + hy * 0.85, GLOW_WHITE, n)


## Bewegliche Teile anpassen: Joysticks (−1 … 1), Lenkrad (rad), Zeiger (0 … 1), Rundumleuchte.
static func animate(cab: Dictionary, lx: float, ly: float, rx: float, ry: float, steer: float, g0: float, g1: float,
		travel_l: float, travel_r: float, t: float) -> void:
	if cab.has("stick_l"):
		(cab["stick_l"] as Node3D).basis = Basis.from_euler(Vector3(ly * 0.35, 0.0, -lx * 0.35))
	if cab.has("stick_r"):
		(cab["stick_r"] as Node3D).basis = Basis.from_euler(Vector3(ry * 0.35, 0.0, -rx * 0.35))
	if cab.has("wheel"):
		var wn := cab["wheel"] as Node3D
		wn.basis = Basis(Vector3.RIGHT, -0.75) * Basis(Vector3.UP, steer * 4.0)
	if cab.has("needles"):
		var arr: Array = cab["needles"]
		var vals := [g0, g1]
		for i in arr.size():
			var nd := arr[i] as Node3D
			nd.basis = Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, deg_to_rad(120.0) - clampf(float(vals[i]), 0.0, 1.0) * deg_to_rad(240.0))
	if cab.has("travel_l"):
		(cab["travel_l"] as Node3D).basis = Basis(Vector3.RIGHT, -travel_l * 0.3)
	if cab.has("travel_r"):
		(cab["travel_r"] as Node3D).basis = Basis(Vector3.RIGHT, -travel_r * 0.3)
	if cab.has("beacon"):
		(cab["beacon"] as Node3D).rotation.y = t * 6.0
