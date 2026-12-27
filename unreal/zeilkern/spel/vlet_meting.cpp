// De getallen voor het meetpaneel en de grafieken (scripts/ui/hud_controller.gd en physics_graphs.gd).
#include <cstdarg>
#include <cstdio>

#include "vlet_binnen.h"

namespace vletspel {

namespace {

std::string zet(const char* vorm, ...) {
	char t[160];
	va_list a;
	va_start(a, vorm);
	std::vsnprintf(t, sizeof t, vorm, a);
	va_end(a);
	return t;
}

}  // namespace

void VletSpel::Binnen::maak_meting() {
	const Variant& t = vlet.telemetry;
	Meting& m = uitleg.meting;
	m.regels.clear();
	if (!t.has("twa_deg")) return;
	const auto g = [&](const char* k) { return getal(t[k]); };

	m.wind_ms = env.wind_speed;
	m.wind_hoek = clampf(g("twa_deg"), 0.0, 180.0);
	m.vaart_kn = meters.vaart_kn;
	m.vmg_kn = g("vmg_kn");
	m.druk.clear();
	for (int64_t i = 0; i < vlet.vlm.main_chord_dp.size(); i++) m.druk.push_back(vlet.vlm.main_chord_dp[i]);
	m.los = clampf(g("vlm_main_f_sep"), 0.0, 1.0);
	const Variant& tabel = vlet.cfg["hydrostatica"]["kn_tabel"];
	const Variant &hoeken = tabel["hoeken_graden"], &rijen = tabel["kn_m"], &boord = tabel["dolboord_onder_graden"];
	m.kenterhoek = getal(boord[boord.size() - 1]);
	m.armen.clear();
	const Variant& kn = rijen[rijen.size() - 1];      // de zwaarste boot uit de tabel
	for (int64_t i = 0; i < hoeken.size() && getal(hoeken[i]) <= 50.0; i++) {
		const double graden = getal(hoeken[i]), arm = getal(kn[i]) - (g("kg_m") + g("fsc_m")) * std::sin(deg_to_rad(graden));
		m.armen.push_back({graden, graden > m.kenterhoek ? arm * 0.45 : arm});      // met het boord onder water loopt hij vol
	}
	m.helling = absf(rad_to_deg(vlet.phi));
	m.arm = absf(g("gz_m"));
	m.gm = g("gm_t_fluid_m");

	auto& r = m.regels;
	const auto kop = [&](const char* naam) { r.push_back({naam, ""}); };
	kop("Wind en zeilen");
	r.push_back({"Schijnbare wind", zet("%.1f m/s, %.0f°", g("schijnbare_wind"), g("schijnbare_wind_hoek"))});
	std::string druk;
	for (const double p : m.druk) druk += zet("%+.0f ", p);
	r.push_back({"Druk grootzeil, voor naar achter", druk + "Pa"});
	r.push_back({"Lucht laat los vanaf", m.los > 0.99 ? "nergens" : zet("%.0f%% van het zeil", m.los * 100.0)});
	r.push_back({"Klapperen voor, achter", zet("%.0f%%, %.0f%%", g("vlm_main_luff_front") * 100.0, g("vlm_main_luff_back") * 100.0)});
	r.push_back({"Spleet: wind op fok, grootzeil", zet("%+.1f°, %+.1f°", g("vlm_slot_upwash_jib_deg"), -g("vlm_slot_downwash_main_deg"))});
	r.push_back({"Vooruit: grootzeil, fok", zet("%.0f N, %.0f N", g("main_drive_N"), g("jib_drive_N"))});
	r.push_back({"Schoot: grootzeil, fok", zet("%.0f N, %.0f N", g("main_sheet_tension_N"), g("jib_sheet_tension_N"))});
	r.push_back({"Gaffel valt weg", zet("%.0f°", g("gaff_twist_deg"))});
	r.push_back({"Snelheid tegen de wind in", zet("%+.1f knopen", m.vmg_kn)});
	kop("Onder water");
	r.push_back({"Zwaard", zet("%.0f N bij %.1f°", absf(g("zwaard_lateral_force_N")), g("zwaard_alpha_deg"))});
	r.push_back({"Roer", zet("%.0f N bij %.1f°", absf(g("roer_lateral_force_N")), g("roer_alpha_deg"))});
	r.push_back({"Verlijeren", zet("%.1f°", absf(rad_to_deg(vlet.leeway)))});
	r.push_back({"Weerstand: wrijving, golven", zet("%.0f N, %.0f N", g("R_wrijving_N"), g("R_golf_N"))});
	r.push_back({"Weerstand: zijkracht, spiegel", zet("%.0f N, %.0f N", g("R_induced_N"), g("R_transom_N"))});
	r.push_back({"Getal van Froude", zet("%.2f", g("froude"))});
	kop("Draaien");
	r.push_back({"Zeilpunt, lateraal punt", zet("%+.2f m, %+.2f m", vlet.ce, vlet.clr)});
	r.push_back({"Zeilen, romp en zwaard, roer", zet("%+.0f, %+.0f, %+.0f Nm", g("zeilen_gier_Nm"), g("romp_zwaard_gier_Nm"), g("roer_gier_Nm"))});
	const double loeft = g("luff_rate_deg_s");
	r.push_back({loeft >= 0.0 ? "Loeft op" : "Valt af", zet("%.1f° per s", absf(loeft))});
	r.push_back({"Draaicirkel", ja(t["icr_defined"]) ? zet("%.1f m", g("turn_radius_m")) : "rechtdoor"});
	kop("Boot");
	r.push_back({"Helling, voor omhoog", zet("%.0f°, %+.1f°", m.helling, g("pitch_deg"))});
	r.push_back({"Stabiliteit: GM, arm", zet("%.2f m, %.2f m", m.gm, m.arm)});
	r.push_back({"Nat oppervlak, waterlijn", zet("%.2f m², %.2f m", g("S_nat_live"), g("Lwl_live"))});
	r.push_back({"Gewicht, water aan boord", zet("%.0f kg, %.0f kg", g("total_mass_kg"), g("water_in_boat_kg"))});
}

}  // namespace vletspel
