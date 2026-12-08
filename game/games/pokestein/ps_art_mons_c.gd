class_name PSArtMonsC
extends RefCounted
## Wesen, Teil 3: Höhlen, Küste, Berge, Eis und Urzeit. Alle schauen nach links.


# === Steine =========================================================================================

func _menhirchen(p: PSPaint) -> void:
	p.pal({"stone": Color8(150, 146, 140), "stone2": Color8(186, 182, 172), "moss": Color8(110, 150, 70),
		"glyph": Color8(110, 200, 230), "foot": Color8(120, 116, 110)})
	p.cap(28, 54, 27, 59, 3, 2.6, "foot")
	p.cap(37, 54, 38, 59, 3, 2.6, "foot")
	p.poly(PackedVector2Array([Vector2(22, 56), Vector2(42, 56), Vector2(40, 28), Vector2(34, 18), Vector2(26, 22), Vector2(23, 34)]), "stone", PSPaint.NEW, 0.8)
	p.ell(29, 30, 4, 7, "stone2", 0.2, PSPaint.PAINT)
	p.ell(33, 22, 6, 3, "moss", 0, PSPaint.PAINT)
	p.line(30, 42, 34, 40, Color8(110, 200, 230))
	p.line(34, 40, 32, 47, Color8(110, 200, 230))
	p.cap(22, 40, 17, 44, 2.2, 1.8, "stone")
	p.cap(41, 40, 46, 44, 2.2, 1.8, "stone")
	p.eye(28, 34, 2.0)
	p.eye(35, 34, 2.0)


func _grossmenhir(p: PSPaint) -> void:
	p.pal({"stone": Color8(130, 126, 124), "stone2": Color8(170, 166, 160), "crys": Color8(140, 120, 220),
		"crys2": Color8(200, 190, 250), "glyph": Color8(110, 210, 240), "foot": Color8(104, 100, 96)})
	p.cap(26, 52, 24, 60, 5, 4.4, "foot")
	p.cap(40, 52, 42, 60, 5, 4.4, "foot")
	p.poly(PackedVector2Array([Vector2(18, 56), Vector2(46, 56), Vector2(44, 18), Vector2(36, 6), Vector2(26, 10), Vector2(20, 26)]), "stone", PSPaint.NEW, 0.8)
	p.ell(27, 24, 5, 10, "stone2", 0.15, PSPaint.PAINT)
	p.tri(Vector2(40, 12), Vector2(50, 4), Vector2(46, 18), "crys")
	p.tri(Vector2(16, 30), Vector2(8, 22), Vector2(20, 22), "crys")
	p.tri(Vector2(44, 38), Vector2(56, 34), Vector2(46, 46), "crys")
	p.line(27, 38, 33, 34, Color8(110, 210, 240))
	p.line(33, 34, 31, 44, Color8(110, 210, 240))
	p.line(31, 44, 37, 46, Color8(110, 210, 240))
	p.cap(20, 36, 12, 44, 4, 3, "stone")
	p.cap(44, 30, 52, 26, 3.4, 2.6, "stone", PSPaint.SOFT)
	p.eye(27, 26, 2.4, -0.5, Color8(20, 40, 70), Color8(200, 240, 250))
	p.eye(36, 26, 2.4, -0.5, Color8(20, 40, 70), Color8(200, 240, 250))


# === Maulwürfe ======================================================================================

func _buddel(p: PSPaint) -> void:
	p.pal({"fur": Color8(90, 80, 96), "fur2": Color8(124, 112, 130), "nose": Color8(240, 150, 160),
		"claw": Color8(240, 200, 170), "dirt": Color8(150, 110, 70)})
	p.ell(36, 56, 16, 4, "dirt")
	p.ell(34, 46, 14, 11, "fur")
	p.ell(36, 42, 8, 4, "fur2", 0.2, PSPaint.PAINT)
	p.ell(22, 47, 6, 5, "fur")
	p.ell(15, 48, 4, 3, "nose")
	p.cap(26, 53, 20, 57, 3, 2.6, "claw")
	p.cap(40, 53, 44, 57, 3, 2.6, "claw")
	p.line(18, 57, 21, 58, Color8(200, 160, 130))
	p.line(24, 43, 27, 43, Color8(30, 26, 30))


func _schaufelmull(p: PSPaint) -> void:
	p.pal({"fur": Color8(78, 68, 86), "fur2": Color8(110, 100, 120), "nose": Color8(240, 140, 150),
		"claw": Color8(236, 196, 160), "helmet": Color8(210, 170, 70), "lamp": Color8(255, 240, 160)})
	p.ell(36, 42, 16, 16, "fur")
	p.ell(38, 36, 9, 6, "fur2", 0.2, PSPaint.PAINT)
	p.cap(30, 54, 28, 60, 4.5, 4, "fur")
	p.cap(42, 54, 44, 60, 4.5, 4, "fur")
	p.ell(22, 38, 8, 7, "fur")
	p.ell(13, 40, 5, 3.6, "nose")
	p.ell(26, 28, 9, 5, "helmet")
	p.circ(20, 28, 2.4, "lamp", PSPaint.SOFT)
	p.poly(PackedVector2Array([Vector2(24, 46), Vector2(12, 50), Vector2(10, 58), Vector2(22, 56)]), "claw")
	p.poly(PackedVector2Array([Vector2(46, 44), Vector2(56, 50), Vector2(56, 58), Vector2(46, 54)]), "claw")
	p.line(14, 52, 16, 57, Color8(190, 150, 120))
	p.line(24, 35, 28, 35, Color8(30, 26, 30))


# === Fledertiere ====================================================================================

func _flederling(p: PSPaint) -> void:
	p.pal({"wing": Color8(96, 80, 130), "body": Color8(130, 110, 160), "belly": Color8(180, 166, 200),
		"ear": Color8(200, 150, 190), "fang": Color8(250, 250, 240)})
	p.poly(PackedVector2Array([Vector2(28, 36), Vector2(6, 24), Vector2(4, 34), Vector2(10, 32), Vector2(10, 42), Vector2(18, 38), Vector2(22, 46)]), "wing", PSPaint.NEW, 0.7)
	p.poly(PackedVector2Array([Vector2(36, 36), Vector2(58, 24), Vector2(60, 34), Vector2(54, 32), Vector2(54, 42), Vector2(46, 38), Vector2(42, 46)]), "wing", PSPaint.NEW, 0.7)
	p.circ(32, 38, 10, "body")
	p.ell(32, 42, 6, 5, "belly", 0, PSPaint.PAINT)
	p.tri(Vector2(23, 32), Vector2(29, 29), Vector2(22, 20), "body")
	p.tri(Vector2(35, 29), Vector2(41, 32), Vector2(42, 20), "body")
	p.tri(Vector2(24, 29), Vector2(27, 28), Vector2(23, 23), "ear", PSPaint.PAINT)
	p.eye(28, 36, 2.0)
	p.eye(36, 36, 2.0)
	p.px(30, 42, Color8(250, 250, 240))
	p.px(34, 42, Color8(250, 250, 240))
	p.cap(29, 47, 28, 52, 1, 0.8, "body")
	p.cap(35, 47, 36, 52, 1, 0.8, "body")


func _nachtfluegler(p: PSPaint) -> void:
	p.pal({"wing": Color8(64, 56, 100), "wing2": Color8(120, 90, 170), "body": Color8(90, 80, 130),
		"belly": Color8(150, 140, 180), "glow": Color8(140, 240, 220), "fang": Color8(250, 250, 240)})
	p.poly(PackedVector2Array([Vector2(28, 30), Vector2(2, 10), Vector2(2, 26), Vector2(8, 24), Vector2(6, 38), Vector2(14, 34), Vector2(16, 46), Vector2(26, 42)]), "wing", PSPaint.NEW, 0.6)
	p.poly(PackedVector2Array([Vector2(36, 30), Vector2(62, 10), Vector2(62, 26), Vector2(56, 24), Vector2(58, 38), Vector2(50, 34), Vector2(48, 46), Vector2(38, 42)]), "wing", PSPaint.NEW, 0.6)
	p.line(6, 16, 14, 30, Color8(120, 90, 170))
	p.line(58, 16, 50, 30, Color8(120, 90, 170))
	p.ell(32, 36, 10, 13, "body")
	p.ell(32, 40, 6, 7, "belly", 0, PSPaint.PAINT)
	p.tri(Vector2(23, 26), Vector2(29, 24), Vector2(20, 10), "body")
	p.tri(Vector2(35, 24), Vector2(41, 26), Vector2(44, 10), "body")
	p.eye(28, 30, 2.4, -0.5, Color8(20, 60, 60), Color8(140, 240, 220))
	p.eye(36, 30, 2.4, -0.5, Color8(20, 60, 60), Color8(140, 240, 220))
	p.px(30, 37, Color8(250, 250, 240))
	p.px(34, 37, Color8(250, 250, 240))
	p.cap(28, 48, 27, 56, 1.4, 1, "body")
	p.cap(36, 48, 37, 56, 1.4, 1, "body")


func _gluehwurm(p: PSPaint) -> void:
	p.pal({"body": Color8(70, 70, 90), "shell": Color8(90, 110, 80), "glow": Color8(240, 250, 120),
		"glow2": Color8(255, 255, 220), "wing": Color8(200, 230, 240)})
	p.ell(46, 34, 10, 5, "wing", -0.6)
	p.ell(48, 50, 10, 8, "glow")
	p.ell(48, 49, 5, 4, "glow2", 0, PSPaint.PAINT)
	p.ell(34, 46, 10, 7, "shell")
	p.line(30, 40, 38, 52, Color8(60, 80, 56))
	p.circ(22, 46, 6, "body")
	p.cap(20, 41, 14, 32, 0.9, 0.7, "body")
	p.circ(14, 31, 1.6, "glow", PSPaint.SOFT)
	p.eye(19, 45, 2.0, -0.5, Color8(30, 30, 40), Color8(250, 250, 200))
	for k in 3:
		p.cap(28 + k * 6, 51, 26 + k * 6, 58, 1, 0.8, "body")


# === Kristallhirsche ================================================================================

func _quarzkitz(p: PSPaint) -> void:
	p.pal({"fur": Color8(206, 160, 110), "spot": Color8(250, 236, 210), "belly": Color8(240, 222, 196),
		"crys": Color8(170, 220, 250), "hoof": Color8(90, 70, 60)})
	p.cap(42, 46, 44, 59, 2, 1.6, "fur")
	p.cap(28, 46, 27, 59, 2, 1.6, "fur")
	p.ell(36, 40, 12, 8, "fur")
	p.ell(34, 44, 7, 4, "belly", 0, PSPaint.PAINT)
	for v in [Vector2(36, 36), Vector2(42, 38), Vector2(39, 42)]:
		p.circ(v.x, v.y, 1.3, "spot", PSPaint.PAINT)
	p.cap(46, 47, 47, 59, 2, 1.6, "fur")
	p.cap(31, 47, 31, 59, 2, 1.6, "fur")
	p.cap(26, 36, 22, 26, 4, 3.4, "fur")
	p.ell(19, 24, 7, 5, "fur", -0.2)
	p.ell(13, 26, 3, 2.4, "belly")
	p.tri(Vector2(20, 19), Vector2(24, 19), Vector2(23, 10), "crys")
	p.tri(Vector2(25, 21), Vector2(28, 19), Vector2(30, 12), "crys")
	p.ell(26, 20, 3, 2, "fur")
	p.eye(18, 23, 2.2)
	for x in [27, 31, 44, 47]:
		p.line(x - 1, 59, x + 1, 59, Color8(90, 70, 60))


func _quarzhirsch(p: PSPaint) -> void:
	p.pal({"fur": Color8(170, 120, 80), "fur2": Color8(206, 160, 116), "belly": Color8(236, 216, 188),
		"crys": Color8(160, 210, 250), "crys2": Color8(230, 246, 255), "hoof": Color8(80, 60, 50)})
	p.cap(48, 42, 50, 59, 2.8, 2.2, "fur")
	p.cap(30, 42, 28, 59, 2.8, 2.2, "fur")
	p.ell(40, 36, 16, 10, "fur")
	p.ell(37, 41, 10, 5, "belly", 0, PSPaint.PAINT)
	p.ell(42, 32, 9, 4, "fur2", 0, PSPaint.PAINT)
	p.cap(52, 43, 54, 59, 2.8, 2.2, "fur")
	p.cap(34, 43, 34, 59, 2.8, 2.2, "fur")
	p.cap(28, 32, 21, 20, 5, 4, "fur")
	p.ell(17, 18, 8, 6, "fur", -0.2)
	p.ell(10, 20, 3.6, 2.8, "belly")
	p.poly(PackedVector2Array([Vector2(18, 12), Vector2(14, 2), Vector2(18, 6), Vector2(20, 0), Vector2(22, 8), Vector2(22, 12)]), "crys", PSPaint.NEW, 0.4)
	p.poly(PackedVector2Array([Vector2(24, 13), Vector2(28, 2), Vector2(30, 8), Vector2(34, 4), Vector2(32, 12), Vector2(27, 15)]), "crys", PSPaint.NEW, 0.4)
	p.circ(20, 4, 1.2, "crys2", PSPaint.PAINT)
	p.circ(29, 5, 1.2, "crys2", PSPaint.PAINT)
	p.tri(Vector2(46, 26), Vector2(50, 20), Vector2(52, 28), "crys")
	p.eye(16, 17, 2.3)
	for x in [28, 34, 50, 54]:
		p.line(x - 2, 59, x + 1, 59, Color8(80, 60, 50))


# === Tropfsteine ====================================================================================

func _tropfling(p: PSPaint) -> void:
	p.pal({"rock": Color8(160, 140, 120), "rock2": Color8(196, 180, 160), "drop": Color8(110, 180, 240),
		"foot": Color8(130, 110, 96)})
	p.cap(27, 54, 26, 59, 2.6, 2.2, "foot")
	p.cap(37, 54, 38, 59, 2.6, 2.2, "foot")
	p.poly(PackedVector2Array([Vector2(20, 56), Vector2(44, 56), Vector2(40, 36), Vector2(32, 16), Vector2(24, 36)]), "rock", PSPaint.NEW, 0.85)
	p.ell(28, 40, 3, 8, "rock2", 0.2, PSPaint.PAINT)
	p.ell(32, 12, 3, 4, "drop")
	p.circ(32, 9, 1.4, "drop", PSPaint.JOIN)
	p.eye(28, 42, 2.0)
	p.eye(36, 42, 2.0)
	p.line(30, 48, 34, 48, Color8(100, 86, 70))


func _stalagmor(p: PSPaint) -> void:
	p.pal({"rock": Color8(140, 124, 110), "rock2": Color8(180, 166, 148), "water": Color8(90, 160, 230),
		"water2": Color8(170, 220, 250), "foot": Color8(110, 96, 84)})
	p.ell(32, 56, 22, 4, "water")
	p.cap(24, 50, 22, 58, 5, 4.5, "foot")
	p.cap(42, 50, 44, 58, 5, 4.5, "foot")
	p.poly(PackedVector2Array([Vector2(14, 54), Vector2(50, 54), Vector2(46, 30), Vector2(38, 4), Vector2(32, 18), Vector2(26, 8), Vector2(18, 30)]), "rock", PSPaint.NEW, 0.85)
	p.ell(26, 34, 4, 10, "rock2", 0.15, PSPaint.PAINT)
	p.tri(Vector2(46, 38), Vector2(58, 30), Vector2(52, 44), "rock")
	p.tri(Vector2(18, 38), Vector2(6, 32), Vector2(14, 46), "rock")
	p.ell(32, 48, 10, 3, "water2", 0, PSPaint.PAINT)
	p.eye(26, 32, 2.4)
	p.eye(37, 32, 2.4)
	p.line(28, 40, 35, 40, Color8(90, 76, 64))


func _grottenolm(p: PSPaint) -> void:
	p.pal({"skin": Color8(240, 200, 200), "skin2": Color8(250, 226, 220), "gill": Color8(230, 110, 140),
		"crys": Color8(160, 210, 250)})
	p.ell(52, 50, 10, 3, "skin", -0.2)
	p.ell(36, 50, 14, 6, "skin")
	p.ell(36, 47, 9, 2.4, "skin2", 0, PSPaint.PAINT)
	p.tri(Vector2(34, 44), Vector2(38, 36), Vector2(40, 44), "crys")
	p.tri(Vector2(42, 45), Vector2(46, 39), Vector2(47, 46), "crys")
	p.ell(20, 48, 8, 5, "skin")
	for k in 3:
		p.cap(25, 44 + k * 2, 30, 38 + k * 4, 1.2, 0.8, "gill")
	p.cap(26, 55, 23, 59, 1.6, 1.2, "skin")
	p.cap(44, 55, 46, 59, 1.6, 1.2, "skin")
	p.line(13, 50, 17, 51, Color8(160, 110, 110))
	p.px(17, 46, Color8(120, 80, 90))


func _glitzerspinne(p: PSPaint) -> void:
	p.pal({"body": Color8(60, 50, 80), "body2": Color8(90, 76, 120), "leg": Color8(70, 60, 90),
		"gem": Color8(240, 120, 220), "gem2": Color8(160, 240, 250), "eye": Color8(255, 80, 90)})
	var knees_back := [Vector2(44, 30), Vector2(52, 34), Vector2(58, 42), Vector2(60, 50)]
	var feet_back := [Vector2(50, 59), Vector2(56, 59), Vector2(61, 59), Vector2(63, 59)]
	for k in 4:
		p.cap(40, 44, knees_back[k].x, knees_back[k].y, 1.4, 1.1, "leg")
		p.cap(knees_back[k].x, knees_back[k].y, feet_back[k].x, feet_back[k].y, 1.1, 0.8, "leg", PSPaint.JOIN)
	p.ell(42, 42, 13, 11, "body")
	p.circ(40, 38, 3, "gem", PSPaint.PAINT)
	p.circ(46, 44, 2.4, "gem2", PSPaint.PAINT)
	p.circ(38, 46, 2, "gem2", PSPaint.PAINT)
	var knees := [Vector2(20, 34), Vector2(12, 38), Vector2(8, 46), Vector2(16, 50)]
	var feet := [Vector2(14, 59), Vector2(6, 59), Vector2(2, 59), Vector2(22, 59)]
	p.ell(26, 46, 8, 7, "body2")
	for k in 4:
		p.cap(26, 46, knees[k].x, knees[k].y, 1.4, 1.1, "leg", PSPaint.SOFT)
		p.cap(knees[k].x, knees[k].y, feet[k].x, feet[k].y, 1.1, 0.8, "leg", PSPaint.JOIN)
	p.circ(21, 44, 1.4, "eye", PSPaint.SOFT)
	p.circ(25, 43, 1.4, "eye", PSPaint.SOFT)
	p.circ(23, 47, 1.0, "eye", PSPaint.SOFT)


# === Steinböcke =====================================================================================

func _bockling(p: PSPaint) -> void:
	p.pal({"fur": Color8(190, 170, 140), "fur2": Color8(226, 212, 186), "horn": Color8(130, 110, 90),
		"hoof": Color8(70, 60, 56), "beard": Color8(150, 130, 110)})
	p.cap(42, 46, 43, 59, 2.4, 2, "fur")
	p.cap(28, 46, 27, 59, 2.4, 2, "fur")
	p.ell(36, 42, 12, 8, "fur")
	p.ell(34, 46, 7, 4, "fur2", 0, PSPaint.PAINT)
	p.cap(46, 47, 47, 59, 2.4, 2, "fur")
	p.cap(31, 47, 31, 59, 2.4, 2, "fur")
	p.ell(22, 34, 8, 7, "fur")
	p.ell(16, 36, 4, 3.4, "fur2")
	p.cap(24, 29, 30, 22, 2, 1.4, "horn")
	p.cap(30, 22, 33, 25, 1.4, 1, "horn", PSPaint.JOIN)
	p.cap(17, 40, 17, 44, 1.4, 0.8, "beard")
	p.eye(20, 33, 2.2)
	for x in [27, 31, 43, 47]:
		p.line(x - 1, 59, x + 1, 59, Color8(70, 60, 56))


func _steinbock(p: PSPaint) -> void:
	p.pal({"fur": Color8(150, 130, 110), "fur2": Color8(196, 180, 156), "horn": Color8(120, 110, 104),
		"rock": Color8(140, 140, 146), "beard": Color8(110, 96, 84), "hoof": Color8(60, 54, 50)})
	p.cap(46, 40, 48, 59, 3.6, 3, "fur")
	p.cap(28, 40, 26, 59, 3.6, 3, "fur")
	p.ell(38, 36, 16, 11, "fur")
	p.ell(36, 41, 10, 5, "fur2", 0, PSPaint.PAINT)
	p.ell(44, 30, 8, 4, "rock", 0.1, PSPaint.PAINT)
	p.cap(51, 41, 53, 59, 3.6, 3, "fur")
	p.cap(32, 41, 32, 59, 3.6, 3, "fur")
	p.ell(20, 26, 9, 8, "fur")
	p.ell(13, 28, 5, 4, "fur2")
	for k in 6:
		var a := lerpf(3.6, 6.2, k / 5.0)
		p.circ(30 + cos(a) * 10.0, 20 + sin(a) * 9.0, 3.2 - k * 0.2, "horn", PSPaint.JOIN if k > 0 else PSPaint.NEW)
	p.cap(14, 32, 14, 40, 2, 1, "beard")
	p.eye(18, 25, 2.4)
	for x in [26, 32, 48, 53]:
		p.line(x - 2, 59, x + 1, 59, Color8(60, 54, 50))


# === Möwen ==========================================================================================

func _moewi(p: PSPaint) -> void:
	p.pal({"feath": Color8(240, 244, 248), "wing": Color8(170, 186, 204), "tip": Color8(70, 80, 96),
		"beak": Color8(250, 200, 70), "leg": Color8(250, 170, 80), "dot": Color8(230, 80, 60)})
	p.cap(30, 52, 29, 59, 1.4, 1.1, "leg")
	p.cap(36, 52, 37, 59, 1.4, 1.1, "leg")
	p.ell(34, 45, 12, 9, "feath")
	p.ell(38, 42, 10, 5, "wing", 0.3)
	p.ell(44, 40, 4, 2.5, "tip", 0.3, PSPaint.PAINT)
	p.circ(25, 34, 8, "feath")
	p.tri(Vector2(18, 33), Vector2(18, 37), Vector2(10, 36), "beak")
	p.px(13, 36, Color8(230, 80, 60))
	p.eye(21, 32, 2.0)
	p.line(27, 59, 32, 59, Color8(220, 140, 60))
	p.line(34, 59, 39, 59, Color8(220, 140, 60))


func _sturmmoewe(p: PSPaint) -> void:
	p.pal({"feath": Color8(240, 244, 248), "wing": Color8(120, 140, 170), "tip": Color8(40, 50, 70),
		"beak": Color8(250, 200, 60), "leg": Color8(250, 170, 80), "water": Color8(120, 190, 240)})
	p.cap(32, 50, 31, 59, 1.6, 1.2, "leg")
	p.cap(38, 50, 39, 59, 1.6, 1.2, "leg")
	p.poly(PackedVector2Array([Vector2(36, 34), Vector2(62, 14), Vector2(60, 24), Vector2(50, 40), Vector2(40, 46)]), "wing")
	p.poly(PackedVector2Array([Vector2(54, 18), Vector2(62, 14), Vector2(60, 24)]), "tip", PSPaint.PAINT)
	p.ell(35, 42, 13, 9, "feath")
	p.poly(PackedVector2Array([Vector2(30, 36), Vector2(4, 22), Vector2(8, 30), Vector2(22, 44)]), "wing")
	p.poly(PackedVector2Array([Vector2(4, 22), Vector2(10, 26), Vector2(8, 30)]), "tip", PSPaint.PAINT)
	p.circ(25, 32, 8, "feath")
	p.tri(Vector2(18, 31), Vector2(18, 35), Vector2(9, 35), "beak")
	p.line(19, 30, 24, 29, Color8(40, 50, 70))
	p.eye(21, 31, 2.0, -0.5, Color8(30, 30, 40), Color8(250, 230, 120))
	p.ell(36, 58, 10, 1.5, "water")


# === Krabben ========================================================================================

func _knipser(p: PSPaint) -> void:
	p.pal({"shell": Color8(220, 100, 70), "shell2": Color8(250, 150, 110), "claw": Color8(230, 110, 80),
		"leg": Color8(190, 80, 60), "eye": Color8(250, 250, 240)})
	for k in 3:
		p.cap(28 + k * 5, 52, 22 + k * 5, 59, 1.4, 1, "leg")
		p.cap(36 + k * 5, 52, 42 + k * 5, 59, 1.4, 1, "leg")
	p.ell(34, 47, 14, 8, "shell")
	p.ell(31, 44, 7, 3, "shell2", 0, PSPaint.PAINT)
	p.cap(22, 46, 14, 38, 2, 1.6, "claw")
	p.ell(12, 34, 5, 4, "claw", 0.3)
	p.tri(Vector2(10, 30), Vector2(14, 30), Vector2(8, 26), "claw", PSPaint.JOIN)
	p.cap(46, 46, 52, 40, 2, 1.6, "claw")
	p.ell(54, 36, 4, 3, "claw", -0.3)
	p.cap(29, 40, 28, 34, 1, 0.8, "leg")
	p.cap(36, 40, 37, 34, 1, 0.8, "leg")
	p.eye(28, 33, 2.0)
	p.eye(37, 33, 2.0)


func _panzerkrabbe(p: PSPaint) -> void:
	p.pal({"shell": Color8(120, 110, 120), "shell2": Color8(170, 160, 170), "claw": Color8(200, 90, 70),
		"leg": Color8(150, 70, 60), "barn": Color8(220, 214, 196)})
	for k in 3:
		p.cap(26 + k * 6, 48, 18 + k * 6, 59, 2, 1.4, "leg")
		p.cap(38 + k * 6, 48, 46 + k * 6, 59, 2, 1.4, "leg")
	p.ell(36, 40, 19, 12, "shell")
	p.ell(32, 35, 9, 4, "shell2", 0, PSPaint.PAINT)
	for v in [Vector2(42, 32), Vector2(48, 38), Vector2(28, 40)]:
		p.circ(v.x, v.y, 2.2, "barn", PSPaint.PAINT)
	p.cap(20, 42, 10, 34, 3, 2.4, "claw")
	p.ell(8, 28, 8, 6, "claw", 0.4)
	p.tri(Vector2(2, 24), Vector2(8, 22), Vector2(2, 16), "claw", PSPaint.JOIN)
	p.cap(52, 42, 58, 34, 3, 2.4, "claw")
	p.ell(58, 28, 5, 5, "claw", -0.3)
	p.cap(30, 30, 29, 24, 1.2, 1, "leg")
	p.cap(38, 30, 39, 24, 1.2, 1, "leg")
	p.eye(29, 23, 2.2)
	p.eye(39, 23, 2.2)


# === Aale ===========================================================================================

func _zitterling(p: PSPaint) -> void:
	p.pal({"skin": Color8(70, 90, 150), "belly": Color8(240, 230, 140), "fin": Color8(120, 150, 220),
		"spark": Color8(255, 240, 120)})
	p.ell(46, 50, 12, 5, "skin", 0.3)
	p.poly(PackedVector2Array([Vector2(54, 48), Vector2(62, 42), Vector2(62, 56)]), "fin")
	p.ell(30, 46, 12, 7, "skin")
	p.ell(29, 50, 9, 3, "belly", 0, PSPaint.PAINT)
	p.tri(Vector2(28, 40), Vector2(38, 38), Vector2(34, 34), "fin")
	p.circ(36, 44, 1.6, "spark", PSPaint.PAINT)
	p.circ(44, 49, 1.4, "spark", PSPaint.PAINT)
	p.eye(23, 44, 2.4)
	p.line(17, 48, 21, 49, Color8(40, 50, 90))
	p.line(10, 38, 13, 40, Color8(255, 240, 120))
	p.line(11, 44, 14, 44, Color8(255, 240, 120))


func _zitteraal(p: PSPaint) -> void:
	p.pal({"skin": Color8(50, 64, 120), "belly": Color8(250, 230, 120), "fin": Color8(90, 120, 200),
		"spark": Color8(255, 244, 140)})
	for k in 6:
		var x := 52.0 - k * 6.0
		var y := 48.0 + sin(k * 1.1) * 6.0
		p.circ(x, y, 6.0 - k * 0.2 if k > 0 else 4.0, "skin", PSPaint.SOFT if k > 0 else PSPaint.NEW)
	p.ell(16, 32, 9, 8, "skin")
	p.ell(15, 37, 6, 3, "belly", 0, PSPaint.PAINT)
	p.cap(20, 38, 24, 46, 6, 5.6, "skin", PSPaint.SOFT)
	p.tri(Vector2(22, 28), Vector2(32, 26), Vector2(28, 20), "fin")
	for v in [Vector2(30, 50), Vector2(40, 46), Vector2(48, 52)]:
		p.circ(v.x, v.y, 1.6, "spark", PSPaint.PAINT)
	p.eye(12, 30, 2.6, -0.5, Color8(30, 30, 60), Color8(250, 250, 200))
	p.line(6, 35, 11, 36, Color8(30, 40, 80))
	p.line(4, 22, 7, 25, Color8(255, 244, 140))
	p.line(26, 18, 28, 14, Color8(255, 244, 140))


# === Schlacke und Lava ==============================================================================

func _schlackling(p: PSPaint) -> void:
	p.pal({"body": Color8(220, 120, 70), "shell": Color8(70, 64, 70), "shell2": Color8(110, 100, 104),
		"lava": Color8(255, 150, 50), "foot": Color8(200, 100, 60)})
	p.ell(32, 56, 18, 4, "foot")
	p.circ(40, 42, 12, "shell")
	p.ell(37, 38, 5, 4, "shell2", 0, PSPaint.PAINT)
	p.line(40, 32, 42, 42, Color8(255, 150, 50))
	p.line(42, 42, 48, 46, Color8(255, 150, 50))
	p.ell(22, 50, 9, 6, "body")
	p.cap(18, 46, 14, 38, 1.4, 1.1, "body")
	p.cap(22, 45, 22, 37, 1.4, 1.1, "body")
	p.circ(14, 37, 1.8, "lava", PSPaint.SOFT)
	p.circ(22, 36, 1.8, "lava", PSPaint.SOFT)
	p.eye(18, 49, 1.8)
	p.line(13, 53, 17, 53, Color8(140, 60, 40))


func _lavaschnecke(p: PSPaint) -> void:
	p.pal({"body": Color8(240, 120, 50), "body2": Color8(255, 180, 90), "shell": Color8(60, 54, 60),
		"shell2": Color8(96, 88, 92), "lava": Color8(255, 140, 40), "glow": Color8(255, 230, 120)})
	p.ell(34, 56, 26, 5, "body")
	p.circ(42, 36, 18, "shell")
	p.ell(37, 30, 7, 5, "shell2", 0, PSPaint.PAINT)
	for k in 3:
		var a := k * 2.2
		p.ell(42 + cos(a) * 9.0, 36 + sin(a) * 8.0, 3, 2, "lava", a, PSPaint.PAINT)
	p.circ(42, 36, 4, "glow", PSPaint.PAINT)
	p.tri(Vector2(42, 18), Vector2(48, 6), Vector2(50, 20), "shell")
	p.circ(48, 6, 2.4, "glow", PSPaint.SOFT)
	p.ell(16, 48, 10, 8, "body")
	p.ell(14, 52, 7, 3, "body2", 0, PSPaint.PAINT)
	p.cap(12, 42, 6, 30, 2, 1.4, "body")
	p.cap(18, 41, 18, 29, 2, 1.4, "body")
	p.circ(6, 29, 2.4, "glow", PSPaint.SOFT)
	p.circ(18, 28, 2.4, "glow", PSPaint.SOFT)
	p.eye(12, 46, 2.2, -0.5, Color8(80, 20, 10))


# === Eiszeit ========================================================================================

func _wollni(p: PSPaint) -> void:
	p.pal({"wool": Color8(170, 130, 96), "wool2": Color8(206, 170, 130), "horn": Color8(230, 224, 210),
		"skin": Color8(110, 90, 80), "frost": Color8(210, 236, 250)})
	p.cap(42, 48, 43, 59, 4, 3.6, "skin")
	p.cap(28, 48, 27, 59, 4, 3.6, "skin")
	p.ell(37, 44, 15, 11, "wool")
	p.ell(40, 38, 9, 4, "wool2", 0, PSPaint.PAINT)
	p.ell(42, 36, 6, 2, "frost", 0, PSPaint.PAINT)
	p.cap(46, 50, 47, 59, 4, 3.6, "skin")
	p.cap(32, 50, 32, 59, 4, 3.6, "skin")
	p.ell(21, 44, 9, 8, "wool")
	p.ell(14, 48, 5, 4, "skin")
	p.tri(Vector2(12, 44), Vector2(16, 44), Vector2(12, 36), "horn")
	p.eye(19, 43, 2.0)


func _wollnashorn(p: PSPaint) -> void:
	p.pal({"wool": Color8(140, 100, 70), "wool2": Color8(180, 140, 100), "horn": Color8(232, 226, 212),
		"skin": Color8(96, 80, 72), "rock": Color8(130, 126, 130), "frost": Color8(210, 236, 250)})
	p.cap(46, 44, 48, 60, 6, 5.4, "skin")
	p.cap(28, 44, 26, 60, 6, 5.4, "skin")
	p.ell(40, 38, 21, 15, "wool")
	p.ell(44, 30, 13, 6, "wool2", 0, PSPaint.PAINT)
	p.ell(48, 26, 8, 3, "frost", 0, PSPaint.PAINT)
	p.ell(36, 46, 9, 4, "rock", 0, PSPaint.PAINT)
	p.cap(52, 46, 54, 60, 6, 5.4, "skin")
	p.cap(34, 46, 33, 60, 6, 5.4, "skin")
	p.ell(17, 38, 12, 11, "wool")
	p.ell(8, 43, 7, 6, "skin")
	p.poly(PackedVector2Array([Vector2(4, 40), Vector2(12, 38), Vector2(2, 20)]), "horn", PSPaint.NEW, 0.5)
	p.tri(Vector2(14, 34), Vector2(19, 34), Vector2(16, 26), "horn")
	p.eye(16, 37, 2.4)
	for x in [26, 33, 48, 54]:
		p.line(x - 3, 60, x + 2, 60, Color8(70, 56, 50))


func _frostkauz(p: PSPaint) -> void:
	p.pal({"feath": Color8(236, 240, 248), "feath2": Color8(190, 206, 226), "spot": Color8(110, 130, 160),
		"beak": Color8(80, 80, 90), "claw": Color8(70, 70, 80), "ice": Color8(160, 220, 250)})
	p.cap(28, 54, 27, 59, 2, 1.6, "claw")
	p.cap(36, 54, 37, 59, 2, 1.6, "claw")
	p.ell(32, 42, 14, 15, "feath")
	p.ell(42, 42, 6, 12, "feath2", -0.1)
	p.ell(22, 42, 6, 12, "feath2", 0.1)
	for v in [Vector2(30, 44), Vector2(35, 48), Vector2(28, 51), Vector2(36, 40)]:
		p.px(v.x, v.y, Color8(110, 130, 160))
	p.circ(32, 24, 11, "feath")
	p.tri(Vector2(22, 16), Vector2(27, 14), Vector2(21, 8), "feath2")
	p.tri(Vector2(37, 14), Vector2(42, 16), Vector2(43, 8), "feath2")
	p.ell(27, 24, 5, 5, "feath2", 0, PSPaint.PAINT)
	p.ell(37, 24, 5, 5, "feath2", 0, PSPaint.PAINT)
	p.eye(27, 24, 2.8, -0.5, Color8(20, 40, 70), Color8(170, 230, 250))
	p.eye(37, 24, 2.8, -0.5, Color8(20, 40, 70), Color8(170, 230, 250))
	p.tri(Vector2(31, 27), Vector2(34, 27), Vector2(32.5, 31), "beak")


func _firnhase(p: PSPaint) -> void:
	p.pal({"fur": Color8(244, 246, 250), "fur2": Color8(206, 216, 232), "ear": Color8(230, 170, 180),
		"tip": Color8(60, 64, 80), "nose": Color8(220, 130, 140)})
	p.ell(48, 50, 4, 4, "fur")
	p.cap(40, 52, 46, 59, 5, 3, "fur")
	p.ell(36, 47, 12, 10, "fur")
	p.ell(34, 51, 7, 5, "fur2", 0, PSPaint.PAINT)
	p.cap(27, 52, 24, 59, 2.4, 2, "fur")
	p.circ(24, 36, 8, "fur")
	p.cap(26, 30, 32, 10, 3, 2.6, "fur")
	p.cap(27, 28, 31, 14, 1.4, 1, "ear", PSPaint.PAINT)
	p.cap(32, 10, 32, 8, 2.6, 2, "tip", PSPaint.JOIN)
	p.cap(22, 30, 20, 12, 3, 2.6, "fur")
	p.cap(20, 12, 20, 10, 2.6, 2, "tip", PSPaint.JOIN)
	p.circ(17, 38, 1.4, "nose", PSPaint.SOFT)
	p.eye(21, 35, 2.2, -0.5, Color8(40, 30, 60))
	p.line(22, 59, 27, 59, Color8(180, 190, 210))


func _gipfeladler(p: PSPaint) -> void:
	p.pal({"feath": Color8(110, 80, 56), "feath2": Color8(150, 112, 80), "head": Color8(240, 236, 226),
		"beak": Color8(250, 200, 60), "claw": Color8(250, 200, 60), "tip": Color8(50, 40, 36)})
	p.cap(32, 48, 30, 59, 2.4, 2, "claw")
	p.cap(40, 48, 41, 59, 2.4, 2, "claw")
	p.poly(PackedVector2Array([Vector2(36, 28), Vector2(64, 6), Vector2(62, 22), Vector2(56, 20), Vector2(56, 32), Vector2(48, 30), Vector2(46, 44)]), "feath")
	p.line(50, 18, 60, 10, Color8(150, 112, 80))
	p.poly(PackedVector2Array([Vector2(28, 30), Vector2(2, 8), Vector2(4, 24), Vector2(10, 22), Vector2(10, 34), Vector2(18, 32), Vector2(22, 44)]), "feath")
	p.ell(36, 38, 12, 13, "feath")
	p.ell(33, 42, 7, 8, "feath2", 0, PSPaint.PAINT)
	p.poly(PackedVector2Array([Vector2(30, 48), Vector2(44, 48), Vector2(40, 58), Vector2(36, 54), Vector2(32, 58)]), "tip")
	p.circ(26, 22, 9, "head")
	p.tri(Vector2(19, 20), Vector2(19, 26), Vector2(11, 25), "beak")
	p.px(12, 26, Color8(200, 140, 40))
	p.line(21, 18, 27, 18, Color8(90, 80, 70))
	p.eye(22, 20, 2.2, -0.5, Color8(40, 20, 10), Color8(250, 210, 90))


# === Urzeit =========================================================================================

func _flint(p: PSPaint) -> void:
	p.pal({"scale": Color8(120, 110, 100), "scale2": Color8(160, 150, 136), "flint": Color8(70, 66, 74),
		"edge": Color8(200, 200, 210), "belly": Color8(210, 196, 170)})
	p.cap(48, 52, 58, 50, 4, 1.5, "scale")
	p.cap(40, 52, 41, 59, 3, 2.6, "scale")
	p.ell(36, 46, 11, 9, "scale")
	p.ell(34, 50, 7, 4, "belly", 0, PSPaint.PAINT)
	for k in 3:
		p.tri(Vector2(32 + k * 6, 38), Vector2(37 + k * 6, 38), Vector2(35 + k * 6, 31), "flint")
	p.cap(29, 53, 28, 59, 3, 2.6, "scale")
	p.ell(22, 40, 9, 7, "scale")
	p.ell(16, 43, 6, 4, "scale2")
	p.tri(Vector2(18, 34), Vector2(24, 33), Vector2(20, 27), "flint")
	p.line(10, 45, 16, 46, Color8(60, 50, 50))
	p.eye(20, 39, 2.2, -0.5, Color8(40, 20, 10), Color8(250, 220, 120))


func _flintechse(p: PSPaint) -> void:
	p.pal({"scale": Color8(110, 100, 94), "scale2": Color8(150, 140, 126), "flint": Color8(60, 56, 66),
		"edge": Color8(210, 210, 220), "belly": Color8(206, 190, 160), "claw": Color8(240, 236, 220)})
	p.cap(46, 48, 62, 52, 6, 1.5, "scale")
	p.cap(44, 46, 46, 59, 4.4, 3.6, "scale")
	p.ell(36, 40, 14, 11, "scale")
	p.ell(33, 45, 9, 5, "belly", 0, PSPaint.PAINT)
	for k in 4:
		p.tri(Vector2(28 + k * 6, 31), Vector2(34 + k * 6, 31), Vector2(31 + k * 6, 20 + (k % 2) * 3), "flint")
		p.line(31 + k * 6, 22 + (k % 2) * 3, 32 + k * 6, 29, Color8(210, 210, 220))
	p.cap(30, 48, 28, 59, 4.4, 3.6, "scale")
	p.cap(24, 42, 18, 48, 2.6, 2, "scale")
	p.ell(18, 30, 10, 8, "scale")
	p.ell(10, 33, 7, 4.5, "scale2")
	p.tri(Vector2(14, 24), Vector2(22, 22), Vector2(18, 14), "flint")
	p.line(4, 35, 12, 36, Color8(50, 40, 40))
	p.px(8, 35, Color8(240, 236, 220))
	p.eye(16, 28, 2.4, -0.5, Color8(40, 20, 10), Color8(250, 210, 100))


func _flintdrache(p: PSPaint) -> void:
	p.pal({"scale": Color8(96, 80, 80), "scale2": Color8(140, 116, 104), "flint": Color8(50, 46, 56),
		"wing": Color8(150, 60, 50), "wing2": Color8(210, 110, 70), "belly": Color8(220, 190, 140),
		"fire": Color8(255, 170, 60), "claw": Color8(240, 236, 220)})
	p.poly(PackedVector2Array([Vector2(38, 24), Vector2(62, 4), Vector2(60, 16), Vector2(64, 22), Vector2(56, 26), Vector2(58, 34), Vector2(44, 34)]), "wing")
	p.line(42, 26, 60, 8, Color8(210, 110, 70))
	p.line(46, 30, 62, 22, Color8(210, 110, 70))
	p.cap(48, 46, 62, 56, 6, 2, "scale")
	p.circ(62, 56, 2.6, "fire", PSPaint.SOFT)
	p.cap(46, 44, 48, 60, 5.4, 4.6, "scale")
	p.ell(37, 38, 15, 13, "scale")
	p.ell(33, 44, 9, 7, "belly", 0, PSPaint.PAINT)
	for k in 3:
		p.tri(Vector2(34 + k * 6, 27), Vector2(40 + k * 6, 27), Vector2(38 + k * 6, 17), "flint")
	p.cap(30, 46, 28, 60, 5.4, 4.6, "scale")
	p.cap(24, 40, 16, 46, 3, 2.4, "scale")
	p.cap(26, 30, 20, 22, 6, 5, "scale")
	p.ell(14, 18, 10, 7, "scale")
	p.ell(6, 21, 7, 4, "scale2")
	p.tri(Vector2(12, 12), Vector2(20, 11), Vector2(18, 2), "flint")
	p.tri(Vector2(18, 12), Vector2(24, 14), Vector2(26, 6), "flint")
	p.line(0, 23, 8, 24, Color8(50, 40, 40))
	p.circ(2, 24, 1.4, "fire", PSPaint.SOFT)
	p.eye(12, 16, 2.6, -0.5, Color8(60, 10, 10), Color8(255, 200, 90))
	for x in [28, 48]:
		p.line(x - 3, 60, x + 2, 60, Color8(240, 236, 220))


func _hoehlenbaer(p: PSPaint) -> void:
	p.pal({"fur": Color8(110, 80, 60), "fur2": Color8(150, 112, 84), "muzzle": Color8(196, 160, 120),
		"claw": Color8(236, 230, 210), "nose": Color8(40, 30, 30), "mark": Color8(200, 180, 120)})
	p.cap(46, 42, 48, 60, 7, 6, "fur")
	p.ell(40, 38, 18, 16, "fur")
	p.ell(44, 30, 10, 6, "fur2", 0.2, PSPaint.PAINT)
	p.line(36, 30, 40, 38, Color8(200, 180, 120))
	p.line(40, 38, 36, 44, Color8(200, 180, 120))
	p.cap(28, 44, 26, 60, 7, 6, "fur")
	p.cap(22, 36, 12, 46, 5, 4, "fur")
	p.ell(20, 24, 12, 11, "fur")
	p.circ(14, 15, 4, "fur")
	p.circ(26, 13, 4, "fur")
	p.ell(12, 28, 7, 5, "muzzle")
	p.circ(7, 26, 2, "nose", PSPaint.SOFT)
	p.eye(16, 22, 2.4, -0.5, Color8(40, 20, 10))
	for x in [10, 13, 24, 27]:
		p.px(x, 48 if x < 20 else 60, Color8(236, 230, 210))


func _saebelzahn(p: PSPaint) -> void:
	p.pal({"fur": Color8(200, 150, 90), "fur2": Color8(236, 200, 140), "stripe": Color8(120, 80, 50),
		"fang": Color8(250, 246, 230), "nose": Color8(60, 40, 40), "belly": Color8(244, 226, 190)})
	p.cap(48, 40, 60, 30, 3, 2, "fur")
	p.cap(46, 42, 48, 59, 4.4, 3.6, "fur")
	p.ell(38, 38, 15, 10, "fur")
	p.ell(36, 43, 9, 4, "belly", 0, PSPaint.PAINT)
	for k in 4:
		p.ell(34 + k * 5, 32, 1.2, 5, "stripe", 0.2, PSPaint.PAINT)
	p.cap(30, 44, 28, 59, 4.4, 3.6, "fur")
	p.cap(24, 40, 20, 50, 3.4, 2.8, "fur")
	p.ell(18, 28, 11, 9, "fur")
	p.tri(Vector2(18, 20), Vector2(24, 20), Vector2(22, 13), "fur")
	p.ell(11, 32, 6, 4, "fur2")
	p.circ(7, 30, 1.6, "nose", PSPaint.SOFT)
	p.cap(10, 35, 9, 44, 1.6, 0.8, "fang")
	p.cap(15, 36, 14, 44, 1.6, 0.8, "fang")
	p.eye(15, 26, 2.4, -0.5, Color8(40, 20, 10), Color8(250, 220, 120))
	p.line(12, 24, 19, 23, Color8(120, 80, 50))


func _riesenhirsch(p: PSPaint) -> void:
	p.pal({"fur": Color8(150, 100, 64), "fur2": Color8(190, 140, 96), "belly": Color8(230, 206, 170),
		"antler": Color8(220, 210, 180), "crys": Color8(160, 220, 250), "hoof": Color8(70, 54, 44)})
	p.cap(48, 42, 50, 60, 3, 2.4, "fur")
	p.cap(30, 42, 28, 60, 3, 2.4, "fur")
	p.ell(40, 38, 16, 11, "fur")
	p.ell(37, 43, 10, 5, "belly", 0, PSPaint.PAINT)
	p.cap(53, 43, 54, 60, 3, 2.4, "fur")
	p.cap(34, 43, 34, 60, 3, 2.4, "fur")
	p.cap(27, 34, 21, 24, 5, 4, "fur")
	p.ell(17, 22, 7, 6, "fur", -0.2)
	p.ell(10, 24, 3.6, 3, "belly")
	p.poly(PackedVector2Array([Vector2(20, 16), Vector2(2, 8), Vector2(6, 2), Vector2(10, 6), Vector2(12, 0), Vector2(16, 6), Vector2(22, 2), Vector2(22, 12)]), "antler", PSPaint.NEW, 0.4)
	p.poly(PackedVector2Array([Vector2(24, 16), Vector2(30, 2), Vector2(36, 6), Vector2(40, 0), Vector2(44, 6), Vector2(44, 12), Vector2(28, 18)]), "antler", PSPaint.NEW, 0.4)
	p.circ(12, 4, 1.4, "crys", PSPaint.PAINT)
	p.circ(40, 3, 1.4, "crys", PSPaint.PAINT)
	p.eye(15, 21, 2.3)
	for x in [28, 34, 50, 54]:
		p.line(x - 2, 60, x + 1, 60, Color8(70, 54, 44))


func _lithara(p: PSPaint) -> void:
	p.pal({"crys": Color8(150, 200, 250), "crys2": Color8(220, 240, 255), "core": Color8(255, 236, 160),
		"stone": Color8(120, 110, 130), "stone2": Color8(160, 150, 170), "glyph": Color8(255, 220, 120)})
	p.poly(PackedVector2Array([Vector2(36, 26), Vector2(62, 6), Vector2(58, 22), Vector2(64, 30), Vector2(48, 38)]), "crys")
	p.poly(PackedVector2Array([Vector2(28, 26), Vector2(2, 6), Vector2(6, 22), Vector2(0, 30), Vector2(16, 38)]), "crys")
	p.line(40, 26, 58, 12, Color8(220, 240, 255))
	p.line(24, 26, 6, 12, Color8(220, 240, 255))
	p.poly(PackedVector2Array([Vector2(20, 30), Vector2(44, 30), Vector2(40, 52), Vector2(32, 60), Vector2(24, 52)]), "stone")
	p.ell(28, 38, 4, 8, "stone2", 0.2, PSPaint.PAINT)
	p.line(32, 36, 28, 44, Color8(255, 220, 120))
	p.line(28, 44, 36, 46, Color8(255, 220, 120))
	p.line(36, 46, 32, 54, Color8(255, 220, 120))
	p.circ(32, 40, 4, "core", PSPaint.SOFT)
	p.poly(PackedVector2Array([Vector2(24, 30), Vector2(40, 30), Vector2(38, 16), Vector2(32, 6), Vector2(26, 16)]), "crys")
	p.ell(30, 18, 2.4, 6, "crys2", 0.2, PSPaint.PAINT)
	p.tri(Vector2(26, 12), Vector2(22, 2), Vector2(29, 8), "crys")
	p.tri(Vector2(38, 12), Vector2(42, 2), Vector2(35, 8), "crys")
	p.eye(29, 21, 2.2, -0.5, Color8(40, 60, 120), Color8(255, 250, 220))
	p.eye(35, 21, 2.2, -0.5, Color8(40, 60, 120), Color8(255, 250, 220))
