class_name SFControls
extends RefCounted
## Verschieben mit Verzögerung und Wiederholung (DAS/ARR) für Steinfall, im festen Takt (90 Hz).
##
## Antippen verschiebt sofort um ein Feld. Wer die Richtung hält, löst nach DAS die automatische
## Wiederholung aus, danach ein Feld je ARR. Sind beide Richtungen gedrückt, gilt die zuletzt
## gedrückte; wird sie losgelassen, übernimmt die andere (sofort ein Feld, DAS beginnt neu).
## Die Verzögerung läuft auch, solange gerade kein Stein fällt (Guideline: „DAS aufladen“).

const DAS := 10.0 / 60.0   ## 167 ms – Verzögerung bis zur Wiederholung (10 Bilder bei 60 Hz)
const ARR := 2.0 / 60.0    ## 33 ms – Wiederholrate (2 Bilder bei 60 Hz)
const EPS := 0.0001

var _dir := 0
var _held := 0.0
var _auto := 0
var _prev_left := false
var _prev_right := false


## Ein Takt: Anzahl Felder (mit Vorzeichen), um die verschoben werden soll.
func update_shift(left: bool, right: bool, dt: float) -> int:
	var left_new := left and not _prev_left
	var right_new := right and not _prev_right
	_prev_left = left
	_prev_right = right
	if right_new and not left_new:
		return _begin(1)
	if left_new and not right_new:
		return _begin(-1)
	if left_new and right_new:
		return _begin(0)
	if _dir == 1 and not right:
		return _begin(-1 if left else 0)
	if _dir == -1 and not left:
		return _begin(1 if right else 0)
	if _dir == 0:
		return 0
	_held += dt
	if _held + EPS < DAS:
		return 0
	var total := int((_held - DAS + EPS) / ARR) + 1
	var n := total - _auto
	_auto = total
	return n * _dir


func reset() -> void:
	_dir = 0
	_held = 0.0
	_auto = 0


func charged() -> bool:
	return _dir != 0 and _held + EPS >= DAS


func _begin(d: int) -> int:
	_dir = d
	_held = 0.0
	_auto = 0
	return d
