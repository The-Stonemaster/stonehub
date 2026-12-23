class_name KWRobot
extends RefCounted
## Ein Kehrroboter: Modell, Name, Eigenheit, Stufe, Module und Zustand (Akku, Verschleiß, Laune).
## Was er tut, entscheidet KWGame.step_robot().

enum Job { IDLE, GO, PICK, HOME, UNLOAD, WAIT, CHARGE, SERVICE, OFF, BROKEN }

const JOB_TEXT := ["Bereit", "Unterwegs", "Räumt auf", "Fährt heim", "Lädt ab", "Wartet: Lager voll", "Lädt", "Wartung", "Feierabend", "Panne!"]

var id := 0
var model := "murmel"
var title := "Pummel"
var trait_key := "frueh"
var level := 1
var xp := 0.0
var modules := {"motor": 0, "greifer": 0, "last": 0, "akku": 0}
var town := 0
var task := -1                  ## -1 = alles, sonst Rohstoff-Index
var takt := 1
var battery := 1.0
var health := 1.0
var mood := 0.8
var pos := Vector2(12, 7)
var prev := Vector2(12, 7)
var face := 1.0                 ## 1 = nach rechts, −1 = nach links
var job: Job = Job.IDLE
var load_by := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
var target := -1
var path: Array[Vector2i] = []
var path_i := 0
var timer := 0.0
var total := 0.0
var today := 0.0


func def() -> Dictionary:
	return KWDefs.MODELS[model]


func way() -> String:
	return str(def()["weg"])


func eff(m: int) -> float:
	return float(def()["kann"][KWDefs.MATS[m]])


func carried() -> float:
	return load_by[0] + load_by[1] + load_by[2] + load_by[3] + load_by[4]


func capacity() -> float:
	var c := float(def()["last"]) * (1.0 + 0.25 * float(modules["last"]))
	return roundf(c * (1.3 if trait_key == "packesel" else 1.0))


func xp_need() -> float:
	return 60.0 * pow(1.45, level - 1)


func cell() -> Vector2i:
	return Vector2i(roundi(pos.x), roundi(pos.y))


func price() -> int:
	return int(def()["preis"])


## Was der Roboter beim Verabschieden noch bringt
func resale() -> int:
	var v := price() * 0.4 * (0.5 + 0.5 * health)
	for k: String in KWDefs.MODULE_ORDER:
		for i in int(modules[k]):
			v += module_price(k, i) * 0.4
	return roundi(v / 5.0) * 5


static func module_price(k: String, at: int) -> int:
	return int(KWDefs.MODULES[k][2]) * (at + 1) * (at + 1)


func mood_factor() -> float:
	return 0.7 + 0.4 * mood


func active() -> bool:
	return job in [Job.GO, Job.PICK, Job.HOME]


func clear_path() -> void:
	path.clear()
	path_i = 0
