class_name SSGirl
extends Node3D
## Die Fahrerin (nach Leons Vorlagebild): schwarze Haare mit Zopf, blaue Jacke mit orangem Kragen, Rucksack,
## braune Shorts, graue Leggings, braune Stiefel mit orangen Socken.
## Aus einzelnen Low-Poly-Teilen; Arme und Beine werden je Bild per Zwei-Gelenk-IK an Griffe und Pedale
## gelegt (Paddelschaft, Riemengriffe, Pinne, Steuerrad, Lenker, Schot). Der Zopf schwingt mit einer Feder.
## Koordinaten: Boot-lokal (Knoten hängt am Optik-Knoten des Boots).

const SKIN := Color(0.98, 0.84, 0.74)
const HAIR := Color(0.09, 0.09, 0.12)
const JACKET := Color(0.22, 0.52, 0.92)
const JACKET_DARK := Color(0.16, 0.40, 0.76)
const COLLAR := Color(0.98, 0.56, 0.16)
const SHORTS := Color(0.66, 0.44, 0.27)
const LEGGINGS := Color(0.64, 0.64, 0.61)
const BOOT := Color(0.56, 0.33, 0.17)
const SOCK := Color(0.98, 0.62, 0.20)
const PACK := Color(0.14, 0.38, 0.80)
const UPPER_ARM := 0.27
const FOREARM := 0.26
const THIGH := 0.41
const SHIN := 0.41

var boat: SSBoat
var parts := {}
var _tail := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _tail_v := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _side := 1.0           ## Segeljolle: Seite, auf der sie sitzt (−1 links, +1 rechts)
var _t := 0.0
var _prev_head := Vector3.ZERO
var pose_name := ""


func setup(b: SSBoat) -> void:
	boat = b
	name = "Fahrerin"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pose_name = str(b.def["pose"])
	_build()


func _mk(n: String, m: SSMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = m.commit()
	mi.material_override = SSArt.world()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = SSArt.LAYER_BOAT
	add_child(mi)
	parts[n] = mi
	return mi


func _build() -> void:
	SSMesh.ico_tris()
	# Rumpf (Jacke) in eigenen Koordinaten: Becken bei 0, Schultern bei y = 0,46, Rücken nach +z
	var t := SSMesh.new()
	t.wedge(0.02, 0.30, -0.09, 0.09, -0.10, 0.10, 0.14, 0.16, JACKET)
	t.wedge(0.30, 0.48, -0.10, 0.10, -0.08, 0.09, 0.16, 0.15, JACKET)
	t.box(Vector3(0, 0.47, 0.02), Vector3(0.36, 0.06, 0.16), JACKET_DARK)
	t.box(Vector3(0, 0.5, -0.0), Vector3(0.13, 0.05, 0.12), COLLAR)
	t.box(Vector3(0, 0.25, -0.102), Vector3(0.012, 0.42, 0.01), JACKET_DARK)
	t.box(Vector3(0, 0.07, 0.0), Vector3(0.3, 0.05, 0.21), Color(0.12, 0.12, 0.14))
	t.blob(Vector3(0, 0.47, 0.11), Vector3(0.12, 0.06, 0.06), JACKET_DARK)
	# Rucksack mit Trägern
	t.aabb(Vector3(-0.15, 0.12, 0.1), Vector3(0.15, 0.47, 0.27), PACK, SSArt.shade(PACK, 1.1))
	t.aabb(Vector3(-0.15, 0.08, 0.12), Vector3(0.15, 0.16, 0.26), Color(0.1, 0.1, 0.12))
	t.aabb(Vector3(-0.11, 0.2, 0.27), Vector3(0.11, 0.36, 0.31), SSArt.shade(PACK, 0.85))
	for side in [-1.0, 1.0]:
		t.box(Vector3(side * 0.09, 0.3, -0.103), Vector3(0.035, 0.36, 0.01), Color(0.1, 0.1, 0.12))
		t.box(Vector3(side * 0.09, 0.47, 0.0), Vector3(0.035, 0.012, 0.2), Color(0.1, 0.1, 0.12))
	_mk("Oberkoerper", t)
	var hp := SSMesh.new()
	hp.wedge(-0.08, 0.08, -0.10, 0.10, -0.10, 0.10, 0.16, 0.15, SHORTS)
	_mk("Huefte", hp)
	var h := SSMesh.new()
	h.blob(Vector3(0, 0, 0), Vector3(0.1, 0.115, 0.105), SKIN)
	h.blob(Vector3(0, 0.03, 0.02), Vector3(0.112, 0.112, 0.112), HAIR)
	h.blob(Vector3(0, -0.04, 0.05), Vector3(0.1, 0.08, 0.08), HAIR)
	for side in [-1.0, 1.0]:
		h.tri2(Vector3(side * 0.02, 0.1, -0.095), Vector3(side * 0.11, 0.06, -0.06), Vector3(side * 0.07, -0.02, -0.095), HAIR)
		h.box(Vector3(side * 0.042, -0.005, -0.1), Vector3(0.028, 0.034, 0.01), Color(0.16, 0.12, 0.12))
		h.box(Vector3(side * 0.048, 0.004, -0.106), Vector3(0.008, 0.009, 0.004), Color(1, 1, 1))
	h.box(Vector3(0, -0.06, -0.1), Vector3(0.02, 0.006, 0.005), Color(0.75, 0.42, 0.38))
	h.box(Vector3(0, 0.035, 0.1), Vector3(0.05, 0.03, 0.03), COLLAR)
	_mk("Kopf", h)
	for i in 3:
		var p := SSMesh.new()
		var r0 := 0.045 - i * 0.01
		p.cone(Vector3.ZERO, Vector3.DOWN, r0, r0 - 0.01, 0.11, 6, HAIR, Color(0, 0, 0, 0), 0.0, false)
		_mk("Zopf%d" % i, p)
	for side in ["L", "R"]:
		var ua := SSMesh.new()
		ua.cylinder(Vector3(0, -UPPER_ARM / 2.0, 0), Vector3.UP, 0.05, UPPER_ARM + 0.04, 7, JACKET)
		_mk("Oberarm" + side, ua)
		var fa := SSMesh.new()
		fa.cylinder(Vector3(0, -FOREARM / 2.0 + 0.01, 0), Vector3.UP, 0.044, FOREARM - 0.02, 7, JACKET)
		fa.cylinder(Vector3(0, -FOREARM + 0.02, 0), Vector3.UP, 0.048, 0.04, 7, JACKET_DARK)
		fa.blob(Vector3(0, -FOREARM - 0.04, 0), Vector3(0.04, 0.055, 0.03), SKIN)
		if side == "L":
			fa.cylinder(Vector3(0, -FOREARM + 0.05, 0), Vector3.UP, 0.047, 0.02, 7, Color(0.1, 0.1, 0.1))
		_mk("Unterarm" + side, fa)
		var th := SSMesh.new()
		th.cylinder(Vector3(0, -0.06, 0), Vector3.UP, 0.075, 0.13, 7, SHORTS)
		th.cone(Vector3(0, -THIGH, 0), Vector3.UP, 0.055, 0.07, THIGH - 0.12, 7, LEGGINGS, Color(0, 0, 0, 0), 0.0, false)
		_mk("Oberschenkel" + side, th)
		var sh := SSMesh.new()
		sh.cone(Vector3(0, -SHIN + 0.12, 0), Vector3.UP, 0.045, 0.055, SHIN - 0.12, 7, LEGGINGS, Color(0, 0, 0, 0), 0.0, false)
		sh.cylinder(Vector3(0, -SHIN + 0.13, 0), Vector3.UP, 0.055, 0.04, 7, SOCK)
		sh.box(Vector3(0, -SHIN + 0.04, -0.02), Vector3(0.11, 0.14, 0.13), BOOT)
		sh.box(Vector3(0, -SHIN - 0.02, -0.06), Vector3(0.11, 0.05, 0.24), SSArt.shade(BOOT, 0.85))
		_mk("Unterschenkel" + side, sh)


# --- Pose -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if boat == null:
		return
	_t += delta
	update_pose(delta)


func update_pose(delta: float) -> void:
	var d := boat.def
	var seat: Vector3 = d["seat"]
	var pelvis := Transform3D(Basis.IDENTITY, seat + Vector3(0, 0.1, 0))
	var pitch := 0.0
	var roll := 0.0
	var twist := 0.0
	var hl := Vector3(-0.25, 0.25, -0.35)
	var hr := Vector3(0.25, 0.25, -0.35)
	var fl := Vector3(-0.12, -0.25, -0.6)
	var fr := Vector3(0.12, -0.25, -0.6)
	var face := 0.0           # Drehung des Beckens um y (π = schaut nach hinten)
	var nodes := boat.art.nodes if boat.art != null else {}
	match pose_name:
		"kayak":
			var pr := _paddle(nodes)
			twist = pr[0]
			hl = pr[1]
			hr = pr[2]
			pitch = 0.18 + pr[3]
			roll = pr[4]
			fl = seat + Vector3(-0.13, 0.02, -0.82)
			fr = seat + Vector3(0.13, 0.02, -0.82)
		"row":
			face = PI
			var r := _row(nodes)
			hl = r[0]
			hr = r[1]
			pitch = r[2]
			fl = seat + Vector3(-0.13, -0.02, 0.55)
			fr = seat + Vector3(0.13, -0.02, 0.55)
		"pedal":
			pitch = -0.12
			var lever: Node3D = nodes.get("Hebel")
			var crank: Node3D = nodes.get("Pedale")
			if lever != null:
				lever.rotation = Vector3(0, 0, -boat.steer * 0.5)
				hr = lever.transform * Vector3(0, 0.44, 0)
			hl = seat + Vector3(-0.08, 0.28, -0.32)
			if crank != null:
				crank.rotation = Vector3(boat.pedal_angle, 0, 0)
				fl = crank.transform * Vector3(-0.16, -0.17, 0) + Vector3(0, 0.05, 0)
				fr = crank.transform * Vector3(0.16, 0.17, 0) + Vector3(0, 0.05, 0)
				fl.x = seat.x - 0.1
				fr.x = seat.x + 0.1
			var wheel: Node3D = nodes.get("Rad")
			if wheel != null:
				wheel.rotation = Vector3(-boat.pedal_angle * 1.6, 0, 0)
			var rud: Node3D = nodes.get("Ruder")
			if rud != null:
				rud.rotation = Vector3(0, -boat.steer * float(d["steer_max"]), 0)
		"tiller":
			face = -0.35
			var motor: Node3D = nodes.get("Motor")
			if motor != null:
				motor.rotation = Vector3(0, -boat.steer * float(d["steer_max"]), 0)
				hl = motor.transform * Vector3(0, 0.33, -0.58)
				var prop: Node3D = nodes.get("Propeller")
				if prop != null:
					prop.rotation = Vector3(0, 0, boat.prop_spin)
			hr = seat + Vector3(0.18, 0.05, -0.15)
			pitch = 0.15 + absf(boat.speed_fwd) * 0.01
			fl = seat + Vector3(-0.32, -0.32, -0.45)
			fr = seat + Vector3(-0.1, -0.32, -0.5)
		"wheel":
			var wh: Node3D = nodes.get("Steuerrad")
			if wh != null:
				wh.rotation = Vector3(-0.55, 0, 0)
				wh.rotate_object_local(Vector3.BACK, -boat.steer * 1.6)
				hl = wh.transform * Vector3(-0.17, 0.08, 0)
				hr = wh.transform * Vector3(0.17, 0.08, 0)
			var drive: Node3D = nodes.get("Antrieb")
			if drive != null:
				drive.rotation = Vector3(0, -boat.steer * float(d["steer_max"]), 0)
				var prop: Node3D = nodes.get("Propeller")
				if prop != null:
					prop.rotation = Vector3(0, 0, boat.prop_spin)
			pitch = 0.05
			fl = seat + Vector3(-0.12, -0.32, -0.62)
			fr = seat + Vector3(0.12, -0.32, -0.62)
		"jetski":
			var bars: Node3D = nodes.get("Lenker")
			if bars != null:
				bars.rotation = Vector3(0.2, -boat.steer * 0.45, 0)
				hl = bars.transform * Vector3(-0.32, 0.2, 0)
				hr = bars.transform * Vector3(0.32, 0.2, 0)
			var nz: Node3D = nodes.get("Duese")
			if nz != null:
				nz.rotation = Vector3(0, -boat.steer * float(d["steer_max"]), 0)
			pitch = 0.42 + clampf(boat.throttle, 0.0, 1.0) * 0.12
			roll = -boat.lean * 0.5
			fl = Vector3(-0.42, 0.34, 0.25)
			fr = Vector3(0.42, 0.34, 0.25)
		"hover":
			var bars: Node3D = nodes.get("Lenker")
			if bars != null:
				bars.rotation = Vector3(0, -boat.steer * 0.4, 0)
				hl = bars.transform * Vector3(-0.2, 0.0, 0)
				hr = bars.transform * Vector3(0.2, 0.0, 0)
			var fan: Node3D = nodes.get("Luftschraube")
			if fan != null:
				fan.rotation = Vector3(0, 0, boat.prop_spin)
			for k in [-1, 1]:
				var vane: Node3D = nodes.get("Klappe_%d" % k)
				if vane != null:
					vane.rotation = Vector3(0, -boat.steer * float(d["steer_max"]), 0)
			pitch = 0.1
			fl = seat + Vector3(-0.12, -0.32, -0.55)
			fr = seat + Vector3(0.12, -0.32, -0.55)
		"sail":
			var s := _sail(nodes, delta)
			pelvis.origin = s[0]
			hl = s[1]
			hr = s[2]
			roll = s[3]
			face = s[4]
			fl = s[5]
			fr = s[6]
			pitch = 0.1
	_apply(pelvis, face, pitch, roll, twist, hl, hr, fl, fr, delta)


## Kajak: Paddel nach Schlagphase stellen; liefert [Drehung, Hand L, Hand R, Vorlage, Seitenneigung].
func _paddle(nodes: Dictionary) -> Array:
	var pad: Node3D = nodes.get("Paddel")
	var seat: Vector3 = boat.def["seat"]
	var side := float(boat.paddle_side)
	var tt := boat.paddle_t
	var yaw := 0.0
	var tilt := 0.0
	var off := Vector3.ZERO
	var lean := 0.0
	if boat.paddle_side != 0:
		var dir := float(boat.paddle_dir)
		if tt < SSBoat.STROKE_POWER:
			var f := tt / SSBoat.STROKE_POWER
			yaw = side * (lerpf(0.65, -0.55, f) if dir > 0.0 else lerpf(-0.55, 0.65, f))
			tilt = side * 0.8
			off = Vector3(side * 0.1, -0.1 * sin(f * PI), 0)
			lean = 0.12 * sin(f * PI)
		else:
			var f := (tt - SSBoat.STROKE_POWER) / (SSBoat.STROKE_TIME - SSBoat.STROKE_POWER)
			yaw = side * lerpf(-0.55, 0.0, f) * (1.0 if dir > 0.0 else -1.0)
			tilt = side * lerpf(0.8, -0.3, f)
	else:
		yaw = sin(_t * 0.8) * 0.04
		tilt = sin(_t * 0.6) * 0.05
	var base := seat + Vector3(0, 0.46, -0.42) + off
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -tilt)
	if pad != null:
		pad.transform = Transform3D(b, base)
	var hand_l := base + b * Vector3(-0.32, 0, 0)
	var hand_r := base + b * Vector3(0.32, 0, 0)
	return [yaw * 0.55, hand_l, hand_r, lean, -tilt * 0.15]


## Ruderboot: Riemen nach Schlagphase; liefert [Hand L, Hand R, Vorlage].
func _row(nodes: Dictionary) -> Array:
	var t := boat.oar_t
	var sweep := 0.0
	var dip := 0.25
	var lean := 0.0
	if t < 1.0:
		if t < SSBoat.OAR_DRIVE:
			var f := t / SSBoat.OAR_DRIVE
			sweep = lerpf(0.7, -0.5, f)
			dip = 0.45
			lean = lerpf(0.35, -0.3, f)
		else:
			var f := (t - SSBoat.OAR_DRIVE) / (1.0 - SSBoat.OAR_DRIVE)
			sweep = lerpf(-0.5, 0.7, f)
			dip = 0.2
			lean = lerpf(-0.3, 0.35, f)
	else:
		sweep = 0.1
		dip = 0.12
	var hands := []
	for side in [-1.0, 1.0]:
		var oar: Node3D = nodes.get("Riemen_L" if side < 0.0 else "Riemen_R")
		var pw := boat.oar_l if side < 0.0 else boat.oar_r
		var sw := sweep if pw >= 0.0 else -sweep
		if oar != null:
			var b := Basis(Vector3.UP, side * sw) * Basis(Vector3.BACK, -side * dip)
			oar.transform = Transform3D(b, oar.transform.origin)
			hands.append(oar.transform * Vector3(-side * 0.7, 0.02, 0))
		else:
			hands.append(Vector3(side * 0.3, 0.4, 0))
	return [hands[0], hands[1], lean]


## Segeljolle: Seite (Luv), Ausreiten, Pinne und Schot; [Becken, Hand L, Hand R, Neigung, Blick, Fuß L, Fuß R].
func _sail(nodes: Dictionary, delta: float) -> Array:
	var d := boat.def
	var want := -signf(boat.boom) if absf(boat.boom) > 0.15 else _side
	_side = move_toward(_side, want, delta * 1.6)
	var s := _side
	var hike := clampf(absf(boat.hike), 0.0, 1.0) * (1.0 if signf(boat.hike) == s or boat.hike == 0.0 else 0.3)
	var seat := Vector3(s * 0.58, 0.48, 0.95)
	var boom: Node3D = nodes.get("Baum")
	if boom != null:
		boom.rotation = Vector3(0, boat.boom, 0)
	SSBoatModels.update_sail(boat.art, d, boat.boom, boat.sail_load, boat.luff, _t)
	var rud: Node3D = nodes.get("Ruder")
	var tiller_end := Vector3(0, 0.45, 1.0)
	if rud != null:
		rud.rotation = Vector3(0, -boat.steer * float(d["steer_max"]), 0)
		tiller_end = rud.transform * Vector3(0, 0.38, -1.15)
	var sheet_pt := Vector3(s * 0.2, 0.55, 0.55)
	var aft_hand := tiller_end
	var fwd_hand := sheet_pt.lerp(Vector3(boat.boom * 0.4, 0.75, 0.9), 0.3)
	var hl := aft_hand if s > 0.0 else fwd_hand
	var hr := fwd_hand if s > 0.0 else aft_hand
	var roll := s * hike * 0.85
	var fl := Vector3(s * 0.15 - 0.12, 0.08, 0.55)
	var fr := Vector3(s * 0.15 + 0.12, 0.08, 0.55)
	return [seat, hl, hr, roll, -s * 0.35, fl, fr]


func _apply(pelvis: Transform3D, face: float, pitch: float, roll: float, twist: float,
		hl: Vector3, hr: Vector3, fl: Vector3, fr: Vector3, delta: float) -> void:
	var pb := Basis(Vector3.UP, face) * Basis(Vector3.BACK, roll)
	var px := Transform3D(pb, pelvis.origin)
	(parts["Huefte"] as Node3D).transform = px
	var torso_b := pb * Basis(Vector3.UP, twist) * Basis(Vector3.RIGHT, -pitch)
	var torso := Transform3D(torso_b, pelvis.origin + pb * Vector3(0, 0.05, 0))
	(parts["Oberkoerper"] as Node3D).transform = torso
	var head_pos := torso * Vector3(0, 0.64, -0.01)
	var head_b := torso_b * Basis(Vector3.RIGHT, pitch * 0.6) * Basis(Vector3.UP, -twist * 0.6)
	(parts["Kopf"] as Node3D).transform = Transform3D(head_b, head_pos)
	# Arme
	for side in [-1.0, 1.0]:
		var sname := "L" if side < 0.0 else "R"
		var sh := torso * Vector3(side * 0.18, 0.45, 0.0)
		var target := hl if side < 0.0 else hr
		var pole := torso * Vector3(side * 0.55, 0.15, 0.35)
		var el := two_bone(sh, target, UPPER_ARM, FOREARM, pole)
		var hand := el + (target - el).normalized() * minf(FOREARM, el.distance_to(target))
		(parts["Oberarm" + sname] as Node3D).transform = aim(sh, el, torso_b.z)
		(parts["Unterarm" + sname] as Node3D).transform = aim(el, hand + (hand - el).normalized() * 0.0, torso_b.z)
	# Beine
	for side in [-1.0, 1.0]:
		var sname := "L" if side < 0.0 else "R"
		var hip := px * Vector3(side * 0.09, -0.02, 0.0)
		var target := fl if side < 0.0 else fr
		var pole := px * Vector3(side * 0.15, 0.5, -0.6)
		var kn := two_bone(hip, target, THIGH, SHIN, pole)
		var foot := kn + (target - kn).normalized() * minf(SHIN, kn.distance_to(target))
		(parts["Oberschenkel" + sname] as Node3D).transform = aim(hip, kn, -pb.z)
		(parts["Unterschenkel" + sname] as Node3D).transform = aim(kn, foot, -pb.z)
	_ponytail(Transform3D(head_b, head_pos), delta)


## Zopf als kleine Federkette am Hinterkopf.
func _ponytail(head: Transform3D, delta: float) -> void:
	var anchor := head * Vector3(0, 0.04, 0.12)
	var dt := clampf(delta, 0.001, 0.05)
	var gravity := global_transform.basis.inverse() * Vector3(0, -9.81, 0)
	var prev := anchor
	for i in 3:
		var rest := prev + head.basis * Vector3(0, -0.1, 0.03)
		var p: Vector3 = _tail[i]
		if p == Vector3.ZERO:
			p = rest
		var v: Vector3 = _tail_v[i]
		v += (rest - p) * 120.0 * dt + gravity * 0.2 * dt
		v *= 1.0 - 6.0 * dt
		p += v * dt
		var dir := p - prev
		if dir.length() < 0.001:
			dir = Vector3.DOWN
		p = prev + dir.normalized() * 0.1
		_tail[i] = p
		_tail_v[i] = v
		(parts["Zopf%d" % i] as Node3D).transform = aim(prev, p, head.basis.x)
		prev = p


## Ellbogen/Knie: Zwei-Gelenk-IK in der Ebene durch pole.
static func two_bone(root: Vector3, target: Vector3, a: float, b: float, pole: Vector3) -> Vector3:
	var d := target - root
	var len := clampf(d.length(), absf(a - b) + 0.01, a + b - 0.002)
	var dir := d.normalized() if d.length() > 0.0001 else Vector3.DOWN
	var cos_a := clampf((a * a + len * len - b * b) / (2.0 * a * len), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	var pv := pole - root
	pv = pv - dir * pv.dot(dir)
	if pv.length() < 0.0001:
		pv = dir.cross(Vector3.RIGHT)
	return root + dir * (a * cos_a) + pv.normalized() * (a * sin_a)


## Lage eines Glieds: Ursprung in from, −y zeigt nach to.
static func aim(from: Vector3, to: Vector3, hint: Vector3) -> Transform3D:
	var y := from - to
	if y.length() < 0.0001:
		y = Vector3.UP
	y = y.normalized()
	var x := hint.cross(y)
	if x.length() < 0.001:
		x = Vector3.FORWARD.cross(y)
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Transform3D(Basis(x, y, z), from)
