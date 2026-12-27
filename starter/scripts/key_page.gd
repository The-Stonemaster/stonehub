class_name KeyPage
extends VBoxContainer
## Eingabe des Update-Schlüssels: GitHub öffnen, Schlüssel kopieren, zurückkommen, speichern.
## Ein kopierter Schlüssel steht beim Zurückkommen schon im Feld.

signal answered(entered: String)  # leer = später

const STEPS := "1. „GitHub öffnen“ wählen und dort anmelden.\n" \
		+ "2. Bei „Repository access“ „Only select repositories“ und stonehub auswählen, am besten auch Pixelboard.\n" \
		+ "3. „Generate token“ drücken, den Schlüssel kopieren und hierher zurückkommen."

var key_url := ""
var field: LineEdit
var hint: Label
var save: Button
var _offered := ""  # zuletzt aus der Zwischenablage übernommen


func _ready() -> void:
	add_theme_constant_override("separation", 22)
	var steps := StonehubStyle.make_label(STEPS, 22, StonehubStyle.TEXT_DIM)
	steps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	steps.custom_minimum_size = Vector2(1000, 0)
	add_child(steps)

	field = LineEdit.new()
	field.secret = true
	field.placeholder_text = "Schlüssel hier einfügen"
	field.custom_minimum_size = Vector2(1000, 58)
	field.add_theme_font_size_override("font_size", 22)
	field.text_changed.connect(func(_t): _update())
	field.text_submitted.connect(func(_t): _submit())
	add_child(field)

	hint = StonehubStyle.make_label("", 20)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(1000, 56)
	add_child(hint)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	var open := _button("GitHub öffnen", func(): OS.shell_open(key_url))
	row.add_child(open)
	save = _button("Speichern", _submit)
	row.add_child(save)
	row.add_child(_button("Später", func(): answered.emit("")))
	_update()
	_take_clipboard()
	if field.text == "":
		open.grab_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready():
		_take_clipboard()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		answered.emit("")


func set_busy() -> void:
	save.disabled = true
	hint.text = "Prüfe…"


func show_error(text: String) -> void:
	_update()
	hint.text = text


func _take_clipboard() -> void:
	var text := DisplayServer.clipboard_get().strip_edges()
	if text == _offered or not text.begins_with("github_pat_"):
		return
	_offered = text
	field.text = text
	_update()
	hint.text = "Kopierter Schlüssel übernommen."
	save.grab_focus()


func _submit() -> void:
	if not save.disabled:
		answered.emit(field.text)


func _update() -> void:
	save.disabled = field.text.strip_edges() == ""
	hint.text = ""


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 58)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(action)
	return b
