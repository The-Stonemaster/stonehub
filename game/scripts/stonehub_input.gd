class_name StonehubInput
extends RefCounted
## Gemeinsame Eingabe-Aktionen für Hauptmenü und Spiele.
##
## Menü (überall gleich): sh_up, sh_down, sh_left, sh_right, sh_accept, sh_back, sh_tab_prev, sh_tab_next
##   Steuerkreuz / linker Stick, A = Auswählen, B = Zurück, L1/R1 = Reiter wechseln
##   Tastatur: Pfeile/WASD, Enter/Leertaste, Esc, Q/E
## Die Aktionen werden zur Laufzeit angelegt, damit jede Szene auch einzeln startbar ist.


static func ensure_menu_actions() -> void:
	add("sh_up", [key(KEY_UP), key(KEY_W), joy_button(JOY_BUTTON_DPAD_UP), joy_axis(JOY_AXIS_LEFT_Y, -1.0)])
	add("sh_down", [key(KEY_DOWN), key(KEY_S), joy_button(JOY_BUTTON_DPAD_DOWN), joy_axis(JOY_AXIS_LEFT_Y, 1.0)])
	add("sh_left", [key(KEY_LEFT), key(KEY_A), joy_button(JOY_BUTTON_DPAD_LEFT), joy_axis(JOY_AXIS_LEFT_X, -1.0)])
	add("sh_right", [key(KEY_RIGHT), key(KEY_D), joy_button(JOY_BUTTON_DPAD_RIGHT), joy_axis(JOY_AXIS_LEFT_X, 1.0)])
	add("sh_tab_prev", [key(KEY_Q), joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	add("sh_tab_next", [key(KEY_E), joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	add("sh_accept", [key(KEY_ENTER), key(KEY_KP_ENTER), key(KEY_SPACE), joy_button(JOY_BUTTON_A)])
	add("sh_back", [key(KEY_ESCAPE), key(KEY_BACKSPACE), joy_button(JOY_BUTTON_B)])


## Legt eine Aktion an, falls es sie noch nicht gibt.
static func add(action: String, events: Array, deadzone: float = 0.5) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, deadzone)
	for e: InputEvent in events:
		InputMap.action_add_event(action, e)


static func key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


static func joy_button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = button
	return e


static func joy_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = axis
	e.axis_value = value
	return e
