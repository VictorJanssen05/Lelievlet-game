class_name SailingKnowledge
extends RefCounted
## Centrale 6-DOF Zeilkennisbank loader & feedback-query API.
## Leest `res://data/knowledge/sailing_knowledge.json` (gegenereerd uit echte 6-DOF JONSWAP-simulaties)
## zodat lesmodules, widgets, ArrivalScorer, InstructorCoach en het in-app Zeilsimulaties-scherm
## allemaal dezelfde gekwantificeerde kennis en feedbackregels gebruiken.

const DB_PATH := "res://data/knowledge/sailing_knowledge.json"

const MANOEUVRE_ALIASES: Dictionary = {
	"M06": "overstag",
	"M07": "gijp",
	"M11": "hogerwal",
	"M12": "lagerwal",
	"M14": "mob",
}

static var _cache: Dictionary = {}
static var _loaded: bool = false


static func reload_db() -> Dictionary:
	_loaded = false
	_cache = {}
	return load_db()


static func load_db() -> Dictionary:
	if _loaded:
		return _cache
	_loaded = true
	if not FileAccess.file_exists(DB_PATH):
		return {}
	var txt := FileAccess.get_file_as_string(DB_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		_cache = parsed
	return _cache


static func resolve_id(manoeuvre_id: String) -> String:
	var up := manoeuvre_id.strip_edges().to_upper()
	if MANOEUVRE_ALIASES.has(up):
		return str(MANOEUVRE_ALIASES[up])
	return manoeuvre_id.strip_edges().to_lower()


static func get_db_meta() -> Dictionary:
	return load_db().get("meta", {})


static func get_general_tips(category: String = "", wind_key: String = "") -> Array:
	var tips: Array = load_db().get("general_tips", [])
	var out: Array = []
	var cat_l := category.strip_edges().to_lower()
	var wk_l := wind_key.strip_edges().to_lower()
	for t in tips:
		if not (t is Dictionary):
			continue
		if cat_l != "" and cat_l != "alle" and str(t.get("categorie", "")).to_lower() != cat_l:
			continue
		if wk_l != "" and wk_l != "alle":
			var wlist: Array = t.get("wind_bereik", ["alle"])
			var matched := false
			for w in wlist:
				var ws := str(w).to_lower()
				if ws == "alle" or ws == wk_l:
					matched = true
					break
			if not matched:
				continue
		out.append(t)
	return out


static func get_gust_playbook() -> Array:
	return load_db().get("gust_playbook", [])


static func get_manoeuvre(manoeuvre_id: String) -> Dictionary:
	var key := resolve_id(manoeuvre_id)
	var mans: Dictionary = load_db().get("manoeuvres", {})
	if mans.has(key):
		return mans[key]
	var basis: Dictionary = load_db().get("basismodules", {})
	if basis.has(key):
		return basis[key]
	return {}


static func list_manoeuvre_keys() -> Array:
	var mans: Dictionary = load_db().get("manoeuvres", {})
	return mans.keys()


static func list_basismodule_keys() -> Array:
	var basis: Dictionary = load_db().get("basismodules", {})
	return basis.keys()


## Bepaalt het windprofiel ("2_bft", "3_bft", "4_5_bft") uit wind_ms.
static func wind_bucket(wind_ms: float) -> String:
	if wind_ms < 3.8:
		return "2_bft"
	elif wind_ms < 6.3:
		return "3_bft"
	return "4_5_bft"


static func get_wind_profile(manoeuvre_id: String, wind_ms: float) -> Dictionary:
	var m := get_manoeuvre(manoeuvre_id)
	var profiles: Dictionary = m.get("wind_profielen", {})
	var b := wind_bucket(wind_ms)
	return profiles.get(b, {})


## Evalueert alle feedback_rules van een manoeuvre tegen gemeten telemetrie.
## Metrics kan bv. bevatten: min_spd_ms, avg_lee_deg, max_rudder, max_trim_x, trim_x_signed,
## max_heel_deg, hike_lij_frac, gybe_hit, klapgijp, start_spd_ms, end_spd_ms, exit_rud_bias, etc.
## Retourneert gesorteerde Array van Dictionaries (hoogste prioriteit eerst).
static func evaluate_feedback(manoeuvre_id: String, metrics: Dictionary, wind_ms: float = 5.0) -> Array:
	var m := get_manoeuvre(manoeuvre_id)
	var rules: Array = m.get("feedback_rules", [])
	var b := wind_bucket(wind_ms)
	var hits: Array = []

	for rule in rules:
		if not (rule is Dictionary):
			continue
		var wctx := str(rule.get("wind_context", "alle"))
		if wctx != "alle" and wctx != b:
			continue
		var cond: Dictionary = rule.get("conditie", {})
		if _match_cond(cond, metrics):
			hits.append({
				"id": str(rule.get("id", "")),
				"fase": str(rule.get("fase", "")),
				"prioriteit": int(rule.get("prioriteit", 50)),
				"ernst": str(rule.get("ernst", "tip")),
				"kort": str(rule.get("kort", "")),
				"uitleg": str(rule.get("uitleg", "")),
				"herstel": str(rule.get("herstel", "")),
			})

	hits.sort_custom(func(a: Dictionary, b_item: Dictionary) -> bool:
		return int(a["prioriteit"]) > int(b_item["prioriteit"])
	)
	return hits


static func _match_cond(cond: Dictionary, metrics: Dictionary) -> bool:
	if cond.is_empty():
		return false
	for k in cond.keys():
		var spec = cond[k]
		if not metrics.has(k):
			return false
		var val = metrics[k]
		if spec is Dictionary:
			var fval := float(val)
			if spec.has("gt") and not (fval > float(spec["gt"])):
				return false
			if spec.has("gte") and not (fval >= float(spec["gte"])):
				return false
			if spec.has("lt") and not (fval < float(spec["lt"])):
				return false
			if spec.has("lte") and not (fval <= float(spec["lte"])):
				return false
			if spec.has("eq") and not (val == spec["eq"]):
				return false
		else:
			if val != spec:
				return false
	return true
