class_name AAInfo
extends Control
## Infotafel unten für Preistheke und Setzkasten: Bild, Name (in der Farbe der Seltenheit), Art,
## Beschreibung, Preis bzw. Verkaufswert, Hinweis und Tastenzeile.

const POS := Vector2(40, 600)
const SIZE := Vector2(1200, 182)

var _panel: Panel
var _name: Label
var _kind: Label
var _text: Label
var _price: Label
var _price_cap: Label
var _status: Label
var _hints: HBoxContainer
var _title: Label
var _icon_id := ""
var _icon_dim := false
var _icon_bg: Panel
var _icon: TextureRect


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = AAUi.panel(Color(0.03, 0.05, 0.06, 0.92), AAUi.LINE, 14)
	AAUi.place(self, _panel, POS, SIZE)
	_icon_bg = AAUi.panel(Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.14), 10)
	AAUi.place(self, _icon_bg, POS + Vector2(24, 40), Vector2(84, 84))
	_icon = TextureRect.new()
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_SCALE
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	AAUi.place(self, _icon, POS + Vector2(34, 50), Vector2(64, 64))
	_title = AAUi.label("", 16, AAUi.DIM)
	AAUi.place(self, _title, POS + Vector2(24, 10))
	_name = AAUi.label("", 30, AAUi.TEXT, 4)
	AAUi.place(self, _name, POS + Vector2(124, 30))
	_kind = AAUi.label("", 17, AAUi.DIM)
	AAUi.place(self, _kind, POS + Vector2(126, 70))
	_text = AAUi.label("", 21, AAUi.TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	AAUi.place(self, _text, POS + Vector2(126, 96), Vector2(760, 52))
	_price_cap = AAUi.label("", 15, AAUi.DIM)
	_price_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	AAUi.place(self, _price_cap, POS + Vector2(900, 26), Vector2(276, 20))
	_price = AAUi.label("", 32, AAUi.TICKET, 4)
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	AAUi.place(self, _price, POS + Vector2(880, 46), Vector2(296, 44))
	_status = AAUi.label("", 18, AAUi.DIM)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	AAUi.place(self, _status, POS + Vector2(880, 96), Vector2(296, 24))
	_hints = AAUi.hints([])
	AAUi.place(self, _hints, POS + Vector2(124, 142))


## Zeigt einen Glücksbringer (id leer → nur Text, z. B. leeres Fach).
func show_item(title: String, id: String, item_name: String, kind: String, text: String, price_cap: String,
		price: String, price_col: Color, status: String, status_col: Color, hints: Array, name_col := AAUi.TEXT,
		icon_dim := false) -> void:
	_title.text = title
	_icon_id = id
	_icon_dim = icon_dim
	_name.text = item_name
	_name.add_theme_color_override("font_color", name_col)
	_kind.text = kind
	_text.text = text
	_price_cap.text = price_cap
	_price.text = price
	_price.add_theme_color_override("font_color", price_col)
	_status.text = status
	_status.add_theme_color_override("font_color", status_col)
	AAUi.fill_hints(_hints, hints, 18)
	_icon.visible = id != ""
	if id != "":
		_icon.texture = AATex.icon_texture(id)
	_icon.modulate = Color(1, 1, 1, 0.4) if icon_dim else Color.WHITE


func status_text() -> String:
	return _status.text


func name_text() -> String:
	return _name.text
