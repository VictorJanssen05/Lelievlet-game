// Gemaakt uit scripts/academy/root_cause_analyzer.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "oorzaak_zoeker.h"

namespace zeil {

// Voegt één compact sample toe aan een manoeuvre-trace array.
void RootCauseAnalyzer::record_sample(Variant trace, double t, BoatPhysics& phys, EnvState& env, Variant inp, double dock_dist, double along_signed, double target_dist, double target_rel_angle_deg) {
	if (!trace.is_empty() && t - getal(trace[trace.size() - 1]["t"]) < TRACE_INTERVAL_S) {
		return;
	}
	double twa = rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -GD_PI, GD_PI));
	double spd = std::sqrt(phys.u * phys.u + phys.v * phys.v);
	double lee = absf(rad_to_deg(std::atan2(phys.v, maxf(0.10, absf(phys.u)))));
	trace.append(Variant::boek({{"t", t}, {"x", phys.pos.x}, {"z", phys.pos.z}, {"u", phys.u}, {"v", phys.v}, {"spd", spd}, {"twa", twa}, {"rud", getal(inp.get("rudder", phys.rudder))}, {"sh", getal(inp.get("sheet", phys.sheet))}, {"jsh", getal(inp.get("jib_sheet", phys.jib_sheet))}, {"jmode", tekst(inp.get("jib_mode", "normal"))}, {"board", getal(inp.get("board", phys.board))}, {"mh", phys.main_hoist}, {"jh", phys.jib_hoist}, {"heel", rad_to_deg(phys.phi)}, {"tx", getal(inp.get("crew_trim_x", phys.crew_trim_x))}, {"hz", getal(inp.get("crew_hike_z", phys.crew_hike_z))}, {"lee", lee}, {"dd", dock_dist}, {"along", along_signed}, {"td", target_dist}, {"trel", target_rel_angle_deg}}));
}

// Extraheert rijke upstream-fase-metrics uit de volledige trace voor alle 11 praktijkfouten + verborgen fouten.
Variant RootCauseAnalyzer::summarize_trace(Variant trace, double wind_ms) {
	if (trace.is_empty()) {
		return Variant::boek({{"has_trace", false}, {"wind_ms", wind_ms}});
	}

	int64_t n = trace.size();
	double t_end = getal(trace[n - 1]["t"]);
	double start_u = getal(trace[0]["spd"]);
	double start_dd = getal(trace[0]["dd"]);
	double min_board = 1.0;
	double max_spd = 0.0;
	double max_abs_twa_after_start = 0.0;
	double min_abs_twa_approach = 180.0;
	double max_heel = 0.0;
	double max_rud_all = 0.0;
	double max_rud_final = 0.0;
	double max_tx_fwd = 0.0;
	double max_tx_aft = 0.0;
	double lee_sum_final = 0.0;
	int64_t lee_n_final = 0;
	double sh_sum_final = 0.0;
	double jsh_sum_final = 0.0;
	int64_t sh_n_final = 0;
	double lij_time_final = 0.0;
	int64_t final_samples = 0;
	double min_along = GD_INF;
	double max_along = -GD_INF;
	double max_dist_mob = 0.0;

	// Overstag-detectie uit TWA sign-flip door de wind heen (|TWA| < 75°)
	int64_t tack_count = 0;
	bool gybe_detected = false;
	double first_tack_t = -1.0;
	double last_tack_t = -1.0;
	double first_tack_along = 0.0;
	double mob_tack_rel_bearing = -1.0;
	int64_t last_side = 0;
	double prev_atwa = absf(getal(trace[0]["twa"]));
	double prev_twa = getal(trace[0]["twa"]);
	double prev_rel = getal(trace[0].get("trel", -1.0));

	// Lagerwal events
	double main_drop_twa = -1.0;
	double main_drop_max_twa = 0.0;
	double main_drop_jsh_sum = 0.0;
	int64_t main_drop_n = 0;
	double main_drop_start_along = 0.0;
	bool saw_main_drop = false;
	bool lw_used_bak = false;
	double jib_drop_dist = -1.0;
	double turn_up_dist = -1.0;
	double turn_up_max_rud = 0.0;
	double turn_up_min_twa = 180.0;
	double turn_up_entry_spd = -1.0;
	double turn_up_trim_sum = 0.0;
	int64_t turn_up_n = 0;
	double luff_sh_sum = 0.0;
	int64_t luff_n = 0;
	double prev_mh = getal(trace[0]["mh"]);
	double prev_jh = getal(trace[0]["jh"]);
	bool saw_jib_down = false;
	bool saw_turn_up = false;

	// MOB fase 1 & 2 events
	double mob_bear_away_s = -1.0;
	bool mob_p1_used_bak = false;
	double mob_p1_max_rud = 0.0;
	double mob_p1_sh_sum = 0.0;
	int64_t mob_p1_lij_n = 0;
	int64_t mob_p1_n = 0;
	bool mob_reached_downwind = false;
	double mob_downwind_dist = -1.0;
	int64_t mob_luff_loose_n = 0;
	int64_t mob_luff_n = 0;
	double mob_luff_min_spd = 99.0;
	bool mob_gybed_p1 = false;

	double end_along_abs = absf(getal(trace[n - 1]["along"]));
	double passed_center_m = 0.0;

	// Pass 1: globale events, overstag-tijdstippen, lagerwal- en MOB-fasen
	for (int64_t i = 0; i < n; i++) {
		Variant s = trace[i];
		double t = getal(s["t"]);
		double spd = getal(s["spd"]);
		double twa = getal(s["twa"]);
		double atwa = absf(twa);
		double rud = absf(getal(s["rud"]));
		double sh = getal(s["sh"]);
		double jsh = getal(s["jsh"]);
		std::string jmode = tekst(s.get("jmode", "normal"));
		double bd = getal(s["board"]);
		double mh = getal(s["mh"]);
		double jh = getal(s["jh"]);
		double heel = absf(getal(s["heel"]));
		double tx = getal(s["tx"]);
		double hz = getal(s["hz"]);
		double dd = getal(s["dd"]);
		double along = getal(s["along"]);
		double td = getal(s["td"]);
		double trel = getal(s.get("trel", -1.0));

		min_board = minf(min_board, bd);
		max_spd = maxf(max_spd, spd);
		max_heel = maxf(max_heel, heel);
		max_rud_all = maxf(max_rud_all, rud);
		max_tx_fwd = maxf(max_tx_fwd, tx);
		max_tx_aft = maxf(max_tx_aft, -tx);
		min_along = minf(min_along, along);
		max_along = maxf(max_along, along);
		if (td >= 0.0) {
			max_dist_mob = maxf(max_dist_mob, td);
		}

		// Overstag vs gijp detecteren via sign-flip van TWA
		int64_t side = twa > 12.0 ? 1 : (twa < -12.0 ? -1 : 0);
		if (side != 0) {
			if (last_side != 0 && side != last_side) {
				if (minf(atwa, prev_atwa) < 75.0) {
					tack_count += 1;
					if (first_tack_t < 0.0) {
						first_tack_t = t;
						first_tack_along = along;
					}
					last_tack_t = t;
					if (trel >= 0.0 || prev_rel >= 0.0) {
						mob_tack_rel_bearing = prev_rel >= 0.0 ? prev_rel : trel;
					}
				} else {
					gybe_detected = true;
					if (t < 12.0 && td >= 0.0) {
						mob_gybed_p1 = true;
					}
				}
			}
			last_side = side;
		}

		if (t >= 2.0) {
			max_abs_twa_after_start = maxf(max_abs_twa_after_start, atwa);
		}
		if (t >= maxf(2.0, t_end - 12.0)) {
			min_abs_twa_approach = minf(min_abs_twa_approach, atwa);
		}

		bool is_lij = (twa > 5.0 && hz < -0.25) || (twa < -5.0 && hz > 0.25);
		if (t >= maxf(0.0, t_end - 10.0) || (dd >= 0.0 && dd <= 10.0)) {
			final_samples += 1;
			sh_sum_final += sh;
			jsh_sum_final += jsh;
			sh_n_final += 1;
			lee_sum_final += getal(s["lee"]);
			lee_n_final += 1;
			max_rud_final = maxf(max_rud_final, rud);
			if (is_lij) {
				lij_time_final += TRACE_INTERVAL_S;
			}
		}

		// Lagerwal events
		if (atwa > 15.0 && atwa < 75.0 && mh > 0.9) {
			luff_sh_sum += sh;
			luff_n += 1;
		}
		if (prev_mh >= 0.95 && mh < 0.95 && !saw_main_drop) {
			saw_main_drop = true;
			main_drop_twa = atwa;
			main_drop_start_along = along;
		}
		if (saw_main_drop && mh > 0.04 && mh < 0.98) {
			main_drop_max_twa = maxf(main_drop_max_twa, atwa);
			main_drop_jsh_sum += jsh;
			main_drop_n += 1;
		}
		if (mh <= 0.10 && jmode == "bak") {
			lw_used_bak = true;
		}
		if (prev_jh >= 0.95 && jh < 0.95 && jib_drop_dist < 0.0) {
			jib_drop_dist = dd;
			saw_jib_down = true;
		}
		if (saw_jib_down && !saw_turn_up && rud >= 0.45 && dd >= 0.0 && dd <= 18.0) {
			turn_up_dist = dd;
			turn_up_entry_spd = spd;
			saw_turn_up = true;
		}
		if (saw_turn_up) {
			turn_up_max_rud = maxf(turn_up_max_rud, rud);
			turn_up_min_twa = minf(turn_up_min_twa, atwa);
			turn_up_trim_sum += tx;
			turn_up_n += 1;
		}

		// MOB fase 1 (afvallen) & fase 2 (voor de wind -> oploeven)
		if (td >= 0.0) {
			if (!mob_reached_downwind) {
				if (atwa >= 145.0) {
					mob_reached_downwind = true;
					mob_bear_away_s = t;
				} else if (t <= 15.0) {
					mob_p1_n += 1;
					mob_p1_max_rud = maxf(mob_p1_max_rud, rud);
					mob_p1_sh_sum += sh;
					if (jmode == "bak") {
						mob_p1_used_bak = true;
					}
					if (is_lij) {
						mob_p1_lij_n += 1;
					}
				}
			} else if (mob_downwind_dist < 0.0 && atwa < 120.0) {
				mob_downwind_dist = td;
			} else if (mob_downwind_dist >= 0.0 && tack_count == 0 && atwa >= 45.0 && atwa <= 135.0) {
				mob_luff_n += 1;
				mob_luff_min_spd = minf(mob_luff_min_spd, spd);
				if (sh > 0.72) {
					mob_luff_loose_n += 1;
				}
			}
		}

		prev_mh = mh;
		prev_jh = jh;
		prev_atwa = atwa;
		prev_twa = twa;
		if (trel >= 0.0) {
			prev_rel = trel;
		}
	}

	// Pass 2: Fout-specifieke fase-splitsing NA de laatste overstag (aanspringen vs sliplijn!)
	double pt_lee_sum = 0.0;
	int64_t pt_lee_n = 0;
	double pt_min_spd = 99.0;
	double pt_max_rud = 0.0;
	int64_t pt_lij_n = 0;
	double pt_bak_s = 0.0;
	double slip_lee_sum = 0.0;
	int64_t slip_lee_n = 0;
	double slip_twa_sum = 0.0;
	double slip_twa_max = 0.0;
	double slip_twa_min = 180.0;
	int64_t slip_loose_early_n = 0;
	int64_t slip_low_spd_n = 0;
	int64_t slip_pinch_n = 0;
	int64_t slip_lij_n = 0;
	int64_t slip_jib_only_n = 0;
	int64_t slip_main_only_n = 0;
	int64_t slip_rud_reversals = 0;
	int64_t prev_rud_sign = 0;
	bool late_opschieter = false;

	for (int64_t i = 0; i < n; i++) {
		Variant s = trace[i];
		double t = getal(s["t"]);
		double spd = getal(s["spd"]);
		double twa = getal(s["twa"]);
		double atwa = absf(twa);
		double rud_s = getal(s["rud"]);
		double rud = absf(rud_s);
		double sh = getal(s["sh"]);
		double jsh = getal(s["jsh"]);
		std::string jmode = tekst(s.get("jmode", "normal"));
		double hz = getal(s["hz"]);
		double dd = getal(s["dd"]);
		double td = getal(s["td"]);
		bool is_lij = (twa > 5.0 && hz < -0.25) || (twa < -5.0 && hz > 0.25);

		if (last_tack_t >= 0.0) {
			if (t >= last_tack_t - 1.5 && t <= last_tack_t + 5.0) {
				pt_min_spd = minf(pt_min_spd, spd);
			}
			if (t >= last_tack_t && t <= last_tack_t + 5.0) {
				pt_lee_sum += getal(s["lee"]);
				pt_lee_n += 1;
				if (is_lij) {
					pt_lij_n += 1;
				}
				if (jmode == "bak") {
					pt_bak_s += TRACE_INTERVAL_S;
				}
				if (t >= last_tack_t + 1.0 && t <= last_tack_t + 4.2) {
					pt_max_rud = maxf(pt_max_rud, rud);
				}
			} else if (t > last_tack_t + 5.0) {
				slip_lee_sum += getal(s["lee"]);
				slip_lee_n += 1;
				slip_twa_sum += atwa;
				slip_twa_max = maxf(slip_twa_max, atwa);
				slip_twa_min = minf(slip_twa_min, atwa);
				bool far_enough = (dd > 3.5) || (td > 5.0);
				if (far_enough && sh > 0.85 && jsh > 0.85) {
					slip_loose_early_n += 1;
				}
				if (far_enough && spd < 0.48) {
					slip_low_spd_n += 1;
				}
				if (far_enough && atwa < 37.0 && atwa > 10.0) {
					slip_pinch_n += 1;
				}
				if (is_lij) {
					slip_lij_n += 1;
				}
				if (sh > 0.78 && jsh < 0.35) {
					slip_jib_only_n += 1;
				}
				if (jsh > 0.78 && sh < 0.35) {
					slip_main_only_n += 1;
				}
				int64_t rsign = rud_s > 0.28 ? 1 : (rud_s < -0.28 ? -1 : 0);
				if (rsign != 0) {
					if (prev_rud_sign != 0 && rsign != prev_rud_sign) {
						slip_rud_reversals += 1;
					}
					prev_rud_sign = rsign;
				}
				if (dd >= 0.0 && dd < 5.0 && atwa < 14.0 && rud > 0.65) {
					late_opschieter = true;
				}
			}
		}
	}

	if (min_along < -1.0 && max_along > 1.0) {
		passed_center_m = maxf(absf(min_along), absf(max_along));
	} else if (end_along_abs > 1.5 && (max_along - min_along) > 5.0) {
		passed_center_m = maxf(0.0, (max_along - min_along) - 2.0);
	}

	double sn = maxf(1.0, getal(slip_lee_n));
	return Variant::boek({{"has_trace", true}, {"wind_ms", wind_ms}, {"duration_s", t_end}, {"start_u", start_u}, {"start_dd_m", start_dd}, {"max_spd", max_spd}, {"min_board", min_board}, {"max_approach_twa_deg", max_abs_twa_after_start}, {"min_approach_twa_deg", min_abs_twa_approach}, {"avg_final_sheet", sh_n_final > 0 ? (sh_sum_final / getal(sh_n_final)) : 0.5}, {"avg_final_jib_sheet", sh_n_final > 0 ? (jsh_sum_final / getal(sh_n_final)) : 0.5}, {"avg_final_lee_deg", lee_n_final > 0 ? (lee_sum_final / getal(lee_n_final)) : 0.0}, {"lij_frac_final", (lij_time_final / maxf(1.0, getal(final_samples) * TRACE_INTERVAL_S))}, {"max_heel_deg", max_heel}, {"max_rud_all", max_rud_all}, {"max_rud_final", max_rud_final}, {"max_tx_fwd", max_tx_fwd}, {"max_tx_aft", max_tx_aft}, {"passed_center_m", passed_center_m}, {"along_span_m", max_along > min_along ? maxf(0.0, max_along - min_along) : 0.0}, {"max_dist_mob_m", max_dist_mob}, {"tack_count", tack_count}, {"gybe_detected", gybe_detected}, {"first_tack_t", first_tack_t}, {"last_tack_t", last_tack_t}, {"first_tack_along_m", first_tack_along}, {"post_tack_lee_deg", pt_lee_n > 0 ? (pt_lee_sum / getal(pt_lee_n)) : 0.0}, {"post_tack_min_spd", pt_min_spd > 50.0 ? 0.0 : pt_min_spd}, {"post_tack_max_rud", pt_max_rud}, {"post_tack_lij_frac", getal(pt_lij_n) / maxf(1.0, getal(pt_lee_n))}, {"post_tack_bak_s", pt_bak_s}, {"slip_lee_deg", slip_lee_n > 0 ? (slip_lee_sum / getal(slip_lee_n)) : 0.0}, {"slip_avg_twa_deg", slip_lee_n > 0 ? (slip_twa_sum / getal(slip_lee_n)) : 0.0}, {"slip_max_twa_deg", slip_twa_max}, {"slip_min_twa_deg", slip_twa_min > 170.0 ? 0.0 : slip_twa_min}, {"slip_loose_early_frac", getal(slip_loose_early_n) / sn}, {"slip_low_spd_frac", getal(slip_low_spd_n) / sn}, {"slip_pinch_frac", getal(slip_pinch_n) / sn}, {"slip_lij_frac", getal(slip_lij_n) / sn}, {"slip_jib_only_frac", getal(slip_jib_only_n) / sn}, {"slip_main_only_frac", getal(slip_main_only_n) / sn}, {"slip_rud_reversals", slip_rud_reversals}, {"late_opschieter", late_opschieter}, {"luff_main_sheet_avg", luff_n > 0 ? (luff_sh_sum / getal(luff_n)) : 0.5}, {"main_drop_twa_deg", main_drop_twa}, {"main_drop_max_twa_deg", main_drop_max_twa}, {"main_drop_avg_jib_sheet", main_drop_n > 0 ? (main_drop_jsh_sum / getal(main_drop_n)) : 1.0}, {"main_drop_start_along_m", main_drop_start_along}, {"saw_main_drop", saw_main_drop}, {"lw_used_bak", lw_used_bak}, {"jib_drop_dist_m", jib_drop_dist}, {"turn_up_dist_m", turn_up_dist}, {"turn_up_max_rud", turn_up_max_rud}, {"turn_up_min_twa_deg", turn_up_min_twa > 170.0 ? 90.0 : turn_up_min_twa}, {"turn_up_entry_spd", turn_up_entry_spd}, {"turn_up_trim_x", turn_up_n > 0 ? (turn_up_trim_sum / getal(turn_up_n)) : 0.0}, {"mob_bear_away_s", mob_bear_away_s}, {"mob_p1_used_bak", mob_p1_used_bak}, {"mob_p1_max_rud", mob_p1_max_rud}, {"mob_p1_avg_sheet", mob_p1_n > 0 ? (mob_p1_sh_sum / getal(mob_p1_n)) : 0.85}, {"mob_p1_lij_frac", getal(mob_p1_lij_n) / maxf(1.0, getal(mob_p1_n))}, {"mob_downwind_dist_m", mob_downwind_dist}, {"mob_luff_loose_frac", getal(mob_luff_loose_n) / maxf(1.0, getal(mob_luff_n))}, {"mob_luff_min_spd", mob_luff_min_spd > 50.0 ? 0.0 : mob_luff_min_spd}, {"mob_tack_rel_bearing_deg", mob_tack_rel_bearing}, {"mob_gybed_p1", mob_gybed_p1}});  // Overstag & sliplijn metrics (Hogerwal + MOB) # Lagerwal metrics # MOB fase 1–3 metrics
}

// Hoofdfunctie: geeft een gesorteerde, getriageerde diagnose terug:
//   { "mode": "speed_only" | "root_cause" | "polish", "primary_focus": String, "items": Array[Dictionary] }
Variant RootCauseAnalyzer::diagnose_dock(Variant m, Variant trace_summary) {
	std::string wal = tekst(m.get("wal", "lager"));
	double clearance = maxf(0.0, getal(m.get("clearance_m", 0.0)));
	double speed_ms = maxf(0.0, getal(m.get("speed_ms", 0.0)));
	double normal_ms = maxf(0.0, getal(m.get("normal_speed_ms", 0.0)));
	double impact_ms = maxf(0.0, getal(m.get("impact_ms", 0.0)));
	double angle_deg = absf(getal(m.get("angle_deg", 0.0)));
	double along_err = getal(m.get("along_err_m", -1.0));
	bool tack_done = ja(m.get("tack_done", true));
	bool tack_req = ja(m.get("tack_required", false));
	int64_t tack_count = geheel(m.get("tack_count", geheel(trace_summary.get("tack_count", tack_done ? 1 : 0))));
	double main_hoist = getal(m.get("main_hoist", 0.0));
	double jib_hoist = getal(m.get("jib_hoist", 0.0));
	double end_twa = getal(m.get("end_twa_abs_deg", -1.0));
	double wind_ms = getal(m.get("wind_ms", trace_summary.get("wind_ms", 5.0)));
	bool has_tr = ja(trace_summary.get("has_trace", false));
	double max_twa = getal(trace_summary.get("max_approach_twa_deg", angle_deg));
	double avg_sh = getal(trace_summary.get("avg_final_sheet", 0.5));
	double max_spd = getal(trace_summary.get("max_spd", speed_ms));
	double min_bd = getal(trace_summary.get("min_board", 1.0));
	double max_rud_f = getal(trace_summary.get("max_rud_final", 0.0));
	double passed_m = getal(trace_summary.get("passed_center_m", 0.0));
	double lij_frac = getal(trace_summary.get("lij_frac_final", 0.0));
	double tx_fwd = getal(trace_summary.get("max_tx_fwd", 0.0));

	// Nieuwe overstag- & sliplijn-metrics
	double pt_lee = getal(trace_summary.get("post_tack_lee_deg", getal(m.get("post_tack_lee_deg", 0.0))));
	double pt_min_spd = getal(trace_summary.get("post_tack_min_spd", 1.0));
	double pt_max_rud = getal(trace_summary.get("post_tack_max_rud", 0.0));
	double pt_lij = getal(trace_summary.get("post_tack_lij_frac", 0.0));
	double pt_bak_s = getal(trace_summary.get("post_tack_bak_s", 0.0));
	double slip_lee = getal(trace_summary.get("slip_lee_deg", 0.0));
	double slip_avg_twa = getal(trace_summary.get("slip_avg_twa_deg", 0.0));
	double slip_max_twa = getal(trace_summary.get("slip_max_twa_deg", 0.0));
	double slip_loose_early = getal(trace_summary.get("slip_loose_early_frac", 0.0));
	double slip_low_spd = getal(trace_summary.get("slip_low_spd_frac", 0.0));
	double slip_pinch = getal(trace_summary.get("slip_pinch_frac", 0.0));
	double slip_lij = getal(trace_summary.get("slip_lij_frac", 0.0));
	double slip_jib_only = getal(trace_summary.get("slip_jib_only_frac", 0.0));
	double slip_main_only = getal(trace_summary.get("slip_main_only_frac", 0.0));
	int64_t slip_zig = geheel(trace_summary.get("slip_rud_reversals", 0));
	bool late_opsch = ja(trace_summary.get("late_opschieter", false));

	// Lagerwal metrics
	double td_m = getal(trace_summary.get("turn_up_dist_m", -1.0));
	double t_rud = getal(trace_summary.get("turn_up_max_rud", 0.0));
	double t_min_twa = getal(trace_summary.get("turn_up_min_twa_deg", 90.0));
	double t_entry_spd = getal(trace_summary.get("turn_up_entry_spd", -1.0));
	double jd_m = getal(trace_summary.get("jib_drop_dist_m", -1.0));
	double drop_max_twa = getal(trace_summary.get("main_drop_max_twa_deg", 0.0));
	double drop_jsh = getal(trace_summary.get("main_drop_avg_jib_sheet", 1.0));
	double drop_start_al = getal(trace_summary.get("main_drop_start_along_m", 0.0));
	bool saw_drop = ja(trace_summary.get("saw_main_drop", false));
	bool lw_bak = ja(trace_summary.get("lw_used_bak", true));
	double start_dd = getal(trace_summary.get("start_dd_m", -1.0));

	double eff_hit = maxf(impact_ms, normal_ms);
	Variant items = Variant::lijst({});

	// ================ TRIAGE 1: HARDE BOTSING / TE SNEL (ALLEEN snelheid & WAAROM!) ================
	// Bv. 7 km/u (1,94 m/s) in de steiger en 3 m naast het mikpunt -> ALLEEN snelheid/oorzaak, NIET locatie!
	bool hard_crash = (wal == "hoger" && (impact_ms >= 0.85 || eff_hit >= 0.85 || speed_ms >= 1.15)) || (wal != "hoger" && (impact_ms >= 0.65 || normal_ms >= 0.55 || speed_ms >= 1.00));
	if (hard_crash) {
		if (wal == "hoger") {
			bool late_tack_broad = has_tr && tack_done && (slip_avg_twa > 58.0 || slip_max_twa > 68.0);
			if (late_tack_broad) {
				items.append(_item("HW-SPD-LATE-TACK", 99, "snelheid"));
			} else if (has_tr && max_twa > 64.0) {
				items.append(_item("HW-SPD-BROAD", 98, "snelheid"));
			}
			if (has_tr && slip_jib_only > 0.25) {
				items.append(_item("HW-SPD-JIB-ONLY", 96, "snelheid"));
			}
			if (has_tr && avg_sh < 0.68) {
				items.append(_item("HW-SPD-SHEETS", 95, "snelheid"));
			}
			if (has_tr && max_spd > 1.05 && items.size() < 2) {
				items.append(_item("HW-SPD-APPROACH", 88, "snelheid"));
			}
			if (items.is_empty()) {
				items.append(_item("HW-SPD-GENERIC", 90, "snelheid"));
			}
		} else {
			// Lagerwal: WAAROM ging hij zo hard?
			if (main_hoist > 0.35) {
				items.append(_item("LW-SPD-MAIN", 99, "snelheid"));
			}
			if (has_tr && td_m >= 0.0 && td_m < 5.8 && wind_ms >= 3.8) {
				items.append(_item("LW-SPD-LATE-TURN", 96, "snelheid"));
			}
			if (jib_hoist > 0.35) {
				items.append(_item("LW-SPD-JIB", 95, "snelheid"));
			}
			if (has_tr && t_rud > 0.01 && t_rud < 0.80) {
				items.append(_item("LW-SPD-SOFT-RUD", 88, "snelheid"));
			}
			if (has_tr && drop_max_twa > 28.0) {
				items.append(_item("LW-SPD-DROP-FALLOFF", 87, "snelheid"));
			}
			if (has_tr && start_dd > 0.0 && start_dd < (wind_ms >= 6.0 ? 13.0 : 11.5)) {
				items.append(_item("LW-SPD-TOO-CLOSE", 85, "snelheid"));
			}
			if (has_tr && jd_m >= 0.0 && jd_m < 10.0 && wind_ms >= 4.0) {
				items.append(_item("LW-SPD-LATE-JIB", 84, "snelheid"));
			}
			if (items.is_empty()) {
				items.append(_item("LW-SPD-GENERIC", 90, "snelheid"));
			}
		}
		_sorteer(items);
		return Variant::boek({{"mode", "speed_only"}, {"primary_focus", "Snelheid & oorzaak (locatie bewust overgeslagen)"}, {"items", _eerste(items, 3)}});
	}

	// ================ TRIAGE 2: DIEPE OORZAAKANALYSE (ALLE PRAKTIJK- & VERBORGEN FOUTEN) ================
	if (wal == "hoger") {
		// 0. Zwaard omhoog
		if (has_tr && min_bd < 0.45) {
			items.append(_item("HW-RC-BOARD", 97, "oorzaak"));
		}

		// 1. Geen overstag (incl. opname1-patroon)
		bool missed_mark = along_err > 2.0;
		bool no_tack = tack_req && !tack_done;
		bool bore_away_beam = has_tr && max_twa > 65.0;
		if (no_tack && bore_away_beam) {
			items.append(_item("HW-RC-OPNAME1", 96, "oorzaak"));
		} else if (no_tack) {
			items.append(_item("HW-RC-NOTACK", 94, "oorzaak"));
		}

		// 2. Verborgen fout H1: Doodvallen in de overstag (te weinig aanloopsnelheid!)
		if (has_tr && tack_done && pt_min_spd > 0.01 && pt_min_spd < 0.36 && (clearance > 1.0 || missed_mark)) {
			items.append(_item("HW-RC-TACK-STALL", 95, "oorzaak"));
		}

		// 3. Praktijkfout #3: Te VROEG overstag (2e overstag nodig, of 1 slag niet te bezeilen!)
		if (tack_done && tack_count >= 2) {
			items.append(_item("HW-RC-EARLY-2TACKS", 94, "oorzaak"));
		} else if (has_tr && tack_done && tack_count == 1 && slip_avg_twa > 0.0 && slip_avg_twa <= 54.0 && (along_err > 2.6 || clearance > 1.8) && pt_lee <= 12.0 && slip_loose_early < 0.35) {
			items.append(_item("HW-RC-EARLY-1SLAG", 91, "oorzaak"));
		}

		// 4. Praktijkfout #4: Te LAAT overstag -> te ruime lijn & te hoge snelheid!
		if (has_tr && tack_done && (slip_avg_twa > 58.0 || slip_max_twa > 68.0)) {
			double d_twa = slip_max_twa > 58.0 ? slip_max_twa : slip_avg_twa;
			items.append(_item("HW-RC-LATE-TACK", 93, "oorzaak"));
		}

		// 5. Verborgen fout H5: Fok te lang bak / vergeten over te zetten na overstag
		if (has_tr && tack_done && pt_bak_s > 2.4) {
			items.append(_item("HW-RC-LONG-BAK", 90, "oorzaak"));
		}

		// 6. Praktijkfout #1: Verlijeren NA de overstag!
		if (tack_done && pt_lee > 9.5) {
			if (has_tr && pt_max_rud > 0.42) {
			} else if (has_tr && pt_lij > 0.30) {
			}
			items.append(_item("HW-RC-POSTTACK-LEE", 89, "oorzaak"));
		}

		// 7. Verborgen fout H2: Knijpen ('pinching') op de sliplijn!
		if (has_tr && tack_done && slip_pinch > 0.25 && (slip_lee > 16.0 || clearance > 1.0 || missed_mark)) {
			items.append(_item("HW-RC-PINCH", 88, "oorzaak"));
		}

		// 8. Verborgen fout H3/H4: Scheve zeilbalans bij het killen
		if (has_tr && slip_jib_only > 0.25) {
			items.append(_item("HW-RC-BAL-JIB", 87, "oorzaak"));
		} else if (has_tr && slip_main_only > 0.25) {
			items.append(_item("HW-RC-BAL-MAIN", 86, "oorzaak"));
		}

		// 9. Praktijkfout #2: Verlijeren BIJ HET UITVAREN van de lijn!
		double slip_lee_thresh = wind_ms >= 6.0 ? 21.0 : 17.5;
		if (has_tr && tack_done && (slip_lee > slip_lee_thresh || (slip_loose_early > 0.30 && clearance > 0.9) || (slip_zig >= 3 && slip_lee > 13.0))) {
			if (slip_loose_early > 0.30 || slip_low_spd > 0.40) {
				items.append(_item("HW-RC-SLIP-LOOSE", 88, "oorzaak"));
			} else if (slip_zig >= 3) {
				items.append(_item("HW-RC-SLIP-ZIGZAG", 85, "oorzaak"));
			} else if (slip_lij > 0.30) {
				items.append(_item("HW-RC-SLIP-LIJ", 85, "oorzaak"));
			} else {
				items.append(_item("HW-RC-SLIP-LEE", 84, "oorzaak"));
			}
		}

		// 10. Abrupte opschieter op het laatst (H6)
		if (has_tr && (late_opsch || ((passed_m > 3.0 && !((no_tack && bore_away_beam)))))) {
			items.append(_item("HW-RC-SHOOT", 80, "oorzaak"));
		}

		// 11. Te ver vóór de steiger stilgevallen (als nog niet afgedekt door sliplijn-oorzaak)
		if (clearance > 1.25 && items.size() < 2) {
			if (has_tr && avg_sh > 0.78 && wind_ms >= 5.5) {
				items.append(_item("HW-RC-SHORT-WIND", 91, "oorzaak"));
			} else if (has_tr && tx_fwd > 0.40) {
				items.append(_item("HW-RC-SHORT-BOW", 86, "oorzaak"));
			} else if (has_tr && lij_frac > 0.30) {
				items.append(_item("HW-RC-SHORT-LIJ", 84, "oorzaak"));
			} else if (items.is_empty()) {
				items.append(_item("HW-RC-SHORT-EARLY", 83, "oorzaak"));
			}
		}

		// 12. Zeilen bleven te strak (niet-crash, lichte botsing)
		if (has_tr && avg_sh < 0.62 && !((no_tack && bore_away_beam && impact_ms <= 0.50)) && items.size() < 3) {
			items.append(_item("HW-RC-SHEET", 68, "oorzaak"));
		}

		// Fijn-afstelling (alleen als er geen grote oorzaak is!)
		if (items.is_empty()) {
			if (along_err > 0.8) {
				items.append(_item("HW-POL-MARK", 50, "fijn"));
			} else if (end_twa > 34.0) {
				items.append(_item("HW-POL-CURVE", 40, "fijn"));
			} else if (impact_ms > 0.15 || speed_ms > 0.18) {
				items.append(_item("HW-POL-SPD", 35, "fijn"));
			}
		}
	} else {
		// ================ LAGERWAL: ALLE 3 PRAKTIJKFOUTEN + VERBORGEN FOUTEN ================
		if (main_hoist > 0.35) {
			items.append(_item("LW-RC-MAIN", 96, "oorzaak"));
		}
		if (jib_hoist > 0.35) {
			items.append(_item("LW-RC-JIB", 90, "oorzaak"));
		}

		// Praktijkfout #1: Al UIT DE WIND draaien tijdens grootzeil laten zakken!
		if (has_tr && drop_max_twa > 26.0) {
			items.append(_item("LW-RC-DROP-FALLOFF", 93, "oorzaak"));
		}

		// Verborgen fout L2: Geen fok bak gezet na grootzeil strijken!
		if (has_tr && saw_drop && main_hoist <= 0.20 && !lw_bak && (clearance > 1.5 || angle_deg > 25.0)) {
			items.append(_item("LW-RC-NO-BAK", 92, "oorzaak"));
		}

		// Praktijkfout #3: Opdraai verpesten (te laat / te vroeg / half roer / doorgedraaid / geen vaart!)
		if (angle_deg > 14.0) {
			if (has_tr && td_m >= 0.0 && td_m < 6.0) {
				items.append(_item("LW-RC-TURN-LATE", 91, "oorzaak"));
			} else if (has_tr && td_m >= 10.5) {
				items.append(_item("LW-RC-TURN-EARLY", 89, "oorzaak"));
			} else if (has_tr && t_entry_spd >= 0.0 && t_entry_spd < 0.45 && jd_m > 16.5) {
				items.append(_item("LW-RC-NO-RUDDERFLOW", 88, "oorzaak"));
			} else if (has_tr && t_min_twa < 68.0) {
				items.append(_item("LW-RC-TURN-OVERTURN", 87, "oorzaak"));
			} else if (has_tr && t_rud > 0.01 && t_rud < 0.80) {
				items.append(_item("LW-RC-TURN-SOFTRUD", 86, "oorzaak"));
			} else {
				items.append(_item("LW-RC-ANGLE", 80, "oorzaak"));
			}
		}

		// Praktijkfout #2: Niet BOVEN HET MIKPUNT de manoeuvre beginnen!
		if (has_tr && saw_drop && absf(drop_start_al) > 4.5 && (along_err < 0.0 || along_err > 3.5)) {
			items.append(_item("LW-RC-NOT-UPWIND-MARK", 84, "oorzaak"));
		}

		if (has_tr && getal(trace_summary.get("main_drop_twa_deg", -1.0)) > 25.0 && drop_max_twa <= 26.0) {
			items.append(_item("LW-RC-DROP-EARLY", 60, "oorzaak"));
		}

		if (items.is_empty() && (impact_ms > 0.16 || normal_ms > 0.18)) {
			items.append(_item("LW-POL-SPD", 45, "fijn"));
		}
	}

	_sorteer(items);
	int64_t top_impact = !items.is_empty() ? geheel(items[0]["impact"]) : 0;
	std::string mode = top_impact >= 65 ? "root_cause" : "polish";
	Variant filtered = Variant::lijst({});
	for (Variant it : items) {
		if (top_impact >= 70 && geheel(it["impact"]) < 48) {
			continue;
		}
		filtered.append(it);
		if (filtered.size() >= 3) {
			break;
		}
	}
	return Variant::boek({{"mode", mode}, {"primary_focus", !filtered.is_empty() ? tekst(filtered[0]["cause_type"]) : "top"}, {"items", filtered}});
}

// Diagnose voor MOB (M14): herkent fase 1 (afvallen), fase 2 (raklengte), fase 3 (dwarspeiling)
// én fase 4 (alle hogerwal-sliplijnfouten!), getriageerd & max 3 punten op impact.
Variant RootCauseAnalyzer::diagnose_mob(Variant m, Variant trace_summary) {
	double dist_m = maxf(0.0, getal(m.get("dist_m", 0.0)));
	double speed_ms = maxf(0.0, getal(m.get("speed_ms", 0.0)));
	bool windward_ok = ja(m.get("windward_ok", true));
	double max_d = getal(m.get("max_dist_mob_m", trace_summary.get("max_dist_mob_m", 0.0)));
	bool has_tr = ja(trace_summary.get("has_trace", false));
	double avg_sh = getal(trace_summary.get("avg_final_sheet", 0.5));
	double tx_fwd = getal(trace_summary.get("max_tx_fwd", 0.0));
	double lij_frac = getal(trace_summary.get("lij_frac_final", 0.0));
	double min_bd = getal(trace_summary.get("min_board", 1.0));
	double max_rud_all = getal(trace_summary.get("max_rud_all", 0.0));
	int64_t tack_count = geheel(m.get("tack_count", geheel(trace_summary.get("tack_count", 1))));
	bool gybed_p1 = ja(trace_summary.get("mob_gybed_p1", false)) || ja(m.get("gybe_hit", false));

	double bear_s = getal(trace_summary.get("mob_bear_away_s", -1.0));
	bool p1_bak = ja(trace_summary.get("mob_p1_used_bak", true));
	double p1_sh = getal(trace_summary.get("mob_p1_avg_sheet", 0.85));
	double p1_rud = getal(trace_summary.get("mob_p1_max_rud", 1.0));
	double p1_lij = getal(trace_summary.get("mob_p1_lij_frac", 0.0));
	double dw_dist = getal(trace_summary.get("mob_downwind_dist_m", -1.0));
	double luff_loose = getal(trace_summary.get("mob_luff_loose_frac", 0.0));
	double dwars = getal(trace_summary.get("mob_tack_rel_bearing_deg", -1.0));

	double pt_lee = getal(trace_summary.get("post_tack_lee_deg", getal(m.get("post_tack_lee_deg", 0.0))));
	double pt_max_rud = getal(trace_summary.get("post_tack_max_rud", 0.0));
	double slip_lee = getal(trace_summary.get("slip_lee_deg", 0.0));
	double slip_avg_twa = getal(trace_summary.get("slip_avg_twa_deg", 0.0));
	double slip_loose_early = getal(trace_summary.get("slip_loose_early_frac", 0.0));
	double slip_pinch = getal(trace_summary.get("slip_pinch_frac", 0.0));
	int64_t slip_zig = geheel(trace_summary.get("slip_rud_reversals", 0));

	Variant items = Variant::lijst({});

	// ================ TRIAGE 1: VEEL TE SNEL LANGS DRENKELING (speed_only -> ALLEEN snelheid & WAAROM!) ================
	if (speed_ms >= 0.80) {
		// Zoek de ECHTE oorzaak van de hoge snelheid (te laat overstag/dwarspeiling, te kort voor de wind, of te laat remmen!)
		if (has_tr && ((dwars > 10.0 && dwars < 74.0) || slip_avg_twa > 60.0)) {
			items.append(_item("MOB-SPD-DWARS-LATE", 99, "snelheid"));
		}
		if (has_tr && dw_dist > 0.0 && dw_dist < 11.5) {
			items.append(_item("MOB-SPD-TOO-SHORT", 97, "snelheid"));
		}
		if (has_tr && bear_s > 5.8) {
			items.append(_item("MOB-SPD-SLOW-BEAR", 94, "snelheid"));
		}
		if (has_tr && avg_sh < 0.65) {
		}
		items.append(_item("MOB-SPD", 96, "snelheid"));
		_sorteer(items);
		return Variant::boek({{"mode", "speed_only"}, {"primary_focus", "Snelheid & oorzaak"}, {"items", _eerste(items, 3)}});
	}

	// ================ TRIAGE 2: DIEPE MOB OORZAAKANALYSE ================
	// Verborgen fout M1: Onbedoeld doorgijpen in fase 1
	if (gybed_p1) {
		items.append(_item("MOB-RC-GYBE", 98, "oorzaak"));
	}

	// Zwaard omhoog
	if (has_tr && min_bd < 0.45) {
		items.append(_item("MOB-RC-BOARD", 97, "oorzaak"));
	}

	// Praktijkfout #1: Niet snel genoeg afvallen (fase 1)
	if (has_tr && bear_s > 5.8) {
		items.append(_item("MOB-RC-SLOW-BEAR", 95, "oorzaak"));
	}

	// Praktijkfout #2A: Te VER voor de wind doorvaren
	if ((max_d > 38.0 || dw_dist > 25.0) && dist_m > 3.5) {
		items.append(_item("MOB-WIDE", 96, "compactheid"));
	} else if (has_tr && dw_dist > 0.0 && dw_dist < 11.5) {
		items.append(_item("MOB-RC-TOO-SHORT", 94, "oorzaak"));
	}

	// Verborgen fout M2: Oploeven uit voor-de-wind met losse zeilen
	if (has_tr && luff_loose > 0.35) {
		items.append(_item("MOB-RC-LUFF-LOOSE", 93, "oorzaak"));
	}

	// Praktijkfout #3: Verkeerde inschatting DWARSPEILING (te vroeg > 106° of 2e overstag vs te laat < 74°)
	if (has_tr && (tack_count >= 2 || (dwars > 106.0 && dist_m > 2.2))) {
		items.append(_item("MOB-RC-DWARS-EARLY", 93, "oorzaak"));
	} else if (has_tr && ((dwars > 10.0 && dwars < 74.0) || slip_avg_twa > 60.0)) {
		items.append(_item("MOB-RC-DWARS-LATE", 92, "oorzaak"));
	}

	// Verkeerde (lij)zijde
	if (!windward_ok) {
		items.append(_item("MOB-LEE", 94, "oorzaak"));
	}

	// Praktijkfout #4: Aan-de-windse lijn uitvaren fouten (gelijk aan hogerwal!)
	if (has_tr && (pt_lee > 11.5 || (dist_m > 4.5 && max_rud_all >= 0.90 && pt_lee > 8.0))) {
		if (pt_max_rud > 0.42) {
		}
		items.append(_item("MOB-RC-POSTTACK-LEE", 92, "oorzaak"));
	}

	if (has_tr && slip_pinch > 0.25 && dist_m > 2.2) {
		items.append(_item("MOB-RC-PINCH", 91, "oorzaak"));
	} else if (has_tr && (slip_loose_early > 0.30 && dist_m > 2.5)) {
		items.append(_item("MOB-RC-SLIP-LOOSE", 91, "oorzaak"));
	} else if (has_tr && slip_zig >= 3 && slip_lee > 15.0) {
		items.append(_item("MOB-RC-SLIP-ZIGZAG", 85, "oorzaak"));
	}

	if (dist_m > 2.4) {
		if (has_tr && tx_fwd > 0.40) {
			items.append(_item("MOB-SHORT-BOW", 90, "oorzaak"));
		} else if (has_tr && lij_frac > 0.30) {
			items.append(_item("MOB-SHORT-LIJ", 84, "oorzaak"));
		} else if (items.is_empty()) {
			items.append(_item("MOB-DIST", 82, "oorzaak"));
		}
	}

	if (max_d > 38.0 && dist_m <= 3.5 && items.size() < 2) {
		items.append(_item("MOB-WIDE", 70, "compactheid"));
	}

	if (items.is_empty() && speed_ms > 0.25) {
		items.append(_item("MOB-POL-SPD", 45, "fijn"));
	}

	_sorteer(items);
	int64_t top_imp = !items.is_empty() ? geheel(items[0]["impact"]) : 0;
	Variant out = Variant::lijst({});
	for (Variant it : items) {
		if (top_imp >= 70 && geheel(it["impact"]) < 48) {
			continue;
		}
		out.append(it);
		if (out.size() >= 3) {
			break;
		}
	}
	return Variant::boek({{"mode", top_imp >= 65 ? "root_cause" : "polish"}, {"primary_focus", !out.is_empty() ? tekst(out[0]["cause_type"]) : "top"}, {"items", out}});
}

Variant RootCauseAnalyzer::_item(const std::string& id, int64_t impact, const std::string& cause_type) {
	return Variant::boek({{"id", id}, {"impact", impact}, {"cause_type", cause_type}});
}

// Zwaarste oorzaak eerst; gelijke blijven op volgorde.
void RootCauseAnalyzer::_sorteer(Variant items) {
	for (int64_t i = 1; i < items.size(); i++) {
		int64_t j = i;
		while (j > 0 && geheel(items[j]["impact"]) > geheel(items[j - 1]["impact"])) {
			Variant ruil = items[j];
			items[j] = items[j - 1];
			items[j - 1] = ruil;
			j -= 1;
		}
	}
}

Variant RootCauseAnalyzer::_eerste(Variant items, int64_t n) {
	Variant uit = Variant::lijst({});
	for (int64_t i = 0; i < mini(n, items.size()); i++) {
		uit.append(items[i]);
	}
	return uit;
}

}  // namespace zeil
