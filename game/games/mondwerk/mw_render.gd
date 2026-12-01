class_name MWRender
extends Node2D
## Darstellung der Mondbasis – nur mit normalem Canvas-Zeichnen (draw_texture_rect_region), ohne
## MultiMesh und ohne eigene Shader. (v0.18.0 nutzte ein 2D-MultiMesh mit Shader und Atlas-Region je
## Instanz; auf dem Steam Deck blieben die Gebäude damit unsichtbar, im Software-OpenGL der Tests nicht.)
##
## Ebenen (von unten nach oben):
##   _base  (Tönung = Umgebungslicht): Karte (Sprite), Gebäude in Abschnitten von 12 × 12 Feldern,
##          Teile auf Bändern (je Bild, nur im Bild Sichtbares)
##   _glow  (additiv, nicht abgedunkelt): Leuchtschicht der Gebäude – nachts leuchten Lampen und Glut
##   Overlay: Leitungen, Rakete, Cursor, Bauvorschau, Drohne
## Je Abschnitt drei Knoten: ruhende Gebäude (nur bei Änderungen neu gezeichnet), animierte (Bänder,
## Bohrer, Elektrolyseure, Reaktoren – im Bild mit 8 Bildern/s) und Leuchten (im Bild reihum, damit
## sich die Rechenzeit gleichmäßig auf die Bilder verteilt).

const T := 16.0
const CHUNK := 12
const SHADE := Color(0.5, 0.55, 0.68)        ## Tönung im ewigen Schatten
const NIGHT := Color(0.30, 0.34, 0.48)
const DAY := Color(1.0, 1.0, 1.0)
const FPS_ANIM := 8.0

var world: MWWorld
var ambient := Color.WHITE
var view := Rect2()                    ## sichtbarer Bereich in Weltpixeln
var instances_b := 0                   ## gezeichnete Gebäude (letzter Neuaufbau, für Messungen)
var instances_i := 0                   ## gezeichnete Teile im letzten Bild
var anim_frame := 0
var anim_time := 0.0

# Overlay-Zustand (setzt die Spielszene)
var cursor := Vector2i(-1, -1)
var drone_pos := Vector2.ZERO          ## Weltpixel
var drone_t := 0.0
var ghost_type := ""
var ghost_rot := 0
var ghost_ok := true
var ghost_cells: Array[Vector2i] = []
var show_power := false
var demolish_mode := false
var show_cursor := true

var _base: Node2D
var _glow: Node2D
var _terrain: Sprite2D
var _chunks: Array[MWChunk] = []        ## ruhende Gebäude
var _anim_chunks: Array[MWChunk] = []   ## Bänder und animierte Maschinen
var _glow_chunks: Array[MWChunk] = []
var _frame := 0
var _items: MWItems
var _overlay: MWOverlay
var _built_ver := -1
var _cw := 0
var _ch := 0


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(w: MWWorld) -> void:
	world = w
	MWArt.ensure()
	for c in get_children():
		c.queue_free()
	_chunks.clear()
	_anim_chunks.clear()
	_glow_chunks.clear()
	_base = Node2D.new()
	_base.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_base)
	_terrain = Sprite2D.new()
	_terrain.centered = false
	_terrain.texture = ImageTexture.create_from_image(MWArt.terrain_image(w))
	_terrain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_base.add_child(_terrain)
	_cw = ceili(MWWorld.W / float(CHUNK))
	_ch = ceili(MWWorld.H / float(CHUNK))
	for cy in _ch:
		for cx in _cw:
			_chunks.append(_make_chunk(_base, cx, cy, false))
	for cy in _ch:
		for cx in _cw:
			_anim_chunks.append(_make_chunk(_base, cx, cy, false))
	_items = MWItems.new()
	_items.render = self
	_items.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_base.add_child(_items)
	_glow = Node2D.new()
	_glow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	add_child(_glow)
	for cy in _ch:
		for cx in _cw:
			_glow_chunks.append(_make_chunk(_glow, cx, cy, true))
	_overlay = MWOverlay.new()
	_overlay.render = self
	_overlay.z_index = 1
	add_child(_overlay)
	_built_ver = -1


func _make_chunk(parent: Node2D, cx: int, cy: int, glow: bool) -> MWChunk:
	var c := MWChunk.new()
	c.render = self
	c.glow = glow
	c.rect = Rect2(Vector2(cx, cy) * CHUNK * T, Vector2(CHUNK, CHUNK) * T).grow(T * 2.0)
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if glow:
		c.use_parent_material = true
	parent.add_child(c)
	return c


func set_ambient(sun: float) -> void:
	var k := clampf(sun / 0.6, 0.0, 1.0)
	ambient = NIGHT.lerp(DAY, k)
	if _base != null:
		_base.modulate = ambient


func refresh(cam_view: Rect2, delta := 0.0) -> void:
	view = cam_view
	if world.struct_version != _built_ver:
		_rebuild()
	anim_time += delta
	var f := int(anim_time * FPS_ANIM) % 4
	var tick := f != anim_frame
	anim_frame = f
	_frame += 1
	var vis := view.grow(T * 2.0)
	for i in _chunks.size():
		var a := _anim_chunks[i]
		if tick and a.animated and a.rect.intersects(vis):
			a.queue_redraw()
		var g := _glow_chunks[i]
		if g.lit and (i + _frame) % 6 == 0 and g.rect.intersects(vis):
			g.queue_redraw()
	_items.queue_redraw()
	_overlay.queue_redraw()


## Gebäude neu auf die Abschnitte verteilen (nur bei Änderungen)
func _rebuild() -> void:
	_built_ver = world.struct_version
	for i in _chunks.size():
		_chunks[i].belts.clear()
		_chunks[i].others.clear()
		_anim_chunks[i].belts.clear()
		_anim_chunks[i].others.clear()
		_glow_chunks[i].others.clear()
	var n := 0
	for b: MWBuilding in world.buildings.values():
		var idx := mini(b.y / CHUNK, _ch - 1) * _cw + mini(b.x / CHUNK, _cw - 1)
		if b.kind == MWDefs.K_BELT:
			_anim_chunks[idx].belts.append(b)
		else:
			if MWArt.animated(b.type):
				_anim_chunks[idx].others.append(b)
			else:
				_chunks[idx].others.append(b)
			if _has_glow(b):
				_glow_chunks[idx].others.append(b)
		n += 1
	instances_b = n
	for i in _chunks.size():
		var a := _anim_chunks[i]
		a.animated = not a.belts.is_empty() or not a.others.is_empty()
		_glow_chunks[i].lit = not _glow_chunks[i].others.is_empty()
		_chunks[i].prepare()
		a.prepare()
		_glow_chunks[i].prepare()
		_chunks[i].queue_redraw()
		a.queue_redraw()
		_glow_chunks[i].queue_redraw()


static func _has_glow(b: MWBuilding) -> bool:
	return b.kind == MWDefs.K_MACHINE or b.kind == MWDefs.K_DRILL or b.kind == MWDefs.K_BATTERY \
		or b.kind == MWDefs.K_POLE or b.kind == MWDefs.K_PAD or b.kind == MWDefs.K_CORE


func shade_of(b: MWBuilding) -> Color:
	var t := world.terrain_at(b.x, b.y)
	if t == MWDefs.T_SCHATTEN or t == MWDefs.T_EIS:
		return SHADE
	if t == MWDefs.T_HANG and b.size == 1 and Vector2(b.x + 0.5, b.y + 0.5).distance_to(MWGen.CRATER) < (MWGen.CRATER_FLOOR + MWGen.CRATER_RIM) * 0.5:
		return SHADE
	return Color.WHITE


static func _directional(b: MWBuilding) -> bool:
	return b.kind == MWDefs.K_BELT or b.kind == MWDefs.K_MACHINE or b.kind == MWDefs.K_DRILL or b.kind == MWDefs.K_SORTER


## Ausschnitt im Atlas für ein Gebäude (Animation: aktuelles Bild, sonst erstes)
func source_rect(b: MWBuilding) -> Rect2:
	var name := MWArt.building_region(b)
	var r := MWArt.region(name)
	if MWArt.animated(name):
		var fw := r.size.x / 4
		var f := 0
		if b.kind == MWDefs.K_BELT or (b.crafting and b.power_ok > 0.0):
			f = anim_frame
		return Rect2(r.position.x + f * fw, r.position.y, fw, r.size.y)
	return Rect2(r)


## Leuchtstärke 0..1 eines Gebäudes
static func glow_level(b: MWBuilding) -> float:
	match b.kind:
		MWDefs.K_MACHINE, MWDefs.K_DRILL:
			return (0.35 + 0.65 * b.power_ok) if b.crafting else 0.12
		MWDefs.K_BATTERY:
			return clampf(b.charge / float(MWDefs.B[b.type]["cap"]), 0.0, 1.0) * 0.9 + 0.05
		MWDefs.K_POLE:
			return 0.9 if b.net >= 0 else 0.15
		MWDefs.K_PAD:
			return 1.0 if b.pad_state == 1 else 0.5
		MWDefs.K_CORE:
			return 0.9
	return 0.0


## Zeichnet ein Gebäude in den Canvas ci (gedreht um seine Mitte)
func draw_building(ci: CanvasItem, b: MWBuilding, glow: bool) -> void:
	var s := b.size * T
	var c := b.center() * T
	var rot := b.rot if _directional(b) else 0
	var src := source_rect(b)
	var dst := Rect2(-s * 0.5, -s * 0.5, s, s)
	ci.draw_set_transform(c, rot * PI * 0.5, Vector2.ONE)
	if glow:
		var g := glow_level(b)
		if g > 0.01:
			ci.draw_texture_rect_region(MWArt.emissive, dst, src, Color(g, g, g, 1.0))
	else:
		ci.draw_texture_rect_region(MWArt.atlas, dst, src, shade_of(b))


## Lage eines Teils auf dem Band relativ zur Feldmitte (in Feldern)
static func _belt_point(b: MWBuilding, p: float) -> Vector2:
	var local: Vector2
	if b.curve == 0:
		local = Vector2(p - 0.5, 0.0)
	else:
		var th := PI - p * PI * 0.5
		local = Vector2(0.5 + cos(th) * 0.5, -0.5 + sin(th) * 0.5)
		if b.curve == -1:
			local.y = -local.y
	match b.rot:
		1:
			return Vector2(-local.y, local.x)
		2:
			return Vector2(-local.x, -local.y)
		3:
			return Vector2(local.y, -local.x)
	return local


## Abschnitte, die im Bild liegen (für die Teile auf Bändern)
func visible_chunks() -> Array[MWChunk]:
	var out: Array[MWChunk] = []
	var vis := view.grow(T * 2.0)
	for i in _chunks.size():
		if _chunks[i].rect.intersects(vis):
			out.append(_chunks[i])
			out.append(_anim_chunks[i])
	return out

