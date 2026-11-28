class_name TRGround
extends Node3D
## Untergrund-Schnittstelle für die Fahrzeugphysik: Art der Oberfläche, Schlammfelder, Wasser.
## TRWorld (die Karte) überschreibt die Abfragen; Tests können eigene, einfache Untergründe bauen.

enum Surf { GRASS, ROAD, DIRT, ROCK, RIVERBED, MUD }

const SURF_NAMES := ["Gras", "Feldweg", "Erde", "Fels", "Bachbett", "Schlamm"]
## Haftreibung (Spitze) und Gleitreibung (durchdrehendes / rutschendes Rad) je Oberfläche
const MU_PEAK := [0.7, 0.85, 0.75, 0.8, 0.6, 0.5]
const MU_SLIDE := [0.54, 0.72, 0.6, 0.64, 0.48, 0.34]
## Rollwiderstandsbeiwert
const ROLL := [0.03, 0.015, 0.025, 0.02, 0.035, 0.05]

const LAYER_GROUND := 1    ## Gelände und Felsen: Räder und Aufbau stoßen dagegen
const LAYER_SOLID := 2     ## Bäume, Kartenrand: nur der Aufbau
const LAYER_VEHICLE := 4

## Schlammfelder (TRMudField); werden auch für die Darstellung aktualisiert
var mud_fields: Array[TRMudField] = []


func surface_at(_p: Vector3, _collider: Object) -> int:
	return Surf.GRASS


## Schlammfeld an dieser Stelle (oder null).
func mud_at(x: float, z: float) -> TRMudField:
	for m in mud_fields:
		if m.contains(x, z):
			return m
	return null


## Faktor auf die Reibung an dieser Stelle (Tests: z. B. Eis unter einem Rad).
func mu_scale_at(_p: Vector3) -> float:
	return 1.0


## Wassertiefe über dem Punkt p (0 = trocken).
func water_depth(_p: Vector3) -> float:
	return 0.0


func _process(_delta: float) -> void:
	for m in mud_fields:
		m.update_texture()
