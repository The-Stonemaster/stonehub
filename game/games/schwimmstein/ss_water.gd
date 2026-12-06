class_name SSWater
extends Node3D
## Wasser von Schwimmstein. Physik (CPU) und Darstellung (Shader) rechnen mit derselben Formel, damit
## Boote genau auf den sichtbaren Wellen schaukeln.
##
## Höhe des Wassers = Grundwellen + Wasserfall-Wellen + Ringwellen (Kielwasser, Paddelschläge):
## - Grundwellen: drei Sinuswellen mit Tiefwasser-Dispersion (ω² = g·k), wenige Zentimeter hoch
## - Wasserfälle: ringförmiger Vorhang (Mitte, Radius, Stärke). Vom Aufprallring laufen Wellen in beide
##   Richtungen, die Strömung zeigt vom Ring weg, im Vorhang drückt fallendes Wasser nach unten
## - Ringwellen aus einem Ringpuffer (32 Quellen: Ort, Startzeit, Stärke). Sie breiten sich mit 2,4 m/s aus
##   und klingen ab. Am Bug nacheinander ausgesendet, ergeben sie das V-förmige Kielwasser; kreuzt ein
##   Boot später seine eigene Spur, schaukelt es darin
## Dazu Strömung (Wasserfälle, Strömungskanäle der Welt) und der Luftzug in den Hallen (für die Segeljolle).
##
## Darstellung: ein Gitter, das mit der Kamera wandert (innen 0,4 m, außen grob), Normalen pro Pixel aus
## der exakten Ableitung, Spiegelung über eine zweite Kamera (gespiegelt an der Wasserfläche, halbe
## Auflösung), Schaum an Wasserfällen und frischen Bugwellen. Unter Wasser liegende Flächen färben und
## beleuchten sich selbst (Tiefe = −y, siehe SSArt.WORLD_SHADER) – das Wasser selbst ist nur ein Schleier
## mit Spiegelung.

const G := 9.81
const N_WAKE := 32
const N_FALLS := 6
const WAKE_C := 2.4          ## Ausbreitung der Ringwellen (m/s)
const WAKE_K := TAU / 1.8    ## Wellenzahl der Ringwellen (1,8 m)
const WAKE_LIFE := 5.0       ## s
const WAKE_DECAY := 0.65     ## 1/s
const FALL_L := 7.0          ## Abklinglänge der Wasserfall-Wellen (m)
const FALL_A1 := 0.055
const FALL_K1 := 2.86        ## 2,2 m
const FALL_A2 := 0.026
const FALL_K2 := 4.83        ## 1,3 m
const FALL_U := 0.9          ## Strömung weg vom Wasserfall (m/s)
const FALL_REACH := 26.0
const LAYER_WATER := 4       ## Sichtbarkeitsebene 3: nicht in der Spiegelung
const LAYER_MASK := 8        ## Ebene 4: Wasser-Abdeckung in Booten (nicht gespiegelt)

## Grundwellen: Richtung (Grad), Wellenlänge (m), Amplitude (m), Phase
const BASE := [
	[20.0, 6.5, 0.020, 0.0],
	[118.0, 3.7, 0.012, 1.7],
	[251.0, 2.1, 0.007, 4.1],
]

var time := 0.0
var wind_base := 0.6         ## Grundrichtung des Luftzugs (rad), je Welt anders
var flow_provider: Object    ## liefert flow_at(x, z) -> Vector2 (Strömungskanäle), optional

var _bkx := PackedFloat32Array()
var _bkz := PackedFloat32Array()
var _bw := PackedFloat32Array()
var _ba := PackedFloat32Array()
var _bp := PackedFloat32Array()
var wakes := PackedFloat32Array()    ## je Quelle x, z, t0, Stärke
var _wake_next := 0
var falls: Array[Vector4] = []       ## alle geladenen Wasserfälle: x, z, Radius, Stärke
# Vorgefilterte Listen für viele Abfragen an einem Ort (Bootsrumpf)
var _qw := PackedInt32Array()
var _qf: Array[Vector4] = []

# Darstellung
var mesh_instance: MeshInstance3D
var material: ShaderMaterial
var refl_viewport: SubViewport
var refl_camera: Camera3D
var reflections := true
var _shader_falls: Array[Vector4] = []


func _init() -> void:
	name = "Wasser"
	wakes.resize(N_WAKE * 4)
	wakes.fill(0.0)
	for b: Array in BASE:
		var ang := deg_to_rad(float(b[0]))
		var k := TAU / float(b[1])
		_bkx.append(cos(ang) * k)
		_bkz.append(sin(ang) * k)
		_bw.append(sqrt(G * k))
		_ba.append(float(b[2]))
		_bp.append(float(b[3]))
	for i in N_FALLS:
		_shader_falls.append(Vector4.ZERO)


func reset(seed_v: int) -> void:
	time = 0.0
	wakes.fill(0.0)
	_wake_next = 0
	falls.clear()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	wind_base = r.randf() * TAU


func step(dt: float) -> void:
	time += dt


# --- Ringwellen ---------------------------------------------------------------------------

## Neue Ringwelle (Bugwelle, Paddelschlag, Aufklatschen). amp in Metern.
func emit_ring(x: float, z: float, amp: float) -> void:
	if amp <= 0.0005:
		return
	var i := _wake_next * 4
	wakes[i] = x
	wakes[i + 1] = z
	wakes[i + 2] = time
	wakes[i + 3] = minf(amp, 0.16)
	_wake_next = (_wake_next + 1) % N_WAKE


func active_rings() -> int:
	var n := 0
	for i in N_WAKE:
		if wakes[i * 4 + 3] > 0.0 and time - wakes[i * 4 + 2] <= WAKE_LIFE:
			n += 1
	return n


# --- Abfragen (CPU) ---------------------------------------------------------------------

## Bereitet viele Abfragen um center (Radius radius) vor: nur Ringwellen und Wasserfälle, die dort wirken.
## min_age blendet junge Ringe aus (ein Boot spürt seine eigene, gerade ausgesendete Bugwelle nicht),
## min_amp kleine Ringe (Paddelspritzer sind nur Optik – sonst schaukelt sich ein Kajak im Takt der Schläge auf).
func prepare(center: Vector2, radius: float, min_age := 0.0, min_amp := 0.0) -> void:
	_qw.clear()
	for i in N_WAKE:
		var amp := wakes[i * 4 + 3]
		if amp <= min_amp:
			continue
		var tau := time - wakes[i * 4 + 2]
		if tau < min_age or tau > WAKE_LIFE:
			continue
		var d := center.distance_to(Vector2(wakes[i * 4], wakes[i * 4 + 1]))
		var front := WAKE_C * tau
		var band := 3.0 * (0.7 + 0.45 * tau) + radius
		if absf(d - front) <= band:
			_qw.append(i)
	_qf.clear()
	for f in falls:
		var d := center.distance_to(Vector2(f.x, f.y))
		if absf(d - f.z) <= FALL_REACH + radius:
			_qf.append(f)


## Höhe der Wasseroberfläche bei (x, z) – nach prepare() für die Umgebung.
func height_q(x: float, z: float) -> float:
	var h := 0.0
	for i in 3:
		h += _ba[i] * sin(_bkx[i] * x + _bkz[i] * z - _bw[i] * time + _bp[i])
	for f in _qf:
		var dx := x - f.x
		var dz := z - f.y
		var d := absf(sqrt(dx * dx + dz * dz) - f.z)
		if d < FALL_REACH:
			var e := exp(-d / FALL_L) * f.w
			h += e * (FALL_A1 * sin(FALL_K1 * d - 5.3 * time) + FALL_A2 * sin(FALL_K2 * d - 6.88 * time + 1.3))
	for i in _qw:
		var j := i * 4
		var tau := time - wakes[j + 2]
		var dx := x - wakes[j]
		var dz := z - wakes[j + 1]
		var rr := sqrt(dx * dx + dz * dz) + 0.0001
		var xx := rr - WAKE_C * tau
		var sig := 0.7 + 0.45 * tau
		if absf(xx) > 3.0 * sig:
			continue
		var amp := wakes[j + 3] * exp(-tau * WAKE_DECAY) / sqrt(1.0 + 0.5 * rr)
		h += amp * exp(-(xx * xx) / (sig * sig)) * cos(WAKE_K * xx)
	return h


## Höhe an einem einzelnen Punkt (ohne eigene Vorbereitung).
func height_at(x: float, z: float, min_age := 0.0) -> float:
	prepare(Vector2(x, z), 0.5, min_age)
	return height_q(x, z)


## Strömung an der Oberfläche (m/s, x/z) – nach prepare().
func current_q(x: float, z: float) -> Vector2:
	var c := Vector2.ZERO
	for f in _qf:
		var dx := x - f.x
		var dz := z - f.y
		var rr := sqrt(dx * dx + dz * dz) + 0.0001
		var sd := rr - f.z
		var d := absf(sd)
		if d < 12.0:
			c += Vector2(dx, dz) / rr * signf(sd) * (FALL_U * f.w * exp(-d / 4.0))
	if flow_provider != null:
		var fl: Vector2 = flow_provider.call("flow_at", x, z)
		c += fl
	return c


## Wie stark fallendes Wasser hier nach unten drückt (0 … 1, im Vorhang 1) – nach prepare().
func fall_load_q(x: float, z: float) -> float:
	var s := 0.0
	for f in _qf:
		var dx := x - f.x
		var dz := z - f.y
		var d := sqrt(dx * dx + dz * dz) - f.z
		if absf(d) < 1.2:
			s += f.w * exp(-(d * d) / 0.2)
	return minf(s, 1.0)


## Luftzug in den Hallen (m/s, x/z): Richtung dreht langsam, mit Böen.
func wind_at(x: float, z: float) -> Vector2:
	var ang := wind_base + 0.45 * sin(time * 0.011) + 0.22 * sin(x * 0.004 + z * 0.0033 + time * 0.021)
	var spd := 5.2 + 1.2 * sin(time * 0.067 + 1.0) + 0.7 * sin(time * 0.31 + x * 0.02) * sin(time * 0.17 + z * 0.015)
	return Vector2(cos(ang), sin(ang)) * spd


# --- Darstellung ------------------------------------------------------------------------

func build_visual() -> void:
	material = ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = shader_code()
	material.render_priority = 1
	var bk: Array[Vector4] = []
	for i in 3:
		bk.append(Vector4(_bkx[i], _bkz[i], _bw[i], _ba[i]))
	material.set_shader_parameter("base_k", bk)
	material.set_shader_parameter("base_p", Vector3(_bp[0], _bp[1], _bp[2]))
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "Wasserflaeche"
	mesh_instance.mesh = _grid_mesh()
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.layers = LAYER_WATER
	mesh_instance.extra_cull_margin = 4.0
	mesh_instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mesh_instance)
	_build_reflection()
	_push_uniforms(0.0)


func _build_reflection() -> void:
	refl_viewport = SubViewport.new()
	refl_viewport.name = "Spiegelung"
	refl_viewport.size = Vector2i(640, 400)
	refl_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	refl_viewport.msaa_3d = Viewport.MSAA_DISABLED
	refl_viewport.positional_shadow_atlas_size = 0
	add_child(refl_viewport)
	refl_camera = Camera3D.new()
	refl_camera.name = "Spiegelkamera"
	refl_camera.cull_mask = 0xFFFFF & ~(LAYER_WATER | LAYER_MASK | 16)
	refl_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	refl_viewport.add_child(refl_camera)
	material.set_shader_parameter("refl_tex", refl_viewport.get_texture())
	set_reflections(reflections)


func set_reflections(on: bool) -> void:
	reflections = on
	if refl_viewport != null:
		refl_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if material != null:
		material.set_shader_parameter("refl_on", 1.0 if on else 0.0)


## Gitter: innen 0,4 m, nach außen gröber (x = 32·u + 168·u³ m, u ∈ −1 … 1). UV.x = Abstand der Punkte.
func _grid_mesh() -> ArrayMesh:
	const N := 160
	var xs := PackedFloat32Array()
	var sp := PackedFloat32Array()
	for i in N + 1:
		var u := float(i) / float(N) * 2.0 - 1.0
		xs.append(32.0 * u + 168.0 * u * u * u)
		sp.append((32.0 + 504.0 * u * u) * (2.0 / float(N)))
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	verts.resize((N + 1) * (N + 1))
	uvs.resize(verts.size())
	norms.resize(verts.size())
	for j in N + 1:
		for i in N + 1:
			var k := j * (N + 1) + i
			verts[k] = Vector3(xs[i], 0.0, xs[j])
			uvs[k] = Vector2(maxf(sp[i], sp[j]), 0.0)
			norms[k] = Vector3.UP
	var idx := PackedInt32Array()
	idx.resize(N * N * 6)
	var n := 0
	for j in N:
		for i in N:
			var a := j * (N + 1) + i
			var b := a + 1
			var c := a + N + 1
			var d := c + 1
			idx[n] = a
			idx[n + 1] = b
			idx[n + 2] = c
			idx[n + 3] = b
			idx[n + 4] = d
			idx[n + 5] = c
			n += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-210, -2, -210), Vector3(420, 4, 420))
	return m


## Jedes Bild: Gitter zur Kamera, Spiegelkamera, Wellenquellen für den Shader.
func update_visual(cam: Camera3D, focus: Vector3, frac: float) -> void:
	if mesh_instance == null or cam == null:
		return
	var c := Vector3(snappedf(focus.x, 0.4), 0.0, snappedf(focus.z, 0.4))
	mesh_instance.global_position = c
	_push_uniforms(frac * (1.0 / float(Engine.physics_ticks_per_second)))
	_choose_shader_falls(cam.global_position)
	if reflections and refl_camera != null:
		var vs := get_viewport().get_visible_rect().size
		var want := Vector2i(maxi(64, int(vs.x / 2.0)), maxi(64, int(vs.y / 2.0)))
		if refl_viewport.size != want:
			refl_viewport.size = want
		var xf := cam.global_transform
		var b := xf.basis
		var rx := Vector3(b.x.x, -b.x.y, b.x.z)
		var ry := Vector3(b.y.x, -b.y.y, b.y.z)
		var rz := Vector3(b.z.x, -b.z.y, b.z.z)
		refl_camera.global_transform = Transform3D(Basis(-rx, ry, rz), Vector3(xf.origin.x, -xf.origin.y, xf.origin.z))
		refl_camera.fov = cam.fov
		refl_camera.near = cam.near
		refl_camera.far = minf(cam.far, 160.0)
		refl_camera.keep_aspect = cam.keep_aspect


func _push_uniforms(extra_t: float) -> void:
	if material == null:
		return
	material.set_shader_parameter("t", time + extra_t)
	var w: Array[Vector4] = []
	for i in N_WAKE:
		w.append(Vector4(wakes[i * 4], wakes[i * 4 + 1], wakes[i * 4 + 2], wakes[i * 4 + 3]))
	material.set_shader_parameter("wakes", w)
	material.set_shader_parameter("falls", _shader_falls)


func _choose_shader_falls(p: Vector3) -> void:
	var list: Array[Vector4] = falls.duplicate()
	list.sort_custom(func(a: Vector4, b: Vector4) -> bool:
		return Vector2(a.x - p.x, a.y - p.z).length_squared() < Vector2(b.x - p.x, b.y - p.z).length_squared())
	for i in N_FALLS:
		_shader_falls[i] = list[i] if i < list.size() else Vector4.ZERO


static func shader_code() -> String:
	return WATER_SHADER.replace("$WAKE_C", str(WAKE_C)).replace("$WAKE_K", str(WAKE_K)) \
		.replace("$WAKE_LIFE", str(WAKE_LIFE)).replace("$WAKE_DECAY", str(WAKE_DECAY)) \
		.replace("$FALL_L", str(FALL_L)).replace("$FALL_A1", str(FALL_A1)).replace("$FALL_K1", str(FALL_K1)) \
		.replace("$FALL_A2", str(FALL_A2)).replace("$FALL_K2", str(FALL_K2)).replace("$N_WAKE", str(N_WAKE)) \
		.replace("$N_FALLS", str(N_FALLS))


const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, unshaded, shadows_disabled;

uniform float t;
uniform vec4 base_k[3];
uniform vec3 base_p;
uniform vec4 wakes[$N_WAKE];
uniform vec4 falls[$N_FALLS];
uniform sampler2D refl_tex : source_color, filter_linear, repeat_disable;
uniform float refl_on = 1.0;
uniform vec3 col_water : source_color = vec3(0.36, 0.80, 0.84);
uniform vec3 col_ceiling : source_color = vec3(0.88, 0.93, 0.96);
uniform vec3 col_sky : source_color = vec3(0.62, 0.82, 0.98);
uniform vec3 sun_dir = vec3(0.35, 0.86, 0.25);

varying vec3 v_world;

float base1(vec4 b, float ph0, vec2 p, out vec2 g) {
	float ph = b.x * p.x + b.y * p.y - b.z * t + ph0;
	float c = cos(ph);
	g = vec2(b.x, b.y) * (b.w * c);
	return b.w * sin(ph);
}

// x = Höhe, yz = Steigung (d/dx, d/dz), w = Schaum
vec4 wave(vec2 p, float fb, float fs) {
	vec4 r = vec4(0.0);
	vec2 g;
	r.x += base1(base_k[0], base_p.x, p, g) * fb; r.yz += g * fb;
	r.x += base1(base_k[1], base_p.y, p, g) * fb; r.yz += g * fb;
	r.x += base1(base_k[2], base_p.z, p, g) * fb; r.yz += g * fb;
	for (int i = 0; i < $N_FALLS; i++) {
		vec4 f = falls[i];
		if (f.w <= 0.0) { continue; }
		vec2 dv = p - f.xy;
		float rr = length(dv) + 0.0001;
		float sd = rr - f.z;
		float d = abs(sd);
		if (d > 26.0) { continue; }
		float e = exp(-d / $FALL_L) * f.w;
		float a1 = $FALL_K1 * d - 5.3 * t;
		float a2 = $FALL_K2 * d - 6.88 * t + 1.3;
		float h = e * ($FALL_A1 * sin(a1) + $FALL_A2 * sin(a2));
		float dh = e * ($FALL_A1 * $FALL_K1 * cos(a1) + $FALL_A2 * $FALL_K2 * cos(a2)) - h / $FALL_L;
		r.x += h * fs;
		r.yz += dh * fs * (dv / rr) * sign(sd);
		r.w += f.w * exp(-d * 1.1) * 0.95;
	}
	for (int i = 0; i < $N_WAKE; i++) {
		vec4 w = wakes[i];
		float tau = t - w.z;
		if (w.w <= 0.0 || tau < 0.0 || tau > $WAKE_LIFE) { continue; }
		vec2 dv = p - w.xy;
		float rr = length(dv) + 0.0001;
		float x = rr - $WAKE_C * tau;
		float sig = 0.7 + 0.45 * tau;
		if (abs(x) > 3.0 * sig) { continue; }
		float amp = w.w * exp(-tau * $WAKE_DECAY) / sqrt(1.0 + 0.5 * rr);
		float gg = exp(-(x * x) / (sig * sig));
		float c = cos($WAKE_K * x);
		float h = amp * gg * c;
		float dh = amp * gg * (-2.0 * x / (sig * sig) * c - $WAKE_K * sin($WAKE_K * x)) - h * 0.25 / (1.0 + 0.5 * rr);
		r.x += h * fs;
		r.yz += dh * fs * dv / rr;
		r.w += clamp(h * 9.0 - 0.25, 0.0, 1.0) * exp(-tau * 1.2);
	}
	return r;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sp = UV.x;
	float fs = clamp((1.3 - sp) / 0.7, 0.0, 1.0);
	float fb = clamp((3.2 - sp) / 1.6, 0.0, 1.0);
	vec4 w = wave(v_world.xz, fb, fs);
	VERTEX.y += w.x;
	v_world.y += w.x;
}

void fragment() {
	vec2 fp2 = fwidth(v_world.xz);
	float fp = max(fp2.x, fp2.y);
	float fs = clamp(1.0 - (fp - 0.06) / 0.30, 0.0, 1.0);
	float fb = clamp(1.0 - (fp - 0.25) / 0.6, 0.0, 1.0);
	vec4 w = wave(v_world.xz, fb, fs);
	float fr = clamp(1.0 - (fp - 0.015) / 0.08, 0.0, 1.0);
	vec2 g = w.yz;
	g += fr * 0.045 * vec2(cos(v_world.x * 9.1 + v_world.z * 4.3 + t * 2.7), cos(v_world.z * 10.7 - v_world.x * 3.1 - t * 3.1));
	g += fr * 0.03 * vec2(cos(v_world.x * 15.3 - v_world.z * 7.9 - t * 3.9), cos(v_world.z * 17.1 + v_world.x * 6.2 + t * 4.4));
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	vec3 vw = normalize(CAMERA_POSITION_WORLD - v_world);
	float ndv = clamp(dot(n, vw), 0.0, 1.0);
	float fres = 0.04 + 0.96 * pow(1.0 - ndv, 4.0);
	vec3 rd = reflect(-vw, n);
	vec3 refl;
	if (refl_on > 0.5) {
		vec2 ruv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + vec2(n.x, n.z) * 0.03;
		refl = texture(refl_tex, clamp(ruv, vec2(0.002), vec2(0.998))).rgb;
	} else {
		refl = mix(col_ceiling, col_sky, smoothstep(0.82, 0.99, rd.y));
	}
	float spec = pow(clamp(dot(rd, normalize(sun_dir)), 0.0, 1.0), 260.0) * 1.2;
	float foam = clamp(w.w, 0.0, 1.0);
	foam *= 0.55 + 0.45 * sin(v_world.x * 6.7 + t * 1.3) * sin(v_world.z * 7.3 - t * 1.1);
	foam = clamp(foam, 0.0, 1.0);
	vec3 col = mix(col_water, refl, fres) + vec3(spec);
	float a = mix(0.30, 1.0, fres);
	col = mix(col, vec3(0.95, 0.98, 1.0), foam);
	a = max(a, foam * 0.9);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""
