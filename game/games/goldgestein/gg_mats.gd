class_name GGMats
extends RefCounted
## Materialien des Baggermodells (models/bagger.glb), nach Namen zugeordnet und einmal je Name angelegt.

## Name → Farbe, Rauheit, Metall, Schmutz, Klarlack, Kratzer
const M := {
	"Paint": [Color(0.93, 0.56, 0.035), 0.38, 0.0, -0.06, 0.5, 0.35],
	"Dark": [Color(0.052, 0.055, 0.06), 0.62, 0.0, 0.20, 0.0, 0.0],
	"Steel": [Color(0.45, 0.45, 0.46), 0.42, 0.85, 0.22, 0.0, 0.0],
	"Track": [Color(0.20, 0.185, 0.17), 0.55, 0.7, 0.42, 0.0, 0.6],
	"Bucket": [Color(0.17, 0.165, 0.16), 0.50, 0.55, 0.34, 0.0, 1.0],
	"Rubber": [Color(0.028, 0.028, 0.03), 0.85, 0.0, 0.22, 0.0, 0.0],
	"CabIn": [Color(0.15, 0.155, 0.165), 0.75, 0.0, -0.8, 0.0, 0.0],
	"Seat": [Color(0.17, 0.175, 0.19), 0.9, 0.0, -0.6, 0.0, 0.0],
	"Rail": [Color(0.035, 0.037, 0.04), 0.45, 0.0, 0.05, 0.0, 0.0],
	"Chrome": [Color(0.86, 0.87, 0.89), 0.12, 1.0, -0.6, 0.0, 0.0],
}

## Werkstoffe der Kipper, Lader und Raupen in der Reihenfolge von tools/modelle/kit.py. Fehlt einer in M, steht er in
## MORE: Farbe, Rauheit, Metall, Schmutz, Klarlack, Kratzer, Eigenleuchten.
const PALETTE := ["Paint", "Paint2", "Dark", "Steel", "Track", "Bucket", "Rubber", "CabIn", "Seat", "Rail", "Chrome", "GlassDark",
	"Mirror", "Lamp", "TailLamp", "Beacon", "ReflRed", "ReflWhite", "White", "GlowGreen", "GlowAmber", "GlowRed", "Yellow", "Belly"]
const MORE := {
	"Paint2": [Color(0.135, 0.135, 0.14), 0.48, 0.0, 0.10, 0.25, 0.3, 0.0],
	"GlassDark": [Color(0.02, 0.025, 0.03), 0.07, 0.0, -0.8, 0.0, 0.0, 0.0],
	"Mirror": [Color(0.5, 0.55, 0.6), 0.08, 1.0, -0.8, 0.0, 0.0, 0.0],
	"Lamp": [Color(0.9, 0.9, 0.86), 0.3, 0.0, -0.8, 0.0, 0.0, 0.25],
	"TailLamp": [Color(0.55, 0.02, 0.02), 0.2, 0.0, -0.6, 0.0, 0.0, 0.15],
	"Beacon": [Color(1.0, 0.36, 0.02), 0.2, 0.0, -0.7, 0.0, 0.0, 0.4],
	"ReflRed": [Color(0.62, 0.03, 0.025), 0.3, 0.0, -0.1, 0.0, 0.0, 0.0],
	"ReflWhite": [Color(0.85, 0.86, 0.86), 0.3, 0.0, -0.1, 0.0, 0.0, 0.0],
	"White": [Color(0.82, 0.83, 0.82), 0.4, 0.0, -0.3, 0.0, 0.0, 0.0],
	"GlowGreen": [Color(0.2, 0.95, 0.35), 0.4, 0.0, -0.8, 0.0, 0.0, 0.8],
	"GlowAmber": [Color(1.0, 0.6, 0.12), 0.4, 0.0, -0.8, 0.0, 0.0, 0.8],
	"GlowRed": [Color(0.95, 0.14, 0.08), 0.4, 0.0, -0.8, 0.0, 0.0, 0.7],
	"Yellow": [Color(0.93, 0.74, 0.05), 0.42, 0.0, 0.0, 0.3, 0.3, 0.0],
	"Belly": [Color(0.08, 0.08, 0.085), 0.7, 0.0, 0.3, 0.0, 0.0, 0.0],
}

static var _cache := {}


static func get_mat(n: String) -> Material:
	if _cache.has(n):
		return _cache[n]
	var r: Material
	if M.has(n) or n == "Glass":
		var s := GGTerrainView.shader_mat("glass" if n == "Glass" else "machine")
		s.set_shader_parameter("noise_tex", GGTerrainView.tex("noise"))
		if M.has(n):
			var p: Array = M[n]
			var names := ["color", "rough", "metal", "dirt", "coat", "streak"]
			for i in 6:
				s.set_shader_parameter(names[i], p[i])
		r = s
	else:
		var s := StandardMaterial3D.new()
		match n:
			"GlassDark":
				s.albedo_color = Color(0.02, 0.025, 0.03)
				s.roughness = 0.07
			"Mirror":
				s.albedo_color = Color(0.5, 0.55, 0.6)
				s.metallic = 1.0
				s.roughness = 0.08
			"Lamp":
				s.albedo_color = Color(0.9, 0.9, 0.86)
				s.emission_enabled = true
				s.emission = Color(1, 0.95, 0.82)
				s.emission_energy_multiplier = 0.25
			"TailLamp":
				s.albedo_color = Color(0.45, 0.02, 0.02)
				s.roughness = 0.2
			"ReflRed":
				s.albedo_color = Color(0.62, 0.03, 0.025)
				s.roughness = 0.3
			"ReflWhite":
				s.albedo_color = Color(0.85, 0.86, 0.86)
				s.roughness = 0.3
			"Beacon":
				s.albedo_color = Color(1.0, 0.36, 0.02)
				s.emission_enabled = true
				s.emission = Color(1, 0.4, 0.05)
				s.emission_energy_multiplier = 0.4
				s.roughness = 0.2
			_:
				s.albedo_color = Color(0.5, 0.5, 0.5)
		r = s
	_cache[n] = r
	return r


## Ein Material für alle Werkstoffe einer Maschine; light: Scheinwerfer an
static func machine(paint: Color, light := false) -> ShaderMaterial:
	var key := "alles_%s_%s" % [paint.to_html(), light]
	if _cache.has(key):
		return _cache[key]
	var cols := PackedColorArray()
	var prop := PackedVector4Array()
	var extra := PackedVector2Array()
	for n: String in PALETTE:
		var q: Array = MORE.get(n, M.get(n, []))
		cols.append(paint if n == "Paint" else q[0])
		prop.append(Vector4(q[1], q[2], q[3], q[4]))
		# Innenraum: etwas Streulicht durch die Scheiben, im Schatten des Dachs wäre er sonst fast schwarz
		var glow := 0.45 if n in ["CabIn", "Seat"] else (float(q[6]) if q.size() > 6 else 0.0)
		extra.append(Vector2(q[5], 6.0 if light and n == "Lamp" else glow))
	var s := GGTerrainView.shader_mat("fahrzeug")
	s.set_shader_parameter("noise_tex", GGTerrainView.tex("noise"))
	s.set_shader_parameter("color", cols)
	s.set_shader_parameter("prop", prop)
	s.set_shader_parameter("extra", extra)
	_cache[key] = s
	return s


## Teile eines Modells als lose Knoten (Name → MeshInstance3D) mit Materialien
static func parts(path: String) -> Dictionary:
	var s: Node = (load(path) as PackedScene).instantiate()
	var d := {}
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(i)
			m.set_surface_override_material(i, get_mat(sm.resource_name if sm != null else ""))
		m.get_parent().remove_child(m)
		m.owner = null
		m.transform = Transform3D(m.transform.basis, Vector3.ZERO)
		d[str(m.name)] = m
	s.free()
	return d
