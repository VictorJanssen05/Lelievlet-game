class_name ArrivalScorer
extends RefCounted
## Beoordeelt een aanleg-, MOB- of overstag-manoeuvre in de "Probeer zelf"-modus van Manoeuvre-Lab.
## Gebruikt de 6-DOF Zeilkennisbank (SailingKnowledge) + diepe trace-analyse (RootCauseAnalyzer).
##
## Volledige Watersport Academy (WSA) 6-niveauschaal (Watersportverbond & Scouting Nederland per 2026):
##   1 = WSA 1 (Instap / Kennismaken)            — t/m 3 Bft, ergens op steiger aankomen
##   2 = WSA 2 (Zelfstandig varen ≈ oud CWO I)   — t/m 3–4 Bft, mikpunt ±6,0 m
##   3 = WSA 3 (Wisselend ≈ oud CWO II)          — t/m 4 Bft, mikpunt ±3,0 m
##   4 = WSA 4 (Gevorderd ≈ oud CWO III)         — t/m 6 Bft, mikpunt ±1,5 m, beheerst (< 0,28 m/s)
##   5 = WSA EV-B (Eigen Vaardigheid B ≈ CWO IV) — instructeursniveau (EZVW), mikpunt ±0,8 m, ≤ 0,18 m/s, strakke trace!
##   6 = WSA EV-C (Eigen Vaardigheid C ≈ CWO V)  — top-/opleidersniveau, mikpunt ±0,4 m, ≤ 0,12 m/s, foutloos!

const SK := preload("res://scripts/academy/sailing_knowledge.gd")
const RCA := preload("res://scripts/academy/root_cause_analyzer.gd")

const WSA_CODES: Dictionary = {
	1: "WSA 1",
	2: "WSA 2",
	3: "WSA 3",
	4: "WSA 4",
	5: "EV-B",
	6: "EV-C",
}

const WSA_LABELS: Dictionary = {
	1: "WSA 1 (Instap)",
	2: "WSA 2 (Basis · ≈ CWO I)",
	3: "WSA 3 (Gevorderd · ≈ CWO II)",
	4: "WSA 4 (Vergevorderd · ≈ CWO III)",
	5: "WSA EV-B (Eigen Vaardigheid B · ≈ CWO IV)",
	6: "WSA EV-C (Eigen Vaardigheid C · ≈ CWO V)",
}

const WSA_DESC: Dictionary = {
	1: "Je bent aangekomen — nu oefenen met rustiger, preciezer en zonder grote aanloopfouten.",
	2: "Zelfstandig en redelijk gecontroleerd! Goed op weg richting WSA 3.",
	3: "Netjes en beheerst uitgevoerd.",
	4: "Strak en zelfstandig onder controle (gevorderd cursistniveau)!",
	5: "Instructeursniveau (EV-B): scherp, reproduceerbaar en zonder aanloopfouten!",
	6: "Topniveau (EV-C): foutloos, superzacht en op de centimeter nauwkeurig!",
}


static func star_text(stars: int) -> String:
	var s := clampi(stars, 1, 5)
	var out := ""
	for i in range(5):
		out += "★" if i < s else "☆"
	return out


## Beoordeelt een aanlegpoging bij een steiger (hogerwal / lagerwal / langs) op WSA 1–4 + EV-B + EV-C.
static func score_dock(m: Dictionary) -> Dictionary:
	var clearance := maxf(0.0, float(m.get("clearance_m", 0.0)))
	var speed_ms := maxf(0.0, float(m.get("speed_ms", 0.0)))
	var normal_ms := maxf(0.0, float(m.get("normal_speed_ms", 0.0)))
	var impact_ms := maxf(0.0, float(m.get("impact_ms", 0.0)))
	var angle_deg := absf(float(m.get("angle_deg", 0.0)))
	var wal := str(m.get("wal", "lager"))
	var main_hoist := float(m.get("main_hoist", 0.0))
	var jib_hoist := float(m.get("jib_hoist", 0.0))
	var hit_count := int(m.get("hit_count", 0))
	var elapsed_s := maxf(0.0, float(m.get("elapsed_s", 0.0)))
	var along_err_m := float(m.get("along_err_m", -1.0))
	var jetty_half_len := maxf(1.0, float(m.get("jetty_half_len", 14.0)))
	var tack_required := bool(m.get("tack_required", false))
	var tack_done := bool(m.get("tack_done", true))
	var end_twa_abs := float(m.get("end_twa_abs_deg", -1.0))
	var wind_ms := float(m.get("wind_ms", 5.0))
	var trace_sum: Dictionary = m.get("trace_summary", {"has_trace": false, "wind_ms": wind_ms})
	var has_tr := bool(trace_sum.get("has_trace", false))
	var tack_count := int(m.get("tack_count", int(trace_sum.get("tack_count", 1 if tack_done else 0))))

	# Effectieve aankomstsnelheid (combineert botsing, loodrechte snelheid en 75% van langs-snelheid)
	var eff_ms := maxf(impact_ms, maxf(normal_ms, speed_ms * 0.75))

	# Hoekfout: bij hogerwal (sliplanding) is ~25°..58° ideaal; bij lagerwal/langs wil je parallel (0°).
	var angle_err := angle_deg
	if wal == "hoger":
		if angle_deg >= 25.0 and angle_deg <= 58.0:
			angle_err = 0.0
		elif angle_deg < 25.0:
			angle_err = 25.0 - angle_deg
		else:
			angle_err = angle_deg - 58.0

	# Snelheidsscore (0..100%)
	var speed_score := clampi(int(round(100.0 - maxf(0.0, eff_ms - 0.10) * 115.0)), 0, 100)

	# Diagnose eerst berekenen zodat grote onderliggende trace-fouten ook meewegen voor EV-B / EV-C!
	var diag := RCA.diagnose_dock(m, trace_sum)
	var diag_items: Array = diag.get("items", [])
	var top_fault_imp := int(diag_items[0]["impact"]) if not diag_items.is_empty() else 0

	# Herkalibreerde 6-niveauschaal (WSA 1 t/m 4 + EV-B + EV-C):
	#   EV-C (6, 5★): <= 0,12 m/s, 0 harde botsingen (<= 0,08), <= 4° hoekfout, <= 0,15 m speling, geen trace-fouten
	#   EV-B (5, 5★): <= 0,18 m/s, impact <= 0,15, <= 7° hoekfout, <= 0,25 m speling, geen grote trace-fouten
	#   WSA 4 (4, 4-5★): <= 0,26 m/s, impact <= 0,25, <= 10° hoekfout, <= 0,45 m speling (≈ oud CWO III)
	#   WSA 3 (3, 4★): <= 0,38 m/s, impact <= 0,38, <= 15° hoekfout, <= 0,75 m speling (≈ oud CWO II)
	#   WSA 2 (2, 2-3★): <= 0,60 m/s, impact <= 0,65, <= 25° hoekfout, <= 1,25 m speling (≈ oud CWO I)
	#   WSA 1 (1, 1-2★): steiger gehaald (ook iets te hard acceptabel t.o.v. 3 m tekort!)
	var wsa := 1
	var stars := 1
	var reached_dock := clearance <= 0.10 or hit_count >= 1
	var sails_ok_lw := (wal == "hoger") or (main_hoist <= 0.25 and jib_hoist <= 0.25)
	if sails_ok_lw and eff_ms <= 0.12 and impact_ms <= 0.08 and angle_err <= 4.0 and clearance <= 0.15 and hit_count == 0 and top_fault_imp < 65:
		wsa = 6
		stars = 5
	elif sails_ok_lw and eff_ms <= 0.18 and impact_ms <= 0.15 and angle_err <= 7.0 and clearance <= 0.25 and hit_count <= 1 and top_fault_imp < 75:
		wsa = 5
		stars = 5
	elif sails_ok_lw and eff_ms <= 0.26 and impact_ms <= 0.25 and angle_err <= 10.0 and clearance <= 0.45 and hit_count <= 1:
		wsa = 4
		stars = 5 if (eff_ms <= 0.20 and clearance <= 0.30) else 4
	elif eff_ms <= 0.38 and impact_ms <= 0.38 and angle_err <= 15.0 and clearance <= 0.75:
		wsa = 3
		stars = 4
	elif eff_ms <= 0.60 and impact_ms <= 0.65 and angle_err <= 25.0 and clearance <= 1.25:
		wsa = 2
		stars = 3 if (eff_ms <= 0.48 and angle_err <= 20.0) else 2
	elif reached_dock and impact_ms <= 0.95 and angle_err <= 25.0 and clearance <= 0.20:
		# Wel bij de steiger aangekomen, zij het iets te hard: acceptabel voor WSA 1 (beter dan ver tekort!)
		wsa = 1
		stars = 2
	else:
		wsa = 1
		stars = 1

	# Hogerwal mikpunt-eisen midden op de steiger (herkalibreerd incl. EV-B & EV-C):
	#   WSA 1: ergens op de steiger    · WSA 2: ±6,0 m    · WSA 3: ±3,0 m
	#   WSA 4: ±1,5 m                  · EV-B: ±0,8 m     · EV-C: ±0,4 m
	if wal == "hoger" and along_err_m >= 0.0:
		if along_err_m > jetty_half_len:
			wsa = 1; stars = 1
		elif along_err_m > 6.0 and wsa > 1:
			wsa = 1; stars = mini(stars, 2)
		elif along_err_m > 3.0 and wsa > 2:
			wsa = 2; stars = mini(stars, 3)
		elif along_err_m > 1.5 and wsa > 3:
			wsa = 3; stars = mini(stars, 4)
		elif along_err_m > 0.8 and wsa > 4:
			wsa = 4; stars = mini(stars, 5)
		elif along_err_m > 0.4 and wsa > 5:
			wsa = 5; stars = 5

	# Kwaliteitspoorten voor EV-B & EV-C (instructeursniveau verdraagt geen 2e overstag, scheef uit de wind strijken of ruime vlaag-eindhoek):
	if wal == "hoger":
		if tack_required and not tack_done:
			wsa = 1; stars = 1
		elif tack_count >= 2 and wsa > 3:
			wsa = 3; stars = mini(stars, 4)
		if end_twa_abs > 36.0 and wsa > 5:
			wsa = 5
	else:
		if has_tr and float(trace_sum.get("main_drop_max_twa_deg", 0.0)) > 28.0 and wsa > 4:
			wsa = 4; stars = mini(stars, 4)
		if along_err_m >= 0.0 and along_err_m > 3.5 and wsa > 4:
			wsa = 4; stars = mini(stars, 4)
		elif along_err_m >= 0.0 and along_err_m > 2.0 and wsa > 5:
			wsa = 5

	var tips: Array[String] = []
	for di in diag_items:
		var line := "%s\n   → Waarom: %s\n   → Tip: %s" % [str(di["headline"]), str(di["why"]), str(di["fix"])]
		tips.append(line)

	if tips.is_empty():
		if wsa >= 6:
			tips.append("Meesterlijk EV-C niveau: foutloze aanloop, superzacht aangekomen en exact op het mikpunt!")
		elif wsa == 5:
			tips.append("Strak EV-B instructeursniveau: beheerst, precies en zonder aanloopfouten!")
		else:
			tips.append("Alles klopte: superzacht aangekomen, nette hoek en exact op het mikpunt!")

	return {
		"kind": "dock",
		"stars": stars,
		"wsa_level": wsa,
		"wsa_code": str(WSA_CODES[wsa]),
		"wsa_label": str(WSA_LABELS[wsa]),
		"summary": str(WSA_DESC[wsa]),
		"feedback_mode": str(diag.get("mode", "polish")),
		"primary_focus": str(diag.get("primary_focus", "top")),
		"diagnosis": diag_items,
		"speed_score_pct": speed_score,
		"eff_speed_ms": eff_ms,
		"speed_ms": speed_ms,
		"normal_speed_ms": normal_ms,
		"impact_ms": impact_ms,
		"angle_err_deg": angle_err,
		"angle_deg": angle_deg,
		"clearance_m": clearance,
		"along_err_m": along_err_m,
		"tack_done": tack_done,
		"tack_count": tack_count,
		"elapsed_s": elapsed_s,
		"tips": tips,
	}


## Beoordeelt een MOB-oppakpoging naast de drenkeling op WSA 1–4 + EV-B + EV-C.
static func score_mob(m: Dictionary) -> Dictionary:
	var dist_m := maxf(0.0, float(m.get("dist_m", 0.0)))
	var speed_ms := maxf(0.0, float(m.get("speed_ms", 0.0)))
	var windward_ok := bool(m.get("windward_ok", true))
	var max_dist_mob := float(m.get("max_dist_mob_m", -1.0))
	var wind_ms := float(m.get("wind_ms", 5.0))
	var elapsed_s := maxf(0.0, float(m.get("elapsed_s", 0.0)))
	var mob_trace: Dictionary = m.get("trace_summary", {"has_trace": false, "wind_ms": wind_ms})

	var speed_score := clampi(int(round(100.0 - maxf(0.0, speed_ms - 0.18) * 95.0)), 0, 100)
	var m_diag := RCA.diagnose_mob(m, mob_trace)
	var m_items: Array = m_diag.get("items", [])
	var top_imp := int(m_items[0]["impact"]) if not m_items.is_empty() else 0

	var compact_evc := (max_dist_mob < 0.0) or (max_dist_mob <= 32.0)
	var compact_evb := (max_dist_mob < 0.0) or (max_dist_mob <= 36.0)
	var wsa := 1
	var stars := 1
	if speed_ms <= 0.22 and dist_m <= 1.0 and windward_ok and compact_evc and top_imp < 65:
		wsa = 6
		stars = 5
	elif speed_ms <= 0.30 and dist_m <= 1.5 and windward_ok and compact_evb and top_imp < 75:
		wsa = 5
		stars = 5
	elif speed_ms <= 0.36 and dist_m <= 1.8 and windward_ok:
		wsa = 4
		stars = 5 if speed_ms <= 0.30 else 4
	elif speed_ms <= 0.48 and dist_m <= 2.3 and windward_ok:
		wsa = 3
		stars = 4
	elif speed_ms <= 0.72 and dist_m <= 2.9:
		wsa = 2
		stars = 3 if windward_ok else 2
	else:
		wsa = 1
		stars = 1

	var tips: Array[String] = []
	for di in m_items:
		tips.append("%s\n   → Waarom: %s\n   → Tip: %s" % [str(di["headline"]), str(di["why"]), str(di["fix"])])
	if tips.is_empty():
		if wsa >= 6:
			tips.append("Meesterlijke EV-C MOB-redding: supercompact, foutloze dwarspeiling en rustig aan loef!")
		elif wsa == 5:
			tips.append("Strakke EV-B MOB-redding: snel afgevallen, compact en rustig aan loef!")
		else:
			tips.append("Perfecte MOB-redding: rustig, dichtbij en aan de goede (loef)zijde!")

	return {
		"kind": "mob",
		"stars": stars,
		"wsa_level": wsa,
		"wsa_code": str(WSA_CODES[wsa]),
		"wsa_label": str(WSA_LABELS[wsa]),
		"summary": str(WSA_DESC[wsa]),
		"feedback_mode": str(m_diag.get("mode", "polish")),
		"primary_focus": str(m_diag.get("primary_focus", "top")),
		"diagnosis": m_items,
		"speed_score_pct": speed_score,
		"eff_speed_ms": speed_ms,
		"speed_ms": speed_ms,
		"normal_speed_ms": 0.0,
		"impact_ms": 0.0,
		"angle_err_deg": 0.0,
		"angle_deg": 0.0,
		"clearance_m": dist_m,
		"elapsed_s": elapsed_s,
		"tips": tips,
	}


## Beoordeelt een overstag-manoeuvre (M06) op 1–5 sterren + WSA 1–4 + EV-B + EV-C.
static func score_tack(m: Dictionary) -> Dictionary:
	var tack_done := bool(m.get("tack_done", false))
	var gybe_hit := bool(m.get("gybe_hit", false))
	var min_spd := maxf(0.0, float(m.get("min_spd_ms", 0.0)))
	var end_spd := maxf(0.0, float(m.get("end_spd_ms", 0.0)))
	var avg_lee := maxf(0.0, float(m.get("avg_lee_deg", 0.0)))
	var max_rud := clampf(absf(float(m.get("max_rudder", 0.5))), 0.0, 1.0)
	var max_trim_x := absf(float(m.get("max_trim_x", 0.0)))
	var trim_x_signed := float(m.get("trim_x_signed", max_trim_x))
	var max_heel := absf(float(m.get("max_heel_deg", 0.0)))
	var wind_ms := float(m.get("wind_ms", 5.0))
	var elapsed_s := maxf(0.0, float(m.get("elapsed_s", 0.0)))

	var speed_score := clampi(int(round(clampf(min_spd / 0.72, 0.0, 1.0) * 100.0)), 0, 100)

	var wsa := 1
	var stars := 1
	var tips: Array[String] = []

	if not tack_done:
		wsa = 1
		stars = 1
		tips.append("De overstag is nog niet voltooid — stuur rustig door de wind naar de andere boeg.")
	else:
		var pts := 0.0
		if min_spd >= 0.66:
			pts += 2.0
		elif min_spd >= 0.55:
			pts += 1.3
		elif min_spd >= 0.38:
			pts += 0.7

		if avg_lee <= 5.5:
			pts += 1.7
		elif avg_lee <= 7.5:
			pts += 1.4
		elif avg_lee <= 10.5:
			pts += 1.0
		elif avg_lee <= 13.5:
			pts += 0.5

		if max_rud <= 0.68:
			pts += 0.8
		elif max_rud <= 0.78:
			pts += 0.6
		elif max_rud <= 0.90:
			pts += 0.3

		var trim_ok := (max_trim_x <= 0.25) if wind_ms < 6.3 else (trim_x_signed <= 0.20 and trim_x_signed >= -0.45)
		var trim_mid := (max_trim_x <= 0.45) if wind_ms < 6.3 else (trim_x_signed <= 0.35 and trim_x_signed >= -0.60)
		if trim_ok:
			pts += 0.7
		elif trim_mid:
			pts += 0.3

		if max_heel > 12.0:
			pts -= 0.4
		if gybe_hit:
			pts -= 1.5

		if pts >= 5.0 and min_spd >= 0.66 and avg_lee <= 5.5 and max_heel <= 8.5 and not gybe_hit:
			wsa = 6; stars = 5
		elif pts >= 4.5 and min_spd >= 0.58 and avg_lee <= 7.0 and max_heel <= 10.5 and not gybe_hit:
			wsa = 5; stars = 5
		elif pts >= 3.9:
			wsa = 4; stars = 5 if pts >= 4.2 else 4
		elif pts >= 3.1:
			wsa = 3; stars = 4
		elif pts >= 2.1:
			wsa = 2; stars = 3
		elif pts >= 1.3:
			wsa = 2; stars = 2
		else:
			wsa = 1; stars = 1

		var eval_metrics := {
			"min_spd_ms": min_spd,
			"end_spd_ms": end_spd,
			"avg_lee_deg": avg_lee,
			"max_rudder": max_rud,
			"max_trim_x": max_trim_x,
			"trim_x_signed": trim_x_signed,
			"max_heel_deg": max_heel,
			"gybe_hit": gybe_hit,
		}
		for hit in SK.evaluate_feedback("overstag", eval_metrics, wind_ms):
			tips.append("%s — %s" % [str(hit["kort"]), str(hit["herstel"])])
			if tips.size() >= 3:
				break

	if tips.is_empty():
		tips.append("Top overstag (%s): boot vlak, rustig roer, juiste gewichtsbalans en minimaal verlijeren!" % str(WSA_CODES[wsa]))

	return {
		"kind": "tack",
		"stars": stars,
		"wsa_level": wsa,
		"wsa_code": str(WSA_CODES[wsa]),
		"wsa_label": str(WSA_LABELS[wsa]),
		"summary": str(WSA_DESC[wsa]),
		"feedback_mode": "root_cause" if stars <= 3 else "polish",
		"primary_focus": "overstag",
		"speed_score_pct": speed_score,
		"eff_speed_ms": min_spd,
		"speed_ms": end_spd,
		"normal_speed_ms": 0.0,
		"impact_ms": 0.0,
		"angle_err_deg": avg_lee,
		"angle_deg": avg_lee,
		"clearance_m": 0.0,
		"elapsed_s": elapsed_s,
		"tips": tips,
	}
