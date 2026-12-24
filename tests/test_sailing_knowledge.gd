extends SceneTree
## Headless unit test voor de 6-DOF Zeilkennisbank (SailingKnowledge + KnowledgeBrowser + Overstag-koppeling).
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_sailing_knowledge.gd

const SK := preload("res://scripts/academy/sailing_knowledge.gd")
const KnowledgeBrowser := preload("res://scripts/academy/knowledge_browser.gd")

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("=== Zeilkennisbank (SailingKnowledge & KnowledgeBrowser) Test ===")

	var db := SK.reload_db()
	_assert(not db.is_empty(), "sailing_knowledge.json laadt zonder fouten")
	var meta := SK.get_db_meta()
	_assert(int(meta.get("total_runs", 0)) == 1118, "Database bevat alle 1118 6-DOF simulaties (%d)" % int(meta.get("total_runs", 0)))
	_assert(int(meta.get("nan_count", -1)) == 0, "Geen enkele simulatie liep vast met NaN")

	# Algemene tips & filters
	var all_tips := SK.get_general_tips()
	_assert(all_tips.size() >= 15, "Algemene zeilkennis bevat >= 15 concrete tips (%d)" % all_tips.size())
	var roer_tips := SK.get_general_tips("roer")
	_assert(roer_tips.size() >= 3, "Filter categorie 'roer' werkt (%d tips)" % roer_tips.size())
	var wind5_tips := SK.get_general_tips("", "4_5_bft")
	_assert(wind5_tips.size() >= 10, "Filter windkracht '4_5_bft' werkt (%d tips)" % wind5_tips.size())

	# Windvlagen-playbook
	var gusts := SK.get_gust_playbook()
	_assert(gusts.size() >= 5, "Windvlagen-playbook bevat >= 5 concrete scenario's (%d)" % gusts.size())

	# Alle 5 manoeuvres + 3 basismodules aanwezig
	for k in ["overstag", "gijp", "hogerwal", "lagerwal", "mob", "M06", "M07", "M11", "M12", "M14"]:
		var m := SK.get_manoeuvre(k)
		_assert(not m.is_empty(), "Manoeuvre/alias '%s' gevonden in kennisbank" % k)
	for bk in ["basis_boei_rondje", "basis_driehoek", "basis_achtje"]:
		var bm := SK.get_manoeuvre(bk)
		_assert(not bm.is_empty() and (bm.get("kernlessen", []) as Array).size() >= 3, "Basismodule '%s' heeft >= 3 kernlessen" % bk)

	# Windprofiel-routing
	_assert(SK.wind_bucket(3.0) == "2_bft", "3,0 m/s -> 2_bft")
	_assert(SK.wind_bucket(5.0) == "3_bft", "5,0 m/s -> 3_bft")
	_assert(SK.wind_bucket(7.5) == "4_5_bft", "7,5 m/s -> 4_5_bft")
	var wp5 := SK.get_wind_profile("M06", 7.5)
	_assert(str(wp5.get("advies", "")).find("achteren") != -1, "4–5 Bft overstag-advies adviseert licht achterin")

	# Feedback-evaluatie (Overstag, Gijp, Hogerwal, Lagerwal, MOB)
	var ov_bad := SK.evaluate_feedback("overstag", {
		"min_spd_ms": 0.35, "max_rudder": 0.95, "avg_lee_deg": 14.0, "max_heel_deg": 15.0, "trim_x_signed": 0.65, "gybe_hit": false
	}, 7.5)
	_assert(ov_bad.size() >= 4, "Slechte 4–5 Bft overstag triggert >= 4 kennisbank-regels (%d)" % ov_bad.size())
	var found_heel_tip := false
	var found_trim5_tip := false
	for h in ov_bad:
		if str(h["id"]) == "OV-07":
			found_heel_tip = true
		if str(h["id"]) == "OV-06":
			found_trim5_tip = true
	_assert(found_heel_tip, "Hoge helling bij overstag triggert zwaard-verlijeren regel (OV-07)")
	_assert(found_trim5_tip, "Voorin zitten bij 4–5 Bft triggert golven-trim regel (OV-06)")

	var gp_bad := SK.evaluate_feedback("gijp", {"klapgijp": true, "broach_overshoot_deg": 7.0, "max_heel_deg": 15.0}, 7.5)
	_assert(gp_bad.size() == 3, "Slechte gijp triggert 3 regels (klapgijp + broach + helling)")
	var lw_bad := SK.evaluate_feedback("lagerwal", {"angle_err_deg": 45.0, "normal_speed_ms": 0.85}, 5.0)
	_assert(lw_bad.size() == 2, "Te laat opdraaien lagerwal triggert 2 regels")
	var mob_bad := SK.evaluate_feedback("mob", {"windward_ok": false, "speed_ms": 0.80, "max_dist_mob_m": 42.0}, 5.0)
	_assert(mob_bad.size() == 3, "Slechte MOB triggert 3 regels (lij + te snel + niet compact)")

	# ArrivalScorer.score_tack koppeling aan kennisbank
	var sc_bad := ArrivalScorer.score_tack({
		"tack_done": true, "gybe_hit": false, "min_spd_ms": 0.38, "end_spd_ms": 0.62,
		"avg_lee_deg": 14.5, "max_rudder": 0.96, "max_trim_x": 0.65, "trim_x_signed": 0.65,
		"max_heel_deg": 15.0, "wind_ms": 7.5, "elapsed_s": 20.0,
	})
	_assert(int(sc_bad["stars"]) <= 2 and (sc_bad["tips"] as Array).size() >= 2 and (sc_bad["tips"] as Array).size() <= 3, "score_tack gebruikt max 3 kennisbank-tips bij slechte 4–5 Bft overstag (%d★, %d tips)" % [int(sc_bad["stars"]), (sc_bad["tips"] as Array).size()])

	# Causale foutketens & triage opgeslagen in kennisbank
	var cm: Dictionary = db.get("causal_impact_matrix", {})
	var chains: Array = cm.get("causal_chains", [])
	_assert(chains.size() >= 20, "Kennisbank bevat >= 20 causale foutketens (%d)" % chains.size())
	_assert((db.get("wsa_diploma_niveaus", []) as Array).size() == 6, "Kennisbank bevat alle 6 WSA-niveaus incl. EV-B en EV-C")
	_assert(cm.has("mob") and (cm["mob"] as Dictionary).has("all_bad_ablation_50"), "Kennisbank bevat MOB ablatie-matrix")
	_assert(int((cm.get("triage_regels", {}) as Dictionary).get("max_feedback_punten", 0)) == 3, "Triage-regel max_feedback_punten = 3 opgeslagen in kennisbank")

	# KnowledgeBrowser UI instanciëren & door alle tabs klikken
	var kb := KnowledgeBrowser.new()
	root.add_child(kb)
	for td in KnowledgeBrowser.TABS:
		kb._active_tab = str(td[0])
		kb._refresh()
		_assert(kb._content.get_child_count() > 0, "KnowledgeBrowser tab '%s' rendert kaarten (%d)" % [str(td[0]), kb._content.get_child_count()])
	kb.queue_free()

	print("=== DONE: %d failure(s) ===" % _failures)
	quit(0 if _failures == 0 else 1)
