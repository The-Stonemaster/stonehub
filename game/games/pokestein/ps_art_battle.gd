class_name PSArtBattle
extends RefCounted
## Kampfhintergründe (320 × 148) je Gegend, mit zwei Plattformen im DS-Stil; nachts dunkler und bläulich.
## Dazu kleine Bilder für den Kampf: Fangstein, Funken.

const W := 320
const H := 148
const ENEMY_PLAT := Vector2(232, 82)
const PLAYER_PLAT := Vector2(86, 134)

const BGS := {
	"wiese": {"sky": [Color8(132, 196, 248), Color8(214, 238, 255)], "far": Color8(126, 186, 110), "ground": Color8(150, 206, 112), "plat": Color8(120, 184, 90), "deco": "huegel"},
	"wald": {"sky": [Color8(120, 176, 210), Color8(190, 226, 236)], "far": Color8(56, 120, 70), "ground": Color8(104, 164, 86), "plat": Color8(84, 146, 70), "deco": "baeume"},
	"moor": {"sky": [Color8(150, 170, 176), Color8(214, 220, 206)], "far": Color8(110, 124, 88), "ground": Color8(138, 146, 92), "plat": Color8(110, 104, 70), "deco": "schilf"},
	"kueste": {"sky": [Color8(120, 190, 250), Color8(220, 240, 255)], "far": Color8(70, 140, 220), "ground": Color8(236, 218, 166), "plat": Color8(220, 196, 140), "deco": "meer"},
	"berg": {"sky": [Color8(136, 176, 230), Color8(220, 232, 246)], "far": Color8(140, 150, 160), "ground": Color8(146, 170, 116), "plat": Color8(150, 140, 120), "deco": "berge"},
	"schnee": {"sky": [Color8(170, 196, 230), Color8(236, 244, 255)], "far": Color8(206, 220, 240), "ground": Color8(234, 242, 252), "plat": Color8(200, 214, 236), "deco": "berge"},
	"vulkan": {"sky": [Color8(70, 30, 30), Color8(170, 76, 40)], "far": Color8(60, 44, 44), "ground": Color8(92, 78, 74), "plat": Color8(70, 58, 56), "deco": "vulkan"},
	"hoehle": {"sky": [Color8(30, 22, 20), Color8(70, 54, 42)], "far": Color8(60, 46, 36), "ground": Color8(126, 100, 76), "plat": Color8(100, 80, 62), "deco": "zapfen"},
	"kristall": {"sky": [Color8(24, 18, 40), Color8(66, 50, 100)], "far": Color8(50, 40, 80), "ground": Color8(96, 84, 136), "plat": Color8(80, 68, 120), "deco": "kristalle"},
	"eis": {"sky": [Color8(40, 70, 100), Color8(120, 170, 210)], "far": Color8(110, 160, 200), "ground": Color8(170, 214, 236), "plat": Color8(140, 190, 220), "deco": "zapfen"},
	"ruine": {"sky": [Color8(60, 46, 36), Color8(140, 112, 80)], "far": Color8(120, 96, 70), "ground": Color8(176, 150, 112), "plat": Color8(150, 124, 90), "deco": "ruine"},
	"wasser": {"sky": [Color8(120, 190, 250), Color8(220, 240, 255)], "far": Color8(70, 140, 220), "ground": Color8(80, 150, 226), "plat": Color8(60, 120, 200), "deco": "meer"},
}

static var _cache := {}


static func background(bg: String, night: bool) -> ImageTexture:
	var key := bg + (":n" if night else "")
	if _cache.has(key):
		return _cache[key]
	var d: Dictionary = BGS.get(bg, BGS["wiese"])
	var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	var sky: Array = d["sky"]
	var horizon := 70
	for y in H:
		for x in W:
			var c: Color
			if y < horizon:
				c = (sky[0] as Color).lerp(sky[1], float(y) / horizon)
			else:
				c = d["ground"]
				var t := float(y - horizon) / (H - horizon)
				c = c.darkened(0.12 * (1.0 - t))
				if PSArtTiles.hsh(x / 3, y / 2, 7) > 0.93:
					c = c.lightened(0.08)
			img.set_pixel(x, y, c)
	_deco(img, String(d["deco"]), d, horizon)
	_platform(img, ENEMY_PLAT, Vector2(52, 13), d["plat"])
	_platform(img, PLAYER_PLAT, Vector2(64, 15), d["plat"])
	if night:
		for y in H:
			for x in W:
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c.r * 0.5, c.g * 0.55, c.b * 0.8))
		for k in 40:
			var sx := int(PSArtTiles.hsh(k, 1, 3) * W)
			var sy := int(PSArtTiles.hsh(k, 2, 3) * (horizon - 10))
			if bg in ["wiese", "wald", "moor", "kueste", "berg", "schnee", "wasser"]:
				img.set_pixel(sx, sy, Color8(240, 240, 255))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _platform(img: Image, c: Vector2, r: Vector2, col: Color) -> void:
	for y in range(int(c.y - r.y - 1), int(c.y + r.y + 4)):
		for x in range(int(c.x - r.x - 1), int(c.x + r.x + 2)):
			if x < 0 or y < 0 or x >= W or y >= H:
				continue
			var u := (x + 0.5 - c.x) / r.x
			var v := (y + 0.5 - c.y) / r.y
			var d := u * u + v * v
			var v2 := (y + 0.5 - c.y - 3.0) / r.y
			if d <= 1.0:
				var cc := col
				if d > 0.78:
					cc = col.darkened(0.25)
				elif v < -0.3:
					cc = col.lightened(0.12)
				img.set_pixel(x, y, cc)
			elif u * u + v2 * v2 <= 1.0 and y > c.y:
				img.set_pixel(x, y, col.darkened(0.45))


static func _deco(img: Image, kind: String, d: Dictionary, horizon: int) -> void:
	var far: Color = d["far"]
	match kind:
		"huegel", "berge", "vulkan":
			for x in W:
				var hgt := 0.0
				if kind == "huegel":
					hgt = 14.0 + sin(x * 0.03) * 8.0 + sin(x * 0.071 + 1.0) * 5.0
				else:
					hgt = 26.0 + absf(sin(x * 0.021)) * 22.0 + sin(x * 0.09) * 4.0
					if kind == "vulkan":
						hgt = 20.0 + maxf(0.0, 36.0 - absf(x - 120.0) * 0.5) + sin(x * 0.07) * 3.0
				for y in range(horizon - int(hgt), horizon + 2):
					if y >= 0:
						var c := far
						if kind == "berge" and y < horizon - hgt + 6:
							c = Color8(240, 244, 250)
						if kind == "vulkan" and absf(x - 120.0) < 8.0 and y < horizon - hgt + 4:
							c = Color8(255, 140, 50)
						img.set_pixel(x, y, c)
		"baeume":
			for k in 22:
				var cx := k * 16 - 4 + int(PSArtTiles.hsh(k, 0, 5) * 8.0)
				var rr := 9 + int(PSArtTiles.hsh(k, 1, 5) * 6.0)
				for y in range(horizon - rr * 2 - 4, horizon + 2):
					for x in range(cx - rr, cx + rr):
						var u := float(x - cx) / rr
						var v := float(y - (horizon - rr)) / rr
						if x >= 0 and x < W and y >= 0 and u * u + v * v <= 1.0:
							img.set_pixel(x, y, far if v > -0.4 else far.lightened(0.1))
		"schilf":
			for x in range(0, W, 3):
				var hh := 8 + int(PSArtTiles.hsh(x, 3, 9) * 14.0)
				for y in range(horizon - hh, horizon + 2):
					img.set_pixel(x, y, far)
			for y in range(horizon - 8, horizon):
				for x in W:
					var c := img.get_pixel(x, y)
					img.set_pixel(x, y, c.lerp(Color8(230, 236, 224), 0.35))
		"meer":
			for y in range(horizon - 10, horizon + 6):
				for x in W:
					var c := far
					if (x + y * 7) % 23 == 0:
						c = far.lightened(0.3)
					img.set_pixel(x, y, c)
		"zapfen", "kristalle":
			for k in 20:
				var cx := int(PSArtTiles.hsh(k, 4, 1) * W)
				var ln := 10 + int(PSArtTiles.hsh(k, 5, 1) * 30.0)
				var col := far if kind == "zapfen" else Color8(150, 110, 220)
				for y in ln:
					var half := maxi(0, (ln - y) / 5)
					for x in range(cx - half, cx + half + 1):
						if x >= 0 and x < W:
							img.set_pixel(x, y, col)
			if kind == "kristalle":
				for k in 30:
					img.set_pixel(int(PSArtTiles.hsh(k, 6, 2) * W), int(PSArtTiles.hsh(k, 7, 2) * 60.0), Color8(230, 200, 255))
		"ruine":
			for k in 6:
				var bx := 10 + k * 54
				for y in range(horizon - 46, horizon + 2):
					for x in range(bx, bx + 22):
						var c := far
						if (y % 8 == 0) or ((x - bx + (y / 8) * 6) % 12 == 0):
							c = far.darkened(0.2)
						img.set_pixel(x, y, c)
				for t in 5:
					img.set_pixel(bx + 8 + t, horizon - 30 + t, Color8(180, 70, 40))
