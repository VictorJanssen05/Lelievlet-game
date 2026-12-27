// Een parkoers varen (scripts/gameplay/course_mode.gd). De regels zelf staan in wedstrijd/baanloop.cpp.
#include "baan_spel.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <sstream>

#include "../wedstrijd/race_baan.h"

namespace vletspel {

using namespace zeil;
using namespace wedstrijd;

static constexpr double WIND = 10.5;      // m/s, windkracht 5: op elk parkoers dezelfde wind (NetWereld.RACE_WINDSTAND)
static const struct { const char *bestand, *plaatje; } LIJST[] = {{"t1_01_eerste_rak.json", "route"}, {"t1_02_slalom.json", "zigzag"}, {"t1_03_opkruisen.json", "boei"}, {"t1_04_gijpen.json", "gijp"},
		{"t2_01_hoger_wal.json", "steiger"}, {"t2_02_lager_wal.json", "steiger"}, {"t2_03_afvaren_lager_wal.json", "zeilboot"}, {"t2_04_man_over_boord.json", "bocht"}};

std::string BaanSpel::laad(const std::function<std::string(const char*)>& lees) {
	for (const auto& [bestand, plaatje] : LIJST) {
		bool goed = false;
		const Variant d = Variant::lees_json(lees(bestand), &goed);
		if (!goed || d.soort != Variant::BOEK) return bestand;
		Baan b = Baan::lees(d, plas.vertrek, &plas);
		if (!b.fout.empty()) return bestand + (": " + b.fout);
		for (const auto& [van, naar] : {std::pair<std::string, std::string>{"(toets 7)", "({groot_strijk})"}, {"(F)", "({fok_over})"}})
			for (size_t i; (i = b.uitleg.find(van)) != std::string::npos;) b.uitleg.replace(i, van.size(), naar);
		banen.push_back(b);
	}
	for (int r = 0; r < RACES; r++) {      // passend bij de wind van de kaart; past er een niet, dan staat hij niet in de lijst
		const Baan b = race_baan(static_cast<RaceSoort>(r), plas, bezet, plas.vertrek, env.wind_base_from);
		if (b.fout.empty()) banen.push_back(b);
	}
	return "";
}

const char* BaanSpel::plaatje(int i) const {
	const int g = banen[static_cast<size_t>(i)].groep;
	return g == EIGEN_GROEP ? "boei" : g == 3 ? "beker" : LIJST[i].plaatje;
}

void BaanSpel::klaarzetten(int i, bool doe_voor) {
	nr = i;
	eigen.reset();
	proef = false;
	begin_baan(doe_voor);
}

void BaanSpel::klaarzetten_proef(const Baan& b) {
	eigen = b;
	proef = true;
	begin_baan(false);
}

void BaanSpel::opnieuw() { proef ? begin_baan(false) : klaarzetten(nr); }

void BaanSpel::begin_baan(bool doe_voor) {
	voordoen = doe_voor;
	automaat = Stuurautomaat();
	if (!loop) wind_was = env.wind_base_from;
	samen.reset();
	const Baan& b = baan();
	env.wind_base_from = env.wind_from = b.wind_van;
	env.reset_rng(b.toeval);
	env.gust_enabled = false;
	zet_wind(WIND);
	maak_klaar(b.start);
	if (b.groep != 3) return;
	race = std::make_unique<RaceSpel>(b, tegenstanders, phys, env, plas, mijn_boot);
	zin = "Blijf achter de startlijn tot de toeter.";
}

void BaanSpel::klaarzetten_samen(const Baan& b, const Vector2& plek) {
	voordoen = proef = false;
	if (!loop) wind_was = env.wind_base_from;
	eigen = b;
	samen.emplace();
	maak_klaar(plek);
	zin = "Blijf achter de startlijn tot de toeter.";
}

/// Boot, zeilen en boeien klaar; de wind staat al goed.
void BaanSpel::maak_klaar(const Vector2& plek) {
	const Baan& b = baan();
	env.gust_enabled = false;      // overal dezelfde wind, dan is elke rit eerlijk
	race.reset();
	loop = std::make_unique<BaanLoop>(b, [this](const std::string& s, const std::string& tekst) {
		soort = s;
		zin = tekst;
		zin_t = s == "hard" || s == "let_op" ? 4.0 : 3.0;
	});
	phys.obstacles = Variant::lijst({});
	for (const Steiger& s : b.steigers) phys.obstacles.append(Variant::boek({{"a", s.a}, {"b", s.b}, {"r", s.r}}));
	phys.reset_state(plek.x, plek.y, b.koers);
	for (const char* k : {"rudder", "player", "crew_trim_x", "crew_hike_z", "rif"}) inp[k] = 0.0;
	for (const char* k : {"main_hoist", "jib_hoist", "board"}) inp[k] = 1.0;
	inp["sheet"] = inp["jib_sheet"] = 0.45;
	inp["jib_mode"] = "normal";
	inp["auto_hike"] = true;
	inp["bailing"] = inp["stormfok"] = false;
	phys.zet_rif(0.0);
	t = 0.0;
	klaar_t = -1.0;
	soort = "goed";
	zin = "Vaar over de startlijn. Dan gaat de klok lopen.";
	zin_t = 5.0;
	leg_spullen();
	verplaatst();
}

void BaanSpel::stop() {
	race.reset();
	eigen.reset();
	proef = false;
	samen.reset();
	loop.reset();
	phys.obstacles = Variant::lijst({});
	env.wind_base_from = env.wind_from = wind_was;
	env.gust_enabled = true;
	spullen.clear();
	spullen_versie++;
	gestopt();
}

void BaanSpel::voor(double dt) {
	if (!voordoen) return;
	const Variant wil = automaat.stuur(loop->af() ? nullptr : loop->doel(), plek(), phys, env, dt);
	for (const auto& [k, v] : *wil.bk) inp[k.c_str()] = v;
	inp["player"] = inp["rudder"];
	inp["free_helm"] = false;
}

void BaanSpel::stap(double dt, bool klap) {
	t += dt;
	if (race) {
		for (const auto& n : race->stap(dt, klap)) {
			if (loop->af()) break;
			loop->straf += n.straf;
			soort = n.soort;
			zin = n.zin + (n.straf > 0.0 ? " +" + std::to_string(static_cast<int>(n.straf)) + " s" : "");
			zin_t = 4.0;
		}
		if (!race->race.gestart()) return;
		t = race->race.tijd();
		klap = klap && !race->raakt_boot();
	}
	if (samen) {
		if (!gestart()) return;
		t = env.sim_time - samen->start_t;
	}
	if (loop->af()) return;
	const size_t was = loop->volgende;
	if (klap) loop->klap(phys.impact_speed, phys.impact_kind, phys.impact_point);
	const Vector3 f = phys.get_forward_xz();
	loop->volg(plek(), Vector2(f.x, f.z), t);
	if (loop->volgende != was) leg_spullen();
	if (loop->af()) klaar_t = 1.8;
}

void BaanSpel::verder(double dt) {
	zin_t = maxf(0.0, zin_t - dt);
	if (klaar_t > 0.0) klaar_t = maxf(0.0, klaar_t - dt);
}

bool BaanSpel::doel(Vector2& waar) const {
	const Poort* p = loop && !loop->af() ? loop->doel() : nullptr;
	if (p) waar = p->midden;
	return p != nullptr;
}

bool BaanSpel::lijn_zichtbaar(size_t i) const {
	constexpr double SAMEN = 30.0;      // m
	const Poort& p = baan().poorten[i];
	if (p.soort != Poort::START && p.soort != Poort::FINISH) return true;
	const size_t nu = loop ? loop->volgende : 0;
	for (size_t k = 0; k < baan().poorten.size(); k++) {
		const Poort& q = baan().poorten[k];
		if (k == i || q.soort == p.soort || (q.soort != Poort::START && q.soort != Poort::FINISH) || q.midden.distance_to(p.midden) > SAMEN) continue;
		const size_t start = p.soort == Poort::START ? i : k;
		return (p.soort == Poort::START) == (nu <= start);
	}
	return true;
}

/// Startlijn oranje, poortjes rood links en groen rechts, finish wit, te ronden boeien geel.
void BaanSpel::leg_spullen() {
	spullen.clear();
	spullen_versie++;
	const auto leg = [&](Voorwerp::Soort s, const Vector2& w, double draai = 0.0, double lengte = 1.0) { spullen.push_back({s, {w.x, 0.0, w.y}, draai, lengte, false}); };
	const auto langs = [](const Vector2& d) { return std::atan2(-d.y, getal(d.x)); };
	for (const Steiger& s : baan().steigers) leg(Voorwerp::STEIGER, (s.a + s.b) * 0.5, langs(s.b - s.a), s.a.distance_to(s.b));
	for (size_t i = 0; i < baan().poorten.size(); i++) {
		const Poort& p = baan().poorten[i];
		switch (p.soort) {
			case Poort::BOEI: leg(Voorwerp::BOEI_GEEL, p.midden); break;
			case Poort::AANLEG: leg(Voorwerp::MIKPUNT, p.midden - p.normaal * 0.18, langs(p.richting)); break;
			case Poort::DRENKELING:
				if (i == loop->volgende) leg(Voorwerp::DRENKELING, p.midden);
				break;
			default: {
				if (!lijn_zichtbaar(i)) break;
				const bool start = p.soort == Poort::START, finish = p.soort == Poort::FINISH;
				leg(start ? Voorwerp::BOEI_ORANJE : finish ? Voorwerp::BOEI_WIT : Voorwerp::BOEI_ROOD, p.links);
				leg(start ? Voorwerp::BOEI_ORANJE : finish ? Voorwerp::BOEI_WIT : Voorwerp::BOEI_GROEN, p.rechts);
			}
		}
	}
}

void BaanSpel::zeg(const std::string& soort_, const std::string& zin_, double straf) {
	if (!loop || loop->af()) return;
	loop->straf += straf;
	soort = soort_;
	zin = zin_ + (straf > 0.0 ? " +" + std::to_string(static_cast<int>(straf)) + " s" : "");
	zin_t = 4.0;
}

bool BaanSpel::gestart() const { return race ? race->race.gestart() : !samen || (samen->fase != Samen::WACHT && env.sim_time >= samen->start_t); }

double BaanSpel::toon_klok() const {
	if (gestart()) return klok();
	return race ? race->race.tot_start() : samen->fase == Samen::WACHT ? 0.0 : samen->start_t - env.sim_time;
}

std::vector<BaanSpel::Regel> BaanSpel::stand() const {
	if (samen) return samen->stand;
	std::vector<Regel> uit;
	for (const Race::Regel& r : race->race.stand(*loop, plek())) {
		uint32_t kl = kleur::WIT;
		for (const Tegenstander& a : race->race.boten) if (a.naam == r.naam) kl = boten::VLOOT[a.boot].scherm;
		uit.push_back({r.naam, kl, r.tijd, r.jij, false});
	}
	return uit;
}

std::vector<BaanSpel::Stip> BaanSpel::stippen() const {
	if (samen) return samen->boten;
	std::vector<Stip> uit;
	for (size_t i = 0; race && i < race->nieuw.size(); i++) uit.push_back({race->nieuw[i].plek, boten::VLOOT[race->race.boten[i].boot].scherm});
	return uit;
}

const std::string& BaanSpel::raad(bool& wijken) const {
	wijken = samen ? samen->raad_wijken : race->scheids.raad_wijken;
	return samen ? samen->raad : race->scheids.raad;
}

double BaanSpel::klok() const {
	if (samen) return (loop->stand == BaanLoop::BINNEN ? loop->eind_t : t) + loop->straf;
	if (race) return (loop->stand == BaanLoop::BINNEN ? loop->eind_t : race->race.tijd()) + loop->straf;
	return loop->stand == BaanLoop::WACHT ? 0.0 : loop->netto();
}

int BaanSpel::sterren() const { return !race ? loop->sterren() : loop->stand != BaanLoop::BINNEN ? 0 : std::max(1, 4 - race->plaats(*loop)); }

BaanSpel::Score BaanSpel::score(const std::string& id) const {
	const auto i = scores.find(id);
	return i == scores.end() ? Score() : i->second;
}

bool BaanSpel::bewaar() {
	if (voordoen || proef || loop->stand != BaanLoop::BINNEN) return false;
	Score& s = scores[baan().id];
	const bool sneller = s.tijd <= 0.0 || klok() < s.tijd;
	s.sterren = std::max(s.sterren, sterren());
	if (sneller) s.tijd = klok();
	return sneller;
}

std::string BaanSpel::voortgang() const {
	std::string uit;
	char t_[24];
	for (const auto& [id, s] : scores) {
		std::snprintf(t_, sizeof t_, "=%d/%.1f", s.sterren, s.tijd);
		uit += (uit.empty() ? "" : " ") + id + t_;
	}
	return uit;
}

void BaanSpel::lees_voortgang(const std::string& regel) {
	scores.clear();
	std::istringstream in(regel);
	for (std::string stuk; in >> stuk;) {
		const size_t i = stuk.find('=');
		Score s;
		if (i != std::string::npos && std::sscanf(stuk.c_str() + i + 1, "%d/%lf", &s.sterren, &s.tijd) == 2) scores[stuk.substr(0, i)] = {std::clamp(s.sterren, 0, 3), s.tijd};
	}
}

}  // namespace vletspel
