// De krachtpijlen (scripts/academy/explain_overlays.gd) en de zeilpunten (force_centre_overlay.gd), en wat er aan en uit gaat.
#include <cstdio>

#include "vlet_binnen.h"

namespace vletspel {

namespace {

constexpr double M_PER_MS = 0.55, M_PER_N = 0.012, HOOGUIT = 7.0, MINSTENS = 0.15;      // m pijl per m/s wind en per N; kortere pijlen blijven weg
constexpr double PUNT_N = 150.0;      // N per m pijl bij de zeilpunten

std::string zet(const char* vorm, double a, double b = 0.0) {
	char t[120];
	std::snprintf(t, sizeof t, vorm, a, b);
	return t;
}

/// Een pijl die in top eindigt (wind), of die in top begint (kracht).
void pijl(std::vector<Merk>& uit, const Stand3& mee, const Vector3& top, const Vector3& wat, double maal, bool erin, uint32_t kleur, const std::string& tekst, double hoger = 0.45, double dik = 0.07) {
	const double groot = wat.length(), lang = minf(groot * maal, HOOGUIT);
	if (lang < MINSTENS) return;
	const Vector3 d = wat * (lang / groot), van = erin ? top - d : top, naar = van + d;
	uit.push_back({Merk::PIJL, {punt(mee * van), punt(mee * naar)}, kleur, dik, tekst, punt(mee * (van + d * 0.5) + Vector3(0.0, hoger, 0.0))});
}

void stip(std::vector<Merk>& uit, const Stand3& mee, const Vector3& plek, double straal, uint32_t kleur, const std::string& tekst, double hoger) {
	uit.push_back({Merk::STIP, {punt(mee * plek)}, kleur, straal, tekst, punt(mee * plek + Vector3(0.0, hoger, 0.0))});
}

}  // namespace

const char* toon_naam(Toon t) {
	switch (t) {
		case TOON_PIJLEN: return "Krachtpijlen";
		case TOON_PUNTEN: return "Zeilpunt en lateraal punt";
		case TOON_DRUK: return "Druk op het zeil";
		case TOON_STROOM: return "Luchtstroom";
		case TOON_METEN: return "Meetgegevens";
		case TOON_GRAFIEKEN: return "Grafieken";
	}
	return "";
}

void VletSpel::Binnen::wissel_uitleg(uint32_t wat) {
	uitleg.toon ^= wat;
	if (wat & TOON_METEN) uitleg.toon &= ~TOON_GRAFIEKEN;      // die staan op dezelfde plek
	if (wat & TOON_GRAFIEKEN) uitleg.toon &= ~TOON_METEN;
	for (const Toon t : {TOON_PIJLEN, TOON_PUNTEN, TOON_DRUK, TOON_STROOM, TOON_METEN, TOON_GRAFIEKEN})
		if (wat & t) meters.bericht = std::string(toon_naam(t)) + (uitleg.toon & t ? ": aan" : ": uit");
	meet_wacht = 0.0;
}

/// Na elk beeld. Alles hoort bij het zeilen: niet aan wal of in een motorboot.
void VletSpel::Binnen::maak_uitleg(double dt) {
	uitleg.merken.clear();
	for (Zeil& z : beeld.zeil) z.kleuren.clear();
	for (auto& w : uitleg.wol) w.clear();
	if (te_voet || aan_stuur >= 0) {
		uitleg.meting.regels.clear();
		return;
	}
	maak_wol();
	const Houding& h = beeld.boot;      // vloeiend: alles beweegt mee met de getekende boot
	const Stand3 mee = stand(h);
	if (uitleg.toon & TOON_STROOM) maak_stroom(mee);
	else stroom.clear();
	if (uitleg.toon & TOON_PIJLEN) maak_pijlen(mee);
	if (uitleg.toon & TOON_PUNTEN) maak_punten(mee);
	if (uitleg.toon & TOON_DRUK) maak_druk();
	meet_wacht -= dt;
	if (!(uitleg.toon & (TOON_METEN | TOON_GRAFIEKEN))) uitleg.meting.regels.clear();
	else if (meet_wacht <= 0.0) {      // vijf keer per seconde, anders zijn de getallen niet te lezen
		maak_meting();
		meet_wacht = 0.2;
	}
}

void VletSpel::Binnen::maak_pijlen(const Stand3& mee) {
	std::vector<Merk>& uit = uitleg.merken;
	const Basis terug = vlet.get_boat_basis().inverse();
	const Vector3 vooruit = vlet.get_forward_xz(), bakboord = vlet.get_right_xz() * -1.0;
	Vector3 vaart = vlet.get_world_velocity();
	vaart.y = 0.0;
	const Vector3 wind(vlet.awx_world, 0.0, vlet.awz_world);
	pijl(uit, mee, terug * Vector3(0.0, 4.6, 0.0), terug * wind, M_PER_MS, true, 0x5A8CFFFF, zet("Ware wind %.1f m/s", wind.length()), -0.4);
	const Vector3 schijn = wind - vaart;
	const double hoek = schijn.length() > 0.01 ? rad_to_deg(std::acos(clampf(-schijn.dot(vooruit) / schijn.length(), -1.0, 1.0))) : 0.0;
	pijl(uit, mee, Vector3(vlet.mast_x_local, 4.9, 0.0), terug * schijn, M_PER_MS, true, 0x33F2FFFF, zet("Schijnbare wind %.1f m/s (%.0f°)", schijn.length(), hoek));

	Vector3 kracht = vlet.get_boat_basis() * vlet.sail_force_vec;
	kracht.y = 0.0;
	pijl(uit, mee, vlet.vlm.ce_local, terug * kracht, M_PER_N, false, 0x40E64DFF, zet("Zeilkracht %.0f N (vooruit %.0f N)", kracht.length(), kracht.dot(vooruit)));
	const Variant& aan = vlet.cfg["aanhangsels"];
	const double zwaard_x = getal(aan["zwaard"]["x"]) - 2.85, roer_x = getal(aan["roer"]["x"]) - 2.85;      // vanaf de spiegel
	pijl(uit, mee, Vector3(zwaard_x, -0.15, 0.0), terug * (bakboord * vlet.board_side_force), M_PER_N, false, 0xFF8C1AFF, zet("Zwaardkracht %.0f N", absf(vlet.board_side_force)));
	pijl(uit, mee, Vector3(roer_x, -0.05, 0.0), terug * (bakboord * vlet.rudder_side_force), M_PER_N, false, 0xFF4048FF, zet("Roerkracht %.0f N", absf(vlet.rudder_side_force)));

	const double snel = vaart.length();
	if (snel <= 0.15) return;
	const Vector3 boeg_plek(2.9, 0.35, 0.0);      // wit: waar de boeg heen wijst, geel: waar de boot echt heen gaat
	pijl(uit, mee, boeg_plek, terug * vooruit * 3.5, 1.0, false, 0xF2F2F2FF, "", 0.45, 0.035);
	pijl(uit, mee, boeg_plek, terug * (vaart * (3.5 / snel)), 1.0, false, 0xFFE633FF, zet("Verlijeren %.0f°", rad_to_deg(absf(vlet.leeway))));
}

void VletSpel::Binnen::maak_punten(const Stand3& mee) {
	std::vector<Merk>& uit = uitleg.merken;
	const Variant& t = vlet.telemetry;
	if (!t.has("ce_local_m")) return;      // nog niet gerekend
	const Vector3 ce = t["ce_local_m"].p3, clr = t["clr_local_m"].p3;
	const bool zeil_er = ja(t["ce_resultant_defined"]), water_er = ja(t["clr_resultant_defined"]);
	const double loeft = getal(t["luff_rate_deg_s"]), zij = getal(t["sail_Fport_N"]);
	if (zeil_er && water_er) {      // de arm: recht omlaag en dan opzij
		const Vector3 a = mee * ce, c = mee * clr;
		uit.push_back({Merk::LIJN, {punt(a), punt(Vector3(a.x, c.y, a.z)), punt(c)}, 0xFFEB40FF, 0.0, "", {}});
	}
	static const char* const SLEUTEL[2][3] = {{"grootzeil_punt_local", "grootzeil_kracht_local", "grootzeil_gier_Nm"}, {"fok_punt_local", "fok_kracht_local", "fok_gier_Nm"}};
	static const uint32_t KLEUR[2] = {0xFF6650FF, 0xFFBF26FF};
	for (int i = 0; i < 2; i++) {
		const Vector3 plek = t[SLEUTEL[i][0]].p3, kracht = t[SLEUTEL[i][1]].p3;
		if (kracht.length() <= 2.0) continue;
		const double draai = getal(t[SLEUTEL[i][2]]);
		stip(uit, mee, plek, 0.10, KLEUR[i], "", 0.0);
		pijl(uit, mee, plek, kracht, 1.0 / PUNT_N, false, KLEUR[i],
				zet(i == 0 ? "Grootzeil %.0f N\n" : "Fok %.0f N\n", kracht.length()) + zet(draai * zij < 0.0 ? "loeft op %.0f Nm" : "valt af %.0f Nm", absf(draai)), 0.18, 0.03);
	}
	if (t.has("roer_cp_local")) stip(uit, mee, t["roer_cp_local"].p3, 0.10, 0x66FF80FF, zet("Roer %+.0f Nm", getal(t["roer_gier_Nm"])), -0.4);
	if (zeil_er) stip(uit, mee, ce, 0.15, 0xFF66C8FF, zet("Zeilpunt %+.2f m", vlet.ce), 0.35);
	if (water_er) stip(uit, mee, clr, 0.15, 0x33E6FFFF, zet("Lateraal punt %+.2f m", vlet.clr), -0.35);
	stip(uit, mee, vlet.hydro.cg_local, 0.12, 0xFFD94DFF, zet(loeft >= 0.0 ? "Zwaartepunt, loeft op %.1f°/s" : "Zwaartepunt, valt af %.1f°/s", absf(loeft)), 0.35);
}

}  // namespace vletspel
