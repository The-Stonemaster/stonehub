class_name GGTerrain
extends RefCounted
## Verformbares Gelände von Goldgestein (256 × 256 m). Gerechnet wird in der C++-Bibliothek GGSoil
## (native/goldgestein, Vorbild: Bagger Simulator) auf 2048 × 2048 Zellen zu 12,5 cm; hier liegen die Karte im
## Raster 0,5 m (GGMap füllt sie) und die Fragen, die das Spiel ans Gelände stellt.
##
## Je Stelle liegen übereinander:
##   Fels (bis base) · Goldkies (base … pay, Gehalt grade, zum Fels hin reicher) · Abraum (pay … nat0) · darauf lose
##   Erde mit eigener Farbe und eigenem Gold.
## Mengen und Gold bleiben erhalten; gewachsener Boden lockert sich beim Lösen auf (GGSoil: 1,18-fach).

const RES := 0.5
const N := 512
const NP := N + 1
const X0 := -128.0
const Z0 := -128.0
const FEST := 0.4                 ## Schnittfestigkeit des Goldkieses je Härte aus GGDefs.CLAIMS
const MAGIC := "GGT2"
const MAX_STATE := 80_000_000

## Sichtbare Art eines Punkts (Reibung für Räder, Farbe der Karte). Reihenfolge wie Kind in erde.hpp.
enum VK { GRAS, WALDBODEN, WEG, BANK, FELS, ABRAUM, KIES, ABRAUM_LOSE, KIES_LOSE, WASCH, SAND, SCHLAMM, BETON, FELS_HELL }
## Haftreibung und Rollwiderstand je sichtbarer Art
const MU := [0.62, 0.6, 0.72, 0.7, 0.75, 0.6, 0.62, 0.55, 0.55, 0.56, 0.5, 0.38, 0.8, 0.75]
const ROLL := [0.035, 0.035, 0.02, 0.022, 0.02, 0.04, 0.035, 0.07, 0.065, 0.06, 0.06, 0.09, 0.015, 0.02]

var soil := GGSoil.new()
var nat0 := PackedFloat32Array()
var base := PackedFloat32Array()
var pay := PackedFloat32Array()
var grade := PackedFloat32Array()
var claim := PackedByteArray()
var skind := PackedByteArray()
var water_y := -0.45
var water_rect := Rect2()         ## Teich: Bereich (x, z), in dem Wasser stehen kann


func setup_arrays() -> void:
	var count := NP * NP
	for arr in [nat0, base, pay, grade]:
		arr.resize(count)
		arr.fill(0.0)
	for arr in [claim, skind]:
		arr.resize(count)
		arr.fill(0)


## Nach dem Erzeugen (oder Ändern) der Karte: unberührtes Gelände aufbauen.
func finish_generation() -> void:
	soil.set_map(nat0, pay, base, grade, claim, skind)
	for c: Dictionary in GGDefs.CLAIMS:
		soil.set_strength(int(c["id"]), float(c["k"]) * FEST)
	var pf := GGMap.PLATFORM
	soil.set_stop(GGMap.STOP_X, pf.position.y, pf.end.y, GGMap.PLATFORM_Y)
	own([1])


## Diese Schürffelder gehören dir (nur dort darf gewachsener Boden gelöst werden).
func own(ids: Array) -> void:
	for c: Dictionary in GGDefs.CLAIMS:
		soil.set_owned(int(c["id"]), ids.has(int(c["id"])))


## Zurück zum unberührten Gelände (neues Spiel; vor dem Laden eines Spielstands).
func reset() -> void:
	soil.reset()
	own([1])


# --- Abfragen ------------------------------------------------------------------------------------------------

func index_at(x: float, z: float) -> int:
	var i := int(roundf((x - X0) / RES))
	var j := int(roundf((z - Z0) / RES))
	if i < 1 or j < 1 or i > N - 1 or j > N - 1:
		return -1
	return j * NP + i


func height_at(x: float, z: float) -> float:
	return soil.height(x, z)


func normal_at(x: float, z: float) -> Vector3:
	return soil.normal(x, z)


func surface_kind_at(x: float, z: float) -> int:
	return soil.kind_at(x, z)


func water_depth(x: float, z: float) -> float:
	if not water_rect.has_point(Vector2(x, z)):
		return 0.0
	return maxf(0.0, water_y - soil.height(x, z))


# --- Material -------------------------------------------------------------------------------------------------

func deposit_at(x: float, z: float, vol: float, gold: float, kind: int) -> void:
	soil.deposit(clampf(x, X0 + 2.0, -X0 - 2.0), clampf(z, Z0 + 2.0, -Z0 - 2.0), vol, gold, kind)


## Summe der losen Masse (m³) und ihres Golds (g) im Rechteck (Weltkoordinaten).
func loose_sum(r: Rect2) -> Vector2:
	return soil.loose_in(r.position.x, r.position.y, r.end.x, r.end.y)


## Gold, das noch im gewachsenen Goldkies steckt (g), im Rechteck.
func native_gold(r: Rect2) -> float:
	return soil.native_gold(r.position.x, r.position.y, r.end.x, r.end.y)


## Volumen des gewachsenen Bodens, das seit dem Anfang fehlt (m³), im Rechteck.
func dug_sum(r: Rect2) -> float:
	return soil.dug_in(r.position.x, r.position.y, r.end.x, r.end.y)


## Erde ohne Maschinen zur Ruhe kommen lassen (Tests, nach dem Laden).
func settle(ticks := 400) -> void:
	for i in ticks:
		soil.tick(1.0 / 90.0)


# --- Spielstand ----------------------------------------------------------------------------------------------

## Veränderungen gegenüber der erzeugten Karte (komprimiert).
func to_bytes() -> PackedByteArray:
	var raw := soil.save_state()
	var out := MAGIC.to_ascii_buffer()
	out.append_array(PackedInt32Array([raw.size()]).to_byte_array())
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


## Gegenstück zu to_bytes(); false, wenn die Daten nicht passen (dann ist das Gelände unberührt).
func from_bytes(data: PackedByteArray) -> bool:
	if data.size() < 9 or data.slice(0, 4).get_string_from_ascii() != MAGIC:
		return false
	var size := data.decode_s32(4)
	if size < 8 or size > MAX_STATE:
		return false
	var raw := data.slice(8).decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() == size and soil.load_state(raw):
		return true
	soil.reset()
	return false
