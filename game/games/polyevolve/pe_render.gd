class_name PERender
extends Node2D
## Darstellung der Arena: Rastergrund per Shader, alle Objekte in EINEM MultiMesh (ein Zeichenaufruf).
## Jede Instanz ist ein Quadrat, dessen Shader die Form per Abstandsfeld zeichnet (Kreis, Vieleck,
## Stern, Rechteck, Trapez, Balken) – mit dunklerem Rand (Füllfarbe × 0,75) wie im Vorbild.
## Die Reihenfolge im Puffer ist die Zeichenreihenfolge. Interpoliert wird selbst (Takt 90 Hz).

const STRIDE := 16
const OUTLINE := 3.4                ## Randbreite in Welteinheiten
const DARK := Color8(85, 85, 85)
const HP_BG := Color8(85, 85, 85)
const HP_FILL := Color8(134, 198, 128)
const FLASH := Color(1.0, 0.35, 0.35)

const SHAPE_SHADER := """
shader_type canvas_item;
varying vec4 cust;
void vertex() {
	cust = INSTANCE_CUSTOM;
}
float sd_poly(vec2 p, float r, float n) {
	float an = 3.14159265 / n;
	vec2 acs = vec2(cos(an), sin(an));
	float bn = mod(atan(p.x, p.y), 2.0 * an) - an;
	p = length(p) * vec2(cos(bn), abs(sin(bn)));
	p -= r * acs;
	p.y += clamp(-p.y, 0.0, r * acs.y);
	return length(p) * sign(p.x);
}
float sd_star(vec2 p, float r, float n, float m) {
	float an = 3.14159265 / n;
	float en = 3.14159265 / m;
	vec2 acs = vec2(cos(an), sin(an));
	vec2 ecs = vec2(cos(en), sin(en));
	float bn = mod(atan(p.x, p.y), 2.0 * an) - an;
	p = length(p) * vec2(cos(bn), abs(sin(bn)));
	p -= r * acs;
	p += ecs * clamp(-dot(p, ecs), 0.0, r * acs.y / ecs.y);
	return length(p) * sign(p.x);
}
float sd_trap(vec2 p, float r1, float r2, float he) {
	vec2 k1 = vec2(r2, he);
	vec2 k2 = vec2(r2 - r1, 2.0 * he);
	p.x = abs(p.x);
	vec2 ca = vec2(p.x - min(p.x, (p.y < 0.0) ? r1 : r2), abs(p.y) - he);
	vec2 cb = p - k1 + k2 * clamp(dot(k1 - p, k2) / dot(k2, k2), 0.0, 1.0);
	float s = (cb.x < 0.0 && ca.y < 0.0) ? -1.0 : 1.0;
	return s * sqrt(min(dot(ca, ca), dot(cb, cb)));
}
void fragment() {
	vec2 hs = cust.zw;
	vec2 p = (UV * 2.0 - 1.0) * hs;
	float kind = cust.x;
	float d;
	if (kind < 0.5) {
		d = length(p) - hs.x;
	} else if (kind < 1.5) {
		vec2 q = abs(p) - hs;
		d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	} else if (kind < 2.5) {
		float rr = hs.y;
		d = length(vec2(max(abs(p.x) - (hs.x - rr), 0.0), p.y)) - rr;
	} else if (kind < 19.5) {
		d = sd_poly(p, hs.x, kind);
	} else if (kind < 39.5) {
		d = sd_star(p, hs.x, floor(kind - 20.0), 2.0 + fract(kind) * 4.0);
	} else {
		float ratio = kind - 40.0;
		float r1 = ratio >= 1.0 ? hs.y / ratio : hs.y;
		float r2 = ratio >= 1.0 ? hs.y : hs.y * ratio;
		d = sd_trap(vec2(p.y, p.x), r1, r2, hs.x);
	}
	float aa = max(fwidth(d), 0.0001);
	float a = 1.0 - smoothstep(-aa, aa, d);
	float ow = cust.y;
	float inner = ow > 0.0 ? smoothstep(-ow - aa, -ow + aa, d) : 0.0;
	vec3 c = mix(COLOR.rgb, COLOR.rgb * 0.75, inner);
	COLOR = vec4(c, COLOR.a * a);
}
"""

const GRID_SHADER := """
shader_type canvas_item;
uniform vec2 cam = vec2(0.0);
uniform float zoom = 1.0;
uniform vec2 screen = vec2(1280.0, 800.0);
uniform vec2 arena = vec2(8000.0, 8000.0);
uniform int base_n = 0;
uniform vec4 base_rect[4];
uniform vec4 base_col[4];
uniform vec4 bg_in : source_color = vec4(0.804, 0.804, 0.804, 1.0);
uniform vec4 bg_out : source_color = vec4(0.722, 0.722, 0.722, 1.0);
uniform vec4 line_col : source_color = vec4(0.0, 0.0, 0.0, 0.08);
uniform float spacing = 25.0;
void fragment() {
	vec2 w = cam + (FRAGCOORD.xy - screen * 0.5) / zoom;
	bool inside = w.x >= 0.0 && w.y >= 0.0 && w.x <= arena.x && w.y <= arena.y;
	vec3 c = inside ? bg_in.rgb : bg_out.rgb;
	for (int i = 0; i < 4; i++) {
		if (i >= base_n) break;
		vec4 r = base_rect[i];
		if (w.x >= r.x && w.y >= r.y && w.x <= r.x + r.z && w.y <= r.y + r.w) {
			c = mix(c, base_col[i].rgb, base_col[i].a);
		}
	}
	vec2 g = abs(fract(w / spacing + 0.5) - 0.5) * spacing;
	float px = 1.0 / zoom;
	float line = 1.0 - smoothstep(px * 0.5, px * 1.5, min(g.x, g.y));
	c = mix(c, line_col.rgb, line * line_col.a);
	COLOR = vec4(c, 1.0);
}
"""

var world: PEWorld
var cam := Vector2.ZERO
var zoom := 0.8
var screen := Vector2(1280, 800)
var follow: PEObj                  ## Panzer, dem die Kamera folgt (sonst feste Kamera)
var look := Vector2.ZERO           ## Predator: Blick nach vorn
var instances := 0                 ## zuletzt gezeichnete Instanzen
var build_us := 0                  ## Zeit für den Puffer (µs)

var _bg: ColorRect
var _bg_mat: ShaderMaterial
var _root: Node2D
var _mmi: MultiMeshInstance2D
var _mm: MultiMesh
var _buf := PackedFloat32Array()
var _cap := 0
var _n := 0
var _names: PENames
var _f := 1.0
var _view := Rect2()


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_mat = ShaderMaterial.new()
	var gs := Shader.new()
	gs.code = GRID_SHADER
	_bg_mat.shader = gs
	_bg.material = _bg_mat
	layer.add_child(_bg)
	_root = Node2D.new()
	_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_root)
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2, 2)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = mesh
	_mmi = MultiMeshInstance2D.new()
	_mmi.multimesh = _mm
	_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHAPE_SHADER
	mat.shader = sh
	_mmi.material = mat
	_root.add_child(_mmi)
	_grow(1024)
	_names = PENames.new()
	_names.render = self
	add_child(_names)


func _grow(n: int) -> void:
	_cap = n
	_mm.instance_count = n
	_buf.resize(n * STRIDE)
	RenderingServer.multimesh_set_custom_aabb(_mm.get_rid(), AABB(Vector3(-1e6, -1e6, -1), Vector3(2e6, 2e6, 2)))


func set_world(w: PEWorld) -> void:
	world = w
	var n := 0
	var rects := PackedVector4Array()
	var cols := PackedVector4Array()
	for b in w.bases:
		var r: Rect2 = b["rect"]
		var c := w.team_color(int(b["team"]))
		rects.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		cols.append(Vector4(c.r, c.g, c.b, 0.22))
		n += 1
	while rects.size() < 4:
		rects.append(Vector4.ZERO)
		cols.append(Vector4.ZERO)
	_bg_mat.set_shader_parameter("base_n", n)
	_bg_mat.set_shader_parameter("base_rect", rects)
	_bg_mat.set_shader_parameter("base_col", cols)
	_bg_mat.set_shader_parameter("arena", w.size)


## Zeichnet den aktuellen Stand. f = Anteil zwischen letztem und aktuellem Takt (Interpolation).
func draw_world(f: float) -> void:
	if world == null:
		return
	var t0 := Time.get_ticks_usec()
	screen = get_viewport_rect().size
	_f = f
	if follow:
		cam = follow.draw_pos(f) + look
	_root.transform = Transform2D(0.0, Vector2(zoom, zoom), 0.0, (screen * 0.5 - cam * zoom).round())
	_bg_mat.set_shader_parameter("cam", cam)
	_bg_mat.set_shader_parameter("zoom", zoom)
	_bg_mat.set_shader_parameter("screen", screen)
	var half := screen * 0.5 / zoom
	_view = Rect2(cam - half, half * 2.0).grow(140.0)
	_n = 0
	var w := world
	if w.maze:
		_walls()
	for o in w.sleepers:
		if _view.has_point(o.pos):
			_shape(o, 1.0, 1.0)
	for o in w.objs:
		if o.kind == PEObj.K.SHAPE and _view.has_point(o.pos):
			_shape(o, 1.0, 1.0)
	for o in w.dying:
		if _view.has_point(o.pos):
			var k := clampf(o.dying / PEWorld.DYING_TIME, 0.0, 1.0)
			var grow := 1.0 + (1.0 - k) * 0.5
			match o.kind:
				PEObj.K.SHAPE:
					_shape(o, grow, k)
				PEObj.K.TANK:
					_tank(o, grow, k)
				PEObj.K.MINION:
					_minion(o, grow, k)
				_:
					_projectile(o, grow, k)
	for o in w.objs:
		if o.kind == PEObj.K.TRAP and _view.has_point(o.pos):
			_projectile(o, 1.0, 1.0)
	for o in w.objs:
		if o.kind == PEObj.K.BULLET and _view.has_point(o.pos):
			_projectile(o, 1.0, 1.0)
	for o in w.objs:
		if (o.kind == PEObj.K.DRONE) and _view.has_point(o.pos):
			_projectile(o, 1.0, 1.0)
		elif o.kind == PEObj.K.MINION and _view.has_point(o.pos):
			_minion(o, 1.0, 1.0)
	var big_view := _view.grow(300.0)
	for o in w.tanks:
		if o != w.player and big_view.has_point(o.pos):
			_tank(o, 1.0, 1.0)
	if w.player and w.player.alive:
		_tank(w.player, 1.0, 1.0)
	# Lebensbalken
	for o in w.tanks:
		if o.hp < o.max_hp and not o.invuln and big_view.has_point(o.pos) and o.alpha > 0.3:
			_hp_bar(o)
	for o in w.objs:
		if o.kind == PEObj.K.SHAPE and o.hp < o.max_hp and _view.has_point(o.pos):
			_hp_bar(o)
	for o in w.objs:
		if o.kind == PEObj.K.MINION and o.hp < o.max_hp and _view.has_point(o.pos):
			_hp_bar(o)
	RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buf)
	_mm.visible_instance_count = _n
	instances = _n
	_names.queue_redraw()
	build_us = Time.get_ticks_usec() - t0


func world_to_screen(p: Vector2) -> Vector2:
	return (p - cam) * zoom + screen * 0.5


# --- Instanzen ----------------------------------------------------------------------------

func _put(kind: float, p: Vector2, ang: float, hw: float, hh: float, c: Color, outline := OUTLINE) -> void:
	if _n >= _cap:
		_grow(_cap * 2)
	var o := _n * STRIDE
	var cs := cos(ang)
	var sn := sin(ang)
	_buf[o] = cs * hw
	_buf[o + 1] = -sn * hh
	_buf[o + 2] = 0.0
	_buf[o + 3] = p.x
	_buf[o + 4] = sn * hw
	_buf[o + 5] = cs * hh
	_buf[o + 6] = 0.0
	_buf[o + 7] = p.y
	_buf[o + 8] = c.r
	_buf[o + 9] = c.g
	_buf[o + 10] = c.b
	_buf[o + 11] = c.a
	_buf[o + 12] = kind
	_buf[o + 13] = outline
	_buf[o + 14] = hw
	_buf[o + 15] = hh
	_n += 1


func _col(o: PEObj, base: Color, a: float) -> Color:
	var c := base
	if o.hit_t > 0.0:
		c = c.lerp(FLASH, 0.45)
	if o.shield > 0.0 and o.kind == PEObj.K.TANK:
		a *= 0.55 + 0.45 * absf(sin(world.time * 14.0))
	c.a = a * o.alpha
	return c


func _shape(o: PEObj, grow: float, a: float) -> void:
	var d: Dictionary = PEWorld.SHAPES[o.sub]
	var p := o.draw_pos(_f)
	var ang := o.angle + o.spin * world.time
	if o.sub >= PEObj.S.CRASHER_S:
		ang = o.draw_angle(_f) + PI * 0.5
	var r := o.radius * grow * (0.5 + 0.5 * o.fade_in)
	var c := _col(o, o.color, a * o.fade_in)
	_put(float(d["sides"]), p, ang, r, r, c)


func _projectile(o: PEObj, grow: float, a: float) -> void:
	var p := o.draw_pos(_f)
	var r := o.radius * grow
	var c := _col(o, o.color, a)
	match o.kind:
		PEObj.K.BULLET:
			if o.sub == PEObj.B.ROCKET:
				var ang := o.draw_angle(_f)
				var dir := Vector2.from_angle(ang)
				_put(1.0, p - dir * r * 0.9, ang, r * 0.9, r * 0.55, _col(o, PEWorld.BARREL, a))
			elif o.sub == PEObj.B.SKIMMER:
				var ang := o.draw_angle(_f)
				for s in [0.5, -0.5]:
					var dir := Vector2.from_angle(ang + PI * s)
					_put(1.0, p + dir * r * 0.7, ang + PI * s, r * 0.7, r * 0.42, _col(o, PEWorld.BARREL, a))
			_put(0.0, p, 0.0, r, r, c)
		PEObj.K.TRAP:
			_put(23.08, p, o.draw_angle(_f) + PI * 0.5, r * 1.25, r * 1.25, c)
		PEObj.K.DRONE:
			match o.sub:
				PEObj.D.NECRO, PEObj.D.SUMMON:
					_put(4.0, p, o.draw_angle(_f) + PI * 0.25, r * 1.15, r * 1.15, c)
				PEObj.D.PROTECTOR:
					_put(3.0, p, o.draw_angle(_f) + PI * 0.5, r * 1.3, r * 1.3, c)
				_:
					_put(3.0, p, o.draw_angle(_f) + PI * 0.5, r * 1.2, r * 1.2, c)


func _minion(o: PEObj, grow: float, a: float) -> void:
	var p := o.draw_pos(_f)
	var ang := o.draw_angle(_f)
	var r := o.radius * grow
	var dir := Vector2.from_angle(ang)
	_put(1.0, p + dir * r * 0.85, ang, r * 0.85, r * 0.42, _col(o, PEWorld.BARREL, a))
	_put(0.0, p, 0.0, r, r, _col(o, o.color, a))


func _tank(t: PEObj, grow: float, a: float) -> void:
	var p := t.draw_pos(_f)
	var ang := t.draw_angle(_f)
	var R := t.radius * grow
	var cd: Dictionary = t.cdef
	var alpha := a
	if t == world.player:
		alpha = a * maxf(t.alpha, 0.35) / maxf(t.alpha, 0.001)
	var gray := _col(t, PEWorld.BARREL, alpha)
	# Sockel (Smasher, Dominator)
	var spikes: String = cd.get("spikes", "")
	if spikes != "":
		var dark := _col(t, DARK, alpha)
		var rot := world.time * (2.0 if spikes != "dom" else 0.0)
		match spikes:
			"hex":
				_put(6.0, p, rot, R * 1.25, R * 1.25, dark)
			"land":
				_put(6.0, p, rot, R * 1.25, R * 1.25, dark)
				_put(6.0, p, -rot * 0.6 + 0.4, R * 1.25, R * 1.25, dark)
			"spike":
				_put(26.375, p, rot * 1.4, R * 1.32, R * 1.32, dark)
				_put(26.375, p, rot * 1.4 + PI / 6.0, R * 1.32, R * 1.32, dark)
			"dom":
				_put(6.0, p, 0.0, R * 1.5, R * 1.5, _col(t, PEWorld.DOM_BASE, alpha))
	# Läufe
	var barrels: Array = cd["barrels"]
	for b: Dictionary in barrels:
		var ba := ang + float(b["a"])
		var dir := Vector2.from_angle(ba)
		var side := Vector2(-dir.y, dir.x)
		var x0 := float(b["x"]) * R
		var x1 := float(b["l"]) * R
		var hw := float(b["w"]) * R * 0.5
		var c := p + dir * ((x0 + x1) * 0.5) + side * float(b["y"]) * R
		var tw := float(b["tw"])
		if absf(tw - 1.0) < 0.01:
			_put(1.0, c, ba, (x1 - x0) * 0.5, hw, gray)
		else:
			_put(40.0 + tw, c, ba, (x1 - x0) * 0.5, hw * maxf(tw, 1.0), gray)
		if b["trap"]:
			var tip := p + dir * (x1 + 0.19 * R) + side * float(b["y"]) * R
			_put(40.0 + 1.45, tip, ba, 0.19 * R, hw * 1.45, gray)
	# Körper
	var body: String = cd.get("body", "circle")
	var bc := _col(t, t.color, alpha)
	match body:
		"square":
			_put(4.0, p, ang + PI * 0.25, R * 1.12, R * 1.12, bc)
		"triangle":
			_put(3.0, p, ang + PI * 0.5, R * 1.25, R * 1.25, bc)
		_:
			_put(0.0, p, 0.0, R, R, bc)
	# Autotürme
	var tds: Array = cd["turrets"]
	for i in tds.size():
		var td: Dictionary = tds[i]
		var tp := p
		if float(td["r"]) > 0.0:
			tp = p + Vector2.from_angle(ang + float(td["a"])) * float(td["r"]) * R
		var ta: float = t.turret_angle[i] if i < t.turret_angle.size() else ang
		var dir := Vector2.from_angle(ta)
		var tl := float(td["l"]) * R
		_put(1.0, tp + dir * tl * 0.5, ta, tl * 0.5, float(td["w"]) * R * 0.5, gray)
		_put(0.0, tp, 0.0, float(td["s"]) * R, float(td["s"]) * R, gray)


func _hp_bar(o: PEObj) -> void:
	var p := o.draw_pos(_f)
	var r := o.radius
	if o.kind == PEObj.K.TANK and o.cdef.get("spikes", "") == "dom":
		r *= 1.5
	var w := maxf(r * 1.6, 30.0)
	var h := 4.5 / maxf(zoom, 0.3) * 0.8
	var y := p.y + r + 12.0 + h
	var k := clampf(o.hp / o.max_hp, 0.0, 1.0)
	var a := o.alpha
	_put(2.0, Vector2(p.x, y), 0.0, w * 0.5 + 1.5, h * 0.5 + 1.5, Color(HP_BG, a), 0.0)
	var fw := maxf(w * k, h)
	_put(2.0, Vector2(p.x - w * 0.5 + fw * 0.5, y), 0.0, fw * 0.5, h * 0.5, Color(HP_FILL, a), 0.0)


func _walls() -> void:
	var m := world.maze
	var b := m.block
	var x0 := maxi(int(_view.position.x / b), 0)
	var y0 := maxi(int(_view.position.y / b), 0)
	var x1 := mini(int(_view.end.x / b), PEMaze.N - 1)
	var y1 := mini(int(_view.end.y / b), PEMaze.N - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if m.blocked[y * PEMaze.N + x] == 1:
				_put(1.0, Vector2((x + 0.5) * b, (y + 0.5) * b), 0.0, b * 0.5, b * 0.5, PEWorld.WALL, 6.0)
