class_name WielIconen
extends RefCounted
## Simpele getekende icoontjes voor het actiewiel: witte vorm, groen = omhoog / aan / vast, rood = omlaag / uit / los,
## geel = waar het om gaat (een lijn, een pijl). teken(vlak, id, midden, straal); een vorm loopt van -1 tot 1.

const W := Color(0.96, 0.97, 0.98)
const GROEN := Color(0.36, 0.86, 0.42)
const ROOD := Color(1.0, 0.36, 0.30)
const GEEL := Color(1.0, 0.80, 0.32)
const D := 0.13                   # lijndikte

const GROOT := [Vector2(-0.55, 0.62), Vector2(-0.55, -0.42), Vector2(0.12, -0.95), Vector2(0.38, 0.62)]
const FOK := [Vector2(-0.55, 0.62), Vector2(0.28, 0.45), Vector2(0.28, -0.95)]
const ROMP := [Vector2(-0.9, 0.0), Vector2(0.95, -0.08), Vector2(0.6, 0.42), Vector2(-0.78, 0.42)]
const DEK := [Vector2(-0.8, -0.24), Vector2(0.3, -0.3), Vector2(0.92, 0.0), Vector2(0.3, 0.3), Vector2(-0.8, 0.24)]


static func teken(v: CanvasItem, id: String, mid: Vector2, straal: float) -> void:
	v.draw_set_transform(mid, 0.0, Vector2.ONE * straal)
	_vorm(v, id)
	v.draw_set_transform(Vector2.ZERO)


static func _vorm(v: CanvasItem, id: String) -> void:
	match id:
		"groot_op", "groot_neer":
			_vlak(v, GROOT)
			_op_neer(v, id.ends_with("op"))
		"fok_op", "fok_neer":
			_vlak(v, FOK)
			_op_neer(v, id.ends_with("op"))
		"reven":      # het onderste stuk rolt om de giek
			_vlak(v, GROOT, 0.7, Vector2(0.0, -0.3))
			_vlak(v, [Vector2(-0.75, 0.5), Vector2(0.75, 0.5), Vector2(0.75, 0.72), Vector2(-0.75, 0.72)], 1.0, Vector2.ZERO, GEEL)
			_pijl(v, Vector2(0.75, -0.75), Vector2(0.75, 0.1), GEEL)
		"rif_eruit":
			_vlak(v, GROOT, 0.7, Vector2(0.0, -0.3))
			_vlak(v, [Vector2(-0.75, 0.5), Vector2(0.75, 0.5), Vector2(0.75, 0.72), Vector2(-0.75, 0.72)], 1.0, Vector2.ZERO, GEEL)
			_pijl(v, Vector2(0.75, 0.1), Vector2(0.75, -0.75), GEEL)
		"stormfok":
			_vlak(v, FOK, 0.6, Vector2(0.0, 0.15), GEEL)
		"fok_over":
			_vlak(v, FOK, 0.75, Vector2(0.1, -0.22))
			_pijl(v, Vector2(0.0, 0.75), Vector2(-0.85, 0.75), GEEL)
			_pijl(v, Vector2(0.0, 0.75), Vector2(0.85, 0.75), GEEL)
		"zwaard_op", "zwaard_neer":
			_vlak(v, ROMP, 0.85, Vector2(-0.15, -0.4))
			_vlak(v, [Vector2(-0.4, 0.05), Vector2(0.15, 0.05), Vector2(0.0, 0.85), Vector2(-0.4, 0.85)], 1.0, Vector2.ZERO, GEEL)
			_op_neer(v, id.ends_with("op"))
		"los", "vast":      # boot met één lijn naar een bolder
			_vlak(v, ROMP, 0.8, Vector2(-0.25, 0.1))
			_bolder(v, Vector2(0.85, 0.3))
			if id == "vast":
				_lijn(v, [Vector2(0.4, 0.05), Vector2(0.62, 0.22), Vector2(0.85, 0.1)], GROEN)
			else:
				_lijn(v, [Vector2(0.38, 0.05), Vector2(0.52, 0.32)], ROOD)
				_pijl(v, Vector2(0.45, -0.55), Vector2(-0.6, -0.55), ROOD)
		"oefenen":      # boot bij een ponton
			_vlak(v, ROMP, 0.75, Vector2(0.0, -0.3))
			_vlak(v, [Vector2(-0.95, 0.4), Vector2(0.95, 0.4), Vector2(0.95, 0.75), Vector2(-0.95, 0.75)], 1.0, Vector2.ZERO, GEEL)
		"voorlijn_vast", "voorlijn_los": _landvast(v, [[Vector2(0.75, 0.05), Vector2(0.95, 0.8)]], id)
		"achterlijn_vast", "achterlijn_los": _landvast(v, [[Vector2(-0.7, 0.05), Vector2(-0.95, 0.8)]], id)
		"voorspring_vast", "voorspring_los": _landvast(v, [[Vector2(0.45, 0.1), Vector2(-0.35, 0.8)]], id)
		"achterspring_vast", "achterspring_los": _landvast(v, [[Vector2(-0.45, 0.1), Vector2(0.35, 0.8)]], id)
		"alles_vast", "alles_los": _landvast(v, [[Vector2(0.75, 0.05), Vector2(0.95, 0.8)], [Vector2(0.0, 0.1), Vector2(-0.4, 0.8)],
			[Vector2(0.0, 0.1), Vector2(0.4, 0.8)], [Vector2(-0.7, 0.05), Vector2(-0.95, 0.8)]], id)
		"wrikken", "wrikken_stop":
			_vlak(v, ROMP, 0.8, Vector2(0.22, 0.2))
			_lijn(v, [Vector2(-0.1, -0.7), Vector2(-0.8, 0.55)], GEEL)
			_lijn(v, [Vector2(-0.72, 0.42), Vector2(-0.95, 0.85)], GEEL, 0.26)
			if id == "wrikken_stop":
				_kruis(v)
		"hozen":      # hoosblik met druppels
			_vlak(v, [Vector2(-0.35, -0.35), Vector2(0.95, -0.55), Vector2(0.62, 0.35), Vector2(-0.35, 0.35)])
			_lijn(v, [Vector2(-0.35, 0.0), Vector2(-0.95, 0.0)], W, 0.2)
			for p: Vector2 in [Vector2(0.45, 0.72), Vector2(0.8, 0.6), Vector2(0.1, 0.8)]:
				_stip(v, p, 0.1, GEEL)
		"piekeval":
			_vlak(v, GROOT)
			_lijn(v, [Vector2(-0.55, -0.42), Vector2(0.12, -0.95)], GEEL, 0.2)
		"onderlijk":
			_vlak(v, GROOT)
			_lijn(v, [Vector2(-0.6, 0.66), Vector2(0.45, 0.66)], GEEL, 0.2)
		"leioog":
			_vlak(v, FOK, 0.85, Vector2(0.1, -0.15))
			_lijn(v, [Vector2(-0.37, 0.38), Vector2(-0.7, 0.8)], GEEL)
			_stip(v, Vector2(-0.7, 0.8), 0.16, GEEL)
		"plaats":      # bemanning naar voren of achteren
			_vlak(v, DEK, 1.0, Vector2(0.0, -0.3))
			_stip(v, Vector2(0.0, -0.3), 0.17, Color(0.1, 0.14, 0.22))
			_pijl(v, Vector2(0.0, 0.55), Vector2(-0.85, 0.55), GEEL)
			_pijl(v, Vector2(0.0, 0.55), Vector2(0.85, 0.55), GEEL)
		"uitzitten", "uitzitten_auto":      # boot van achteren, iemand hangt naar buiten
			_vlak(v, [Vector2(-0.35, 0.05), Vector2(0.95, 0.05), Vector2(0.65, 0.6), Vector2(-0.05, 0.6)])
			_lijn(v, [Vector2(-0.2, 0.0), Vector2(-0.62, -0.35)], GEEL, 0.24)
			_stip(v, Vector2(-0.78, -0.52), 0.19, GEEL)
			if id == "uitzitten_auto":
				v.draw_arc(Vector2(0.4, -0.5), 0.3, -PI * 0.4, PI * 1.2, 20, GROEN, D, true)
				_punt(v, Vector2(0.49, -0.79), Vector2(-1.0, -0.25), GROEN, 0.24)
		"scouts":
			for p: Vector2 in [Vector2(-0.42, 0.0), Vector2(0.42, 0.0)]:
				_mens(v, p)
		"grafiek":
			_lijn(v, [Vector2(-0.8, -0.8), Vector2(-0.8, 0.75), Vector2(0.9, 0.75)], W)
			_lijn(v, [Vector2(-0.5, 0.4), Vector2(-0.1, -0.15), Vector2(0.25, 0.1), Vector2(0.8, -0.65)], GEEL)
		"meten":      # wijzerplaat
			v.draw_arc(Vector2(0.0, 0.35), 0.85, PI, TAU, 28, W, D, true)
			_lijn(v, [Vector2(0.0, 0.35), Vector2(0.45, -0.25)], GEEL)
			_stip(v, Vector2(0.0, 0.35), 0.13, GEEL)
		"druk":
			_vlak(v, GROOT)
			_vlak(v, [Vector2(-0.55, 0.62), Vector2(-0.55, -0.42), Vector2(-0.33, -0.59), Vector2(-0.24, 0.62)], 1.0, Vector2.ZERO, ROOD)
			_vlak(v, [Vector2(-0.24, 0.62), Vector2(-0.33, -0.59), Vector2(-0.1, -0.77), Vector2(0.07, 0.62)], 1.0, Vector2.ZERO, GEEL)
		"stroom":
			for y: float in [-0.5, 0.0, 0.5]:
				_golf(v, y, GEEL if y == 0.0 else W)
		"punten":
			v.draw_arc(Vector2.ZERO, 0.55, 0.0, TAU, 32, W, D, true)
			for r: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_lijn(v, [r * 0.38, r * 0.92], W)
			_stip(v, Vector2.ZERO, 0.17, GEEL)
		"pijlen":
			_pijl(v, Vector2(-0.6, 0.7), Vector2(-0.6, -0.75), GROEN)
			_pijl(v, Vector2(-0.6, 0.7), Vector2(0.85, 0.7), ROOD)
			_pijl(v, Vector2(-0.6, 0.7), Vector2(0.6, -0.5), GEEL)
		"camera":
			_vlak(v, [Vector2(-0.95, -0.45), Vector2(0.4, -0.45), Vector2(0.4, 0.5), Vector2(-0.95, 0.5)])
			_vlak(v, [Vector2(0.48, 0.0), Vector2(0.95, -0.42), Vector2(0.95, 0.47)])
			_stip(v, Vector2(-0.27, 0.02), 0.24, GEEL)
		"wind_meer", "wind_minder", "wind_draai":
			_wind(v)
			if id == "wind_draai":
				v.draw_arc(Vector2(0.45, 0.5), 0.36, -PI * 0.4, PI * 1.1, 24, GEEL, D, true)
				_punt(v, Vector2(0.56, 0.16), Vector2(-1.0, -0.25), GEEL, 0.26)
			else:
				var k := GROEN if id == "wind_meer" else ROOD
				_lijn(v, [Vector2(0.15, 0.55), Vector2(0.85, 0.55)], k, 0.2)
				if id == "wind_meer":
					_lijn(v, [Vector2(0.5, 0.2), Vector2(0.5, 0.9)], k, 0.2)
		"paneel":      # drie schuiven
			for r: Vector2 in [Vector2(-0.55, 0.35), Vector2(0.0, -0.4), Vector2(0.55, 0.1)]:
				_lijn(v, [Vector2(-0.85, r.x), Vector2(0.85, r.x)], W)
				_stip(v, Vector2(r.y, r.x), 0.2, GEEL)
		"sluis":      # twee puntdeuren met water ertussen
			_lijn(v, [Vector2(-0.8, -0.75), Vector2(-0.1, -0.35), Vector2(-0.8, 0.05)], W, 0.2)
			_lijn(v, [Vector2(0.1, -0.75), Vector2(0.8, -0.35), Vector2(0.1, 0.05)], W, 0.2)
			_golf(v, 0.6, GEEL)
		"rib", "rib_weg":
			_rib(v)
			if id == "rib_weg":
				_kruis(v)
		"trim_in", "trim_half", "trim_uit":      # buitenboordmotor: staart naar voren, recht of naar achteren
			var hoek: float = {"trim_in": -0.3, "trim_half": 0.15, "trim_uit": 0.75}[id]
			_lijn(v, [Vector2(0.95, -0.35), Vector2(0.35, -0.35), Vector2(0.2, 0.35), Vector2(0.95, 0.35)], W)
			var as_ := Vector2(-0.05, -0.3)
			_lijn(v, [as_, as_ + Vector2(0.0, 1.05).rotated(hoek)], GEEL, 0.2)
			_stip(v, as_ + Vector2(0.0, -0.18).rotated(hoek), 0.3, GEEL)
			_lijn(v, [as_ + Vector2(-0.28, 1.0).rotated(hoek), as_ + Vector2(0.12, 1.0).rotated(hoek)], GEEL, 0.16)
		"motor_start", "motor_stop":
			_motor(v)
			if id == "motor_start":
				_vlak(v, [Vector2(-0.26, -0.24), Vector2(0.24, 0.1), Vector2(-0.26, 0.44)], 1.0, Vector2.ZERO, GROEN)
			else:
				_vlak(v, [Vector2(-0.28, -0.18), Vector2(0.28, -0.18), Vector2(0.28, 0.38), Vector2(-0.28, 0.38)], 1.0, Vector2.ZERO, ROOD)
		"neutraal":      # handel rechtop, tussen vooruit en achteruit
			v.draw_arc(Vector2(0.0, 0.6), 1.2, -PI * 0.78, -PI * 0.22, 24, Color(W, 0.45), D, true)
			_vlak(v, [Vector2(-0.45, 0.55), Vector2(0.45, 0.55), Vector2(0.45, 0.85), Vector2(-0.45, 0.85)])
			_lijn(v, [Vector2(0.0, 0.6), Vector2(0.0, -0.45)], W, 0.18)
			_stip(v, Vector2(0.0, -0.55), 0.24, GEEL)
		"hoorn":
			_vlak(v, [Vector2(-0.9, -0.16), Vector2(-0.35, -0.16), Vector2(0.25, -0.6), Vector2(0.25, 0.6), Vector2(-0.35, 0.16), Vector2(-0.9, 0.16)])
			for r: float in [0.42, 0.75]:
				v.draw_arc(Vector2(0.2, 0.0), r, -0.7, 0.7, 14, GEEL, D, true)
		"sleep_vast", "sleep_los":
			var los := id.ends_with("los")
			_vlak(v, ROMP, 0.48, Vector2(0.55, 0.1))
			_vlak(v, ROMP, 0.48, Vector2(-0.57, 0.1))
			if los:
				_lijn(v, [Vector2(-0.14, 0.07), Vector2(-0.06, 0.3)], ROOD)
				_lijn(v, [Vector2(0.14, 0.1), Vector2(0.08, 0.32)], ROOD)
			else:
				_lijn(v, [Vector2(-0.16, 0.07), Vector2(0.16, 0.1)], GROEN)
			_pijl(v, Vector2(-0.4, -0.55), Vector2(0.5, -0.55), ROOD if los else GROEN)
		"hut_op", "hut_neer":
			_vlak(v, ROMP, 0.85, Vector2(-0.15, 0.4))
			_lijn(v, [Vector2(-0.6, 0.35), Vector2(-0.6, -0.4), Vector2(0.15, -0.4), Vector2(0.15, 0.35)], W)
			_lijn(v, [Vector2(-0.75, -0.42), Vector2(0.3, -0.42)], GEEL, 0.18)
			_op_neer(v, id.ends_with("op"))
		"stuurwiel_los":
			v.draw_arc(Vector2(-0.2, 0.0), 0.55, 0.0, TAU, 32, W, D, true)
			for i in 4:
				var r := Vector2.from_angle(i * PI * 0.25)
				_lijn(v, [Vector2(-0.2, 0.0) - r * 0.78, Vector2(-0.2, 0.0) + r * 0.78], W, 0.09)
			_pijl(v, Vector2(0.45, 0.72), Vector2(1.0, 0.72), GEEL)
		"uitstappen":
			_mens(v, Vector2(-0.4, 0.0))
			_pijl(v, Vector2(0.1, 0.1), Vector2(0.95, 0.1), GEEL)


# ---------------------------------------------------------------- bouwstenen

static func _vlak(v: CanvasItem, p: Array, maat := 1.0, plek := Vector2.ZERO, kleur := W) -> void:
	var uit := PackedVector2Array()
	for q: Vector2 in p:
		uit.append(q * maat + plek)
	v.draw_colored_polygon(uit, kleur)


static func _lijn(v: CanvasItem, p: Array, kleur: Color, dik := D) -> void:
	v.draw_polyline(PackedVector2Array(p), kleur, dik, true)


static func _stip(v: CanvasItem, p: Vector2, r: float, kleur: Color) -> void:
	var uit := PackedVector2Array()      # draw_circle met een straal onder 1 tekent niets
	for i in 24:
		uit.append(p + Vector2.from_angle(TAU * i / 24.0) * r)
	v.draw_colored_polygon(uit, kleur)


static func _punt(v: CanvasItem, p: Vector2, richting: Vector2, kleur: Color, maat := 0.3) -> void:
	var r := richting.normalized() * maat
	v.draw_colored_polygon(PackedVector2Array([p + r, p + r.orthogonal(), p - r.orthogonal()]), kleur)


static func _pijl(v: CanvasItem, van: Vector2, naar: Vector2, kleur: Color) -> void:
	var r := (naar - van).normalized() * 0.28
	_lijn(v, [van, naar - r], kleur, 0.17)
	_punt(v, naar - r, r, kleur, 0.28)


## Groene pijl omhoog of rode pijl omlaag, rechts van de vorm.
static func _op_neer(v: CanvasItem, op: bool) -> void:
	if op:
		_pijl(v, Vector2(0.78, 0.62), Vector2(0.78, -0.62), GROEN)
	else:
		_pijl(v, Vector2(0.78, -0.62), Vector2(0.78, 0.62), ROOD)


static func _kruis(v: CanvasItem) -> void:
	_lijn(v, [Vector2(-0.75, -0.75), Vector2(0.75, 0.75)], ROOD, 0.17)
	_lijn(v, [Vector2(-0.75, 0.75), Vector2(0.75, -0.75)], ROOD, 0.17)


static func _bolder(v: CanvasItem, p: Vector2) -> void:
	_lijn(v, [p + Vector2(0.0, -0.3), p + Vector2(0.0, 0.2)], W, 0.2)
	_lijn(v, [p + Vector2(-0.18, -0.3), p + Vector2(0.18, -0.3)], W)


## Boot van boven met de boeg naar rechts, eronder de steiger. Vast = groene lijn, los = rood en onderbroken.
static func _landvast(v: CanvasItem, lijnen: Array, id: String) -> void:
	_vlak(v, DEK, 1.0, Vector2(0.0, -0.25))
	_lijn(v, [Vector2(-1.0, 0.88), Vector2(1.0, 0.88)], Color(W, 0.6), 0.12)
	for l: Array in lijnen:
		var a: Vector2 = l[0] - Vector2(0.0, 0.1)
		var b: Vector2 = l[1]
		if id.ends_with("vast"):
			_lijn(v, [a, b], GROEN, 0.16)
		else:
			_lijn(v, [a, a.lerp(b, 0.35)], ROOD, 0.16)
			_lijn(v, [a.lerp(b, 0.7), b], ROOD, 0.16)


static func _mens(v: CanvasItem, p: Vector2) -> void:
	_stip(v, p + Vector2(0.0, -0.5), 0.27, W)
	_vlak(v, [Vector2(-0.34, 0.75), Vector2(-0.34, 0.05), Vector2(-0.18, -0.13), Vector2(0.18, -0.13), Vector2(0.34, 0.05), Vector2(0.34, 0.75)], 1.0, p)


static func _golf(v: CanvasItem, y: float, kleur: Color) -> void:
	var p := []
	for i in 21:
		p.append(Vector2(-0.9 + i * 0.09, y + sin(i / 20.0 * TAU) * 0.17))
	_lijn(v, p, kleur)


static func _wind(v: CanvasItem) -> void:
	for r: Array in [[-0.35, 0.35, 0.24], [0.0, 0.7, 0.2]]:
		var y: float = r[0]
		var c := Vector2(r[1], y - float(r[2]))
		_lijn(v, [Vector2(-0.9, y), Vector2(r[1], y)], W)
		v.draw_arc(c, r[2], PI * 0.5, -PI * 0.75, 16, W, D, true)
	_lijn(v, [Vector2(-0.9, 0.35), Vector2(-0.1, 0.35)], W)


static func _rib(v: CanvasItem) -> void:
	_vlak(v, [Vector2(-0.65, 0.0), Vector2(0.55, 0.0), Vector2(1.0, -0.28), Vector2(0.7, 0.4), Vector2(-0.65, 0.4)])
	_lijn(v, [Vector2(0.05, 0.0), Vector2(0.2, -0.45)], W)
	_lijn(v, [Vector2(-0.82, -0.3), Vector2(-0.82, 0.65)], GEEL, 0.22)


static func _motor(v: CanvasItem) -> void:
	_vlak(v, [Vector2(-0.6, -0.4), Vector2(0.4, -0.4), Vector2(0.62, -0.14), Vector2(0.62, 0.6), Vector2(-0.3, 0.6), Vector2(-0.6, 0.34)])
	_lijn(v, [Vector2(-0.3, -0.68), Vector2(0.25, -0.68)], W, 0.16)
	_lijn(v, [Vector2(-0.02, -0.68), Vector2(-0.02, -0.36)], W, 0.16)
	_lijn(v, [Vector2(-0.88, -0.25), Vector2(-0.88, 0.4)], W, 0.16)
	_lijn(v, [Vector2(-0.88, 0.08), Vector2(-0.55, 0.08)], W, 0.16)
	_lijn(v, [Vector2(0.88, -0.2), Vector2(0.88, 0.6)], W, 0.2)
	_lijn(v, [Vector2(0.6, 0.2), Vector2(0.88, 0.2)], W, 0.16)
