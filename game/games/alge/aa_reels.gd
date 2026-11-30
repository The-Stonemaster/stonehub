class_name AAReels
extends Node3D
## Die fünf Walzen des Automaten: Trommeln mit 12 Feldern, die sich nach unten drehen und genau auf dem
## vorher berechneten Ergebnis anhalten (von links nach rechts, mit kleinem Nachfedern).
##
## Winkel: Feld k einer Trommel steht bei k · 30° + theta (0° = zum Spieler, positiv = nach oben).
## Sichtbar sind drei Felder: oben (+30°), Mitte (0°), unten (−30°). Beim Drehen sinkt theta.
## Felder, die hinten (verdeckt) vorbeikommen, bekommen neue Zufallssymbole; die Zielfelder werden
## belegt, solange sie noch verdeckt sind.

signal reel_stopped(index: int)
signal all_stopped

const FACES := 12
const STEP := TAU / FACES
const RADIUS := 0.297            ## Umkreis der Trommel
const WIDTH := 0.16
const SPACING := 0.175
const AXIS := Vector3(0.0, 1.205, -0.087)
const SPEED := 15.0              ## rad/s beim vollen Drehen
const EASE_TIME := 0.34
const MIN_AHEAD := deg_to_rad(200.0)
const BOUNCE := deg_to_rad(5.0)
const BOUNCE_TIME := 0.12
const FIRST_STOP := 0.32
const STOP_GAP := 0.2
const HURRY_GAP := 0.06
const KICK_TIME := 0.09

enum { IDLE, KICK, SPIN, STOPPING, BOUNCING }

var reels: Array = []
var frames: Array[MeshInstance3D] = []
var frame_mats: Array[StandardMaterial3D] = []
var spinning := false
var _t := 0.0
var _vis_rng := RandomNumberGenerator.new()
var _mat: ShaderMaterial


class Reel extends RefCounted:
	var pivot: Node3D
	var mesh_inst: MeshInstance3D
	var sym := PackedInt32Array()
	var variant := PackedInt32Array()
	var locked := PackedByteArray()
	var seen := PackedByteArray()
	var theta := 0.0
	var state := 0
	var t := 0.0
	var stop_time := 0.0
	var target := 0.0
	var ease_from := 0.0
	var ease_dur := 0.0
	var ease_start := 0.0
	var dirty := true
	var blur := false
	var goal_sym := PackedInt32Array()
	var goal_var := PackedInt32Array()


static func shader_code() -> String:
	return """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D atlas : filter_nearest, source_color;
uniform float brightness = 1.0;
varying float facing;
void vertex() {
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	facing = clamp(wn.z, 0.0, 1.0);
}
void fragment() {
	vec4 c = texture(atlas, UV);
	float s = mix(0.25, 1.0, pow(facing, 2.0));
	ALBEDO = c.rgb * s * brightness;
}
"""


func setup() -> void:
	_vis_rng.seed = 4242
	var sh := Shader.new()
	sh.code = shader_code()
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("atlas", AATex.symbol_atlas())
	for i in AASym.COLS:
		var r := Reel.new()
		r.pivot = Node3D.new()
		r.pivot.name = "Walze%d" % (i + 1)
		r.pivot.position = Vector3((i - 2) * SPACING, AXIS.y, AXIS.z)
		add_child(r.pivot)
		r.mesh_inst = MeshInstance3D.new()
		r.mesh_inst.material_override = _mat
		r.pivot.add_child(r.mesh_inst)
		r.sym.resize(FACES)
		r.variant.resize(FACES)
		r.locked.resize(FACES)
		r.seen.resize(FACES)
		for k in FACES:
			r.sym[k] = AASym.pick_weighted(_vis_rng, PackedInt32Array(AASym.WEIGHT))
			r.variant[k] = AATex.V_NORMAL
		r.theta = 0.0
		reels.append(r)
		_apply_angle(r)
		_rebuild(r)
	_build_frames()


## Zeigt ein Feld sofort (ohne Drehen), z. B. nach dem Laden.
func show_grid(grid: PackedInt32Array, stickers: PackedInt32Array) -> void:
	for i in reels.size():
		var r: Reel = reels[i]
		r.state = IDLE
		r.theta = 0.0
		var km := _mid_face(r.theta)
		for row in AASym.ROWS:
			var k := posmod(km + 1 - row, FACES)
			var c := row * AASym.COLS + i
			r.sym[k] = grid[c]
			r.variant[k] = _variant_for(stickers[c] if stickers.size() > c else 0)
		_apply_angle(r)
		_rebuild(r)
	spinning = false


static func _variant_for(sticker: int) -> int:
	match sticker:
		AASym.MOD_GOLD:
			return AATex.V_GOLD
		AASym.MOD_TICKET:
			return AATex.V_TICKET
	return AATex.V_NORMAL


## Startet das Drehen auf ein festes Ergebnis.
func spin_to(grid: PackedInt32Array, stickers: PackedInt32Array) -> void:
	clear_highlights()
	_t = 0.0
	spinning = true
	for i in reels.size():
		var r: Reel = reels[i]
		r.state = KICK
		r.t = 0.0
		r.stop_time = FIRST_STOP + i * STOP_GAP
		r.goal_sym = PackedInt32Array()
		r.goal_var = PackedInt32Array()
		for row in AASym.ROWS:
			var c := row * AASym.COLS + i
			r.goal_sym.append(grid[c])
			r.goal_var.append(_variant_for(stickers[c] if stickers.size() > c else 0))
		r.locked.fill(0)
		r.seen.fill(1)
		r.ease_from = r.theta


## Spieler drückt während des Drehens: alle Walzen halten schnell nacheinander an.
func hurry() -> void:
	if not spinning:
		return
	var n := 0
	for r: Reel in reels:
		if r.state == KICK or r.state == SPIN:
			r.stop_time = minf(r.stop_time, r.t + n * HURRY_GAP)
			n += 1


func is_spinning() -> bool:
	return spinning


func _process(delta: float) -> void:
	if not spinning:
		return
	_t += delta
	var all_done := true
	for i in reels.size():
		var r: Reel = reels[i]
		r.t += delta
		match r.state:
			KICK:
				# kurzer Ruck nach oben, dann los
				r.theta = r.ease_from + sin(clampf(r.t / KICK_TIME, 0.0, 1.0) * PI) * deg_to_rad(6.0)
				if r.t >= KICK_TIME:
					r.state = SPIN
					if not r.blur:
						r.blur = true
						r.dirty = true
			SPIN:
				r.theta -= SPEED * delta
				if r.t >= r.stop_time:
					_begin_stop(r)
			STOPPING:
				# erst gleichmäßig weiter, dann weich abbremsen (Tempo bleibt stetig)
				var elapsed := r.t - r.ease_start
				var lin_end := r.ease_dur - EASE_TIME
				if elapsed < lin_end:
					r.theta = r.ease_from - SPEED * elapsed
				else:
					var e := clampf((elapsed - lin_end) / EASE_TIME, 0.0, 1.0)
					var start := r.ease_from - SPEED * lin_end
					var rem := start - (r.target - BOUNCE)
					r.theta = start - rem * (1.0 - pow(1.0 - e, 3.0))
					if r.blur:
						r.blur = false
						r.dirty = true
				if elapsed >= r.ease_dur:
					r.theta = r.target - BOUNCE
					r.state = BOUNCING
					r.ease_start = r.t
					reel_stopped.emit(i)
			BOUNCING:
				var b := clampf((r.t - r.ease_start) / BOUNCE_TIME, 0.0, 1.0)
				r.theta = r.target - BOUNCE * (1.0 - (1.0 - pow(1.0 - b, 2.0)))
				if b >= 1.0:
					r.theta = r.target
					r.state = IDLE
		if r.state != IDLE:
			all_done = false
		_refresh_hidden(r)
		_apply_angle(r)
		if r.dirty:
			_rebuild(r)
	if all_done:
		spinning = false
		for r: Reel in reels:
			r.theta = fposmod(r.theta, TAU)
			_apply_angle(r)
		all_stopped.emit()


func _begin_stop(r: Reel) -> void:
	# Zielwinkel: mindestens MIN_AHEAD weiter, auf ein Feld ausgerichtet
	var tgt := floorf((r.theta - MIN_AHEAD) / STEP) * STEP
	r.target = tgt
	var km := _mid_face(tgt)
	for row in AASym.ROWS:
		var k := posmod(km + 1 - row, FACES)
		r.sym[k] = r.goal_sym[row]
		r.variant[k] = r.goal_var[row]
		r.locked[k] = 1
	r.dirty = true
	r.state = STOPPING
	r.ease_start = r.t
	r.ease_from = r.theta
	var dist := r.theta - (tgt - BOUNCE)
	var ease_dist := SPEED * EASE_TIME / 3.0
	r.ease_dur = EASE_TIME + maxf(0.0, dist - ease_dist) / SPEED


static func _mid_face(theta: float) -> int:
	return posmod(int(round(-theta / STEP)), FACES)


## Verdeckte Felder neu belegen (nur nicht gesperrte, die seit dem letzten Mal sichtbar waren).
func _refresh_hidden(r: Reel) -> void:
	for k in FACES:
		var w := fposmod(k * STEP + r.theta, TAU)
		var hidden := w > deg_to_rad(95.0) and w < deg_to_rad(265.0)
		if hidden:
			if r.seen[k] == 1 and r.locked[k] == 0:
				r.sym[k] = AASym.pick_weighted(_vis_rng, PackedInt32Array(AASym.WEIGHT))
				var roll := _vis_rng.randf()
				r.variant[k] = AATex.V_GOLD if roll < 0.02 else (AATex.V_TICKET if roll < 0.05 else AATex.V_NORMAL)
				r.seen[k] = 0
				r.dirty = true
		else:
			r.seen[k] = 1


func _apply_angle(r: Reel) -> void:
	r.pivot.rotation = Vector3(-r.theta, 0.0, 0.0)


func _rebuild(r: Reel) -> void:
	r.dirty = false
	var m := AAMesh.new()
	var hw := WIDTH / 2.0
	for k in FACES:
		var a0 := k * STEP - STEP / 2.0
		var a1 := k * STEP + STEP / 2.0
		var y0 := RADIUS * sin(a0)
		var z0 := RADIUS * cos(a0)
		var y1 := RADIUS * sin(a1)
		var z1 := RADIUS * cos(a1)
		var v := r.variant[k]
		if r.blur and r.locked[k] == 0:
			v = AATex.V_BLUR
		var uv := AATex.symbol_uv(r.sym[k], v)
		# halbes Texel nach innen, damit keine Nachbarzelle durchblitzt
		uv = uv.grow(-0.0012)
		m.quad_uv(Vector3(-hw, y0, z0), Vector3(hw, y0, z0), Vector3(hw, y1, z1), Vector3(-hw, y1, z1), Color.WHITE, uv)
	r.mesh_inst.mesh = m.commit()


# --- Hervorheben ----------------------------------------------------------------------------------

func _build_frames() -> void:
	var face_h := 2.0 * RADIUS * sin(STEP / 2.0)
	var apo := RADIUS * cos(STEP / 2.0) + 0.006
	var m := AAMesh.new()
	m.frame(Vector3.ZERO, Vector2(WIDTH - 0.004, face_h - 0.004), 0.011, 0.004, Color.WHITE)
	var mesh := m.commit()
	for c in AASym.CELLS:
		var row := c / AASym.COLS
		var col := c % AASym.COLS
		var phi := (1 - row) * STEP
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = false
		mat.albedo_color = Color(1, 1, 1)
		mi.material_override = mat
		mi.transform = Transform3D(Basis(Vector3.RIGHT, -phi),
			Vector3((col - 2) * SPACING, AXIS.y + apo * sin(phi), AXIS.z + apo * cos(phi)))
		mi.visible = false
		add_child(mi)
		frames.append(mi)
		frame_mats.append(mat)


func highlight(cells: PackedInt32Array, col: Color) -> void:
	for c in cells:
		if c >= 0 and c < frames.size():
			frames[c].visible = true
			frame_mats[c].albedo_color = col


func clear_highlights() -> void:
	for f in frames:
		f.visible = false


## Bildschirm-Mitte einer Zelle (für Gewinn-Einblendungen).
func cell_world(c: int) -> Vector3:
	var row := c / AASym.COLS
	var col := c % AASym.COLS
	var phi := (1 - row) * STEP
	var apo := RADIUS * cos(STEP / 2.0)
	return global_transform * Vector3((col - 2) * SPACING, AXIS.y + apo * sin(phi), AXIS.z + apo * cos(phi))


## Aktuell sichtbares Feld (für Tests): Symbol je Zelle.
func visible_grid() -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(AASym.CELLS)
	for i in reels.size():
		var r: Reel = reels[i]
		var km := _mid_face(r.theta)
		for row in AASym.ROWS:
			out[row * AASym.COLS + i] = r.sym[posmod(km + 1 - row, FACES)]
	return out
