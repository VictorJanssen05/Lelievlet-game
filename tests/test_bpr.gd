extends SceneTree
## WP-5.2 — Headless test van de BPR-scheidsrechter (scripts/gameplay/bpr_referee.gd).
## Draaien: godot --headless --path . --script res://tests/test_bpr.gd
## Assen: Vector2(x, z), +x = Oost, +z = Zuid. yaw 0 = boeg Oost, PI/2 = Noord, PI = West, -PI/2 = Zuid.

var _failures := 0
var _count := 0

const N := PI / 2.0
const S := -PI / 2.0
const E := 0.0
const W := PI
const WIND_FROM_NORTH := Vector2(0, 1)   # wind uit het noorden waait naar het zuiden (+z)


func _assert(cond: bool, msg: String) -> void:
	_count += 1
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _v(name: String, x: float, z: float, yaw: float, speed: float, type := "zeil", length := 4.9, sw := false) -> Dictionary:
	return BPRReferee.make_vessel(name, Vector2(x, z), yaw, speed, type, length, sw)


func _decide(a: Dictionary, b: Dictionary, wind := WIND_FROM_NORTH) -> Dictionary:
	return BPRReferee.decide(a, b, wind)


func _init() -> void:
	print("=== Assen & boeg ===")
	var east := _v("a", 0, 0, E, 2.0)
	_assert(BPRReferee.starboard(E).is_equal_approx(Vector2(0, 1)), "boeg Oost -> stuurboord is Zuid (+z)")
	_assert(BPRReferee.starboard(N).is_equal_approx(Vector2(1, 0)), "boeg Noord -> stuurboord is Oost (+x)")
	_assert(BPRReferee.wind_side(east, WIND_FROM_NORTH) == "bakboord", "boeg Oost, wind uit Noord -> wind van bakboord")
	_assert(BPRReferee.wind_side(_v("b", 0, 0, W, 2.0), WIND_FROM_NORTH) == "stuurboord", "boeg West, wind uit Noord -> wind van stuurboord")

	print("=== CPA (dichtste nadering) ===")
	var c := BPRReferee.cpa(_v("a", 0, 0, E, 2.0), _v("b", 100, 0, W, 2.0))
	_assert(absf(c.t - 25.0) < 1e-3 and c.d < 1e-3 and c.approaching, "recht op elkaar af, 100 m, 2+2 m/s -> t 25 s, d 0 m")
	_assert(not BPRReferee.collision_risk(_v("a", 0, 0, E, 2.0), _v("b", 100, 0, W, 2.0)), "25 s weg is nog geen gevaar (grens 18 s)")
	_assert(BPRReferee.collision_risk(_v("a", 0, 0, E, 2.0), _v("b", 60, 0, W, 2.0)), "15 s weg, recht op elkaar af -> gevaar")
	_assert(not BPRReferee.collision_risk(_v("a", 0, 0, E, 2.0), _v("b", 10, -40, S, 2.0)), "kruisend maar ruim (21 m) langs elkaar -> geen gevaar")
	_assert(BPRReferee.collision_risk(_v("a", 0, 0, E, 2.0), _v("b", 20, -20, S, 2.0)), "kruisend op ramkoers -> gevaar")
	_assert(not BPRReferee.collision_risk(_v("a", 0, 0, E, 2.0), _v("b", -30, 0, W, 2.0)), "uit elkaar varen -> geen gevaar")

	print("=== 1. Klein wijkt voor groot ===")
	var big := _v("schip", 40, -20, S, 3.0, "motor", 35.0)
	var d := _decide(_v("vlet", 0, 0, E, 2.0), big)
	_assert(d.wijkt == "a" and d.regel == "groot", "lelievlet (zeil) wijkt voor groot motorschip, ook al is zeil normaal sterker")
	d = _decide(big, _v("vlet", 0, 0, E, 2.0))
	_assert(d.wijkt == "b" and d.regel == "groot", "andersom: groot schip als a -> b (vlet) wijkt")
	d = _decide(_v("vlet", 0, 0, E, 2.0, "zeil", 4.9, true), big)
	_assert(d.wijkt == "a" and d.regel == "groot", "ook op de stuurboordwal wijkt klein voor groot")

	print("=== 2. Oplopen ===")
	d = _decide(_v("vlet", 0, 0, E, 2.5), _v("motor", 15, 0, E, 1.0, "motor"))
	_assert(d.wijkt == "a" and d.regel == "oplopen", "zeilvlet haalt langzame motorboot in -> zeilvlet wijkt")
	d = _decide(_v("vlet", 15, 0, E, 1.5), _v("motor", 0, 2, E, 4.0, "motor"))
	_assert(d.wijkt == "b" and d.regel == "oplopen", "motorboot haalt vlet in -> motorboot wijkt")
	d = _decide(_v("vlet", 0, 0, E, 2.0), _v("motor", 0, 10, N, 1.0, "motor"))
	_assert(d.regel != "oplopen", "dwars van de ander (90 graden) is geen oplopen")

	print("=== 3. Stuurboordwal ===")
	d = _decide(_v("vlet", 0, 0, E, 2.0), _v("motor", 20, -20, S, 2.0, "motor", 5.0, true))
	_assert(d.wijkt == "a" and d.regel == "stuurboordwal", "motor op stuurboordwal heeft voorrang op kruisende zeilvlet")
	d = _decide(_v("vlet", 0, 0, E, 2.0, "zeil", 4.9, true), _v("motor", 20, -20, S, 2.0, "motor", 5.0, true))
	_assert(d.regel == "motor_wijkt", "allebei op de stuurboordwal -> gewone regels (motor wijkt)")

	print("=== 4. Kleine schepen onderling: Zeil > Spier > Motor ===")
	d = _decide(_v("vlet", 0, 0, E, 2.0), _v("motor", 20, -20, S, 2.0, "motor"))
	_assert(d.wijkt == "b" and d.regel == "motor_wijkt", "motor wijkt voor zeil")
	d = _decide(_v("roei", 0, 0, E, 1.0, "spier"), _v("motor", 20, -20, S, 2.0, "motor"))
	_assert(d.wijkt == "b" and d.regel == "motor_wijkt", "motor wijkt voor spierkracht")
	d = _decide(_v("roei", 0, 0, E, 1.0, "spier"), _v("vlet", 20, -20, S, 2.0))
	_assert(d.wijkt == "a" and d.regel == "spier_wijkt", "spierkracht wijkt voor zeil")

	print("=== 5. Zeil tegen zeil ===")
	# a vaart West (wind van stuurboord), b vaart Oost (wind van bakboord), ze kruisen.
	d = _decide(_v("a", 20, 0, W, 2.0), _v("b", 0, 2, E, 2.0))
	_assert(d.wijkt == "b" and d.regel == "boeg", "wind van bakboord (b) wijkt voor wind van stuurboord (a)")
	d = _decide(_v("a", 0, 2, E, 2.0), _v("b", 20, 0, W, 2.0))
	_assert(d.wijkt == "a" and d.regel == "boeg", "zelfde situatie omgedraaid: speler met wind van bakboord wijkt")
	# Zelfde boeg (beide wind van bakboord, varen Oost-Zuidoost en Oost-Noordoost), a ligt noordelijk = loef.
	d = _decide(_v("a", 0, -10, deg_to_rad(-30), 2.0), _v("b", 0, 10, deg_to_rad(30), 2.0))
	_assert(d.wijkt == "a" and d.regel == "loef_lij", "zelfde boeg: loef (bovenwinds, noord) wijkt voor lij")
	d = _decide(_v("a", 0, 10, deg_to_rad(30), 2.0), _v("b", 0, -10, deg_to_rad(-30), 2.0))
	_assert(d.wijkt == "b" and d.regel == "loef_lij", "zelfde boeg omgedraaid: lij (a) heeft voorrang")
	var pal := _v("a", 0, -10, S, 2.0)
	pal["wind_side"] = "stuurboord"
	d = _decide(pal, _v("b", -10, 0, 0.3, 2.0))
	_assert(d.regel == "boeg" and d.wijkt == "b", "pal voor de wind: wind_side-overschrijving wordt gebruikt")

	print("=== 6. Gelijke soort zonder zeil ===")
	d = _decide(_v("m1", 0, 0, E, 3.0, "motor"), _v("m2", 50, 0, W, 3.0, "motor"))
	_assert(d.wijkt == "beide" and d.regel == "recht_op", "twee motorboten recht op elkaar af -> beide naar stuurboord")
	d = _decide(_v("m1", 0, 0, E, 3.0, "motor"), _v("m2", 20, 20, N, 3.0, "motor"))
	_assert(d.wijkt == "a" and d.regel == "kruisen", "motorboot die de ander aan stuurboord heeft, wijkt")

	print("=== Uitleg-teksten ===")
	var txt := BPRReferee.explain(_decide(_v("a", 0, 2, E, 2.0), _v("b", 20, 0, W, 2.0)), _v("a", 0, 2, E, 2.0), _v("b", 20, 0, W, 2.0), WIND_FROM_NORTH)
	_assert(txt.begins_with("Jij moet wijken") and txt.contains("wind van bakboord") and txt.contains("BPR Art."), "uitleg wijkplichtige: '%s'" % txt)
	txt = BPRReferee.explain(_decide(_v("a", 20, 0, W, 2.0), _v("b", 0, 2, E, 2.0)), _v("a", 20, 0, W, 2.0), _v("b", 0, 2, E, 2.0), WIND_FROM_NORTH)
	_assert(txt.begins_with("Jij hebt voorrang"), "uitleg koershouder: '%s'" % txt)

	print("=== Live beoordeling (simulatie) ===")
	_assert(_run_scenario("achterlangs") == ["goed"], "wijkplichtig, ruim achterlangs -> 'Netjes uitgeweken'")
	_assert(_run_scenario("voorlangs") == ["overtreding"], "wijkplichtig, voor de boeg langs -> overtreding")
	_assert(_run_scenario("botsing_voorrang") == ["aanvaring"], "voorrang maar toch gebotst -> aanvaring (goed zeemanschap)")
	_assert(_run_scenario("koershouder") == [], "koershouder houdt koers, ander wijkt -> geen events")
	var hint := _first_hint("voorlangs")
	_assert(hint.get("kleur", "") == "oranje" and String(hint.get("tekst", "")).contains("Jij moet wijken"), "leer-indicator oranje voor wijkplichtige")
	hint = _first_hint("koershouder")
	_assert(hint.get("kleur", "") == "groen", "leer-indicator groen voor koershouder")

	print("\n=== DONE: %d failure(s) out of %d assertions ===" % [_failures, _count])
	quit(1 if _failures > 0 else 0)


## Kruisende zeilvletten aan de wind (wind uit het noorden): speler vaart NO (wind van bakboord), de ander NW
## (wind van stuurboord) -> speler wijkt. In "koershouder" en "botsing_voorrang" zijn de rollen omgedraaid.
## Simpele kinematica: rechte lijnen + vaste nieuwe koers na 3 s.
func _simulate(kind: String) -> Dictionary:
	var ref := BPRReferee.new()
	var dt := 0.1
	var swap := kind == "koershouder" or kind == "botsing_voorrang"
	var player := _v("speler", 40, 0, deg_to_rad(135), 2.0) if swap else _v("speler", 0, 0, deg_to_rad(45), 2.0)
	var other := _v("vlet7", 0, 0, deg_to_rad(45), 2.0) if swap else _v("vlet7", 40, 0, deg_to_rad(135), 2.0)
	var events: Array = []
	var first_hint := {}
	for i in 400:
		var t := i * dt
		var collided: Array = []
		if t > 3.0:
			match kind:
				"achterlangs":   # flink afvallen (naar stuurboord) en achter de ander langs
					player.yaw = deg_to_rad(-20)
				"voorlangs":     # sneller en hoger: net voor de boeg van de ander langs
					player.yaw = deg_to_rad(60)
				"koershouder":   # de wijkplichtige ander valt af en gaat achter de speler langs
					other.yaw = deg_to_rad(-20)
		var p_speed := 3.0 if kind == "voorlangs" and t > 3.0 else 2.0
		player.vel = BPRReferee.forward(player.yaw) * p_speed
		other.vel = BPRReferee.forward(other.yaw) * 2.0
		if kind == "botsing_voorrang" and (player.pos - other.pos).length() < 4.0:
			collided = ["vlet7"]   # ander wijkt niet, physics meldt een botsing
		var res := ref.update(player, [other], WIND_FROM_NORTH, collided)
		if first_hint.is_empty() and not res.hint.is_empty():
			first_hint = res.hint
		for e in res.events:
			print("      %s: %s — %s" % [kind, e.soort, e.tekst])
			events.append(e.soort)
		if not collided.is_empty():
			break
		player.pos += player.vel * dt
		other.pos += other.vel * dt
	return {"events": events, "hint": first_hint}


func _run_scenario(kind: String) -> Array:
	return _simulate(kind).events


func _first_hint(kind: String) -> Dictionary:
	return _simulate(kind).hint
