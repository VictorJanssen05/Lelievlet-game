class_name MenuIconen
extends WielIconen
## Plaatjes op de menuknoppen, in dezelfde stijl als het actiewiel. Wat hier niet staat, tekent WielIconen.

const DONKER := Color(0.05, 0.12, 0.18, 0.85)


static func teken(v: CanvasItem, id: String, mid: Vector2, straal: float) -> void:
	v.draw_set_transform(mid, 0.0, Vector2.ONE * straal)
	if not _menuvorm(v, id):
		_vorm(v, id)
	v.draw_set_transform(Vector2.ZERO)


static func _menuvorm(v: CanvasItem, id: String) -> bool:
	match id:
		"zeilboot":
			_vlak(v, [Vector2(-0.95, 0.5), Vector2(1.0, 0.42), Vector2(0.65, 0.95), Vector2(-0.75, 0.95)])
			_vlak(v, [Vector2(0.02, 0.32), Vector2(0.02, -1.0), Vector2(-0.85, 0.32)], 1.0, Vector2.ZERO, GEEL)
			_vlak(v, [Vector2(0.18, 0.3), Vector2(0.18, -0.75), Vector2(0.85, 0.3)])
		"boek":
			_vlak(v, [Vector2(-1.0, -0.62), Vector2(-0.08, -0.42), Vector2(-0.08, 0.78), Vector2(-1.0, 0.55)])
			_vlak(v, [Vector2(1.0, -0.62), Vector2(0.08, -0.42), Vector2(0.08, 0.78), Vector2(1.0, 0.55)])
			for y: float in [-0.12, 0.2]:
				_lijn(v, [Vector2(-0.8, y - 0.1), Vector2(-0.3, y)], DONKER, 0.1)
				_lijn(v, [Vector2(0.8, y - 0.1), Vector2(0.3, y)], DONKER, 0.1)
		"route":      # stippellijn tussen boeien naar een vlag
			_stip(v, Vector2(-0.75, 0.72), 0.24, GEEL)
			for p: Vector2 in [Vector2(-0.38, 0.62), Vector2(-0.08, 0.42), Vector2(-0.05, 0.1), Vector2(0.12, -0.12)]:
				_stip(v, p, 0.1, W)
			_lijn(v, [Vector2(0.42, 0.85), Vector2(0.42, -0.95)], W)
			_vlak(v, [Vector2(0.42, -0.95), Vector2(1.0, -0.65), Vector2(0.42, -0.32)], 1.0, Vector2.ZERO, GEEL)
		"beker":
			for s: float in [-1.0, 1.0]:
				v.draw_arc(Vector2(0.5 * s, -0.5), 0.34, 0.0, TAU, 24, GEEL, D, true)
			_vlak(v, [Vector2(-0.6, -0.95), Vector2(0.6, -0.95), Vector2(0.48, -0.15), Vector2(0.14, 0.2), Vector2(-0.14, 0.2), Vector2(-0.48, -0.15)], 1.0, Vector2.ZERO, GEEL)
			_lijn(v, [Vector2(0.0, 0.15), Vector2(0.0, 0.65)], GEEL, 0.2)
			_vlak(v, [Vector2(-0.45, 0.62), Vector2(0.45, 0.62), Vector2(0.55, 0.92), Vector2(-0.55, 0.92)])
		"tandwiel":
			for i in 8:
				var r := Vector2.from_angle(i * TAU / 8.0)
				_lijn(v, [r * 0.5, r * 0.98], W, 0.3)
			v.draw_arc(Vector2.ZERO, 0.52, 0.0, TAU, 32, W, 0.36, true)
		"stoppen":
			v.draw_arc(Vector2(0.0, 0.1), 0.72, -PI * 0.28, PI * 1.28, 32, W, 0.18, true)
			_lijn(v, [Vector2(0.0, -0.95), Vector2(0.0, 0.05)], ROOD, 0.2)
		"zeiler":      # scout met hoed
			_stip(v, Vector2(0.0, -0.3), 0.38, W)
			_vlak(v, [Vector2(-0.72, -0.48), Vector2(0.72, -0.48), Vector2(0.62, -0.34), Vector2(-0.62, -0.34)], 1.0, Vector2.ZERO, GEEL)
			_vlak(v, [Vector2(-0.34, -0.48), Vector2(-0.24, -0.98), Vector2(0.24, -0.98), Vector2(0.34, -0.48)], 1.0, Vector2.ZERO, GEEL)
			_vlak(v, [Vector2(-0.8, 0.95), Vector2(-0.6, 0.35), Vector2(-0.25, 0.18), Vector2(0.25, 0.18), Vector2(0.6, 0.35), Vector2(0.8, 0.95)])
		"terug":
			_lijn(v, [Vector2(-0.6, 0.0), Vector2(0.9, 0.0)], W, 0.24)
			_punt(v, Vector2(-0.45, 0.0), Vector2.LEFT, W, 0.55)
		"verder":
			_vlak(v, [Vector2(-0.6, -0.85), Vector2(0.9, 0.0), Vector2(-0.6, 0.85)])
		"opnieuw":
			v.draw_arc(Vector2.ZERO, 0.68, -PI * 0.2, PI * 1.35, 32, W, 0.2, true)
			_punt(v, Vector2(0.52, -0.42), Vector2(-0.35, -1.0), W, 0.42)
		"huis":
			_vlak(v, [Vector2(-1.0, 0.0), Vector2(0.0, -0.95), Vector2(1.0, 0.0)])
			_vlak(v, [Vector2(-0.68, 0.0), Vector2(0.68, 0.0), Vector2(0.68, 0.85), Vector2(-0.68, 0.85)])
			_vlak(v, [Vector2(-0.2, 0.3), Vector2(0.2, 0.3), Vector2(0.2, 0.85), Vector2(-0.2, 0.85)], 1.0, Vector2.ZERO, DONKER)
		"wind":
			_wind(v)
		"kompas":
			v.draw_arc(Vector2.ZERO, 0.85, 0.0, TAU, 36, W, 0.15, true)
			_vlak(v, [Vector2(0.0, -0.62), Vector2(0.24, 0.0), Vector2(-0.24, 0.0)], 1.0, Vector2.ZERO, ROOD)
			_vlak(v, [Vector2(0.0, 0.62), Vector2(0.24, 0.0), Vector2(-0.24, 0.0)])
		"zon":
			_stip(v, Vector2.ZERO, 0.45, GEEL)
			for i in 8:
				var r := Vector2.from_angle(i * TAU / 8.0)
				_lijn(v, [r * 0.65, r * 0.98], GEEL, 0.14)
		"boten":
			for r: Array in [[Vector2(-0.45, -0.25), W], [Vector2(0.4, 0.3), GEEL]]:
				var p: Vector2 = r[0]
				_vlak(v, [Vector2(-0.55, 0.3), Vector2(0.55, 0.3), Vector2(0.38, 0.6), Vector2(-0.42, 0.6)], 1.0, p, r[1])
				_vlak(v, [Vector2(-0.05, 0.2), Vector2(-0.05, -0.62), Vector2(0.42, 0.2)], 1.0, p, r[1])
		"plus":
			_lijn(v, [Vector2(-0.8, 0.0), Vector2(0.8, 0.0)], W, 0.32)
			_lijn(v, [Vector2(0.0, -0.8), Vector2(0.0, 0.8)], W, 0.32)
		"potlood":
			_vlak(v, [Vector2(-0.9, 0.9), Vector2(-0.72, 0.3), Vector2(-0.3, 0.72)], 1.0, Vector2.ZERO, GEEL)
			_vlak(v, [Vector2(-0.62, 0.2), Vector2(0.45, -0.87), Vector2(0.87, -0.45), Vector2(-0.2, 0.62)])
		"ster":
			_ster(v, GEEL)
		"vink":
			_stip(v, Vector2.ZERO, 1.0, Color("#2fa35c"))
			_lijn(v, [Vector2(-0.48, 0.02), Vector2(-0.12, 0.4), Vector2(0.5, -0.38)], W, 0.24)
		"boei":      # reddingsboei
			v.draw_arc(Vector2.ZERO, 0.66, 0.0, TAU, 40, W, 0.5, true)
			for i in 4:
				v.draw_arc(Vector2.ZERO, 0.66, i * PI * 0.5 - 0.32, i * PI * 0.5 + 0.32, 10, ROOD, 0.5, true)
		"anker":
			v.draw_arc(Vector2(0, -0.72), 0.2, 0.0, TAU, 20, W, 0.14, true)
			_lijn(v, [Vector2(0, -0.5), Vector2(0, 0.85)], W, 0.2)
			_lijn(v, [Vector2(-0.42, -0.25), Vector2(0.42, -0.25)], W, 0.16)
			v.draw_arc(Vector2(0, 0.1), 0.75, 0.25, PI - 0.25, 24, GEEL, 0.2, true)
		"steiger":
			_vlak(v, ROMP, 0.75, Vector2(0.12, -0.35))
			_lijn(v, [Vector2(-1.0, 0.35), Vector2(1.0, 0.35)], GEEL, 0.22)
			for x: float in [-0.7, 0.0, 0.7]:
				_lijn(v, [Vector2(x, 0.4), Vector2(x, 0.95)], GEEL, 0.17)
		"bocht":
			v.draw_arc(Vector2(0.0, 0.25), 0.62, PI, TAU, 28, W, 0.22, true)
			_lijn(v, [Vector2(-0.62, 0.25), Vector2(-0.62, 0.9)], W, 0.22)
			_punt(v, Vector2(0.62, 0.35), Vector2.DOWN, GEEL, 0.48)
		"voorrang":
			_vlak(v, [Vector2(0.0, -0.95), Vector2(1.0, 0.8), Vector2(-1.0, 0.8)], 1.0, Vector2.ZERO, GEEL)
			_lijn(v, [Vector2(0.0, -0.35), Vector2(0.0, 0.25)], DONKER, 0.2)
			_stip(v, Vector2(0.0, 0.52), 0.12, DONKER)
		"toetsenbord":
			_vlak(v, [Vector2(-1.0, -0.6), Vector2(1.0, -0.6), Vector2(1.0, 0.6), Vector2(-1.0, 0.6)])
			for y in 2:
				for x in 5:
					_stip(v, Vector2(-0.72 + x * 0.36, -0.3 + y * 0.3), 0.11, DONKER)
			_lijn(v, [Vector2(-0.45, 0.34), Vector2(0.45, 0.34)], DONKER, 0.16)
		"controller":
			_vlak(v, [Vector2(-0.6, -0.5), Vector2(0.6, -0.5), Vector2(0.85, -0.2), Vector2(1.0, 0.55), Vector2(0.72, 0.7), Vector2(0.4, 0.25), Vector2(-0.4, 0.25), Vector2(-0.72, 0.7), Vector2(-1.0, 0.55), Vector2(-0.85, -0.2)])
			_stip(v, Vector2(-0.48, -0.1), 0.17, DONKER)
			_stip(v, Vector2(0.48, -0.1), 0.17, ROOD)
		"slot":
			v.draw_arc(Vector2(0.0, -0.2), 0.42, PI, TAU, 20, W, 0.18, true)
			_vlak(v, [Vector2(-0.65, -0.2), Vector2(0.65, -0.2), Vector2(0.65, 0.8), Vector2(-0.65, 0.8)])
			_stip(v, Vector2(0.0, 0.3), 0.16, DONKER)
		# --- de lessen van de WSA-lijn ---
		"roer":      # helmstok met roerblad
			_lijn(v, [Vector2(-0.95, -0.7), Vector2(0.35, -0.45)], GEEL, 0.2)
			_vlak(v, [Vector2(0.2, -0.7), Vector2(0.62, -0.7), Vector2(0.9, 0.95), Vector2(0.2, 0.95)])
		"schoot":      # zeil met een lijn eraan
			_vlak(v, [Vector2(-0.6, 0.3), Vector2(-0.6, -1.0), Vector2(0.75, 0.3)])
			_lijn(v, [Vector2(0.7, 0.3), Vector2(0.35, 0.62), Vector2(-0.1, 0.55), Vector2(-0.6, 0.92)], GEEL, 0.17)
		"fok":      # alleen het voorste zeil gekleurd
			_vlak(v, [Vector2(-0.95, 0.5), Vector2(1.0, 0.42), Vector2(0.65, 0.95), Vector2(-0.75, 0.95)])
			_lijn(v, [Vector2(-0.1, 0.45), Vector2(-0.1, -1.0)], W, 0.12)
			_vlak(v, [Vector2(0.08, 0.3), Vector2(0.08, -0.85), Vector2(0.9, 0.3)], 1.0, Vector2.ZERO, GEEL)
		"gijp":      # de giek zwaait van de ene naar de andere kant
			_lijn(v, [Vector2(0.0, -0.75), Vector2(-0.8, 0.45)], Color(W, 0.45), 0.18)
			_lijn(v, [Vector2(0.0, -0.75), Vector2(0.8, 0.45)], W, 0.2)
			_stip(v, Vector2(0.0, -0.75), 0.2, W)
			v.draw_arc(Vector2(0.0, -0.75), 1.5, PI * 0.33, PI * 0.63, 20, GEEL, 0.17, true)
			_punt(v, Vector2(0.62, 0.62), Vector2(1.0, -0.45), GEEL, 0.4)
		"zigzag":      # opkruisen
			_lijn(v, [Vector2(-0.5, 0.95), Vector2(0.6, 0.4), Vector2(-0.6, -0.15), Vector2(0.3, -0.6)], W, 0.2)
			_punt(v, Vector2(0.4, -0.65), Vector2(1.0, -0.5), GEEL, 0.48)
		"stop":
			_lijn(v, [Vector2(-0.38, -0.7), Vector2(-0.38, 0.7)], W, 0.38)
			_lijn(v, [Vector2(0.38, -0.7), Vector2(0.38, 0.7)], W, 0.38)
		"opschieter":      # op het laatst recht naar de steiger
			_lijn(v, [Vector2(-0.95, -0.8), Vector2(0.95, -0.8)], GEEL, 0.24)
			_lijn(v, [Vector2(-0.95, 0.75), Vector2(0.0, 0.75), Vector2(0.2, 0.55), Vector2(0.2, 0.0)], W, 0.2)
			_punt(v, Vector2(0.2, -0.1), Vector2.UP, W, 0.48)
		_:
			return false
	return true


static func _ster(v: CanvasItem, kleur: Color) -> void:
	var p := PackedVector2Array()
	for i in 10:
		p.append(Vector2.from_angle(-PI * 0.5 + i * PI * 0.2) * (1.0 if i % 2 == 0 else 0.45))
	v.draw_colored_polygon(p, kleur)
