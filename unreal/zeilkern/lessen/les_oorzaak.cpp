// Zoeken waardoor een manoeuvre misging (scripts/academy/wsa/les_oorzaak.gd). Het rekenwerk zit in bron/oorzaak_zoeker.
#include "les_oorzaak.h"

#include "../bron/oorzaak_zoeker.h"

namespace lessen {

static constexpr double DICHTBIJ = 40.0;      // m: van daar af telt de aanloop naar de steiger; opkruisen ervoor hoort er niet bij
static constexpr double GROOT = 45.0;         // m: verder van de drenkeling is het rondje zelf de oorzaak

static bool in(const std::string& x, std::initializer_list<const char*> rij) {
	for (const char* r : rij)
		if (x == r) return true;
	return false;
}

static Variant stuk(const Variant& rij, int64_t van) {
	Variant uit = Variant::lijst({});
	for (int64_t i = maxi(0, van); i < rij.size(); i++) uit.append(rij[i]);
	return uit;
}

static std::vector<std::string> ids_uit(const Variant& diagnose) {
	std::vector<std::string> uit;
	for (const Variant& x : diagnose["items"]) uit.push_back(tekst(x["id"]));
	return uit;
}

bool LesOorzaak::past_bij(const std::string& soort) { return in(soort, {"aanleg", "drenkeling", "overstag", "gijp"}); }

void LesOorzaak::neem(const LesOpdracht& o, const LesStand& s, BoatPhysics& phys, EnvState& env, const Variant& inp, double dt) {
	if (!past_bij(soort)) return;
	t += dt;
	const int64_t n = spoor.size();
	const Vector2 naar = o.doel() - s.p;
	if (soort == "aanleg") {
		const double af = o.tot_steiger(s);
		RootCauseAnalyzer::record_sample(spoor, t, phys, env, inp, maxf(0.0, af), o.lagerwal() ? -naar.x : 0.0);
		if (s.hoek > 60.0) draai_af = NAN;
		else if (std::isnan(draai_af) && s.hoek < 50.0) draai_af = af;
		if (spoor.size() > n) spoor[n]["ver"] = naar.length();
	} else if (soort == "drenkeling") {
		const double hoek = std::atan2(s.boeg.x * naar.y - s.boeg.y * naar.x, s.boeg.dot(naar));
		RootCauseAnalyzer::record_sample(spoor, t, phys, env, inp, -1.0, 0.0, naar.length(), rad_to_deg(absf(hoek)));
	} else {
		RootCauseAnalyzer::record_sample(spoor, t, phys, env, inp);
	}
	if (spoor.size() > n) spoor[n]["hoek"] = s.hoek;
}

Oorzaak LesOorzaak::zoek(const std::string& fout, const LesOpdracht& o, const LesStand& s, double wind, int niveau, const ZeilHulp& hulp, const Variant& teksten) const {
	if (spoor.size() < 4) return {};
	Ids ids;
	if (fout == "klapgijp") ids = {klapgijp(hulp)};
	else if (soort == "aanleg") ids = aanleg(fout, o, s, wind);
	else if (soort == "drenkeling") ids = drenkeling(fout, o, s, wind);
	else if (soort == "overstag") ids = overstag(fout);
	else if (fout == "verkeerd") ids = {"GY-KANT"};
	else if (fout == "plat") ids = {"GY-PLAT"};
	for (const auto& id : ids) {
		const Variant alle = teksten.get(id.c_str());
		const Variant zinnen = alle.soort == Variant::BOEK ? alle.get(niveau <= 2 ? "makkelijk" : "zeiler") : Variant();
		if (zinnen.size() == 2) return {fout, id, tekst(zinnen[0]), tekst(zinnen[1])};
	}
	return {};
}

LesOorzaak::Ids LesOorzaak::aanleg(const std::string& fout, const LesOpdracht& o, const LesStand& s, double wind) const {
	// met vaart langs de steiger schieten is ook te hard
	const bool hard = in(fout, {"te_hard", "tik"}) || (fout == "gemist" && s.v > 0.7);
	if (!hard && !in(fout, {"marge", "zeil", "gemist"})) return {};
	const bool opschieter = o.tekst_uit("manier") == "opschieter";
	if (opschieter && !std::isnan(draai_af)) return {hard ? "OPS-LAAT" : "OPS-VROEG"};
	if (fout == "zeil") return {"LW-RC-MAIN"};
	const Variant som = RootCauseAnalyzer::summarize_trace(laatste_stuk(), wind);
	const bool lager = o.lagerwal();
	// een tik of botsing: dan telt alleen waarom je zo hard ging, niet waar je uitkwam
	const double klap = hard ? maxf(o.aankomst, 0.9) : 0.0;
	const Variant m = Variant::boek({{"wal", lager ? "lager" : "hoger"}, {"clearance_m", maxf(0.0, o.tot_steiger(s))}, {"speed_ms", hard ? klap : minf(s.v, 0.5)},
			{"normal_speed_ms", klap}, {"impact_ms", klap}, {"angle_deg", lager ? absf(90.0 - s.hoek) : 0.0},
			{"along_err_m", absf(s.p.x + s.boeg.x * BOEG * 0.8 - o.doel().x)}, {"tack_required", false}, {"tack_done", geheel(som.get("tack_count", 0)) > 0},
			{"main_hoist", s.groot_op}, {"jib_hoist", s.fok_op}, {"end_twa_abs_deg", s.hoek}, {"wind_ms", wind}});
	const bool niet_los = getal(som.get("avg_final_sheet", 0.5)) < 0.6;      // te vroeg losgelaten kan alleen als ze ook los waren
	Ids uit;
	for (const auto& id : ids_uit(RootCauseAnalyzer::diagnose_dock(m, som))) {
		if (niet_los && in(id, {"HW-RC-SLIP-LOOSE", "HW-RC-SHORT-EARLY", "HW-RC-SHORT-WIND"})) continue;
		if (opschieter && in(id, {"HW-SPD-BROAD", "HW-SPD-LATE-TACK", "HW-RC-LATE-TACK", "HW-RC-SHOOT"})) continue;      // hoort zo bij een opschieter
		uit.push_back(id);
	}
	return uit;
}

LesOorzaak::Ids LesOorzaak::drenkeling(const std::string& fout, const LesOpdracht& o, const LesStand& s, double wind) const {
	if (fout == "lij") return {"MOB-LEE"};
	if (!in(fout, {"hard", "tijd", "gemist"})) return {};
	const Variant som = RootCauseAnalyzer::summarize_trace(spoor, wind);
	if (getal(som["max_dist_mob_m"]) > GROOT) return {"MOB-WIDE"};
	return ids_uit(RootCauseAnalyzer::diagnose_mob(Variant::boek({{"dist_m", o.doel().distance_to(s.p)}, {"speed_ms", fout == "hard" ? maxf(s.v, 0.85) : minf(s.v, 0.5)}, {"windward_ok", true}}), som));
}

/// Hoe begon je aan de draai, en bleef je sturen?
LesOorzaak::Ids LesOorzaak::overstag(const std::string& fout) const {
	if (!in(fout, {"mislukt", "traag", "in_wind"})) return {};
	const auto uit = [&](int64_t i, const char* k) { return getal(spoor[i][k]); };
	// de laatste keer dat de boot vanaf aan de wind de wind in draaide
	int64_t b = -1;
	for (int64_t i = 1; i < spoor.size(); i++)
		if (uit(i, "hoek") < 45.0 && uit(i - 1, "hoek") >= 45.0 && signf(uit(i, "twa")) == signf(uit(i - 1, "twa"))) b = i;
	if (b < 0) return {};
	double roer = 0.0, meest = 0.0;
	int n = 0;
	for (int64_t i = b; i < spoor.size(); i++) {
		if (uit(i, "hoek") >= 45.0) continue;
		n++;
		roer += absf(uit(i, "rud"));
		meest = maxf(meest, absf(uit(i, "rud")));
	}
	if (uit(b, "sh") > 0.55) return {"OV-SCHOOT"};
	if (uit(maxi(0, b - 7), "u") < 0.9) return {"OV-VAART"};      // een tel voor de draai
	if (fout != "traag" && roer / n < 0.2) return {"OV-LOS"};
	if (meest > 0.7) return {"OV-ROER"};
	return {};
}

/// Nooit aangetrokken, te vroeg weer los, of te snel gedraaid voor de hulp.
std::string LesOorzaak::klapgijp(const ZeilHulp& hulp) const {
	if (hulp.wending && hulp.zeilen != "los") return "GY-SNEL";
	for (const Variant& x : stuk(spoor, spoor.size() - 80))      // de laatste 12 s
		if (getal(x["sh"]) < 0.3) return "GY-VROEG";
	return "GY-SCHOOT";
}

Variant LesOorzaak::laatste_stuk() const {
	int64_t i = spoor.size() - 1;
	while (i > 0 && getal(spoor[i - 1]["ver"]) < DICHTBIJ) i--;
	return stuk(spoor, i);
}

}  // namespace lessen
