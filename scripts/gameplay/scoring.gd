class_name Scoring
extends RefCounted
## WP-3.1 — Sterren, nettotijd en korte kindvriendelijke feedback voor een gevaren parkoers.
## Puur rekenwerk: CourseRunner levert de ruwe uitslag, Scoring maakt er een eindscore van.


## Nettotijd = gevaren tijd + strafseconden.
static func net_time(elapsed_s: float, penalty_s: float) -> float:
	return elapsed_s + penalty_s


## 0–3 sterren op basis van de nettotijd en de drempels uit het parkoers ({"3": s, "2": s, "1": s}).
static func stars_for(net_s: float, thresholds: Dictionary) -> int:
	if net_s <= float(thresholds.get("3", 0.0)):
		return 3
	if net_s <= float(thresholds.get("2", 0.0)):
		return 2
	if net_s <= float(thresholds.get("1", INF)):
		return 1
	return 0


## Tijd als "1:07,4" (min:sec,tiende) — Nederlandse komma.
static func format_time(t: float) -> String:
	if t < 0.0 or is_inf(t) or is_nan(t):
		return "–:––"
	var tenths := int(round(t * 10.0))
	var m := tenths / 600
	var s := (tenths / 10) % 60
	var d := tenths % 10
	return "%d:%02d,%d" % [m, s, d]


static func star_string(n: int) -> String:
	return "★".repeat(clampi(n, 0, 3)) + "☆".repeat(3 - clampi(n, 0, 3))


## Maakt de eindscore uit de ruwe runner-uitslag.
## result: {"finished": bool, "elapsed": s, "penalty": s, "buoy_hits": n, "splits": [s...], "reason": str}
static func evaluate(course: Dictionary, result: Dictionary) -> Dictionary:
	var finished := bool(result.get("finished", false))
	var elapsed := float(result.get("elapsed", 0.0))
	var penalty := float(result.get("penalty", 0.0))
	var net := net_time(elapsed, penalty)
	var stars := stars_for(net, course["stars"]) if finished else 0
	var tips: Array[String] = []
	var hits := int(result.get("buoy_hits", 0))
	if not finished:
		tips.append(str(result.get("reason", "Parkoers niet uitgevaren.")))
	else:
		if hits > 0:
			tips.append("Je raakte %d× een boei (+%s s). Geef boeien wat meer ruimte!" % [hits, _num(penalty)])
		if stars < 3:
			var need := float(course["stars"]["3"])
			tips.append("Voor 3 sterren moet je binnen %s blijven (nu %s te langzaam)." % [format_time(need), format_time(net - need)])
		else:
			tips.append("Top: 3 sterren!" if hits > 0 else "Perfect gevaren: 3 sterren!")
	return {
		"course_id": course["id"],
		"finished": finished,
		"elapsed": elapsed,
		"penalty": penalty,
		"net": net,
		"stars": stars,
		"splits": result.get("splits", []),
		"buoy_hits": int(result.get("buoy_hits", 0)),
		"tips": tips,
	}


static func _num(v: float) -> String:
	return ("%d" % int(v)) if is_equal_approx(v, round(v)) else ("%.1f" % v).replace(".", ",")
