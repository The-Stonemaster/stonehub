class_name MWChunk
extends Node2D
## Ein Abschnitt von 12 × 12 Feldern: zeichnet seine Gebäude (Grundbild) oder deren Leuchten.
## Was sich nicht ändert (Lage, Drehung, Atlas-Ausschnitt, Tönung), wird beim Neuverteilen einmal
## berechnet (prepare()); beim Zeichnen kommt nur noch das Animationsbild bzw. die Leuchtstärke dazu.

var render: MWRender
var glow := false
var rect := Rect2()
var belts: Array[MWBuilding] = []
var others: Array[MWBuilding] = []
var animated := false
var lit := false
static var draw_usec := 0               ## Messung: Rechenzeit aller Abschnitte seit dem Zurücksetzen

var _list: Array[MWBuilding] = []
var _xf: Array[Transform2D] = []
var _dst: Array[Rect2] = []
var _src: Array[Rect2] = []
var _fw: PackedFloat32Array = []        ## Breite eines Animationsbilds (0 = keine Animation)
var _tint: Array[Color] = []
var _always := PackedByteArray()        ## Bänder laufen immer, Maschinen nur beim Arbeiten


## Zeichendaten einmal berechnen (nach jeder Änderung an den Gebäuden)
func prepare() -> void:
	_list.clear()
	_xf.clear()
	_dst.clear()
	_src.clear()
	_fw = PackedFloat32Array()
	_tint.clear()
	_always = PackedByteArray()
	if not glow:
		_list.append_array(belts)
	_list.append_array(others)
	for b in _list:
		var s := b.size * MWRender.T
		var rot := b.rot if MWRender._directional(b) else 0
		_xf.append(Transform2D(rot * PI * 0.5, b.center() * MWRender.T))
		_dst.append(Rect2(-s * 0.5, -s * 0.5, s, s))
		var name := MWArt.building_region(b)
		var r := Rect2(MWArt.region(name))
		var fw := 0.0
		if MWArt.animated(name):
			fw = r.size.x / 4.0
			r.size.x = fw
		_src.append(r)
		_fw.append(fw)
		_tint.append(render.shade_of(b))
		_always.append(1 if b.kind == MWDefs.K_BELT else 0)


func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	var tex := MWArt.emissive if glow else MWArt.atlas
	var f := render.anim_frame
	for i in _list.size():
		var b := _list[i]
		var src := _src[i]
		var fw := _fw[i]
		if fw > 0.0 and (_always[i] == 1 or (b.crafting and b.power_ok > 0.0)):
			src.position.x += fw * f
		draw_set_transform_matrix(_xf[i])
		if glow:
			var g := MWRender.glow_level(b)
			if g > 0.01:
				draw_texture_rect_region(tex, _dst[i], src, Color(g, g, g, 1.0))
		else:
			draw_texture_rect_region(tex, _dst[i], src, _tint[i])
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_usec += Time.get_ticks_usec() - t0
