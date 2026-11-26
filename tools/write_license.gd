extends SceneTree
## Schreibt den Lizenztext der Godot Engine in die als Argument übergebene Datei.
## Aufruf: godot --headless --script tools/write_license.gd -- <ziel>

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Zielpfad fehlt")
		quit(1)
		return
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(Engine.get_license_text())
	f.close()
	quit(0)
