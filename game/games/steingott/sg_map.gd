class_name SGMap
extends Node2D
## Gelände und Gebiete. Die ganze Karte ist ein Rechteck mit dem Shader sg_terrain.gdshader: Er liest je
## Feld Höhe, Feuchte und Geländeart und malt daraus Pixel für Pixel Küsten mit Brandung, Wellen und
## Glitzern, Wälder aus einzelnen Bäumen, Dünen, Fels mit Licht und Schatten, Schneegipfel und die Grenzen
## der Völker. Die drei Feldtexturen sind 1 Byte je Feld und kommen ohne Umrechnung aus den Feldern der
## Welt; eine Geländeänderung lädt sie neu hoch (je 256 KB). Die Gebiete liegen grob (2 × 2 Felder je
## Wert) in einer vierten Textur, die über mehrere Bilder verteilt neu aufgebaut wird.

const T := 8                       ## Weltpixel je Feld
const ROWS_PER_FRAME := 25         ## grobe Gebietszeilen je Bild
const SHADER := preload("res://games/steingott/sg_terrain.gdshader")

var world: SGWorld
var show_territory := true
var zoom := 1.0                    ## von der Spielszene gesetzt (Pixelgröße und Feinheit der Muster)
var anim := 0.0

var _mat: ShaderMaterial
var _h_tex: ImageTexture
var _m_tex: ImageTexture
var _t_tex: ImageTexture
var _terr_data := PackedByteArray()
var _terr_tex: ImageTexture
var _terr_ver := -1
var _terr_row := -1
var _white: ImageTexture          ## Zeichenfläche (die Feldtexturen selbst brauchen eigene Filter)


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat
	# offenes Meer jenseits des Kartenrandes (eigener Knoten ohne den Geländeshader, liegt dahinter)
	var bg := Node2D.new()
	bg.show_behind_parent = true
	bg.draw.connect(func(): bg.draw_rect(Rect2(-6000, -6000, SGDefs.W * T + 12000, SGDefs.H * T + 12000), Color(0.06, 0.15, 0.37)))
	add_child(bg)
	var wi := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	wi.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(wi)


static func _r8(data: PackedByteArray) -> Image:
	return Image.create_from_data(SGDefs.W, SGDefs.H, false, Image.FORMAT_R8, data)


func setup(w: SGWorld) -> void:
	world = w
	_h_tex = ImageTexture.create_from_image(_r8(w.heights))
	_m_tex = ImageTexture.create_from_image(_r8(w.moist))
	_t_tex = ImageTexture.create_from_image(_r8(w.terrain))
	_terr_data.resize(SGWorld.CW * SGWorld.CH * 4)
	_terr_data.fill(0)
	_terr_tex = ImageTexture.create_from_image(Image.create_from_data(SGWorld.CW, SGWorld.CH, false, Image.FORMAT_RGBA8, _terr_data))
	_terr_ver = -1
	_terr_row = -1
	world.dirty_rects.clear()
	_mat.set_shader_parameter("h_lin", _h_tex)
	_mat.set_shader_parameter("m_lin", _m_tex)
	_mat.set_shader_parameter("t_near", _t_tex)
	_mat.set_shader_parameter("terr", _terr_tex)
	_mat.set_shader_parameter("tiles", Vector2(SGDefs.W, SGDefs.H))
	_mat.set_shader_parameter("tpx", float(T))
	queue_redraw()


func _process(delta: float) -> void:
	if world == null:
		return
	anim += delta
	_mat.set_shader_parameter("anim_time", fmod(anim, 3600.0))
	# Pixelgröße: bei weitem Blick mehrere Weltpixel je Kartenpixel, feine Muster blenden aus
	_mat.set_shader_parameter("pix", maxf(1.0, roundf(1.0 / maxf(zoom, 0.05))))
	_mat.set_shader_parameter("detail", clampf((zoom - 0.45) / 0.55, 0.0, 1.0))
	_mat.set_shader_parameter("show_terr", 1.0 if show_territory else 0.0)
	# Geländeänderungen: die drei Feldtexturen neu hochladen (die Welt hat ihre Felder schon geändert)
	if not world.dirty_rects.is_empty():
		world.dirty_rects.clear()
		_h_tex.update(_r8(world.heights))
		_m_tex.update(_r8(world.moist))
		_t_tex.update(_r8(world.terrain))
	# Gebiete stückweise neu aufbauen
	if _terr_row < 0 and _terr_ver != world.territory_version:
		_terr_ver = world.territory_version
		_terr_row = 0
	if _terr_row >= 0:
		_build_territory_rows(_terr_row, mini(SGWorld.CH, _terr_row + ROWS_PER_FRAME))
		_terr_row += ROWS_PER_FRAME
		if _terr_row >= SGWorld.CH:
			_terr_row = -1
			_terr_tex.update(Image.create_from_data(SGWorld.CW, SGWorld.CH, false, Image.FORMAT_RGBA8, _terr_data))


## Grobe Zeilen cy0..cy1: Volksfarbe, Alpha 255 = besetzt (Rand und Tönung macht der Shader)
func _build_territory_rows(cy0: int, cy1: int) -> void:
	var own := world.owner
	var cw := SGWorld.CW
	var fc := world.factions.size()
	var cols := PackedByteArray()
	cols.resize(fc * 3)
	var alive := PackedByteArray()
	alive.resize(fc)
	for i in fc:
		var c: Color = world.factions[i].color
		cols[i * 3] = c.r8
		cols[i * 3 + 1] = c.g8
		cols[i * 3 + 2] = c.b8
		alive[i] = 1 if world.factions[i].alive else 0
	for cy in range(cy0, cy1):
		var row := cy * cw
		for cx in cw:
			var o: int = own[row + cx]
			var k := (row + cx) * 4
			if o == SGWorld.NONE or o >= fc or alive[o] == 0:
				_terr_data[k + 3] = 0
				continue
			_terr_data[k] = cols[o * 3]
			_terr_data[k + 1] = cols[o * 3 + 1]
			_terr_data[k + 2] = cols[o * 3 + 2]
			_terr_data[k + 3] = 255


func _draw() -> void:
	if world == null:
		return
	draw_texture_rect(_white, Rect2(0, 0, SGDefs.W * T, SGDefs.H * T), false)
