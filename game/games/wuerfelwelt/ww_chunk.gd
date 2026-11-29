class_name WWChunk
extends RefCounted
## Ein Chunk (16 × 16 × 128) mit Blöcken, Licht und Verwaltungszustand.
## Zellindex: (x << 11) | (z << 7) | y.

var key := Vector2i.ZERO
var blocks := PackedByteArray()
var sky := PackedByteArray()       ## Himmelslicht 0–15
var blk := PackedByteArray()       ## Blocklicht 0–15
var sky_h := PackedByteArray()     ## je Säule: erste Höhe ohne dämpfende Blöcke darüber
var max_top := 0                   ## höchster Block (für leere Abschnitte)
var lights := PackedInt32Array()   ## Zellen mit leuchtenden Blöcken
var ticking := {}                  ## Zellen mit zufälligen Updates (Feldfrüchte, Setzlinge, Acker, Ofen)
var block_entities := {}           ## Zelle → Daten (Truhen, Öfen)
var mobs := []                     ## Tiere, solange sie nicht aktiv sind (beim Laden/Entladen)
var extra := {}                    ## Unbekanntes aus neueren Versionen (bleibt beim Speichern erhalten)

var lit := false
var light_dirty := true
var light_serial := -1             ## Nummer des zuletzt übernommenen Licht-Jobs
var mesh_dirty := 0                ## Bit je Abschnitt
var section_serial := PackedInt32Array([-1, -1, -1, -1, -1, -1, -1, -1])
var sections: Array = [null, null, null, null, null, null, null, null]
var version := 0                   ## zählt Blockänderungen
var light_jobs := 0                ## laufende Licht-Jobs
var mesh_jobs := 0                 ## laufende Darstellungs-Jobs
var modified := true               ## seit dem letzten Speichern geändert (neue Chunks: noch nie gespeichert)


static func idx(lx: int, y: int, lz: int) -> int:
	return (lx << 11) | (lz << 7) | y


func get_block(lx: int, y: int, lz: int) -> int:
	return blocks[(lx << 11) | (lz << 7) | y]


## Abschnitte, die überhaupt Blöcke enthalten können
func section_mask() -> int:
	var m := 0
	for s in 8:
		if s * 16 <= max_top:
			m |= 1 << s
	return m


## Leuchtende und tickende Zellen aus den Blöcken bestimmen (nach Erzeugen/Laden, im Worker).
static func scan(blocks_arr: PackedByteArray) -> Array:
	var emit := WWBlocks.EMIT
	var lights_out := PackedInt32Array()
	var ticks := PackedInt32Array()
	var n := blocks_arr.size()
	for i in n:
		var b := blocks_arr[i]
		if b == 0:
			continue
		if emit[b] > 0:
			lights_out.append(i)
		if (b >= WWBlocks.WHEAT and b < WWBlocks.CARROT + 4) or WWBlocks.is_sapling(b) or WWBlocks.is_farmland(b):
			ticks.append(i)
	return [lights_out, ticks]
