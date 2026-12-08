class_name PSArtMonsB
extends RefCounted
## Wesen, Teil 2: Wiesen, Wald und Moor. Alle schauen nach links, Füße auf Höhe 59–60 im 64er-Raster.


# === Vögel =========================================================================================

func _spaetzle(p: PSPaint) -> void:
	p.pal({"back": Color8(150, 104, 70), "belly": Color8(232, 214, 180), "wing": Color8(118, 80, 54),
		"cap": Color8(110, 100, 96), "beak": Color8(240, 190, 70), "leg": Color8(200, 140, 90), "mark": Color8(60, 50, 46)})
	p.cap(30, 52, 29, 59, 1.2, 1, "leg")
	p.cap(36, 52, 36, 59, 1.2, 1, "leg")
	p.ell(46, 46, 9, 3.5, "wing", 0.5)
	p.ell(34, 46, 12, 9, "back")
	p.ell(31, 49, 9, 6, "belly", 0, PSPaint.PAINT)
	p.ell(37, 43, 9, 5, "wing", 0.25)
	p.ell(36, 42, 6, 2, "back", 0.25, PSPaint.PAINT)
	p.circ(25, 36, 8, "back")
	p.ell(25, 31, 6, 3, "cap", 0, PSPaint.PAINT)
	p.ell(23, 40, 5, 3, "belly", 0, PSPaint.PAINT)
	p.tri(Vector2(18, 35), Vector2(18, 39), Vector2(12, 37.5), "beak")
	p.line(20, 41, 23, 42, Color8(60, 50, 46))
	p.eye(21, 35, 2.0)
	p.line(27, 59, 32, 59, Color8(170, 110, 70))
	p.line(34, 59, 38, 59, Color8(170, 110, 70))


func _turmfalk(p: PSPaint) -> void:
	p.pal({"back": Color8(196, 112, 64), "belly": Color8(242, 222, 186), "wing": Color8(170, 92, 52),
		"tip": Color8(70, 60, 64), "head": Color8(140, 150, 170), "beak": Color8(250, 200, 70), "leg": Color8(250, 200, 70)})
	p.cap(32, 50, 31, 59, 1.6, 1.2, "leg")
	p.cap(39, 50, 39, 59, 1.6, 1.2, "leg")
	p.poly(PackedVector2Array([Vector2(44, 40), Vector2(62, 50), Vector2(60, 54), Vector2(42, 48)]), "back")
	p.rect(55, 49, 6, 3, "tip", PSPaint.PAINT)
	p.ell(36, 40, 12, 13, "back")
	p.ell(33, 44, 8, 9, "belly", 0, PSPaint.PAINT)
	for k in 4:
		p.px(30 + k * 2, 41 + (k % 2) * 4, Color8(150, 90, 60))
	p.poly(PackedVector2Array([Vector2(36, 30), Vector2(58, 18), Vector2(62, 22), Vector2(50, 40), Vector2(38, 44)]), "wing")
	p.poly(PackedVector2Array([Vector2(52, 20), Vector2(58, 18), Vector2(62, 22), Vector2(57, 28)]), "tip", PSPaint.PAINT)
	p.circ(27, 26, 8, "head")
	p.ell(24, 30, 5, 3, "belly", 0, PSPaint.PAINT)
	p.tri(Vector2(20, 25), Vector2(20, 30), Vector2(14, 29), "beak")
	p.line(22, 29, 23, 33, Color8(60, 50, 50))
	p.eye(23, 25, 2.2, -0.6, Color8(30, 20, 20))
	p.line(29, 59, 34, 59, Color8(210, 160, 50))
	p.line(37, 59, 41, 59, Color8(210, 160, 50))


# === Murmeltiere ===================================================================================

func _murmli(p: PSPaint) -> void:
	p.pal({"fur": Color8(176, 132, 88), "belly": Color8(232, 206, 160), "dark": Color8(120, 86, 60),
		"nose": Color8(60, 40, 36), "tooth": Color8(250, 246, 230)})
	p.ell(44, 54, 6, 3.5, "dark", 0.3)
	p.ell(34, 46, 11, 13, "fur")
	p.ell(31, 50, 7, 8, "belly", 0, PSPaint.PAINT)
	p.cap(28, 54, 26, 59, 3.6, 3, "fur")
	p.cap(38, 55, 39, 59, 3.6, 3, "fur")
	p.circ(29, 30, 9, "fur")
	p.ell(25, 34, 5, 4, "belly")
	p.circ(21, 32, 1.8, "nose", PSPaint.SOFT)
	p.rect(23, 37, 2, 2, "tooth", PSPaint.NEW, 0.2)
	p.circ(33, 22, 2.6, "dark")
	p.cap(25, 42, 24, 46, 2.2, 1.8, "fur")
	p.cap(31, 42, 31, 46, 2.2, 1.8, "fur")
	p.eye(26, 28, 2.2)
	p.line(22, 59, 30, 59, Color8(100, 70, 50))


func _pfiffmurmel(p: PSPaint) -> void:
	p.pal({"fur": Color8(160, 116, 76), "belly": Color8(238, 214, 168), "dark": Color8(96, 70, 52),
		"nose": Color8(56, 38, 34), "tooth": Color8(250, 246, 230), "scarf": Color8(70, 150, 140)})
	p.ell(48, 54, 9, 4, "dark", 0.25)
	p.ell(35, 42, 14, 17, "fur")
	p.ell(32, 47, 9, 11, "belly", 0, PSPaint.PAINT)
	p.cap(28, 54, 25, 60, 4.5, 3.6, "fur")
	p.cap(41, 55, 42, 60, 4.5, 3.6, "fur")
	p.circ(29, 22, 10, "fur")
	p.ell(24, 26, 6, 5, "belly")
	p.circ(19, 24, 2, "nose", PSPaint.SOFT)
	p.rect(21, 30, 3, 2.5, "tooth", PSPaint.NEW, 0.2)
	p.circ(35, 13, 3, "dark")
	p.circ(24, 13, 2.6, "dark")
	p.ell(31, 32, 9, 2, "scarf", 0.1)
	p.cap(24, 38, 20, 42, 2.6, 2.2, "fur")
	p.cap(33, 38, 34, 44, 2.6, 2.2, "fur")
	p.eye(25, 20, 2.4)
	p.line(21, 60, 31, 60, Color8(90, 64, 48))


# === Raupen und Käfer ==============================================================================

func _raupel(p: PSPaint) -> void:
	p.pal({"body": Color8(150, 196, 80), "ring": Color8(110, 160, 60), "dot": Color8(250, 220, 90),
		"head": Color8(170, 210, 96), "foot": Color8(96, 130, 50)})
	for k in 5:
		var x := 50.0 - k * 6.0
		var y := 54.0 - sin(k * 0.9) * 2.0
		p.cap(x, y + 3, x, y + 6, 1.4, 1.2, "foot")
		p.circ(x, y, 5.5 - k * 0.1, "body" if k % 2 == 0 else "ring", PSPaint.SOFT if k > 0 else PSPaint.NEW)
		p.circ(x - 1, y - 3, 1, "dot", PSPaint.PAINT)
	p.circ(20, 46, 8, "head")
	p.cap(17, 39, 14, 33, 1, 0.8, "foot")
	p.cap(23, 39, 25, 33, 1, 0.8, "foot")
	p.circ(14, 32, 1.5, "dot")
	p.circ(25, 32, 1.5, "dot")
	p.eye(17, 45, 2.0)
	p.line(14, 50, 18, 51, Color8(70, 100, 40))


func _mottlicht(p: PSPaint) -> void:
	p.pal({"wing": Color8(140, 120, 190), "wing2": Color8(200, 180, 240), "body": Color8(110, 92, 140),
		"fluff": Color8(236, 230, 250), "crys": Color8(140, 230, 250), "eye": Color8(255, 240, 150)})
	p.ell(44, 28, 16, 13, "wing", -0.5)
	p.ell(46, 26, 9, 7, "wing2", -0.5, PSPaint.PAINT)
	p.circ(48, 24, 3, "crys", PSPaint.PAINT)
	p.ell(42, 46, 11, 8, "wing", 0.5)
	p.circ(45, 47, 2.4, "crys", PSPaint.PAINT)
	p.ell(32, 42, 6, 12, "body", 0.4)
	p.circ(28, 32, 7, "fluff")
	p.circ(24, 28, 6, "body")
	p.cap(21, 22, 14, 14, 0.9, 0.7, "body")
	p.cap(25, 22, 24, 13, 0.9, 0.7, "body")
	p.ell(13, 13, 2.5, 2, "fluff")
	p.ell(24, 12, 2.5, 2, "fluff")
	p.cap(30, 52, 28, 59, 1, 0.8, "body")
	p.cap(35, 52, 36, 59, 1, 0.8, "body")
	p.eye(21, 28, 2.4, -0.5, Color8(60, 30, 90))


func _kaeferling(p: PSPaint) -> void:
	p.pal({"shell": Color8(70, 120, 170), "shell2": Color8(110, 170, 220), "body": Color8(40, 44, 60),
		"horn": Color8(60, 70, 90)})
	for k in 3:
		p.cap(28 + k * 7, 52, 25 + k * 7, 59, 1.4, 1.1, "body")
	p.ell(36, 46, 14, 10, "shell")
	p.line(36, 37, 38, 55, Color8(40, 70, 110))
	p.ell(32, 42, 6, 3, "shell2", -0.3, PSPaint.PAINT)
	p.circ(22, 48, 7, "body")
	p.cap(17, 45, 12, 38, 2, 1, "horn")
	p.eye(19, 47, 2.0, -0.5, Color8(30, 20, 20), Color8(250, 230, 120))
	for k in 3:
		p.cap(30 + k * 7, 53, 33 + k * 7, 59, 1.4, 1.1, "body", PSPaint.SOFT)


func _geweihkaefer(p: PSPaint) -> void:
	p.pal({"shell": Color8(120, 60, 40), "shell2": Color8(170, 96, 64), "body": Color8(50, 40, 40),
		"horn": Color8(90, 60, 46), "arm": Color8(70, 54, 50)})
	for k in 3:
		p.cap(30 + k * 8, 48, 26 + k * 8, 59, 2, 1.5, "body")
	p.ell(40, 38, 16, 13, "shell", -0.15)
	p.line(40, 26, 42, 50, Color8(80, 36, 24))
	p.ell(35, 33, 7, 4, "shell2", -0.3, PSPaint.PAINT)
	p.ell(23, 40, 9, 8, "body")
	p.cap(18, 34, 6, 24, 2.6, 1.6, "horn")
	p.cap(10, 27, 12, 20, 1.6, 1.0, "horn", PSPaint.JOIN)
	p.cap(18, 44, 6, 48, 2.4, 1.6, "horn")
	p.cap(8, 48, 6, 42, 1.6, 1.0, "horn", PSPaint.JOIN)
	p.cap(24, 46, 16, 54, 2.6, 2.2, "arm")
	p.circ(15, 55, 3, "arm", PSPaint.JOIN)
	p.eye(20, 38, 2.2, -0.5, Color8(30, 10, 10), Color8(250, 200, 100))
	for k in 3:
		p.cap(33 + k * 8, 49, 36 + k * 8, 59, 2, 1.5, "body", PSPaint.SOFT)


# === Hörnchen ======================================================================================

func _funkhoernchen(p: PSPaint) -> void:
	p.pal({"fur": Color8(116, 132, 170), "belly": Color8(226, 230, 240), "tail": Color8(84, 96, 140),
		"spark": Color8(255, 226, 90), "nose": Color8(50, 40, 50)})
	p.ell(48, 34, 10, 16, "tail", 0.35)
	p.ell(50, 28, 6, 9, "belly", 0.35, PSPaint.PAINT)
	p.line(46, 22, 50, 27, Color8(255, 226, 90))
	p.line(50, 27, 47, 31, Color8(255, 226, 90))
	p.line(47, 31, 52, 37, Color8(255, 226, 90))
	p.ell(34, 48, 10, 9, "fur")
	p.ell(31, 51, 6, 6, "belly", 0, PSPaint.PAINT)
	p.cap(30, 54, 28, 59, 3, 2.6, "fur")
	p.cap(39, 55, 40, 59, 3, 2.6, "fur")
	p.circ(26, 37, 8, "fur")
	p.tri(Vector2(24, 31), Vector2(30, 30), Vector2(25, 22), "fur")
	p.tri(Vector2(29, 31), Vector2(34, 32), Vector2(33, 23), "fur")
	p.circ(25, 22, 1.4, "spark", PSPaint.SOFT)
	p.circ(33, 23, 1.4, "spark", PSPaint.SOFT)
	p.ell(22, 40, 4.5, 3.5, "belly")
	p.circ(18, 38, 1.5, "nose", PSPaint.SOFT)
	p.cap(26, 46, 23, 49, 2, 1.6, "fur")
	p.eye(23, 35, 2.2)
	p.line(25, 59, 31, 59, Color8(80, 90, 120))


func _blitzhoernchen(p: PSPaint) -> void:
	p.pal({"fur": Color8(96, 110, 160), "belly": Color8(226, 232, 244), "wing": Color8(72, 84, 130),
		"tail": Color8(70, 80, 126), "spark": Color8(255, 226, 90), "nose": Color8(40, 34, 50)})
	p.ell(50, 26, 10, 15, "tail", 0.5)
	p.ell(52, 21, 5, 8, "belly", 0.5, PSPaint.PAINT)
	p.line(47, 14, 52, 20, Color8(255, 226, 90))
	p.line(52, 20, 48, 25, Color8(255, 226, 90))
	p.line(48, 25, 55, 33, Color8(255, 226, 90))
	p.poly(PackedVector2Array([Vector2(28, 36), Vector2(56, 42), Vector2(50, 50), Vector2(30, 50)]), "wing")
	p.line(32, 47, 52, 45, Color8(255, 226, 90))
	p.ell(34, 45, 11, 11, "fur")
	p.ell(31, 48, 7, 7, "belly", 0, PSPaint.PAINT)
	p.cap(30, 52, 28, 59, 3.4, 2.8, "fur")
	p.cap(40, 53, 41, 59, 3.4, 2.8, "fur")
	p.circ(25, 31, 9, "fur")
	p.tri(Vector2(22, 24), Vector2(29, 23), Vector2(21, 12), "fur")
	p.tri(Vector2(28, 24), Vector2(34, 26), Vector2(35, 14), "fur")
	p.circ(21, 13, 1.6, "spark", PSPaint.SOFT)
	p.circ(35, 15, 1.6, "spark", PSPaint.SOFT)
	p.ell(20, 35, 5, 4, "belly")
	p.circ(15, 33, 1.6, "nose", PSPaint.SOFT)
	p.eye(21, 29, 2.4, -0.5, Color8(30, 30, 60))
	p.line(24, 34, 26, 30, Color8(255, 226, 90))
	p.line(25, 59, 31, 59, Color8(60, 70, 110))
	p.line(37, 59, 43, 59, Color8(60, 70, 110))


# === Frösche ========================================================================================

func _kaulquapp(p: PSPaint) -> void:
	p.pal({"body": Color8(80, 110, 150), "belly": Color8(190, 210, 230), "tail": Color8(110, 150, 200),
		"fin": Color8(160, 200, 240), "spot": Color8(50, 70, 110)})
	p.poly(PackedVector2Array([Vector2(36, 46), Vector2(58, 40), Vector2(60, 50), Vector2(38, 54)]), "tail", PSPaint.NEW, 0.9)
	p.poly(PackedVector2Array([Vector2(44, 44), Vector2(58, 36), Vector2(60, 40)]), "fin", PSPaint.SOFT, 0.9)
	p.ell(28, 49, 13, 11, "body")
	p.ell(26, 54, 9, 5, "belly", 0, PSPaint.PAINT)
	p.circ(33, 44, 2, "spot", PSPaint.PAINT)
	p.circ(37, 49, 1.5, "spot", PSPaint.PAINT)
	p.eye(21, 45, 3.0)
	p.line(16, 52, 21, 53, Color8(40, 60, 90))
	p.cap(28, 58, 24, 60, 2, 1.5, "body")


func _teichfrosch(p: PSPaint) -> void:
	p.pal({"skin": Color8(96, 170, 90), "belly": Color8(226, 230, 170), "spot": Color8(60, 120, 60),
		"leg": Color8(80, 150, 76), "mouth": Color8(50, 80, 50)})
	p.cap(44, 52, 52, 58, 5, 3.5, "leg")
	p.cap(52, 58, 44, 60, 3, 2, "leg", PSPaint.JOIN)
	p.ell(34, 46, 15, 11, "skin")
	p.ell(30, 51, 10, 6, "belly", 0, PSPaint.PAINT)
	p.circ(40, 42, 3, "spot", PSPaint.PAINT)
	p.circ(46, 48, 2, "spot", PSPaint.PAINT)
	p.circ(23, 34, 5, "skin")
	p.circ(33, 33, 5, "skin")
	p.cap(26, 54, 22, 60, 3, 2.4, "leg")
	p.cap(36, 55, 36, 60, 3, 2.4, "leg")
	p.line(19, 47, 27, 49, Color8(50, 80, 50))
	p.eye(22, 33, 2.8)
	p.eye(32, 32, 2.6)


func _moorkroete(p: PSPaint) -> void:
	p.pal({"skin": Color8(110, 96, 70), "belly": Color8(200, 186, 130), "wart": Color8(170, 90, 160),
		"leg": Color8(96, 82, 60), "gland": Color8(200, 120, 200)})
	p.cap(46, 48, 56, 56, 7, 4.5, "leg")
	p.cap(56, 56, 46, 60, 4, 3, "leg", PSPaint.JOIN)
	p.ell(36, 42, 20, 15, "skin")
	p.ell(32, 49, 14, 8, "belly", 0, PSPaint.PAINT)
	for k in 7:
		p.circ(28 + (k * 7) % 22, 32 + (k * 5) % 12, 1.8, "wart", PSPaint.PAINT)
	p.ell(40, 30, 6, 3, "gland", -0.2, PSPaint.PAINT)
	p.circ(20, 30, 6, "skin")
	p.circ(31, 27, 6, "skin")
	p.cap(26, 52, 20, 60, 4.5, 3.4, "leg")
	p.cap(38, 53, 38, 60, 4.5, 3.4, "leg")
	p.line(14, 42, 25, 45, Color8(60, 50, 40))
	p.eye(19, 29, 3.0, -0.5, Color8(30, 20, 20), Color8(240, 210, 90))
	p.eye(30, 26, 2.8, -0.5, Color8(30, 20, 20), Color8(240, 210, 90))


# === Pilze ==========================================================================================

func _pilzlein(p: PSPaint) -> void:
	p.pal({"cap": Color8(150, 110, 190), "dot": Color8(230, 220, 250), "stem": Color8(236, 226, 206),
		"foot": Color8(200, 186, 160)})
	p.cap(28, 54, 27, 59, 3, 2.6, "foot")
	p.cap(37, 54, 38, 59, 3, 2.6, "foot")
	p.ell(32, 47, 9, 10, "stem")
	p.ell(32, 33, 17, 10, "cap", 0, PSPaint.NEW, 0.8)
	p.circ(25, 29, 2.6, "dot", PSPaint.PAINT)
	p.circ(35, 26, 2.2, "dot", PSPaint.PAINT)
	p.circ(42, 33, 2.0, "dot", PSPaint.PAINT)
	p.eye(28, 46, 2.0)
	p.eye(35, 46, 2.0)
	p.line(30, 51, 33, 51, Color8(120, 90, 80))


func _fliegenpilz(p: PSPaint) -> void:
	p.pal({"cap": Color8(214, 50, 46), "dot": Color8(250, 248, 240), "stem": Color8(240, 232, 214),
		"ring": Color8(250, 246, 236), "arm": Color8(220, 206, 184), "spore": Color8(220, 160, 230)})
	p.cap(28, 52, 26, 60, 4, 3.4, "arm")
	p.cap(38, 52, 40, 60, 4, 3.4, "arm")
	p.ell(33, 44, 11, 13, "stem")
	p.ell(33, 40, 13, 3, "ring", 0, PSPaint.SOFT)
	p.cap(23, 44, 15, 50, 2.6, 2, "arm")
	p.cap(43, 44, 50, 48, 2.6, 2, "arm")
	p.ell(33, 24, 23, 13, "cap", 0, PSPaint.NEW, 0.75)
	for v in [Vector2(20, 22), Vector2(29, 16), Vector2(39, 18), Vector2(47, 25), Vector2(33, 27), Vector2(24, 30)]:
		p.circ(v.x, v.y, 2.6, "dot", PSPaint.PAINT)
	p.circ(54, 14, 1.5, "spore", PSPaint.SOFT)
	p.circ(12, 12, 1.2, "spore", PSPaint.SOFT)
	p.eye(29, 46, 2.4, -0.5, Color8(60, 20, 30))
	p.eye(37, 46, 2.4, -0.5, Color8(60, 20, 30))
	p.line(31, 52, 35, 52, Color8(120, 70, 70))


# === Moor ===========================================================================================

func _torfling(p: PSPaint) -> void:
	p.pal({"peat": Color8(110, 80, 56), "peat2": Color8(140, 104, 72), "moss": Color8(120, 160, 70),
		"grass": Color8(160, 190, 90), "foot": Color8(90, 66, 46)})
	p.cap(28, 52, 27, 59, 3.4, 3, "foot")
	p.cap(38, 52, 39, 59, 3.4, 3, "foot")
	p.ell(33, 44, 15, 13, "peat")
	p.ell(30, 49, 8, 5, "peat2", 0.2, PSPaint.PAINT)
	p.ell(34, 33, 13, 5, "moss")
	for k in 6:
		p.cap(24 + k * 4, 31, 22 + k * 4 + (k % 2) * 3, 22 + (k % 3) * 2, 1, 0.6, "grass")
	p.eye(27, 41, 2.3)
	p.eye(36, 41, 2.3)
	p.line(29, 48, 34, 48, Color8(70, 50, 36))


func _moorgeist(p: PSPaint) -> void:
	p.pal({"body": Color8(120, 150, 130), "body2": Color8(170, 200, 170), "moss": Color8(90, 130, 70),
		"glow": Color8(220, 255, 180), "dark": Color8(50, 60, 60)})
	p.poly(PackedVector2Array([Vector2(18, 30), Vector2(46, 30), Vector2(52, 56), Vector2(44, 50), Vector2(38, 58), Vector2(32, 50), Vector2(24, 58), Vector2(20, 50), Vector2(12, 54)]), "body", PSPaint.NEW, 0.9)
	p.circ(32, 26, 14, "body", PSPaint.JOIN)
	p.ell(28, 22, 7, 5, "body2", -0.3, PSPaint.PAINT)
	p.ell(32, 14, 12, 4, "moss")
	p.cap(22, 13, 18, 4, 1.2, 0.8, "moss")
	p.cap(38, 12, 42, 3, 1.2, 0.8, "moss")
	p.circ(18, 4, 2, "glow", PSPaint.SOFT)
	p.circ(42, 3, 2, "glow", PSPaint.SOFT)
	p.ell(26, 27, 3, 4, "dark")
	p.ell(37, 27, 3, 4, "dark")
	p.circ(26, 26, 1.2, "glow", PSPaint.SOFT)
	p.circ(37, 26, 1.2, "glow", PSPaint.SOFT)
	p.ell(31, 36, 4, 2, "dark")


# === Schlangen ======================================================================================

func _natterli(p: PSPaint) -> void:
	p.pal({"skin": Color8(120, 150, 80), "belly": Color8(230, 220, 150), "band": Color8(80, 100, 60),
		"tongue": Color8(220, 70, 80)})
	p.ell(42, 54, 14, 6, "skin")
	p.ell(42, 57, 11, 3, "belly", 0, PSPaint.PAINT)
	p.ell(36, 48, 11, 5, "skin", -0.2)
	for k in 4:
		p.ell(34 + k * 6, 52, 1.6, 4, "band", 0, PSPaint.PAINT)
	p.cap(28, 46, 24, 34, 5, 4.5, "skin")
	p.ell(21, 31, 8, 6, "skin", -0.2)
	p.ell(22, 35, 5, 2, "belly", -0.2, PSPaint.PAINT)
	p.line(13, 34, 9, 36, Color8(220, 70, 80))
	p.line(9, 36, 8, 35, Color8(220, 70, 80))
	p.eye(18, 30, 2.2, -0.5, Color8(30, 20, 10), Color8(250, 220, 90))


func _giftnatter(p: PSPaint) -> void:
	p.pal({"skin": Color8(120, 96, 140), "belly": Color8(220, 200, 210), "band": Color8(70, 50, 90),
		"zig": Color8(230, 200, 90), "tongue": Color8(220, 70, 80), "fang": Color8(250, 250, 240)})
	p.ell(42, 54, 18, 7, "skin")
	p.ell(42, 57, 14, 3, "belly", 0, PSPaint.PAINT)
	p.ell(38, 45, 13, 6, "skin", -0.3)
	p.line(30, 46, 46, 41, Color8(230, 200, 90))
	p.line(32, 53, 54, 53, Color8(230, 200, 90))
	p.cap(28, 42, 23, 26, 6, 5, "skin")
	p.ell(19, 22, 10, 7, "skin", -0.2)
	p.tri(Vector2(14, 16), Vector2(24, 15), Vector2(20, 10), "band")
	p.ell(19, 27, 6, 2.4, "belly", -0.2, PSPaint.PAINT)
	p.line(10, 26, 6, 29, Color8(220, 70, 80))
	p.px(14, 27, Color8(250, 250, 240))
	p.px(15, 28, Color8(250, 250, 240))
	p.eye(16, 20, 2.4, -0.5, Color8(40, 10, 10), Color8(250, 120, 70))


# === Irrlichter =====================================================================================

func _irrlicht(p: PSPaint) -> void:
	p.pal({"flame": Color8(120, 200, 250), "core": Color8(220, 250, 255), "lamp": Color8(110, 90, 80),
		"glass": Color8(250, 210, 120)})
	p.poly(PackedVector2Array([Vector2(20, 44), Vector2(44, 44), Vector2(40, 22), Vector2(34, 28), Vector2(32, 12), Vector2(26, 26), Vector2(22, 20)]), "flame", PSPaint.NEW, 0.9)
	p.ell(32, 38, 11, 9, "flame", 0, PSPaint.JOIN)
	p.ell(31, 38, 6, 5, "core", 0, PSPaint.PAINT)
	p.eye(28, 37, 2.0, -0.5, Color8(30, 40, 80))
	p.eye(35, 37, 2.0, -0.5, Color8(30, 40, 80))
	p.ell(32, 50, 3, 3, "flame", 0, PSPaint.SOFT)
	p.ell(36, 56, 2, 2, "flame", 0, PSPaint.SOFT)


func _irrfeuer(p: PSPaint) -> void:
	p.pal({"flame": Color8(90, 150, 250), "flame2": Color8(170, 120, 250), "core": Color8(230, 240, 255),
		"rock": Color8(80, 76, 96)})
	p.poly(PackedVector2Array([Vector2(14, 46), Vector2(50, 46), Vector2(48, 20), Vector2(42, 26), Vector2(40, 6), Vector2(32, 22), Vector2(26, 4), Vector2(22, 24), Vector2(16, 16)]), "flame2", PSPaint.NEW, 0.9)
	p.ell(32, 38, 15, 12, "flame", 0, PSPaint.JOIN)
	p.ell(31, 37, 8, 7, "core", 0, PSPaint.PAINT)
	p.ell(12, 40, 4, 6, "flame", -0.4)
	p.ell(52, 40, 4, 6, "flame", 0.4)
	p.eye(27, 35, 2.6, -0.5, Color8(40, 20, 90))
	p.eye(36, 35, 2.6, -0.5, Color8(40, 20, 90))
	p.line(29, 42, 34, 42, Color8(60, 40, 120))
	p.ell(32, 54, 5, 3, "rock")
	p.ell(32, 51, 3, 2, "flame", 0, PSPaint.SOFT)
