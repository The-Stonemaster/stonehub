class_name CSViewModel
extends Node3D
## Die eigene Waffe in der Ich-Ansicht: Unterarme mit Handschuhen und Waffe, Wippen beim Laufen,
## Nachziehen beim Umsehen, Rückstoß, Nachladen, Ziehen, Messer, Granate, Bombe/Entschärfer.
## Verkleinert und nah an der Kamera (sieht gleich aus, steckt aber nie in Wänden).

const SCALE := 0.3
const SCALE_RIFLE := 0.23
const BASE := {
	"rifle": Vector3(0.068, -0.074, -0.15),
	"pistol": Vector3(0.07, -0.072, -0.19),
	"knife": Vector3(0.08, -0.075, -0.15),
	"nade": Vector3(0.075, -0.072, -0.16),
}
## Haltung beim Zielen (LT): Waffe mittig vor dem Auge, Visier knapp unter dem Fadenkreuz
const AIM_POS := {
	"rifle": Vector3(0.0, -0.047, -0.14),
	"pistol": Vector3(0.0, -0.05, -0.17),
}

var agent: CSAgent
var holder: Node3D
var weapon: MeshInstance3D
var arms: MeshInstance3D
var muzzle: MeshInstance3D
var _id := "?"
var _kind := "rifle"
var _team := -1
var _bob := 0.0
var _sway := Vector2.ZERO
var _kick := 0.0
var _kick_rot := 0.0
var _last_seq := 0
var _knife_t := 0.0
var _land := 0.0


func setup(a: CSAgent) -> void:
	agent = a
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	holder = Node3D.new()
	add_child(holder)
	weapon = MeshInstance3D.new()
	weapon.scale = Vector3.ONE * SCALE
	weapon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(weapon)
	arms = MeshInstance3D.new()
	arms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weapon.add_child(arms)
	muzzle = MeshInstance3D.new()
	muzzle.mesh = CSArt.muzzle_mesh()
	muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.scale = Vector3.ONE * 1.6
	muzzle.visible = false
	weapon.add_child(muzzle)


## look_delta: Drehung der Ansicht in diesem Bild (für das Nachziehen).
func update_view(dt: float, look_delta: Vector2) -> void:
	var a := agent
	# Scharfschützengewehr: beim Zielen nur das Zielfernrohr (Anzeige), keine Waffe
	visible = a.alive and not (a.scoped and CSWeapons.weapon_class(a.weapon_id()) == "sniper")
	if not visible:
		return
	var id := a.weapon_id()
	if a.planting:
		id = "bombe"
	elif a.defusing:
		id = "kit"
	if id != _id or a.team != _team:
		_id = id
		_team = a.team
		_kind = CSArt.hold_kind(id)
		weapon.mesh = CSArt.weapon_mesh(id) if id != "" else null
		weapon.scale = Vector3.ONE * (SCALE_RIFLE if _kind == "rifle" else SCALE)
		arms.mesh = CSArt.view_arms_mesh(a.team, _kind if _kind != "nade" else "knife")
		muzzle.position = Vector3(0, CSArt.muzzle_y(id), CSArt.muzzle_z(id))
	# Wippen beim Laufen
	var v := Vector2(a.velocity.x, a.velocity.z).length()
	if a.on_ground:
		_bob += v * dt * 1.25
	var bob_amt := clampf(v / 6.0, 0.0, 1.0)
	var bob := Vector3(sin(_bob * PI) * 0.0045, -absf(cos(_bob * PI)) * 0.0035, 0) * bob_amt
	# Landen
	if a.land_t > 0.2:
		_land = 1.0
	_land = maxf(0.0, _land - dt * 5.0)
	bob.y -= _land * 0.012
	# Nachziehen beim Umsehen
	_sway = _sway.lerp(look_delta * 0.6, 1.0 - exp(-12.0 * dt))
	_sway = _sway.limit_length(0.06)
	# Rückstoß
	if a.shot_seq != _last_seq:
		_last_seq = a.shot_seq
		if _kind == "knife":
			_knife_t = 0.3
		else:
			_kick = 1.0
			_kick_rot = 1.0 if _kind == "rifle" else 1.6
	_kick = maxf(0.0, _kick - dt * 12.0)
	_kick_rot = maxf(0.0, _kick_rot - dt * 8.0)
	_knife_t = maxf(0.0, _knife_t - dt)
	var base: Vector3 = BASE.get(_kind, BASE["rifle"])
	# Zielen: weich zur Mitte, weniger Wippen und Nachziehen
	var aim := clampf(a.aim_amt, 0.0, 1.0) if AIM_POS.has(_kind) else 0.0
	if aim > 0.0:
		base = base.lerp(AIM_POS[_kind], aim)
		bob *= 1.0 - aim * 0.7
	var pos := base + bob + Vector3(-_sway.x * 0.06, _sway.y * 0.06, 0) * (1.0 - aim * 0.6)
	var rot := Vector3(_kick_rot * 0.07 + _sway.y * 0.3, -_sway.x * 0.4, 0)
	pos.z += _kick * 0.014
	# Ziehen: von unten hereinschwenken
	if a.draw_t > 0.0 and a.draw_total > 0.0:
		var k := a.draw_t / a.draw_total
		pos.y -= k * k * 0.07
		rot.x -= k * 0.6
	# Nachladen: absenken und kippen
	if a.reload_t > 0.0 and a.reload_total > 0.0:
		var r := sin(clampf(1.0 - a.reload_t / a.reload_total, 0.0, 1.0) * PI)
		pos.y -= r * 0.03
		rot.z += r * 0.5
		rot.x -= r * 0.2
	# Messer: Hieb von rechts nach links
	if _knife_t > 0.0:
		var t := 1.0 - _knife_t / 0.3
		rot.y += sin(t * PI) * 0.9
		rot.x -= sin(t * PI) * 0.4
		pos.x -= sin(t * PI) * 0.03
	# Granate: Stift ziehen, ausholen
	if _kind == "nade" and a.pin_t >= 0.0:
		var t := 1.0 - a.pin_t / CSAgent.PIN_TIME
		pos.y += t * 0.03
		pos.z += t * 0.03
		rot.x += t * 0.5
	# Legen / Entschärfen: tief und mittig
	if a.planting or a.defusing:
		pos = Vector3(0.0, -0.09, -0.12)
		rot = Vector3(-0.5, 0, 0)
	if a.crouch_amt > 0.0:
		pos.y += a.crouch_amt * 0.004
	holder.position = pos
	holder.rotation = rot
	muzzle.visible = a.muzzle_t > 0.03 and _kind in ["rifle", "pistol"]
	if muzzle.visible:
		muzzle.rotation.z = randf() * TAU
