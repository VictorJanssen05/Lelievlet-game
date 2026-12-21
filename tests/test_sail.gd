extends SceneTree
## Comprehensive 42-assertion Maritime Engineering Validation Suite for Scouting Lelievlet (Godot 4.8):
##  0. Performance: VLM 32x32 + 102-tri indexed waterline-clipped hydrostatics
##  1. Static Rest Equilibrium, Exact Naval Stability (BM_T, GM_T) & Crew Count (2 vs 4 scouts)
##  2. Full Polar Speed Matrix vs VletSim polair_log.txt (3 / 4 / 5 Bft, TWA 55 / 90 / 135 / 160 deg)
##  3. Arvel Gentry Slot Effect & Wilkinson (1984) Round-Mast Separation Bubble Suppression
##  4. Kirchhoff-Leishman-Beddoes Trailing-Edge Separation, Viola LE Suction & Partial-Sail Luffing
##  5. Apparent Wind & Leeway ("verlijeren" -> forward AWA shift + wrong-side inflow/backwinding)
##  6. Dynamic Boom/Gaff, Sheet Tensions, Accidental Gybe ("klapgijp"), Boom-in-Water & Fine Trims
##  7. 3D Crew Fore/Aft Weight Trim -> Bow-down "blok" vs Balanced vs Stern "spiegel" Drag
##  8. Crew Hiking, Gunwale Flooding, Analytical Free-Surface Effect (FSC = I_fs/V), Bailing & Rudder Vent
##  9. Gerstner 3D Wave Orbital Kinematics & Keuning/ORC Effective Draft (Te)
## 10. Centreboard Leeway, In-Irons Stop, Backed Jib Bearing Off & 4 Bft Stability

var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		print("  [PASS] ", msg)
	else:
		print("  [FAIL] ", msg)
		_failures += 1


func _make_sim(wind: float, with_gusts: bool = false) -> Dictionary:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(225.0)
	env.wind_base_from = env.wind_from
	env.wind_speed = wind
	env.gust_enabled = with_gusts
	env.sim_time = 0.0
	env.rebuild_waves()

	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")

	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	return {"env": env, "model": model, "phys": phys}


func _sim(twa_deg: float, sheet: float, jib_sheet: float, wind: float, opts: Dictionary = {}) -> Dictionary:
	var ctx := _make_sim(wind)
	var env: EnvState = ctx["env"]
	var phys: BoatPhysics = ctx["phys"]

	var h_target := deg_to_rad(225.0 + twa_deg)
	var crew_trim_x: float = float(opts.get("crew_trim_x", 0.0))
	var crew_hike_z: float = float(opts.get("crew_hike_z", 0.0))
	var crew_count: int = int(opts.get("crew_count", 2))
	phys.crew_trim_x = crew_trim_x
	phys.crew_hike_z = crew_hike_z
	phys.crew_count = crew_count
	phys.reset_state(0.0, 0.0, h_target)
	if opts.has("v0"):
		phys.u = float(opts["v0"])

	var secs: int = int(opts.get("secs", 24))
	var free_steer: bool = bool(opts.get("free", false))
	var jib_mode: String = str(opts.get("mode", "normal"))
	var board_val: float = float(opts.get("board", 1.0))
	var fixed_rudder: float = float(opts.get("rudder", 0.0))
	var piekeval: float = float(opts.get("piekeval", 0.55))
	var outhaul: float = float(opts.get("outhaul", 0.50))
	var jib_lead: float = float(opts.get("jib_lead", 0.45))
	var auto_hike: bool = bool(opts.get("auto_hike", true))
	var bailing: bool = bool(opts.get("bailing", false))

	var dt := 1.0 / 60.0
	var steps := secs * 60
	var err_i := 0.0
	var sum_v := 0.0; var sum_lee := 0.0; var sum_heel := 0.0; var sum_heel_signed := 0.0; var sum_pitch := 0.0
	var sum_upwash := 0.0; var sum_downwash := 0.0; var sum_drive := 0.0; var sum_fsep := 0.0; var sum_mast_b := 0.0
	var sum_dp_f := 0.0; var sum_dp_b := 0.0; var sum_lf_f := 0.0; var sum_lf_b := 0.0
	var sum_rbow := 0.0; var sum_rtr := 0.0; var sum_rtot := 0.0
	var sum_awa := 0.0; var sum_twa := 0.0; var sum_lee_shift := 0.0
	var sum_t_main := 0.0; var sum_t_jib := 0.0; var sum_tt_f := 0.0; var sum_tt_b := 0.0
	var sum_te := 0.0; var sum_vmg := 0.0
	var n_acc := 0
	var max_heel := 0.0; var max_vent := 0.0
	var cum_turned := 0.0; var max_turned := 0.0

	for i in range(steps):
		var hdg := phys.get_compass_heading()
		var err := atan2(sin(h_target - hdg), cos(h_target - hdg))
		err_i = clampf(err_i + err * dt, -0.6, 0.6)
		var rud := fixed_rudder if free_steer else phys.pilot_helm(err * 2.6 + err_i * 1.1 + phys.r * 1.4)
		var out := phys.step({
			"rudder": rud,
			"sheet": sheet,
			"jib_sheet": jib_sheet,
			"jib_mode": jib_mode,
			"board": board_val,
			"piekeval": piekeval,
			"outhaul": outhaul,
			"jib_lead": jib_lead,
			"crew_trim_x": crew_trim_x,
			"crew_hike_z": crew_hike_z,
			"crew_count": crew_count,
			"auto_hike": auto_hike,
			"bailing": bailing,
		}, env, null, dt)
		env.sim_time += dt
		max_heel = maxf(max_heel, absf(phys.phi))
		max_vent = maxf(max_vent, phys.rudder_ventilation)
		if i > steps / 2:
			sum_v += float(out["speed"])
			sum_lee += phys.leeway
			sum_heel += absf(phys.phi)
			sum_heel_signed += phys.phi
			sum_pitch += phys.pitch
			sum_upwash += phys.vlm.slot_upwash_jib_deg
			sum_downwash += phys.vlm.slot_downwash_main_deg
			sum_drive += phys.drive
			sum_fsep += phys.vlm.main_f_sep_avg
			sum_mast_b += phys.vlm.mast_bubble_deficit
			sum_dp_f += phys.vlm.main_dp_front
			sum_dp_b += phys.vlm.main_dp_back
			sum_lf_f += phys.vlm.main_luff_front
			sum_lf_b += phys.vlm.main_luff_back
			sum_rbow += float(phys.telemetry.get("R_bow_N", 0.0))
			sum_rtr += float(phys.telemetry.get("R_transom_N", 0.0))
			sum_rtot += float(phys.telemetry.get("R_totaal_N", 0.0))
			sum_awa += absf(float(phys.telemetry.get("schijnbare_wind_hoek", 0.0)))
			sum_twa += float(phys.telemetry.get("twa_deg", twa_deg))
			sum_lee_shift += float(phys.telemetry.get("awa_leeway_shift_deg", 0.0))
			sum_t_main += phys.main_cloth.main_sheet_tension_N
			sum_t_jib += phys.jib_cloth.jib_sheet_tension_N
			sum_tt_f += phys.vlm.panel_tt_windward[5]  # front luff panel (i=0, j=1)
			sum_tt_b += phys.vlm.panel_tt_windward[9]  # aft leech panel (i=4, j=1)
			sum_te += phys.effective_draft_m
			sum_vmg += float(phys.telemetry.get("vmg_kn", 0.0))
			n_acc += 1
		cum_turned += rad_to_deg(-phys.r * dt)
		max_turned = maxf(max_turned, absf(cum_turned))

	var mc := phys.main_cloth
	var mid_j := mc.nv / 2
	var st_m := mc.nu + 1
	var chord_mid := mc.pos[mid_j * st_m].lerp(mc.pos[mid_j * st_m + mc.nu], 0.5)
	var mid_belly_m := mc.pos[mid_j * st_m + mc.nu / 2].distance_to(chord_mid)

	var d := float(maxi(1, n_acc))
	var v_avg := sum_v / d
	return {
		"kn": v_avg * 1.94384,
		"v": v_avg,
		"vmg": sum_vmg / d,
		"lee": rad_to_deg(sum_lee / d),
		"heel": rad_to_deg(sum_heel / d),
		"heel_signed": rad_to_deg(sum_heel_signed / d),
		"max_heel": rad_to_deg(max_heel),
		"max_vent": max_vent,
		"pitch": rad_to_deg(sum_pitch / d),
		"upwash": sum_upwash / d,
		"downwash": sum_downwash / d,
		"drive": sum_drive / d,
		"f_sep": sum_fsep / d,
		"mast_b": sum_mast_b / d,
		"dp_f": sum_dp_f / d,
		"dp_b": sum_dp_b / d,
		"lf_f": sum_lf_f / d,
		"lf_b": sum_lf_b / d,
		"tt_f": sum_tt_f / d,
		"tt_b": sum_tt_b / d,
		"r_bow": sum_rbow / d,
		"r_tr": sum_rtr / d,
		"r_tot": sum_rtot / d,
		"awa": sum_awa / d,
		"twa": sum_twa / d,
		"lee_shift": sum_lee_shift / d,
		"t_main": sum_t_main / d,
		"t_jib": sum_t_jib / d,
		"te": sum_te / d,
		"belly_m": mid_belly_m,
		"jib_clew_y": phys.jib_cloth.pos[phys.jib_cloth.nu].y,
		"water_kg": phys.hydro.water_in_boat_kg,
		"turned": max_turned,
		"phys": phys,
		"env": env,
		"tel": phys.telemetry.duplicate(true),
	}


func _initialize() -> void:
	print("=== Lelievlet 43-Assertion Maritime Engineering Validation Suite ===")

	# ---- 0. Performance Benchmark ----
	var bctx := _make_sim(6.2)
	var bp: BoatPhysics = bctx["phys"]
	var benv: EnvState = bctx["env"]
	bp.reset_state(0.0, 0.0, deg_to_rad(280.0))
	var w_fn := func(_p): return Vector3(-4.0, 0.0, 4.0)
	var t0 := Time.get_ticks_usec()
	for _k in range(10):
		bp.vlm.solve(bp.main_cloth.pos, bp.jib_cloth.pos, w_fn, bp.hydro.cg_local, bp.mast_x_local, 1.0, 1.0, true, "normal", true)
	var ms_aic := float(Time.get_ticks_usec() - t0) / 10000.0
	var t1 := Time.get_ticks_usec()
	for _k in range(50):
		bp.vlm.solve(bp.main_cloth.pos, bp.jib_cloth.pos, w_fn, bp.hydro.cg_local, bp.mast_x_local, 1.0, 1.0, true, "normal", false)
	var ms_rhs := float(Time.get_ticks_usec() - t1) / 50000.0
	var avg_vlm_ms := (ms_aic * 10.0 + ms_rhs * 20.0) / 60.0
	var t2 := Time.get_ticks_usec()
	var b_basis := bp.get_boat_basis()
	for _k in range(100):
		bp.hydro.integrate_hydrostatics(bp.pos, b_basis, Vector3.ZERO, Vector3.ZERO, benv)
	var ms_hydro := float(Time.get_ticks_usec() - t2) / 100000.0
	print("\n0. Performance: VLM 32x32 avg=%.2f ms/frame (AIC+LU=%.2f ms, RHS=%.2f ms) | %d-tri Hydro=%.2f ms/step" % [avg_vlm_ms, ms_aic, ms_rhs, bp.hydro.n_tris, ms_hydro])
	_assert(avg_vlm_ms < 4.5, "VLM average frame budget < 4.5 ms/frame (got %.2f ms)" % avg_vlm_ms)
	_assert(ms_hydro < 1.5, "%d-triangle exact waterline-clipped hydrostatics < 1.5 ms/step (got %.2f ms)" % [bp.hydro.n_tris, ms_hydro])

	# ---- 1. Static Rest Equilibrium, Exact GM_T/BM_T & Crew Load Scaling (2 vs 4 scouts) ----
	print("\n1. Static Rest Equilibrium, Exact Naval Stability (BM_T/GM_T) & Crew Count (2 vs 4 scouts):")
	var r_rest := _sim(90.0, 0.5, 0.5, 0.01, {"secs": 8, "crew_count": 2})
	var r_4crew := _sim(90.0, 0.5, 0.5, 0.01, {"secs": 8, "crew_count": 4})
	var rp2: BoatPhysics = r_rest["phys"]
	var rp4: BoatPhysics = r_4crew["phys"]
	print("   2 scouts (900 kg):  pitch=%.3f°, vol=%.3f m³, S_nat=%.2f m², draft=%.3f m, KB=%.2f, BM_T=%.2f, KG=%.2f -> GM_T=%.2f m" % [
		r_rest["pitch"], rp2.hydro.submerged_volume, rp2.hydro.s_nat_live, rp2.hydro.draft_live, rp2.hydro.kb_live, rp2.hydro.bm_t_live, rp2.hydro.kg_live, rp2.hydro.gm_t_solid
	])
	print("   4 scouts (1050 kg): pitch=%.3f°, vol=%.3f m³, S_nat=%.2f m², draft=%.3f m, GM_T=%.2f m" % [
		r_4crew["pitch"], rp4.hydro.submerged_volume, rp4.hydro.s_nat_live, rp4.hydro.draft_live, rp4.hydro.gm_t_solid
	])
	_assert(absf(float(r_rest["pitch"])) < 0.25 and absf(rp2.hydro.submerged_volume - 0.90) < 0.08,
		"Dead-level rest equilibrium (pitch %.3f°, vol %.3f m³)" % [r_rest["pitch"], rp2.hydro.submerged_volume])
	_assert(rp2.hydro.gm_t_solid > 0.35 and rp2.hydro.gm_t_solid < 1.20 and rp2.hydro.bm_t_live > 0.50,
		"Realistic Lelievlet metacentric stability: BM_T=%.2f m, GM_T=%.2f m" % [rp2.hydro.bm_t_live, rp2.hydro.gm_t_solid])
	_assert(rp4.hydro.submerged_volume > rp2.hydro.submerged_volume + 0.10 and rp4.hydro.s_nat_live > rp2.hydro.s_nat_live + 0.15,
		"4 scouts (1050 kg) increases displacement (%.3f vs %.3f m³) & S_nat (%.2f vs %.2f m²)" % [rp4.hydro.submerged_volume, rp2.hydro.submerged_volume, rp4.hydro.s_nat_live, rp2.hydro.s_nat_live])

	# ---- 2. Polar Speed Matrix vs VletSim polair_log.txt (uniform 6.0 m/s wind-tunnel benchmark!) ----
	print("\n2. Polar Speed Matrix (uniform 6.0 m/s vs VletSim polair_log.txt: 55°~4.1, 90°~4.4, 135°~4.2, 160°~4.0 kn):")
	var r55 := _sim(55.0, 0.16, 0.16, 6.0)
	var r90 := _sim(90.0, 0.58, 0.54, 6.0)
	var r135 := _sim(135.0, 0.85, 0.85, 6.0)
	var r160 := _sim(160.0, 0.96, 0.95, 6.0, {"secs": 20})
	# 55° lower bound 2.6 (was 2.8): since 20-12-2026 the sail sits on the real boom and under the real gaff
	# of the 3D model (data/vlet_physics.json "tuig"), 8.15 m² instead of 8.95 m² (it used to run into the
	# mast with a too-steep gaff), so close-hauled is ~0.15 kn slower.
	# 55° lower bound 2.2 (was 2.6): since 20-12-2026 the jib sheet runs to the real lead eye on the gunwale
	# (shroud chainplate, z 0.88 m) instead of an inboard car at z 0.56 m, so the jib cannot be sheeted
	# tighter than ~29° and close-hauled is ~0.3 kn slower, like a real lelievlet.
	# TWA 90 ondergrens 3.4 kn: overtrokken stroming legt pas weer aan ~4° onder de overtrekhoek (hysterese, McCroskey 1981), dat kost ~0,05 kn.
	for pair in [[55, r55, 2.2, 4.9], [90, r90, 3.4, 5.4], [135, r135, 2.8, 5.0], [160, r160, 2.3, 4.8]]:
		var r: Dictionary = pair[1]
		var kn := float(r["kn"])
		_assert(not is_nan(kn) and kn > float(pair[2]) and kn < float(pair[3]),
			"4 Bft (6.0 m/s) TWA %d°: %.2f kn (VMG %+.2f, heel %.1f°, pitch %.2f°, lee %.1f°, f_sep %.0f%%)" % [
				pair[0], kn, r["vmg"], r["heel"], r["pitch"], r["lee"], float(r["f_sep"]) * 100.0
			])
	var r90_b3 := _sim(90.0, 0.54, 0.52, 4.0, {"secs": 18})
	var r90_b5 := _sim(90.0, 0.54, 0.52, 8.6, {"secs": 18})
	_assert(float(r90_b5["kn"]) > float(r90["kn"]) + 0.25 and float(r90["kn"]) > float(r90_b3["kn"]) + 0.30,
		"Wind scaling monotonic: 4 m/s %.2f kn < 6 m/s %.2f kn < 8.6 m/s %.2f kn" % [r90_b3["kn"], r90["kn"], r90_b5["kn"]])

	# ---- 3. Arvel Gentry Slot Effect & Wilkinson (1984) Mast Separation Bubble ----
	print("\n3. Arvel Gentry Slot Effect & Wilkinson (1984) Mast Separation Bubble:")
	var r55_nojib := _sim(55.0, 0.14, 0.14, 6.2, {"mode": "los", "secs": 18})
	_assert(float(r55["upwash"]) > 0.5, "Mainsail induces positive UPWASH on jib: +%.2f deg" % r55["upwash"])
	_assert(float(r55["downwash"]) > 0.5, "Jib induces positive DOWNWASH on mainsail luff: +%.2f deg" % r55["downwash"])
	_assert(float(r55["kn"]) > float(r55_nojib["kn"]) + 0.20,
		"Coupled jib+main slot beats main alone (%.2f kn vs %.2f kn)" % [r55["kn"], r55_nojib["kn"]])
	_assert(float(r55["mast_b"]) < float(r55_nojib["mast_b"]) - 0.02,
		"Wilkinson (1984): Jib slot shrinks round-mast separation bubble (%.1f%% vs %.1f%% without jib)" % [float(r55["mast_b"]) * 100.0, float(r55_nojib["mast_b"]) * 100.0])

	# ---- 4. Kirchhoff Trailing-Edge Separation + Partial-Sail Luffing & Telltales ----
	print("\n4. Kirchhoff-Leishman-Beddoes Separation & Partial-Sail Luffing:")
	var tight := _sim(90.0, 0.0, 0.0, 6.2, {"secs": 18})
	_assert(float(r90["f_sep"]) > 0.72,
		"Optimal beam-reach trim keeps cambered sail attached (Kirchhoff f_sep = %.0f%%, no false aft stall!)" % (float(r90["f_sep"]) * 100.0))
	_assert(float(tight["f_sep"]) < float(r90["f_sep"]) - 0.25,
		"Over-trimming triggers progressive Kirchhoff trailing-edge stall (f_sep %.0f%% vs %.0f%%)" % [float(tight["f_sep"]) * 100.0, float(r90["f_sep"]) * 100.0])
	var r_luff := _sim(36.0, 0.28, 0.02, 6.2, {"secs": 16})
	var c_dp: PackedFloat32Array = r_luff["tel"]["vlm_main_chord_dp"]
	print("   Pinched/over-trimmed jib: chord Δp=[%.1f | %.1f | %.1f | %.1f | %.1f] Pa, luff F=%.2f B=%.2f, tt_w F=%.2f B=%.2f" % [
		c_dp[0], c_dp[1], c_dp[2], c_dp[3], c_dp[4], r_luff["lf_f"], r_luff["lf_b"], r_luff["tt_f"], r_luff["tt_b"]
	])
	_assert(float(r_luff["dp_f"]) < float(r_luff["dp_b"]) - 1.0,
		"Front of mainsail has lower/inverted pressure (%.1f Pa) than back (%.1f Pa)" % [r_luff["dp_f"], r_luff["dp_b"]])
	# Real (smaller) centreboard from handbook + 3D model: more leeway, so the pinched luff margin is a bit smaller.
	_assert(float(r_luff["lf_f"]) > float(r_luff["lf_b"]) + 0.05 and float(r_luff["tt_f"]) > float(r_luff["tt_b"]) + 0.08,
		"Front luffs & lifts windward telltale (luff %.2f vs %.2f, telltale %.2f vs %.2f)" % [r_luff["lf_f"], r_luff["lf_b"], r_luff["tt_f"], r_luff["tt_b"]])

	# ---- 5. Apparent Wind & Leeway ("verlijeren" -> wrong-side wind on luff!) ----
	print("\n5. Apparent Wind & Leeway (verlijeren -> wind van verkeerde kant op voorlijk):")
	var r_clean := _sim(50.0, 0.14, 0.14, 6.2, {"board": 1.0, "secs": 18})
	var r_drift := _sim(50.0, 0.14, 0.14, 6.2, {"board": 0.0, "secs": 18})
	_assert(float(r_clean["awa"]) < float(r_clean["twa"]) - 4.0,
		"Forward motion rotates AWA forward (TWA %.1f° -> AWA %.1f°)" % [r_clean["twa"], r_clean["awa"]])
	_assert(float(r_drift["lee_shift"]) < float(r_clean["lee_shift"]) - 0.5,
		"Heavy leeway (%.1f° vs %.1f°) pulls AWA further forward (ΔAWA %+.2f° vs %+.2f°)" % [r_drift["lee"], r_clean["lee"], r_drift["lee_shift"], r_clean["lee_shift"]])
	var lctx := _make_sim(5.5)
	var lp: BoatPhysics = lctx["phys"]; var lenv: EnvState = lctx["env"]
	lp.reset_state(0.0, 0.0, deg_to_rad(225.0 + 36.0))
	lp.main_cloth._reset_mainsail_geometry(deg_to_rad(26.0), 0.55, 0.50)
	for _s in range(24):
		lp.u = 1.6; lp.v = -2.2
		lp.step({"rudder": 0.0, "sheet": 0.28, "jib_sheet": 0.25, "jib_mode": "normal", "board": 0.0}, lenv, null, 1.0 / 60.0)
		lenv.sim_time += 1.0 / 60.0
	_assert(lp.awa_leeway_shift_deg < -8.0 and lp.vlm.main_wrong_side_frac > 0.15 and lp.vlm.main_dp_front < 1.0,
		"Severe leeway shifts AWA by %+.1f° onto wrong side (%.0f%% panels, front Δp %.1f Pa)" % [lp.awa_leeway_shift_deg, lp.vlm.main_wrong_side_frac * 100.0, lp.vlm.main_dp_front])

	# ---- 6. Sheet Trim, Tensions, Accidental Gybe ("klapgijp"), Boom-in-Water & Fine Trims ----
	print("\n6. Sheet Trim, Tensions, Gybe Impulse, Boom-in-Water, Piekeval, Outhaul & Fok-Leioog:")
	var loose := _sim(90.0, 1.0, 1.0, 6.2, {"secs": 18})
	_assert(float(r90["kn"]) > float(tight["kn"]) + 0.30 and float(r90["kn"]) > float(loose["kn"]) + 0.30,
		"Beam reach trim optimum: tight %.2f kn < half %.2f kn > loose %.2f kn" % [tight["kn"], r90["kn"], loose["kn"]])
	_assert(float(r90["t_main"]) > 30.0 and float(r90["t_jib"]) > 10.0 and float(r55_nojib["t_jib"]) < 2.0,
		"Physical sheet tensions: main=%.0f N, jib=%.0f N (jib los=%.1f N)" % [r90["t_main"], r90["t_jib"], r55_nojib["t_jib"]])

	# Accidental gybe ("klapgijp") test: start dead downwind with boom on starboard, swing wind onto starboard quarter!
	var gctx := _make_sim(8.5)
	var gp: BoatPhysics = gctx["phys"]; var genv: EnvState = gctx["env"]
	gp.reset_state(0.0, 0.0, deg_to_rad(225.0 + 170.0))
	gp.main_cloth.boom_angle = deg_to_rad(60.0)
	gp.main_cloth.boom_vel = -2.2  # Slamming across to port stop!
	var max_gybe_jolt := 0.0
	for _g in range(180):
		gp.step({"rudder": 0.0, "sheet": 0.70, "jib_sheet": 0.70, "jib_mode": "normal"}, genv, null, 1.0 / 60.0)
		genv.sim_time += 1.0 / 60.0
		max_gybe_jolt = maxf(max_gybe_jolt, absf(gp.main_cloth.gybe_roll_Nm))
	_assert(max_gybe_jolt > 150.0, "Accidental gybe ('klapgijp') transfers real boom-stop roll impulse (%.0f Nm)" % max_gybe_jolt)

	# Boom-in-water ("giek in het water") check: deep heel (36 deg) with eased sheet (boom at 55 deg leeward)
	var bwctx := _make_sim(6.2)
	var bwp: BoatPhysics = bwctx["phys"]; var bwenv: EnvState = bwctx["env"]
	bwp.reset_state(0.0, 0.0, deg_to_rad(225.0 + 90.0))
	bwp.phi = deg_to_rad(36.0)
	bwp.main_cloth.boom_angle = deg_to_rad(55.0)
	bwp.u = 1.5
	bwp.step({"rudder": 0.0, "sheet": 0.65, "jib_sheet": 0.50, "auto_hike": false, "crew_hike_z": 1.0}, bwenv, null, 1.0 / 60.0)
	_assert(bwp.boom_in_water, "Boom tip physically dips into waves at 36° heel with eased sheet (boom_in_water = true)")

	var r_pk_lo := _sim(90.0, 0.45, 0.45, 6.2, {"piekeval": 0.05, "secs": 10})
	var r_pk_hi := _sim(90.0, 0.45, 0.45, 6.2, {"piekeval": 0.95, "secs": 10})
	_assert(float(r_pk_lo["tel"]["gaff_twist_deg"]) > float(r_pk_hi["tel"]["gaff_twist_deg"]) + 3.0,
		"Easing piekeval increases gaff twist (%.1f° vs %.1f°)" % [r_pk_lo["tel"]["gaff_twist_deg"], r_pk_hi["tel"]["gaff_twist_deg"]])
	var r_oh_lo := _sim(90.0, 0.45, 0.45, 6.2, {"outhaul": 0.05, "secs": 10})
	var r_oh_hi := _sim(90.0, 0.45, 0.45, 6.2, {"outhaul": 0.95, "secs": 10})
	_assert(float(r_oh_lo["belly_m"]) > float(r_oh_hi["belly_m"]) + 0.025,
		"Easing outhaul deepens FSI sail belly (%.3f m vs %.3f m)" % [r_oh_lo["belly_m"], r_oh_hi["belly_m"]])
	var r_jl_fwd := _sim(55.0, 0.14, 0.14, 6.2, {"jib_lead": 0.05, "secs": 10})
	var r_jl_aft := _sim(55.0, 0.14, 0.14, 6.2, {"jib_lead": 0.95, "secs": 10})
	_assert(absf(float(r_jl_fwd["downwash"]) - float(r_jl_aft["downwash"])) > 0.15 or absf(float(r_jl_fwd["jib_clew_y"]) - float(r_jl_aft["jib_clew_y"])) > 0.02,
		"Fok-leioog shifts slot/clew geometry (fwd dw=%.2f° clew_y=%.2f vs aft dw=%.2f° clew_y=%.2f)" % [r_jl_fwd["downwash"], r_jl_fwd["jib_clew_y"], r_jl_aft["downwash"], r_jl_aft["jib_clew_y"]])

	# ---- 7. 3D Crew Fore/Aft Trim -> Pitch & Resistance ("blok" vs optimal vs "spiegel") ----
	print("\n7. Crew fore/aft weight trim -> 3D pitch & hydrodynamic resistance:")
	var r_fwd := _sim(90.0, 0.45, 0.45, 6.2, {"crew_trim_x": 1.0, "secs": 20})
	var r_mid := _sim(90.0, 0.45, 0.45, 6.2, {"crew_trim_x": 0.0, "secs": 20})
	var r_aft := _sim(90.0, 0.45, 0.45, 6.2, {"crew_trim_x": -1.0, "secs": 20})
	print("   Forward (blok): pitch=%.2f°, CG_x=%+.2f m, R_bow=%.1f N, R_tr=%.1f N, speed=%.2f kn" % [r_fwd["pitch"], float(r_fwd["tel"]["cg_x"]), r_fwd["r_bow"], r_fwd["r_tr"], r_fwd["kn"]])
	print("   Balanced (mid): pitch=%.2f°, CG_x=%+.2f m, R_bow=%.1f N, R_tr=%.1f N, speed=%.2f kn" % [r_mid["pitch"], float(r_mid["tel"]["cg_x"]), r_mid["r_bow"], r_mid["r_tr"], r_mid["kn"]])
	print("   Aft (spiegel):  pitch=%.2f°, CG_x=%+.2f m, R_bow=%.1f N, R_tr=%.1f N, speed=%.2f kn" % [r_aft["pitch"], float(r_aft["tel"]["cg_x"]), r_aft["r_bow"], r_aft["r_tr"], r_aft["kn"]])
	_assert(float(r_fwd["pitch"]) < float(r_mid["pitch"]) - 1.0 and float(r_fwd["tel"]["cg_x"]) > float(r_mid["tel"]["cg_x"]) + 0.15,
		"Crew forward shifts CG_x forward and pitches bow down (%.2f° vs %.2f°)" % [r_fwd["pitch"], r_mid["pitch"]])
	_assert(float(r_aft["pitch"]) > float(r_mid["pitch"]) + 0.8,
		"Crew aft pitches stern down (%.2f° vs %.2f°)" % [r_aft["pitch"], r_mid["pitch"]])
	_assert(float(r_fwd["r_bow"]) > float(r_mid["r_bow"]) + 10.0 and float(r_mid["kn"]) > float(r_fwd["kn"]) + 0.08,
		"Bow-down 'blok' adds bow resistance (%.1f vs %.1f N) and slows boat (%.2f vs %.2f kn)" % [r_fwd["r_bow"], r_mid["r_bow"], r_fwd["kn"], r_mid["kn"]])
	_assert(float(r_aft["r_tr"]) > float(r_mid["r_tr"]) + 3.0,
		"Stern-down immerses transom (%.1f vs %.1f N)" % [r_aft["r_tr"], r_mid["r_tr"]])

	# ---- 8. Crew Hiking, Flooding, Analytical Free-Surface Effect (FSC), Bailing & Rudder Ventilation ----
	print("\n8. Crew Lateral Hiking, Flooding, Analytical Free-Surface Effect (FSC=I_fs/V), Bailing & Rudder Vent:")
	var r_hike_hi := _sim(90.0, 0.45, 0.45, 6.2, {"auto_hike": false, "crew_hike_z": -1.0, "secs": 14})
	var r_hike_lo := _sim(90.0, 0.45, 0.45, 6.2, {"auto_hike": false, "crew_hike_z": 1.0, "secs": 14})
	_assert(float(r_hike_lo["heel_signed"]) > float(r_hike_hi["heel_signed"]) + 10.0,
		"Sitting leeward heels strongly (%+.1f°) vs hiking windward (%+.1f°)" % [r_hike_lo["heel_signed"], r_hike_hi["heel_signed"]])
	var r_flood := _sim(75.0, 0.18, 0.18, 12.2, {"auto_hike": false, "crew_hike_z": 1.0, "secs": 10})
	var fp: BoatPhysics = r_flood["phys"]; var fenv: EnvState = r_flood["env"]
	var w_before_bail := fp.hydro.water_in_boat_kg
	for _b in range(240):
		fp.step({"rudder": 0.0, "sheet": 1.0, "jib_sheet": 1.0, "jib_mode": "los", "auto_hike": false, "crew_hike_z": -1.0, "bailing": true}, fenv, null, 1.0 / 60.0)
		fenv.sim_time += 1.0 / 60.0
	var w_after_bail := fp.hydro.water_in_boat_kg
	# Analytical Free-Surface Effect (Rawson & Tupper: FSC = I_fs / V -> reduces GM_T_fluid!)
	var dry_m := _make_sim(6.2)
	var dp: BoatPhysics = dry_m["phys"]; var denv: EnvState = dry_m["env"]
	dp.hydro.water_in_boat_kg = 0.0
	dp.hydro.update_crew_mass(0.0, 0.0, false, deg_to_rad(18.0), 0.0)
	dp.hydro.integrate_hydrostatics(Vector3(0.0, 0.04, 0.0), Basis.IDENTITY, Vector3.ZERO, Vector3.ZERO, denv)
	var gm_dry := dp.hydro.gm_t_fluid; var cg_z_dry := dp.hydro.cg_local.z
	dp.hydro.water_in_boat_kg = 180.0
	# upright: free-surface correction from the real free surface (small-angle stability, GM_T)
	dp.hydro.step_bilge(Basis.IDENTITY, 1.0 / 60.0)
	dp.hydro.update_crew_mass(0.0, 0.0, false, 0.0, 0.0)
	dp.hydro.integrate_hydrostatics(Vector3(0.0, 0.04, 0.0), Basis.IDENTITY, Vector3.ZERO, Vector3.ZERO, denv)
	var gm_wet := dp.hydro.gm_t_fluid; var fsc_wet := dp.hydro.fsc_live
	# heeled 18 deg to SB: the water runs to the low side in the real hull volume
	dp.hydro.water_in_boat_kg = 0.0; dp.hydro.step_bilge(Basis.IDENTITY, 1.0 / 60.0)
	dp.hydro.water_in_boat_kg = 180.0
	dp.hydro.step_bilge(Basis(Vector3(1.0, 0.0, 0.0), deg_to_rad(18.0)), 1.0 / 60.0)
	dp.hydro.update_crew_mass(0.0, 0.0, false, deg_to_rad(18.0), 0.0)
	var cg_z_wet := dp.hydro.cg_local.z
	_assert(w_before_bail > 12.0 and w_after_bail < w_before_bail - minf(w_before_bail * 0.5, 45.0),
		"Gunwale flooding takes on water (%.0f kg) and bailing ('hozen') removes %.0f kg -> %.0f kg" % [w_before_bail, w_before_bail - w_after_bail, w_after_bail])
	_assert(cg_z_wet > cg_z_dry + 0.025 and fsc_wet > 0.12 and gm_wet < gm_dry - 0.10,
		"Free surface in the real hull volume: FSC=%.2f m drops GM_T from %.2f m -> %.2f m & shifts CG_z +%+.3f m" % [fsc_wet, gm_dry, gm_wet, cg_z_wet])
	_assert(float(r_flood["max_vent"]) > 0.10,
		"High heel induces rudder ventilation (%.0f%% lift attenuation at %.1f° heel)" % [float(r_flood["max_vent"]) * 100.0, r_flood["max_heel"]])

	# ---- 9. Gerstner 3D Wave Orbital Kinematics & Keuning Effective Draft (Te) ----
	print("\n9. Gerstner 3D Wave Orbital Kinematics & Keuning/ORC Effective Draft (Te):")
	var wenv := EnvState.new(); wenv.wind_from = deg_to_rad(225.0); wenv.wind_speed = 8.6; wenv.rebuild_waves()
	var wdir := wenv.wind_vec()
	var v_surf := wenv.wave_orbital_vel(0.0, 0.0, 0.0, 0.0)
	var v_deep := wenv.wave_orbital_vel(0.0, 0.0, -2.5, 0.0)
	# Sample along 1 wavelength in wave direction to verify positive crest & negative trough surge orbitals
	var max_orb_fwd := -9.0; var min_orb_fwd := 9.0
	for k_w in range(24):
		var dist := float(k_w) * 0.25
		var vo := wenv.wave_orbital_vel(wdir.x * dist, wdir.y * dist, 0.0, 0.0)
		var vf := vo.x * wdir.x + vo.z * wdir.y
		max_orb_fwd = maxf(max_orb_fwd, vf); min_orb_fwd = minf(min_orb_fwd, vf)
	_assert(max_orb_fwd > 0.12 and min_orb_fwd < -0.12 and v_deep.length() < v_surf.length() * 0.25,
		"Gerstner 3D orbitals: crest %+.2f m/s, trough %+.2f m/s, exponential depth decay %.2f -> %.3f m/s" % [max_orb_fwd, min_orb_fwd, v_surf.length(), v_deep.length()])
	var up := _sim(55.0, 0.14, 0.14, 6.2, {"board": 0.0, "secs": 18})
	_assert(float(r55["te"]) > float(up["te"]) + 0.25,
		"Keuning/ORC Effective Draft Te: board down %.2f m vs board up %.2f m" % [r55["te"], up["te"]])

	# ---- 10. Centreboard Leeway, In-Irons, Backed Jib, Spatial Gusts & 4 Bft Stability ----
	print("\n10. Centreboard Leeway, In-Irons, Backed Jib, Spatial Gust Field & Stability:")
	_assert(absf(float(up["lee"])) > absf(float(r55["lee"])) * 1.4,
		"Centreboard up leeway %.1f° vs down %.1f°" % [up["lee"], r55["lee"]])
	var htw := _sim(0.0, 0.1, 0.1, 6.0, {"secs": 18})
	# < 1.3 kn (was 1.2): the jib sheeted to the gunwale eye stands more open and keeps a bit more drive.
	_assert(float(htw["kn"]) < 1.3, "Head to wind speed %.2f kn (< 1.3 kn)" % htw["kn"])
	var bak := _sim(10.0, 1.0, 0.25, 6.0, {"free": true, "secs": 14, "mode": "bak"})
	_assert(absf(float(bak["turned"])) > 35.0, "Backed jib powerfully bears bow off: %.1f° (> 35°)" % bak["turned"])
	_assert(float(r90["max_heel"]) < 40.0, "No capsize in 4 Bft (max heel %.1f°)" % r90["max_heel"])
	var g_env := EnvState.new(); g_env.wind_speed = 6.2; g_env.gust_enabled = true
	var g_min := 9.0; var g_max := 0.0
	for gx in range(20):
		var gv := g_env.gust_at(float(gx) * 35.0, 0.0, 12.0)
		g_min = minf(g_min, gv); g_max = maxf(g_max, gv)
	_assert(g_max - g_min > 0.20, "Spatial Kralingse Plas gust field spans realistic range (%.2fx .. %.2fx)" % [g_min, g_max])

	print("\n=== DONE: %d failure(s) out of 43 assertions ===" % _failures)
	quit(1 if _failures > 0 else 0)
