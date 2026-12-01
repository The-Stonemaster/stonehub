class_name MWBuilding
extends RefCounted
## Ein Gebäude in Mondwerk (Band, Maschine, Mast …). Reine Daten, die Logik steckt in MWWorld.

var id := 0
var type := ""
var kind := 0
var x := 0                        ## linke obere Ecke
var y := 0
var size := 1
var rot := 0                      ## 0 Osten, 1 Süden, 2 Westen, 3 Norden (vorne = Ausgabe)

# Band: Teile von vorne nach hinten (pos 1.0 = vorderer Rand, 0.0 = hinterer Rand)
var items := PackedInt32Array()
var pos := PackedFloat32Array()
var curve := 0                    ## Darstellung: 0 gerade, 1 Kurve von links, -1 Kurve von rechts
var next_id := 0                  ## Gebäude vor dem Band (0 = nichts)

# Kreuzung, Verteiler, Sortierer: wartende Teile mit Restzeit
var pass_items := PackedInt32Array()   ## Teil je Eingangsseite (Kreuzung: je Achse 0/1; sonst Index 0)
var pass_from := PackedInt32Array()    ## Richtung, aus der es kam (Bewegungsrichtung)
var pass_t := PackedFloat32Array()
var filter := 0                   ## Sortierer: Rohstoff, der geradeaus geht
var rr := 0                       ## reihum (Verteiler, Ausgabeseiten)

# Maschinen und Bohrer
var inbuf := PackedInt32Array()   ## Vorrat je Rohstoff
var outq := PackedInt32Array()    ## fertige Teile in Ausgabereihenfolge
var crafting := false
var progress := 0.0
var drill_item := 0               ## Bohrer: was gefördert wird (0 = nichts)
var drill_time := 0.0             ## Bohrer: Sekunden je Teil
var produced := 0

# Strom
var net := -1
var charge := 0.0                 ## Akku: gespeicherte Energie in kJ
var sun_factor := 1.0             ## Solar: 0 im Schatten, sonst 1
var working := false              ## hat im letzten Takt Strom gebraucht
var power_ok := 1.0               ## Anteil der Leistung, der zuletzt ankam

# Startrampe
var fuel := 0
var pad_state := 0                ## 0 betanken, 1 Countdown, 2 Start, 3 neue Rakete
var pad_t := 0.0


func center() -> Vector2:
	return Vector2(x + size * 0.5, y + size * 0.5)


func contains(tx: int, ty: int) -> bool:
	return tx >= x and ty >= y and tx < x + size and ty < y + size


func front_dir() -> Vector2i:
	return MWDefs.DIRS[rot]
