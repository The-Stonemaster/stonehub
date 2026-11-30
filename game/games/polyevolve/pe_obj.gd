class_name PEObj
extends RefCounted
## Ein Objekt in der Arena: Panzer (auch Bosse, Dominatoren, Mutterschiffe), Kugel, Drohne, Falle,
## Minion oder Form. Alle Felder in einer Klasse – das spart Typumwandlungen in den heißen Schleifen.

enum K { TANK, BULLET, DRONE, TRAP, MINION, SHAPE }
## Rollen der Panzer
enum R { PLAYER, BOT, BOSS, DOMINATOR, MOTHERSHIP, CLOSER, MINION }
## Unterarten: Formen
enum S { SQUARE, TRIANGLE, PENTAGON, ALPHA, CRASHER_S, CRASHER_L }
## Unterarten: Kugeln
enum B { NORMAL, ROCKET, SKIMMER }
## Unterarten: Drohnen
enum D { DRONE, AUTO, NECRO, UNIT, AUTO_UNIT, CRASHER, SUMMON, PROTECTOR }

var id := 0
var kind := K.SHAPE
var sub := 0
var role := R.BOT
var team := 0                ## 0 = neutral (Formen, Bosse)
var alive := true
var owner: PEObj             ## Erzeuger eines Geschosses (Panzer)
var pos := Vector2.ZERO
var prev_pos := Vector2.ZERO
var vel := Vector2.ZERO
var angle := 0.0             ## Blickrichtung
var prev_angle := 0.0
var spin := 0.0              ## Eigendrehung je Sekunde (Formen, Spikes)
var radius := 10.0
var mass := 1.0
var hp := 1.0
var max_hp := 1.0
var dmg := 1.0               ## Schaden je Vorbild-Takt bei Berührung (×25 je Sekunde)
var life := -1.0             ## Restlebenszeit in s (-1 = unbegrenzt)
var age := 0.0
var color := Color.WHITE
var hit_t := 0.0             ## Aufblitzen nach Treffer
var calm_t := 0.0            ## Zeit seit dem letzten Schaden
var last_hit: PEObj          ## letzter Verursacher von Schaden (Panzer)
var xp_value := 0
var sleeping := false        ## ruhende Form (liegt im festen Raster)
var static_cell := -1
var sleep_idx := -1
var in_objs := true          ## steht in PEWorld.objs
var stamp := 0
var alpha := 1.0             ## Sichtbarkeit (Unsichtbarkeit)
var fade_in := 0.0           ## Erscheinen (0 → 1)
var invuln := false          ## nimmt keinen Schaden (Basisdrohnen, Arena-Schließer)
var shield := 0.0            ## Schutz nach dem Erscheinen (s)
var dying := 0.0             ## Ausblenden nach dem Tod (s)
var region := 0              ## Formen: 0 = Feld, 1 = Nest
var home := Vector2.ZERO     ## Basis / Ausgangspunkt (Bosse, Basisdrohnen, Mutterschiff)
var seek_t := 0.0            ## Drohnen/Türme: Zeit bis zur nächsten Zielsuche

# --- Geschosse --------------------------------------------------------------------------
var speed := 0.0
var friction := 0.0          ## Bremsen je Sekunde (Fallen)
var barrel := {}             ## Lauf, aus dem das Geschoss kam (Raketen, Skimmer)
var sub_t := 0.0             ## Zeitgeber für Nebenläufe (Raketen, Skimmer)
var drone_slot := 0

# --- Panzer -------------------------------------------------------------------------------
var name := ""
var cls := "tank"
var cdef := {}               ## PETanks.info(cls)
var level := 1
var score := 0.0
var points := 0              ## freie Skillpunkte
var stats := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
var reload := PackedFloat32Array()      ## je Lauf: Zeit bis zum nächsten Schuss
var turret_angle := PackedFloat32Array()
var turret_reload := PackedFloat32Array()
var move := Vector2.ZERO     ## Eingabe Bewegung (Länge ≤ 1)
var aim := Vector2.RIGHT     ## Eingabe Zielrichtung (Einheitsvektor)
var cursor := Vector2.ZERO   ## Zielpunkt in der Welt (Drohnen, Autotürme)
var firing := false
var was_firing := false
var special := false
var auto_fire := false
var auto_spin := false
var drones := 0              ## lebende Drohnen/Minions
var kills := 0
var born := 0.0              ## Zeitpunkt des Erscheinens
var idle_t := 0.0            ## ohne Bewegung/Schuss (Unsichtbarkeit)
var respawn_t := 0.0
var upgrade_skip := false    ## Upgrade-Auswahl für dieses Level ausgeblendet
var zone := -1               ## Basis-Index (Basisdrohnen)

# --- Bot ----------------------------------------------------------------------------------
var skill := 0.5
var aggro := 0.5             ## Angriffslust (0 = farmt lieber, 1 = jagt jeden)
var think_t := 0.0
var target: PEObj
var goal := Vector2.ZERO
var mode_goal := Vector2.ZERO
var strafe := 1.0
var style := ""
var arch := "bullet"          ## Spielweise der aktuellen Klasse (PEBot.archetype)
var path: Array[String] = []
var build: PackedInt32Array = PackedInt32Array()
var stuck_t := 0.0
var route: PackedVector2Array = PackedVector2Array()
var route_i := 0
var route_t := 0.0
var route_goal := Vector2.ZERO
var flee := false
var dodge := Vector2.ZERO
var duty := 0                ## Modusaufgabe: 0 frei, 1 Angriff auf Ziele, 2 Verteidigung
var aim_err := 0.0
var wander_t := 0.0


func is_tank() -> bool:
	return kind == K.TANK


## Interpolierte Darstellungsposition
func draw_pos(f: float) -> Vector2:
	return prev_pos.lerp(pos, f)


func draw_angle(f: float) -> float:
	return lerp_angle(prev_angle, angle, f)
