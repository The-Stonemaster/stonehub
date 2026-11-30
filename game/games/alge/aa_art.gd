class_name AAArt
extends RefCounted
## Low-Poly-Spielhalle der 2000er für Alge Alge Alge, komplett im Code erzeugt (keine fremden Assets):
## Teppich mit Neon-Mustern, dunkle Wände mit Neonschriften, der Automat „ALGE ALGE ALGE“ (5 Walzen,
## Hebel, Lauflichter, LED-Anzeigen), Nachbarautomaten, Preistheke mit Vitrine, Setzkasten für die
## Glücksbringer, Greifautomat, Kaugummiautomat, Wechselgeldautomat, Regale mit Plüschtieren.
##
## Raum: x −3,2 … 3,2 · z −1,4 … 3,6 · Decke 3,0 m. Der Spieler sitzt bei (0, 1,3, 1,0) vor dem Automaten
## (Front bei z = 0,30). Links (−x) die Preistheke, rechts (+x) der Setzkasten.

const RED := Color8(176, 20, 46)
const RED_DARK := Color8(112, 12, 32)
const CHROME := Color8(196, 202, 212)
const GOLD := Color8(232, 178, 58)
const BLACK := Color8(18, 14, 24)
const WALL := Color8(44, 26, 70)
const WALL_DARK := Color8(28, 17, 46)
const NEON_GREEN := Color8(90, 255, 140)
const NEON_PINK := Color8(255, 80, 216)
const NEON_CYAN := Color8(60, 236, 255)
const NEON_YELLOW := Color8(255, 222, 74)
const NEON_ORANGE := Color8(255, 150, 50)
const WOOD := Color8(156, 100, 56)
const WOOD_DARK := Color8(98, 60, 32)

const MACHINE_FRONT := 0.30
const SIGN_TEXT := "ALGE ALGE ALGE"

## Kamera-Stationen: Position und Blickpunkt
const CAM := {
	"automat": [Vector3(0.0, 1.30, 1.45), Vector3(0.0, 1.235, 0.0)],
	"theke": [Vector3(-1.32, 1.40, 1.05), Vector3(-2.62, 1.07, 1.05)],
	"brett": [Vector3(0.98, 1.45, 1.0), Vector3(3.08, 1.25, 1.0)],
	"start": [Vector3(2.15, 1.85, 3.05), Vector3(-0.15, 0.98, -0.2)],
}

## Preistheke: Sockel (4 Glücksbringer + neuer Platz)
const THEKE_X := -2.62
const THEKE_Z := [1.95, 1.5, 1.05, 0.6, 0.15]
const THEKE_Y := 0.99

## Setzkasten: 4 × 4 Fächer, Reihe 0–1 = Plätze, 2–3 = Ablage
const KASTEN_X := 3.08
const KASTEN_COLS := 4
const KASTEN_ROWS := 4
const KASTEN_STEP := 0.25
const KASTEN_Z := 1.0
const KASTEN_Y := [1.815, 1.565, 1.235, 0.985]

static var _mats := {}

## Pult vor den Walzen: von (y 1,0 | z 0,30) nach (y 0,93 | z 0,47) geneigt
const DECK_TILT := 0.3906   ## atan(0,07 / 0,17), Neigung gegen die Waagerechte


## Punkt auf der Pultfläche (x, z) mit Abstand lift entlang der Flächennormalen.
static func deck_point(x: float, z: float, lift: float) -> Vector3:
	var y := 1.0 - 0.07 * (z - MACHINE_FRONT) / 0.17
	return Vector3(x, y, z) + Vector3(0.0, cos(DECK_TILT), sin(DECK_TILT)) * lift


# --- Materialien ----------------------------------------------------------------------------------

static func mat_paint() -> StandardMaterial3D:
	if not _mats.has("paint"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.6
		_mats["paint"] = m
	return _mats["paint"]


static func mat_shiny() -> StandardMaterial3D:
	if not _mats.has("shiny"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.22
		m.metallic_specular = 0.9
		_mats["shiny"] = m
	return _mats["shiny"]


static func mat_neon() -> StandardMaterial3D:
	if not _mats.has("neon"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats["neon"] = m
	return _mats["neon"]


static func mat_glass() -> StandardMaterial3D:
	if not _mats.has("glass"):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.75, 0.85, 1.0, 0.10)
		m.roughness = 0.05
		m.metallic_specular = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["glass"] = m
	return _mats["glass"]


static func mat_carpet() -> StandardMaterial3D:
	if not _mats.has("carpet"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = AATex.carpet()
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.uv1_scale = Vector3(8.0, 6.25, 1.0)
		m.roughness = 1.0
		_mats["carpet"] = m
	return _mats["carpet"]


static func mat_unshaded_tex(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m


## Neonschrift: heller Kern, farbiger Rand → leuchtet über den Glow.
static func neon_label(text: String, col: Color, size := 64, pixel := 0.0016, outline := 14) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = pixel
	l.shaded = false
	l.modulate = col.lerp(Color.WHITE, 0.55)
	l.outline_modulate = col
	l.outline_size = outline
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return l


## Normale Beschriftung (Preisschilder, LED).
static func plain_label(text: String, col: Color, size := 32, pixel := 0.0012, outline := 0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = pixel
	l.shaded = false
	l.modulate = col
	l.outline_size = outline
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return l


static func icon_sprite(id: String, pixel := 0.007) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = AATex.icon_texture(id)
	s.pixel_size = pixel
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	return s


# --- Umgebung und Licht ---------------------------------------------------------------------------

static func build_environment(root: Node3D) -> WorldEnvironment:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.02, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.34, 0.6)
	env.ambient_light_energy = 0.55
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.78
	for i in 7:
		env.set_glow_level(i, 1.0 if i in [1, 3, 4] else 0.0)
	we.environment = env
	root.add_child(we)
	return we


static func build_lights(root: Node3D) -> void:
	var specs := [
		[Vector3(0.0, 2.5, 1.35), Color(1.0, 0.86, 0.72), 1.15, 4.5],
		[Vector3(-1.7, 2.4, 0.2), Color(1.0, 0.45, 0.85), 0.9, 3.6],
		[Vector3(1.7, 2.4, 0.2), Color(0.4, 0.9, 1.0), 0.9, 3.6],
		[Vector3(-2.2, 2.3, 1.05), Color(1.0, 0.9, 0.78), 1.1, 2.8],
		[Vector3(2.35, 2.35, 1.0), Color(1.0, 0.9, 0.78), 1.1, 2.8],
		[Vector3(0.0, 2.4, -0.95), Color(0.6, 0.4, 1.0), 0.7, 3.2],
	]
	for s: Array in specs:
		var l := OmniLight3D.new()
		l.position = s[0]
		l.light_color = s[1]
		l.light_energy = s[2]
		l.omni_range = s[3]
		l.omni_attenuation = 1.2
		l.shadow_enabled = false
		root.add_child(l)


# --- Raum -----------------------------------------------------------------------------------------

static func build_room(root: Node3D) -> void:
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.4, 5.0)
	floor_mi.mesh = pm
	floor_mi.position = Vector3(0.0, 0.0, 1.1)
	floor_mi.material_override = mat_carpet()
	floor_mi.name = "Teppich"
	root.add_child(floor_mi)

	var m := AAMesh.new()
	var x0 := -3.2
	var x1 := 3.2
	var z0 := -1.4
	var z1 := 3.6
	var h := 3.0
	m.quad_out(Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, h, z0), Vector3(x0, h, z0), WALL, Vector3(0, 0, 1))
	m.quad_out(Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(x0, h, z1), Vector3(x0, h, z0), WALL, Vector3(1, 0, 0))
	m.quad_out(Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x1, h, z1), Vector3(x1, h, z0), WALL, Vector3(-1, 0, 0))
	m.quad_out(Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, h, z1), Vector3(x0, h, z1), WALL_DARK, Vector3(0, 0, -1))
	m.quad_out(Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3(x0, h, z1), Color8(14, 10, 22), Vector3(0, -1, 0))
	# Wandpaneele (dunkler unten), Sockelleiste
	for z_wall in [z0 + 0.01]:
		m.box_mm(Vector3(x0, 0.0, z_wall), Vector3(x1, 0.9, z_wall + 0.02), WALL_DARK)
	m.box_mm(Vector3(x0 + 0.01, 0.0, z0), Vector3(x0 + 0.03, 0.9, z1), WALL_DARK)
	m.box_mm(Vector3(x1 - 0.03, 0.0, z0), Vector3(x1 - 0.01, 0.9, z1), WALL_DARK)
	# Senkrechte Leisten an der Rückwand
	for i in 9:
		var x := -3.0 + i * 0.75
		m.box_mm(Vector3(x - 0.02, 0.9, z0), Vector3(x + 0.02, 3.0, z0 + 0.03), Color8(60, 36, 92))
	m.instance(mat_paint(), root, "Raum")

	var n := AAMesh.new()
	# Neonleisten: Boden (cyan), Wandmitte (pink), Decke (lila)
	n.box_mm(Vector3(x0, 0.06, z0 + 0.04), Vector3(x1, 0.085, z0 + 0.06), NEON_CYAN)
	n.box_mm(Vector3(x0 + 0.04, 0.06, z0), Vector3(x0 + 0.06, 0.085, z1), NEON_CYAN)
	n.box_mm(Vector3(x1 - 0.06, 0.06, z0), Vector3(x1 - 0.04, 0.085, z1), NEON_CYAN)
	n.box_mm(Vector3(x0, 0.9, z0 + 0.04), Vector3(x1, 0.92, z0 + 0.06), NEON_PINK)
	n.box_mm(Vector3(x0, 2.93, z0 + 0.03), Vector3(x1, 2.95, z0 + 0.05), Color8(150, 90, 255))
	# Deckenleuchten
	for p: Vector3 in [Vector3(0, 2.99, 1.2), Vector3(-2.2, 2.99, 1.0), Vector3(2.2, 2.99, 1.0), Vector3(0, 2.99, -0.6),
			Vector3(-1.4, 2.99, 2.6), Vector3(1.4, 2.99, 2.6)]:
		n.box(p, Vector3(0.6, 0.01, 0.3), Color8(255, 236, 210))
	n.instance(mat_neon(), root, "Neonleisten")

	# Neonschriften an den Wänden
	var s1 := neon_label("SPIELHALLE", NEON_PINK, 96, 0.0042, 18)
	s1.position = Vector3(-0.45, 2.42, z0 + 0.06)
	root.add_child(s1)
	var s2 := neon_label("★ JACKPOT ★", NEON_YELLOW, 72, 0.003, 14)
	s2.position = Vector3(2.0, 2.05, z0 + 0.06)
	root.add_child(s2)
	var s3 := neon_label("24 STD.", NEON_CYAN, 64, 0.0026, 12)
	s3.position = Vector3(-2.4, 1.98, z0 + 0.06)
	root.add_child(s3)
	var s4 := neon_label("PREISE", NEON_CYAN, 96, 0.0034, 16)
	s4.position = Vector3(x0 + 0.06, 2.48, 1.05)
	s4.rotation.y = PI / 2.0
	root.add_child(s4)
	var s5 := neon_label("GLÜCKSBRINGER", NEON_YELLOW, 72, 0.0024, 14)
	s5.position = Vector3(x1 - 0.06, 2.26, 1.0)
	s5.rotation.y = -PI / 2.0
	root.add_child(s5)


# --- Automat --------------------------------------------------------------------------------------

## Baut einen Automaten an pos. main = der bespielbare Automat (Hebel, Lauflichter, LED-Anzeigen).
## Ergebnis: {"lever": Node3D, "bulbs": MultiMeshInstance3D, "led_kredit": Label3D, "led_einsatz": Label3D,
##   "led_gewinn": Label3D, "sign": Label3D, "buttons": {...}}
static func build_machine(root: Node3D, pos: Vector3, body: Color, sign_text: String, sign_col: Color,
		main := false) -> Dictionary:
	var node := Node3D.new()
	node.name = "Automat" if main else "Nachbarautomat"
	node.position = pos
	root.add_child(node)
	var out := {"node": node}
	var trim := body.darkened(0.35)
	var f := MACHINE_FRONT
	var m := AAMesh.new()
	# Unterbau mit Tür und Sockel
	m.box_mm(Vector3(-0.56, 0.0, -0.45), Vector3(0.56, 0.86, f), body)
	m.box_mm(Vector3(-0.40, 0.16, f), Vector3(0.40, 0.72, f + 0.012), trim)
	m.box_mm(Vector3(-0.30, 0.44, f + 0.012), Vector3(0.30, 0.50, f + 0.10), CHROME.darkened(0.1))
	m.box_mm(Vector3(-0.05, 0.60, f + 0.012), Vector3(0.05, 0.66, f + 0.02), BLACK)
	# Pult (schräg)
	m.box_mm(Vector3(-0.58, 0.86, -0.45), Vector3(0.58, 1.0, f), BLACK)
	m.hexa([Vector3(-0.58, 0.86, f), Vector3(0.58, 0.86, f), Vector3(0.58, 0.86, 0.47), Vector3(-0.58, 0.86, 0.47),
		Vector3(-0.58, 1.0, f), Vector3(0.58, 1.0, f), Vector3(0.58, 0.93, 0.47), Vector3(-0.58, 0.93, 0.47)],
		BLACK, BLACK, trim)
	# Walzenteil: Seiten, oben, Rückwand hinter den Walzen
	m.box_mm(Vector3(-0.56, 1.0, -0.45), Vector3(-0.455, 1.44, f), body)
	m.box_mm(Vector3(0.455, 1.0, -0.45), Vector3(0.56, 1.44, f), body)
	m.box_mm(Vector3(-0.455, 1.41, -0.45), Vector3(0.455, 1.44, f), body)
	m.box_mm(Vector3(-0.455, 1.0, -0.45), Vector3(0.455, 1.41, -0.43), Color8(10, 8, 14))
	m.box_mm(Vector3(-0.455, 0.995, -0.45), Vector3(0.455, 1.003, f), BLACK)
	# Trennstege zwischen den Walzen (schwarz, hinter der Scheibe)
	for i in 4:
		var x := (i - 1.5) * AAReels.SPACING
		m.box_mm(Vector3(x - 0.006, 1.0, 0.12), Vector3(x + 0.006, 1.41, 0.235), BLACK)
	# Schildteil und Aufsatz
	m.box_mm(Vector3(-0.56, 1.44, -0.45), Vector3(0.56, 1.67, f), body)
	m.box_mm(Vector3(-0.50, 1.47, f), Vector3(0.50, 1.64, f + 0.01), BLACK)
	var top := 1.67
	for i in 8:
		var a0 := PI * i / 8.0
		var a1 := PI * (i + 1) / 8.0
		var p0 := Vector3(-cos(a0) * 0.56, top + sin(a0) * 0.26, 0)
		var p1 := Vector3(-cos(a1) * 0.56, top + sin(a1) * 0.26, 0)
		m.quad_out(Vector3(p0.x, p0.y, -0.40), Vector3(p1.x, p1.y, -0.40), Vector3(p1.x, p1.y, f - 0.04),
			Vector3(p0.x, p0.y, f - 0.04), trim, Vector3(p0.x + p1.x, p0.y + p1.y - 2 * top, 0))
		m.tri_out(Vector3(0, top, f - 0.04), Vector3(p0.x, p0.y, f - 0.04), Vector3(p1.x, p1.y, f - 0.04), body, Vector3(0, 0, 1))
		m.tri_out(Vector3(0, top, -0.40), Vector3(p0.x, p0.y, -0.40), Vector3(p1.x, p1.y, -0.40), body, Vector3(0, 0, -1))
	m.instance(mat_paint(), node, "Gehaeuse")

	# Chrom und Gold
	var c := AAMesh.new()
	c.frame(Vector3(0, 1.205, f + 0.012), Vector2(0.95, 0.455), 0.026, 0.03, CHROME)
	c.frame(Vector3(0, 1.555, f + 0.016), Vector2(1.04, 0.2), 0.016, 0.02, GOLD)
	for sx in [-1.0, 1.0]:
		c.box_mm(Vector3(sx * 0.57 - 0.012, 0.05, f - 0.02), Vector3(sx * 0.57 + 0.012, 1.67, f + 0.012), CHROME)
	c.box_mm(Vector3(-0.58, 0.0, f - 0.01), Vector3(0.58, 0.06, f + 0.03), CHROME)
	c.box_mm(Vector3(-0.585, 0.935, 0.44), Vector3(0.585, 0.95, 0.485), CHROME)
	c.instance(mat_shiny(), node, "Chrom")

	# Scheibe vor den Walzen
	var glass := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.91, 0.41)
	glass.mesh = qm
	glass.position = Vector3(0, 1.205, 0.262)
	glass.material_override = mat_glass()
	node.add_child(glass)

	# Schild
	var sign := neon_label(sign_text, sign_col, 72, 0.0013 if main else 0.0011, 14)
	sign.position = Vector3(0, 1.555, f + 0.03)
	node.add_child(sign)
	out["sign"] = sign

	# Neon am Aufsatz
	var n := AAMesh.new()
	for i in 8:
		var a0 := PI * i / 8.0
		var a1 := PI * (i + 1) / 8.0
		n.box((Vector3(-cos(a0) * 0.52, top + sin(a0) * 0.22, f - 0.03) + Vector3(-cos(a1) * 0.52, top + sin(a1) * 0.22, f - 0.03)) / 2.0,
			Vector3(0.21, 0.018, 0.012), sign_col.lerp(Color.WHITE, 0.2), Color(0, 0, 0, 0), Color(0, 0, 0, 0),
			Basis(Vector3(0, 0, 1), PI / 2.0 - (a0 + a1) / 2.0))
	n.instance(mat_neon(), node, "Neon")
	var seven := neon_label("7", NEON_YELLOW if main else sign_col, 120, 0.0016, 16)
	seven.position = Vector3(0, top + 0.1, f - 0.02)
	node.add_child(seven)

	# Lauflichter um das Schild
	var bulbs := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := AAMesh.new()
	bm.sphere(Vector3.ZERO, 0.011, 3, 6, Color.WHITE)
	mm.mesh = bm.commit(null, null)
	var pts := []
	for i in 15:
		pts.append(Vector3(-0.49 + i * 0.07, 1.632, f + 0.02))
	for i in 2:
		pts.append(Vector3(0.49, 1.584 - i * 0.05, f + 0.02))
	for i in 15:
		pts.append(Vector3(0.49 - i * 0.07, 1.478, f + 0.02))
	for i in 2:
		pts.append(Vector3(-0.49, 1.528 + i * 0.05, f + 0.02))
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pts[i]))
		mm.set_instance_color(i, Color(1.0, 0.85, 0.4))
	bulbs.multimesh = mm
	bulbs.material_override = mat_neon()
	node.add_child(bulbs)
	out["bulbs"] = bulbs

	if not main:
		# Nachbarn: stehendes Walzenbild statt Walzen
		var img := Image.create(AATex.CELL * 5, AATex.CELL * 3, false, Image.FORMAT_RGBA8)
		var atlas := AATex.symbol_atlas_image()
		var rng := RandomNumberGenerator.new()
		rng.seed = int(pos.x * 100.0) + 7
		for cell in 15:
			var s := AASym.pick_weighted(rng, PackedInt32Array(AASym.WEIGHT))
			img.blit_rect(atlas, Rect2i(s * AATex.CELL, 0, AATex.CELL, AATex.CELL),
				Vector2i((cell % 5) * AATex.CELL, (cell / 5) * AATex.CELL))
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 0.405)
		mi.mesh = q
		var mat := mat_unshaded_tex(ImageTexture.create_from_image(img))
		mat.albedo_color = Color(0.8, 0.78, 0.74)
		mi.material_override = mat
		mi.position = Vector3(0, 1.205, 0.2)
		node.add_child(mi)
		return out

	# Hebel rechts
	var base := AAMesh.new()
	base.box(Vector3(0.6, 1.06, 0.02), Vector3(0.07, 0.17, 0.17), CHROME)
	base.cylinder(Vector3(0.635, 1.08, 0.02), Vector3.RIGHT, 0.045, 0.03, 10, CHROME.darkened(0.2))
	base.instance(mat_shiny(), node, "Hebelfuss")
	var lever := Node3D.new()
	lever.name = "Hebel"
	lever.position = Vector3(0.66, 1.08, 0.02)
	node.add_child(lever)
	var arm := AAMesh.new()
	arm.cylinder(Vector3(0.0, 0.17, 0.0), Vector3.UP, 0.012, 0.34, 8, CHROME)
	arm.instance(mat_shiny(), lever, "Hebelarm")
	var ball := AAMesh.new()
	ball.sphere(Vector3(0.0, 0.36, 0.0), 0.045, 5, 10, Color8(220, 24, 40))
	ball.instance(mat_shiny(), lever, "Hebelkugel")
	out["lever"] = lever

	# Knöpfe auf dem geneigten Pult
	var slope := Basis(Vector3.RIGHT, -(PI / 2.0 - DECK_TILT))
	var btn := AAMesh.new()
	var btn_glow := AAMesh.new()
	var specs := [[-0.42, NEON_YELLOW, 0.028], [-0.31, NEON_YELLOW, 0.028], [0.27, Color8(255, 50, 60), 0.04],
		[0.43, Color8(70, 255, 110), 0.04]]
	for s: Array in specs:
		var p := deck_point(s[0], 0.39, 0.0)
		btn.cylinder(p, slope * Vector3(0, 0, 1), s[2] + 0.008, 0.012, 12, CHROME)
		btn_glow.cylinder(p + slope * Vector3(0, 0, 0.009), slope * Vector3(0, 0, 1), s[2], 0.012, 12, s[1])
	btn.instance(mat_shiny(), node, "Knopfringe")
	out["buttons"] = btn_glow.instance(mat_neon(), node, "Knoepfe")
	# LED-Anzeigen in der Mitte des Pults
	var led_bg := AAMesh.new()
	led_bg.box(deck_point(-0.02, 0.385, 0.002), Vector3(0.44, 0.006, 0.13), Color8(8, 6, 10), Color(0, 0, 0, 0),
		Color(0, 0, 0, 0), Basis(Vector3.RIGHT, -DECK_TILT))
	led_bg.instance(mat_paint(), node, "LED-Feld")
	var led_col := Color8(255, 70, 40)
	var lk := plain_label("KREDIT 50", led_col, 40, 0.00085)
	lk.position = deck_point(-0.13, 0.355, 0.008)
	lk.rotation.x = -(PI / 2.0 - DECK_TILT)
	node.add_child(lk)
	var le := plain_label("EINSATZ 1", NEON_YELLOW, 40, 0.00085)
	le.position = deck_point(0.09, 0.355, 0.008)
	le.rotation.x = -(PI / 2.0 - DECK_TILT)
	node.add_child(le)
	var lg := plain_label("GEWINN 0", Color8(80, 255, 120), 40, 0.00085)
	lg.position = deck_point(-0.02, 0.415, 0.008)
	lg.rotation.x = -(PI / 2.0 - DECK_TILT)
	node.add_child(lg)
	out["led_kredit"] = lk
	out["led_einsatz"] = le
	out["led_gewinn"] = lg
	return out


# --- Preistheke -----------------------------------------------------------------------------------

## Ergebnis: {"sprites": [Sprite3D × 5], "tags": [Label3D × 5], "cursor": Node3D}
static func build_counter(root: Node3D) -> Dictionary:
	var out := {}
	var m := AAMesh.new()
	var x0 := -2.95
	var x1 := -2.35
	var z0 := -0.1
	var z1 := 2.2
	m.box_mm(Vector3(x0, 0.0, z0), Vector3(x1, 0.95, z1), Color8(70, 40, 110), Color8(30, 20, 40), Color(0, 0, 0, 0))
	m.box_mm(Vector3(x1, 0.08, z0 + 0.04), Vector3(x1 + 0.012, 0.88, z1 - 0.04), Color8(110, 60, 160))
	# Rückwand-Regale mit Plüschtieren
	for y in [1.32, 1.72, 2.12]:
		m.box_mm(Vector3(-3.2, y - 0.02, -0.3), Vector3(-2.95, y, 2.4), WOOD)
	m.instance(mat_paint(), root, "Theke")
	var shiny := AAMesh.new()
	# Vitrinenrahmen (Chrom)
	for z in [z0 + 0.03, z1 - 0.03]:
		for x in [x0 + 0.03, x1 - 0.03]:
			shiny.box(Vector3(x, 1.1, z), Vector3(0.02, 0.3, 0.02), CHROME)
	shiny.box_mm(Vector3(x0 + 0.02, 1.24, z0 + 0.02), Vector3(x1 - 0.02, 1.26, z0 + 0.045), CHROME)
	shiny.box_mm(Vector3(x0 + 0.02, 1.24, z1 - 0.045), Vector3(x1 - 0.02, 1.26, z1 - 0.02), CHROME)
	shiny.box_mm(Vector3(x0 + 0.02, 1.24, z0 + 0.02), Vector3(x0 + 0.045, 1.26, z1 - 0.02), CHROME)
	shiny.box_mm(Vector3(x1 - 0.045, 1.24, z0 + 0.02), Vector3(x1 - 0.02, 1.26, z1 - 0.02), CHROME)
	for z: float in THEKE_Z:
		shiny.cylinder(Vector3(THEKE_X, THEKE_Y - 0.02, z), Vector3.UP, 0.075, 0.04, 14, Color8(230, 220, 240))
	shiny.instance(mat_shiny(), root, "Vitrine")
	# Glas
	var g := AAMesh.new()
	g.box_mm(Vector3(x0 + 0.03, 0.95, z0 + 0.03), Vector3(x1 - 0.03, 1.24, z1 - 0.03), Color(1, 1, 1))
	var glass := MeshInstance3D.new()
	glass.mesh = g.commit()
	glass.material_override = mat_glass()
	root.add_child(glass)
	# Neonband an der Theke
	var n := AAMesh.new()
	n.box_mm(Vector3(x1 + 0.012, 0.9, z0 + 0.04), Vector3(x1 + 0.02, 0.92, z1 - 0.04), NEON_PINK)
	n.box_mm(Vector3(x1 + 0.012, 0.1, z0 + 0.04), Vector3(x1 + 0.02, 0.115, z1 - 0.04), NEON_CYAN)
	n.instance(mat_neon(), root, "Thekenneon")
	_plush(root)
	var sprites := []
	var tags := []
	for i in THEKE_Z.size():
		var s := icon_sprite("platz", 0.0068)
		s.position = Vector3(THEKE_X, THEKE_Y + 0.115, THEKE_Z[i])
		s.rotation.y = PI / 2.0
		root.add_child(s)
		sprites.append(s)
		var t := plain_label("", Color8(255, 240, 200), 30, 0.0011, 6)
		t.position = Vector3(-2.45, 0.965, THEKE_Z[i])
		t.rotation = Vector3(0, PI / 2.0, 0)
		root.add_child(t)
		tags.append(t)
	out["sprites"] = sprites
	out["tags"] = tags
	# Auswahl-Ring (Neon) unter dem markierten Glücksbringer
	var cur := AAMesh.new()
	for k in 16:
		var a0 := TAU * k / 16.0
		var a1 := TAU * (k + 1) / 16.0
		var p0 := Vector3(cos(a0) * 0.1, 0, sin(a0) * 0.1)
		var p1 := Vector3(cos(a1) * 0.1, 0, sin(a1) * 0.1)
		cur.box((p0 + p1) / 2.0, Vector3(0.042, 0.008, 0.012), NEON_GREEN, Color(0, 0, 0, 0), Color(0, 0, 0, 0),
			Basis(Vector3.UP, -(a0 + a1) / 2.0 + PI / 2.0))
	var cursor := cur.instance(mat_neon(), root, "Thekenauswahl")
	out["cursor"] = cursor
	return out


static func _plush(root: Node3D) -> void:
	var m := AAMesh.new()
	var cols := [Color8(255, 170, 200), Color8(140, 210, 255), Color8(255, 230, 120), Color8(170, 240, 170),
		Color8(220, 170, 255), Color8(255, 190, 140)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for y in [1.32, 1.72, 2.12]:
		var z := -0.15
		while z < 2.25:
			var col: Color = cols[rng.randi_range(0, cols.size() - 1)]
			var r := rng.randf_range(0.07, 0.1)
			var x := -3.06
			m.sphere(Vector3(x, y + r, z), r, 4, 7, col)
			m.sphere(Vector3(x + 0.02, y + r * 2.2, z), r * 0.7, 4, 7, col)
			m.sphere(Vector3(x + 0.02, y + r * 2.75, z - r * 0.45), r * 0.25, 2, 5, col.darkened(0.1))
			m.sphere(Vector3(x + 0.02, y + r * 2.75, z + r * 0.45), r * 0.25, 2, 5, col.darkened(0.1))
			m.box(Vector3(x + 0.02 + r * 0.66, y + r * 2.25, z - r * 0.25), Vector3(0.01, 0.018, 0.018), BLACK)
			m.box(Vector3(x + 0.02 + r * 0.66, y + r * 2.25, z + r * 0.25), Vector3(0.01, 0.018, 0.018), BLACK)
			z += r * 2.0 + rng.randf_range(0.04, 0.1)
	m.instance(mat_paint(), root, "Pluesch")


# --- Setzkasten -----------------------------------------------------------------------------------

static func kasten_pos(col: int, row: int) -> Vector3:
	return Vector3(KASTEN_X, KASTEN_Y[row], KASTEN_Z + (col - 1.5) * KASTEN_STEP)


## Ergebnis: {"sprites": [16], "locks": [8], "cursor": Node3D, "held": Sprite3D}
static func build_setzkasten(root: Node3D) -> Dictionary:
	var out := {}
	var m := AAMesh.new()
	var back := 3.17
	var front := KASTEN_X - 0.05
	var zc := KASTEN_Z
	var z0 := zc - 2 * KASTEN_STEP - 0.04
	var z1 := zc + 2 * KASTEN_STEP + 0.04
	var y0 := 0.82
	var y1 := 2.0
	m.box_mm(Vector3(back - 0.02, y0, z0), Vector3(back, y1, z1), WOOD_DARK)
	# Außenrahmen
	m.box_mm(Vector3(front, y1 - 0.05, z0), Vector3(back, y1, z1), WOOD)
	m.box_mm(Vector3(front, y0, z0), Vector3(back, y0 + 0.05, z1), WOOD)
	m.box_mm(Vector3(front, y0, z0), Vector3(back, y1, z0 + 0.04), WOOD)
	m.box_mm(Vector3(front, y0, z1 - 0.04), Vector3(back, y1, z1), WOOD)
	# Trennleisten
	for c in range(1, KASTEN_COLS):
		var z := zc + (c - 2) * KASTEN_STEP
		m.box_mm(Vector3(front + 0.01, y0, z - 0.012), Vector3(back, y1, z + 0.012), WOOD)
	for y in [1.69, 1.44, 1.36, 1.11]:
		m.box_mm(Vector3(front + 0.01, y - 0.012, z0), Vector3(back, y + 0.012, z1), WOOD)
	# Schildleiste zwischen Plätzen und Ablage
	m.box_mm(Vector3(front - 0.005, 1.36, z0), Vector3(front + 0.01, 1.44, z1), WOOD_DARK)
	m.instance(mat_paint(), root, "Setzkasten")
	var l1 := plain_label("AUSGERÜSTET", Color8(255, 236, 190), 40, 0.0014, 6)
	l1.position = Vector3(front - 0.01, y1 + 0.06, zc)
	l1.rotation.y = -PI / 2.0
	root.add_child(l1)
	var l2 := plain_label("ABLAGE", Color8(255, 236, 190), 36, 0.0012, 6)
	l2.position = Vector3(front - 0.012, 1.40, zc)
	l2.rotation.y = -PI / 2.0
	root.add_child(l2)
	out["label_top"] = l1
	var sprites := []
	var locks := []
	for row in KASTEN_ROWS:
		for col in KASTEN_COLS:
			var s := icon_sprite("unbekannt", 0.0056)
			s.position = kasten_pos(col, row) + Vector3(-0.03, 0, 0)
			s.rotation.y = -PI / 2.0
			s.visible = false
			root.add_child(s)
			sprites.append(s)
			if row < 2:
				var lk := icon_sprite("schloss", 0.0042)
				lk.position = kasten_pos(col, row) + Vector3(-0.03, 0, 0)
				lk.rotation.y = -PI / 2.0
				lk.modulate = Color(0.75, 0.7, 0.65)
				lk.visible = false
				root.add_child(lk)
				locks.append(lk)
	out["sprites"] = sprites
	out["locks"] = locks
	var cur := AAMesh.new()
	cur.frame(Vector3.ZERO, Vector2(0.235, 0.235), 0.012, 0.01, NEON_GREEN)
	var cursor := cur.instance(mat_neon(), root, "Kastenauswahl")
	cursor.rotation.y = -PI / 2.0
	out["cursor"] = cursor
	var held := icon_sprite("unbekannt", 0.0062)
	held.rotation.y = -PI / 2.0
	held.visible = false
	root.add_child(held)
	out["held"] = held
	return out


# --- Weitere Einrichtung --------------------------------------------------------------------------

static func build_props(root: Node3D) -> Dictionary:
	var out := {}
	out["left"] = build_machine(root, Vector3(-1.3, 0, 0.02), Color8(30, 80, 170), "GLOCKEN-GOLD", NEON_YELLOW)
	out["right"] = build_machine(root, Vector3(1.3, 0, 0.02), Color8(110, 40, 150), "KIRSCH-EXPRESS", NEON_PINK)
	var m := AAMesh.new()
	var n := AAMesh.new()
	# Greifautomat (hinten links)
	var gx := -2.55
	var gz := -0.95
	m.box_mm(Vector3(gx - 0.4, 0, gz - 0.35), Vector3(gx + 0.4, 0.9, gz + 0.35), Color8(240, 120, 40))
	m.box_mm(Vector3(gx - 0.4, 1.85, gz - 0.35), Vector3(gx + 0.4, 2.05, gz + 0.35), Color8(240, 120, 40))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			m.box(Vector3(gx + sx * 0.38, 1.37, gz + sz * 0.33), Vector3(0.03, 0.95, 0.03), CHROME)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 14:
		var col := Color.from_hsv(rng.randf(), 0.45, 1.0)
		m.sphere(Vector3(gx + rng.randf_range(-0.3, 0.3), 0.98 + rng.randf_range(0.0, 0.12), gz + rng.randf_range(-0.25, 0.25)),
			rng.randf_range(0.06, 0.09), 3, 6, col)
	m.box(Vector3(gx, 1.75, gz), Vector3(0.03, 0.18, 0.03), CHROME)
	m.box(Vector3(gx, 1.64, gz), Vector3(0.12, 0.04, 0.12), CHROME)
	n.box_mm(Vector3(gx - 0.36, 1.9, gz + 0.351), Vector3(gx + 0.36, 2.0, gz + 0.36), NEON_PINK)
	var gl := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(0.76, 0.95, 0.66)
	gl.mesh = gb
	gl.position = Vector3(gx, 1.375, gz)
	gl.material_override = mat_glass()
	root.add_child(gl)
	# Videospielautomat (hinten rechts)
	var vx := 2.55
	var vz := -0.95
	m.hexa([Vector3(vx - 0.32, 0, vz - 0.32), Vector3(vx + 0.32, 0, vz - 0.32), Vector3(vx + 0.32, 0, vz + 0.3),
		Vector3(vx - 0.32, 0, vz + 0.3), Vector3(vx - 0.32, 1.9, vz - 0.32), Vector3(vx + 0.32, 1.9, vz - 0.32),
		Vector3(vx + 0.32, 1.9, vz + 0.05), Vector3(vx - 0.32, 1.9, vz + 0.05)], Color8(30, 30, 40))
	m.box_mm(Vector3(vx - 0.3, 0.9, vz + 0.3), Vector3(vx + 0.3, 1.0, vz + 0.42), Color8(40, 40, 52))
	m.box(Vector3(vx - 0.1, 1.03, vz + 0.36), Vector3(0.025, 0.06, 0.025), BLACK)
	n.box(Vector3(vx - 0.1, 1.07, vz + 0.36), Vector3(0.04, 0.03, 0.04), Color8(255, 60, 60))
	n.box(Vector3(vx + 0.06, 1.01, vz + 0.36), Vector3(0.04, 0.02, 0.04), NEON_CYAN)
	n.box(Vector3(vx + 0.14, 1.01, vz + 0.33), Vector3(0.04, 0.02, 0.04), NEON_YELLOW)
	n.quad_out(Vector3(vx - 0.27, 1.12, vz + 0.27), Vector3(vx + 0.27, 1.12, vz + 0.27), Vector3(vx + 0.27, 1.6, vz + 0.12),
		Vector3(vx - 0.27, 1.6, vz + 0.12), Color8(40, 80, 200), Vector3(0, 0.3, 1))
	for i in 5:
		n.box(Vector3(vx - 0.16 + i * 0.08, 1.3 + (i % 2) * 0.08, vz + 0.215 - (i % 2) * 0.03), Vector3(0.05, 0.05, 0.005),
			[NEON_YELLOW, NEON_PINK, NEON_GREEN, NEON_CYAN, NEON_ORANGE][i])
	n.box_mm(Vector3(vx - 0.3, 1.72, vz + 0.051), Vector3(vx + 0.3, 1.86, vz + 0.06), NEON_CYAN)
	# Kaugummiautomat (rechts, links vom Setzkasten)
	var kx := 2.9
	var kz := -0.2
	m.cylinder(Vector3(kx, 0.45, kz), Vector3.UP, 0.05, 0.9, 8, Color8(200, 30, 40))
	m.box(Vector3(kx, 0.95, kz), Vector3(0.22, 0.12, 0.22), Color8(220, 34, 46))
	var globe := AAMesh.new()
	globe.sphere(Vector3(kx, 1.16, kz), 0.15, 5, 10, Color(1, 1, 1))
	var gm := MeshInstance3D.new()
	gm.mesh = globe.commit()
	gm.material_override = mat_glass()
	root.add_child(gm)
	for i in 18:
		var a := rng.randf() * TAU
		var r := rng.randf() * 0.1
		m.sphere(Vector3(kx + cos(a) * r, 1.08 + rng.randf() * 0.14, kz + sin(a) * r), 0.03, 2, 5,
			Color.from_hsv(rng.randf(), 0.6, 1.0))
	m.cylinder(Vector3(kx, 1.33, kz), Vector3.UP, 0.04, 0.05, 8, Color8(200, 30, 40))
	# Wechselgeldautomat (rechts, rechts vom Setzkasten)
	var wx := 2.98
	var wz := 2.35
	m.box_mm(Vector3(wx - 0.2, 0.0, wz - 0.3), Vector3(3.18, 1.7, wz + 0.3), Color8(60, 64, 76), Color(0, 0, 0, 0),
		Color(0, 0, 0, 0))
	m.box(Vector3(wx - 0.205, 1.2, wz), Vector3(0.01, 0.3, 0.4), Color8(30, 30, 36))
	m.box(Vector3(wx - 0.205, 0.5, wz), Vector3(0.01, 0.12, 0.3), CHROME)
	n.box(Vector3(wx - 0.21, 1.2, wz), Vector3(0.008, 0.18, 0.3), Color8(60, 220, 120))
	m.instance(mat_paint(), root, "Einrichtung")
	n.instance(mat_neon(), root, "Einrichtung-Neon")
	var wl := plain_label("WECHSELGELD", Color8(255, 236, 190), 32, 0.0012, 4)
	wl.position = Vector3(wx - 0.215, 1.5, wz)
	wl.rotation.y = -PI / 2.0
	root.add_child(wl)
	var cl := neon_label("GREIFER", NEON_PINK, 48, 0.0022, 10)
	cl.position = Vector3(gx, 1.95, gz + 0.37)
	root.add_child(cl)
	return out
