class_name InstructorCoach
extends RefCounted
## WP-2.2 — Kindvriendelijke instructeur voor de "Nu jij!"-oefenmodus.
##
## Pure logica (geen nodes, geen UI, direct headless te testen):
##   - Leest `oefen_criteria` uit een manoeuvre-definitie (met defaults per id).
##   - Geeft geprioriteerde live Nederlandse tips met cooldown zodat ze niet flikkeren.
##   - Houdt een stappen-checklist, pogingenteller (0..doel_pogingen, standaard 3) en badge bij.

const TIP_COOLDOWN_S := 2.8
const ALL_KOERSEN: Array[String] = [
	"in de wind",
	"aan de wind",
	"halve wind",
	"ruime wind",
	"voor de wind",
]

var definition: Dictionary = {}
var criteria: Dictionary = {}
var attempts_done: int = 0
var attempts_target: int = 3
var badge_earned: bool = false
var checklist: Array[Dictionary] = []
var current_tip: String = ""
var current_tip_kind: String = "tip" # "tip" | "warn" | "good"
var status_message: String = ""

var _tip_cooldown: float = 0.0
var _last_tip_id: String = ""
var _hold_timer: float = 0.0
var _koers_timers: Dictionary = {}
var _trim_timer: float = 0.0
var _bail_timer: float = 0.0
var _saw_water_or_bail: bool = false


func _init(manoeuvre_def: Dictionary = {}) -> void:
	reset(manoeuvre_def)


func reset(manoeuvre_def: Dictionary = {}) -> void:
	definition = manoeuvre_def.duplicate(true) if not manoeuvre_def.is_empty() else {}
	var mid := str(definition.get("id", "M06")).to_upper()
	var defaults := _default_criteria_for(mid)
	var raw_crit: Variant = definition.get("oefen_criteria", {})
	criteria = defaults.duplicate(true)
	if raw_crit is Dictionary:
		for k in (raw_crit as Dictionary).keys():
			criteria[k] = (raw_crit as Dictionary)[k]

	attempts_target = maxi(1, int(criteria.get("doel_pogingen", 3)))
	attempts_done = 0
	badge_earned = false
	current_tip = ""
	current_tip_kind = "tip"
	status_message = ""
	_tip_cooldown = 0.0
	_last_tip_id = ""
	_reset_timers()
	_rebuild_checklist()


func restart_attempt() -> void:
	_reset_timers()
	status_message = ""
	_tip_cooldown = 0.0
	_rebuild_checklist()


func _reset_timers() -> void:
	_hold_timer = 0.0
	_koers_timers.clear()
	_trim_timer = 0.0
	_bail_timer = 0.0
	_saw_water_or_bail = false


func _rebuild_checklist() -> void:
	checklist.clear()
	var raw: Variant = criteria.get("stappen_checklist", [])
	if raw is Array and not (raw as Array).is_empty():
		for item in (raw as Array):
			if item is Dictionary:
				checklist.append({
					"id": str(item.get("id", "")),
					"label": str(item.get("label", "")),
					"done": false,
				})
		return

	# Standaard checklist per type / manoeuvre
	var ctype := str(criteria.get("type", "manoeuvre_event"))
	match ctype:
		"hold_all_koersen":
			for k in ALL_KOERSEN:
				checklist.append({"id": k, "label": k.capitalize(), "done": false})
		"hold_koers":
			var target_k := str(criteria.get("koers", "halve wind"))
			var hold_s := int(round(float(criteria.get("hold_s", 5.0))))
			checklist.append({"id": "koers", "label": "Koers: %s" % target_k, "done": false})
			checklist.append({"id": "hold", "label": "%d s rustig houden" % hold_s, "done": false})
		"good_trim":
			var hold_s := int(round(float(criteria.get("hold_s", 10.0))))
			checklist.append({"id": "geen_klapper", "label": "Geen klapperend zeil", "done": false})
			checklist.append({"id": "geen_stall", "label": "Niet overtrokken", "done": false})
			checklist.append({"id": "trim_tijd", "label": "%d s mooie trim" % hold_s, "done": false})
		"no_capsize_bail":
			var hold_s := int(round(float(criteria.get("hold_s", 15.0))))
			checklist.append({"id": "overeind", "label": "%d s overeind blijven" % hold_s, "done": false})
			checklist.append({"id": "hozen", "label": "Hozen (L) bij water", "done": false})
		"quiz_onderdelen", "bpr_quiz":
			checklist.append({"id": "quiz", "label": "Vragen goed beantwoorden", "done": false})
		_:
			var ev := str(criteria.get("event", "overstag"))
			match ev:
				"overstag":
					checklist.append({"id": "vaart", "label": "Voldoende vaart maken", "done": false})
					checklist.append({"id": "door_de_wind", "label": "Boeg door de wind", "done": false})
					checklist.append({"id": "nieuwe_boeg", "label": "Op nieuwe boeg varen", "done": false})
				"gijp":
					checklist.append({"id": "ruim", "label": "Ruime / voor de wind", "done": false})
					checklist.append({"id": "schoot_in", "label": "Grootschoot eerst inhalen", "done": false})
					checklist.append({"id": "gijp_ok", "label": "Netjes gegijpt (geen klap)", "done": false})
				"oploeven":
					checklist.append({"id": "loef", "label": "Minstens 20° oploeven", "done": false})
					checklist.append({"id": "schoot", "label": "Schoten aanhalen", "done": false})
				"afvallen":
					checklist.append({"id": "val_af", "label": "Minstens 20° afvallen", "done": false})
					checklist.append({"id": "schoot", "label": "Schoten vieren", "done": false})
				"opstoppen":
					checklist.append({"id": "vaart", "label": "Eerst vaart maken", "done": false})
					checklist.append({"id": "opstop", "label": "In de wind stilvallen", "done": false})
				"bijliggen":
					checklist.append({"id": "fok_bak", "label": "Fok over zetten (F)", "done": false})
					checklist.append({"id": "stil", "label": "Rustig dwars stilliggen", "done": false})
				_:
					checklist.append({"id": "uitvoeren", "label": "Manoeuvre uitvoeren", "done": false})


static func _default_criteria_for(mid: String) -> Dictionary:
	match mid:
		"M01":
			return {"doel_pogingen": 3, "type": "quiz_onderdelen"}
		"M02":
			return {"doel_pogingen": 3, "type": "hold_koers", "koers": "halve wind", "hold_s": 5.0}
		"M03":
			return {"doel_pogingen": 1, "type": "hold_all_koersen", "hold_s": 5.0}
		"M04":
			return {"doel_pogingen": 3, "type": "manoeuvre_event", "event": "oploeven"}
		"M05":
			return {"doel_pogingen": 3, "type": "good_trim", "hold_s": 10.0}
		"M06":
			return {"doel_pogingen": 3, "type": "manoeuvre_event", "event": "overstag", "min_snelheid_kn": 0.0}
		"M07":
			return {"doel_pogingen": 3, "type": "manoeuvre_event", "event": "gijp", "max_klapgijp": true}
		"M08":
			return {"doel_pogingen": 3, "type": "manoeuvre_event", "event": "overstag", "min_snelheid_kn": 0.0}
		"M09":
			return {"doel_pogingen": 3, "type": "manoeuvre_event", "event": "opstoppen"}
		"M10":
			return {"doel_pogingen": 3, "type": "manoeuvre_event", "event": "bijliggen"}
		"M15":
			return {"doel_pogingen": 3, "type": "no_capsize_bail", "hold_s": 15.0}
		"M16":
			return {"doel_pogingen": 3, "type": "bpr_quiz"}
		_:
			return {"doel_pogingen": 3, "type": "manoeuvre_event", "event": "overstag", "min_snelheid_kn": 0.0}


## Berekent de hoogst geprioriteerde live tip zonder cooldown-mutatie.
## Retourneert `{ "id": String, "text": String, "kind": "tip"|"warn"|"good" }` of `{}`.
func get_live_tips(phys: BoatPhysics, _env: EnvState, inp: Dictionary, detector: ManoeuvreDetector) -> Dictionary:
	if phys == null:
		return {}

	var koers_idx := detector.koers if detector != null else ManoeuvreDetector._koers_zonder_hysterese(absf(phys.twa_deg))
	var koers_str := ManoeuvreDetector.koers_naam(koers_idx)
	var in_wind := (koers_idx == ManoeuvreDetector.Koers.IN_DE_WIND)
	var is_tacking := detector.bezig_met_overstag if detector != null else false
	var fok_bak := phys.fok_staat_bak(str(inp.get("jib_mode", "normal")))
	var tel: Dictionary = phys.telemetry

	# 1. Vollopen (hoogste prioriteit — veiligheid)
	var water_kg := phys.hydro.water_in_boat_kg if phys.hydro != null else 0.0
	if phys.flooded or water_kg > 25.0:
		return {"id": "water", "kind": "warn", "text": "Er staat water in de boot! Druk op L om te hozen."}

	# 2. Te veel helling
	if absf(rad_to_deg(phys.phi)) > 24.0:
		return {"id": "heel", "kind": "warn", "text": "Veel helling! Vier je grootschoot een stukje en ga op het dolboord zitten."}

	# 3. Veel drift met zwaard omhoog (bij aan/halve wind)
	if phys.board < 0.3 and absf(rad_to_deg(phys.leeway)) > 12.0 and (koers_str == "aan de wind" or koers_str == "halve wind"):
		return {"id": "board_up", "kind": "warn", "text": "Je verlijert sterk — zet het midzwaard naar beneden (Z)!"}

	# 4. Te veel roer (buiten overstag)
	if absf(phys.rudder) > 0.78 and not is_tacking:
		return {"id": "rudder", "kind": "tip", "text": "Je stuurt te hard, het roer remt nu af — iets rustiger sturen!"}

	# 5. Grootzeil bakt door fok
	if float(tel.get("vlm_main_backwind", 0.0)) > 0.35:
		return {"id": "backwind", "kind": "tip", "text": "De fok staat te strak — vier de fokkeschoot iets zodat de spleet openblijft!"}

	# 6. Grootzeil klappert
	if phys.flap > 0.35 or float(tel.get("vlm_main_luff_front", 0.0)) > 0.4:
		return {"id": "main_flap", "kind": "tip", "text": "Je voorlijk wappert — trek je grootschoot iets aan!"}

	# 7. Fok klappert
	if phys.jflap > 0.35 and not fok_bak:
		return {"id": "jib_flap", "kind": "tip", "text": "Je fok klappert — haal je fokkeschoot iets aan!"}

	# 8. Zeil overtrokken (niet in de wind)
	if phys.stall_main and not in_wind:
		return {"id": "stall_main", "kind": "tip", "text": "Je grootzeil staat te strak — vier de grootschoot een beetje!"}

	# 9. Goede spleetwerking (positieve feedback)
	if float(tel.get("vlm_slot_upwash_jib_deg", 0.0)) > 1.5 and not phys.stall_main and phys.flap <= 0.35 and phys.jflap <= 0.35:
		return {"id": "slot_good", "kind": "good", "text": "Mooie zeiltrim — fok en grootzeil werken goed samen!"}

	return {}


## Werkt live tips, checklist en pogingenteller bij.
## Geef `det_events` mee als de caller zelf al `detector.pop_events()` aanroept;
## laat `null` om automatisch uit `detector` te lezen.
func update(phys: BoatPhysics, env: EnvState, inp: Dictionary, detector: ManoeuvreDetector, dt: float, det_events: Variant = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var events: Array = []
	if det_events is Array:
		events = det_events
	elif detector != null:
		events = detector.pop_events()

	# 1. Live tip met cooldown (voorkomt flikkeren; waarschuwingen mogen direct doorbreken)
	_tip_cooldown = maxf(0.0, _tip_cooldown - dt)
	var tip := get_live_tips(phys, env, inp, detector)
	if not tip.is_empty():
		var tid := str(tip["id"])
		var tkind := str(tip["kind"])
		var is_urgent := (tkind == "warn" and current_tip_kind != "warn")
		if current_tip == "" or is_urgent or _tip_cooldown <= 0.0:
			var changed := (tid != _last_tip_id or current_tip != str(tip["text"]))
			_last_tip_id = tid
			current_tip = str(tip["text"])
			current_tip_kind = tkind
			_tip_cooldown = TIP_COOLDOWN_S
			if changed:
				out.append({"type": "tip", "id": tid, "kind": tkind, "text": current_tip})

	# 2. Voortgang & checklist op basis van criteria["type"]
	var ctype := str(criteria.get("type", "manoeuvre_event"))
	var koers_idx := detector.koers if detector != null else ManoeuvreDetector._koers_zonder_hysterese(absf(phys.twa_deg))
	var koers_str := ManoeuvreDetector.koers_naam(koers_idx)
	var speed_ms := sqrt(phys.u * phys.u + phys.v * phys.v) if phys != null else 0.0

	match ctype:
		"manoeuvre_event":
			_update_manoeuvre_event(phys, inp, detector, koers_str, speed_ms, events, out)
		"hold_koers":
			var target_k := str(criteria.get("koers", "halve wind"))
			var hold_s := maxf(0.5, float(criteria.get("hold_s", 5.0)))
			if koers_str == target_k:
				_mark_checklist("koers", true)
				_hold_timer += dt
				if _hold_timer >= hold_s:
					_hold_timer = 0.0
					_mark_checklist("hold", true)
					_record_attempt_success("Goed %s gevaren!" % target_k, out)
			else:
				_hold_timer = maxf(0.0, _hold_timer - dt * 0.5)
		"hold_all_koersen":
			var hold_s := maxf(0.5, float(criteria.get("hold_s", 5.0)))
			_koers_timers[koers_str] = float(_koers_timers.get(koers_str, 0.0)) + dt
			var all_done := true
			for k in ALL_KOERSEN:
				var ok := float(_koers_timers.get(k, 0.0)) >= hold_s
				if ok:
					_mark_checklist(k, true)
				else:
					all_done = false
			if all_done:
				_koers_timers.clear()
				_record_attempt_success("Alle 5 zeilkoersen gehad! Top!", out)
		"good_trim":
			var hold_s := maxf(0.5, float(criteria.get("hold_s", 10.0)))
			if phys != null:
				var no_flap := phys.flap <= 0.25 and phys.jflap <= 0.30
				var no_stall := not phys.stall_main
				if no_flap:
					_mark_checklist("geen_klapper", true)
				if no_stall:
					_mark_checklist("geen_stall", true)
				if no_flap and no_stall and speed_ms > 0.6:
					_trim_timer += dt
					if _trim_timer >= hold_s:
						_trim_timer = 0.0
						_mark_checklist("trim_tijd", true)
						_record_attempt_success("Mooie trim vastgehouden!", out)
				else:
					_trim_timer = maxf(0.0, _trim_timer - dt * 0.5)
		"no_capsize_bail":
			var hold_s := maxf(0.5, float(criteria.get("hold_s", 15.0)))
			if phys != null:
				if absf(rad_to_deg(phys.phi)) > 65.0:
					_bail_timer = 0.0
					status_message = "Omgeslagen! Vier eerder je grootschoot in een vlaag."
					out.append({"type": "attempt_fail", "text": status_message})
				else:
					var water_kg := phys.hydro.water_in_boat_kg if phys.hydro != null else 0.0
					if water_kg > 15.0 or bool(inp.get("bailing", false)):
						_saw_water_or_bail = true
						_mark_checklist("hozen", true)
					_bail_timer += dt
					if _bail_timer >= hold_s:
						_bail_timer = 0.0
						_mark_checklist("overeind", true)
						_record_attempt_success("Goed overeind gebleven!", out)
		"quiz_onderdelen", "bpr_quiz", "dock_target", "mob_target":
			pass # Wordt via record_quiz_pass() / DockChecker bijgewerkt

	return out


func _update_manoeuvre_event(
	phys: BoatPhysics,
	inp: Dictionary,
	detector: ManoeuvreDetector,
	koers_str: String,
	speed_ms: float,
	events: Array,
	out: Array[Dictionary]
) -> void:
	var target_ev := str(criteria.get("event", "overstag"))
	var min_kn := float(criteria.get("min_snelheid_kn", 0.0))
	var max_klap := bool(criteria.get("max_klapgijp", true))

	# Live tussentijdse checklist-vinkjes
	if target_ev == "overstag":
		if speed_ms > 0.8:
			_mark_checklist("vaart", true)
		if detector != null and detector.bezig_met_overstag:
			_mark_checklist("door_de_wind", true)
	elif target_ev == "gijp":
		if koers_str == "ruime wind" or koers_str == "voor de wind":
			_mark_checklist("ruim", true)
		if phys != null and float(inp.get("sheet", phys.sheet)) <= 0.45:
			_mark_checklist("schoot_in", true)
	elif target_ev == "opstoppen":
		if speed_ms > 1.0:
			_mark_checklist("vaart", true)
	elif target_ev == "bijliggen":
		if phys != null and phys.fok_staat_bak(str(inp.get("jib_mode", "normal"))):
			_mark_checklist("fok_bak", true)

	for ev in events:
		if not (ev is Dictionary):
			continue
		var ev_type := str(ev.get("type", ""))
		if target_ev == "overstag":
			if ev_type == "overstag":
				var min_s_kn := float(ev.get("min_snelheid_ms", speed_ms)) * 1.94384
				if min_kn <= 0.0 or min_s_kn >= min_kn:
					_mark_checklist("nieuwe_boeg", true)
					_record_attempt_success("Knap overstag gegaan!", out)
				else:
					status_message = "Bijna! Je snelheid zakte onder %.1f kn. Eerst iets meer vaart maken." % min_kn
					out.append({"type": "attempt_fail", "text": status_message})
			elif ev_type == "overstag_mislukt":
				status_message = "Wending mislukt — eerst vaart maken en rustig door de wind sturen."
				out.append({"type": "attempt_fail", "text": status_message})
		elif target_ev == "gijp":
			if ev_type == "gijp":
				_mark_checklist("gijp_ok", true)
				_record_attempt_success("Netjes gegijpt zonder klap!", out)
			elif ev_type == "klapgijp":
				if max_klap:
					status_message = "Klapgijp! Haal de grootschoot eerst strak in voordat de giek overgaat."
					out.append({"type": "attempt_fail", "text": status_message})
				else:
					_mark_checklist("gijp_ok", true)
					_record_attempt_success("Gegijpt!", out)
		elif ev_type == target_ev:
			_record_attempt_success("Goed uitgevoerd: %s!" % target_ev, out)


## Helper voor quiz-oefeningen (M01 onderdelen, M16 BPR).
func record_quiz_pass(msg: String = "Goed beantwoord!") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_mark_checklist("quiz", true)
	_record_attempt_success(msg, out)
	return out


func get_progress_text() -> String:
	if badge_earned:
		return "Badge behaald! (%d / %d)" % [attempts_done, attempts_target]
	return "Pogingen: %d / %d" % [attempts_done, attempts_target]


func _mark_checklist(item_id: String, done: bool) -> void:
	for item in checklist:
		if str(item.get("id", "")) == item_id:
			item["done"] = done
			return


func _record_attempt_success(msg: String, out: Array[Dictionary]) -> void:
	attempts_done = mini(attempts_done + 1, attempts_target)
	for item in checklist:
		item["done"] = true
	status_message = msg
	out.append({
		"type": "attempt_success",
		"text": msg,
		"attempts_done": attempts_done,
		"attempts_target": attempts_target,
	})
	if attempts_done >= attempts_target and not badge_earned:
		badge_earned = true
		status_message = "Badge behaald! Goed gedaan!"
		out.append({
			"type": "badge_earned",
			"text": status_message,
			"attempts_done": attempts_done,
			"attempts_target": attempts_target,
		})
	SpelerProfiel.les_klaar(str(definition.get("id", "")), 0, badge_earned)      # hoort bij je eigen vlet
	# Reset vinkjes voor de volgende poging zolang badge nog niet behaald is
	if not badge_earned and str(criteria.get("type", "")) != "quiz_onderdelen" and str(criteria.get("type", "")) != "bpr_quiz":
		_rebuild_checklist()
