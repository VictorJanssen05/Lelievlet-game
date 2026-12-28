// Een wedstrijd tegen andere spelers. De server zegt wanneer de toeter gaat en houdt de stand bij; elke speler legt zelf dezelfde baan uit
// en kijkt bij zichzelf of hij goed vaart en voorrang geeft.
#include "samen.h"

#include "../wedstrijd/race.h"
#include "../wedstrijd/race_baan.h"

namespace vletspel {

using namespace wedstrijd;

namespace {
constexpr double KIJK = 0.1, MELD = 1.0;      // s: zo vaak kijkt de scheidsrechter, en zo vaak sturen we hoe ver we zijn
constexpr double LAAT = 3.0;                  // s na de toeter: dan kwam je later binnen
constexpr double RAAK = 6.5;                  // m tussen de boten
}

void VletSpel::Binnen::Samen::leg_race() {
	const net::Wedloop& w = klant.wedloop;
	race_ronde = w.ronde;
	race_soort = w.soort;
	race_van = b.env.wind_base_from;
	race_bft = b.windkracht;
	Baan baan = race_baan(static_cast<RaceSoort>(std::clamp(w.soort, 0, RACES - 1)), b.plas, b.baan.bezet, b.plas.vertrek, race_van);
	gemeld = -1;
	getoeterd = gebotst = false;
	scheids = {};
	if (!baan.fout.empty()) {
		melding = beheerder() ? "Deze baan past niet bij deze wind. Kies een andere" : "Deze baan past niet bij deze wind";
		if (!b.baan.bezig()) ligplek();
		return;
	}
	const net::Speler* ik = klant.ik();
	b.neem_vlet();
	b.te_voet = false;
	b.aan_stuur = -1;
	b.baan.klaarzetten_samen(baan, startplek(baan, ik ? ik->plek : 0));
	b.zet_wind();
	plek_was = b.baan.plek();
	if (beheerder() && w.zelf_start && w.fase == net::Wedloop::WACHT) scherm.open();
}

/// Elk beeld: een nieuwe ronde klaarleggen, en de stand voor het scherm.
void VletSpel::Binnen::Samen::race_beeld() {
	const net::Wedloop& w = klant.wedloop;
	if (klant.wedloop_versie == 0) return;
	const bool wacht = w.fase == net::Wedloop::WACHT || w.fase == net::Wedloop::AFTELLEN;
	const bool anders = w.soort != race_soort || b.env.wind_base_from != race_van || b.windkracht != race_bft;
	if (w.ronde != race_ronde || (wacht && anders)) leg_race();
	// de vorige baas ging weg en nu ben jij het: dan komt de startknop vanzelf in beeld
	if (beheerder() && !was_baas && w.zelf_start && w.fase == net::Wedloop::WACHT && scherm.wat == SamenScherm::DICHT) scherm.open();
	was_baas = beheerder();
	if (!b.baan.samen) return;
	BaanSpel::Samen& s = *b.baan.samen;
	s.start_t = w.start_t;
	s.fase = w.fase == net::Wedloop::WACHT ? BaanSpel::Samen::WACHT : w.fase == net::Wedloop::UITSLAG ? BaanSpel::Samen::UITSLAG : BaanSpel::Samen::VAREN;
	s.wacht = beheerder() ? "Druk op Start als iedereen er is" : "Wacht op de start";
	s.stand.clear();
	const net::Speler* ik = klant.ik();
	s.kijker = std::none_of(w.vaarders.begin(), w.vaarders.end(), [&](const net::Wedloop::Vaarder& v) { return v.id == klant.welkom.id; });
	for (const net::Wedloop::Vaarder& v : w.vaarders) {
		const net::Speler* p = klant.zoek(v.id);
		s.stand.push_back({v.naam, p && p->boot < b.vloot->aantal ? (*b.vloot)[p->boot].scherm : kleur::DIM, v.tijd, ik && v.id == ik->id, v.gestopt});
	}
	s.boten.clear();
	for (const Ander& a : anderen) {
		const net::Speler* p = klant.zoek(a.id);
		if (a.er && p && p->boot < b.vloot->aantal) s.boten.push_back({Vector2(a.toen.boot.x, a.toen.boot.z), (*b.vloot)[p->boot].scherm});
	}
}

void VletSpel::Binnen::Samen::race_opnieuw() {
	if (!b.baan.samen || b.baan.samen->start_t - b.env.sim_time < 10.0) {
		if (!b.baan.samen || b.baan.samen->fase != BaanSpel::Samen::WACHT) {
			b.baan.zeg("let_op", "De wedstrijd is bezig. Vaar verder.");
			return;
		}
	}
	leg_race();
}

void VletSpel::Binnen::Samen::meld() {
	const BaanLoop& l = b.baan.verloop();
	const Poort* p = l.doel();
	net::Wens w{net::Wens::VOORTGANG, static_cast<int>(l.volgende), l.stand == BaanLoop::BINNEN ? b.baan.klok() : l.stand == BaanLoop::GESTOPT ? -2.0 : -1.0,
			p ? p->midden.distance_to(b.baan.plek()) : 0.0, race_ronde};
	klant.wens(w);
	meld_t = MELD;
	gemeld = static_cast<int>(l.volgende) * 4 + static_cast<int>(l.stand);
}

/// Na elke rekenstap.
void VletSpel::Binnen::Samen::race_stap(bool klap) {
	if (!b.baan.samen || !b.baan.bezig()) return;
	const Vector2 plek = b.baan.plek(), vaart = (plek - plek_was) / STAP;
	plek_was = plek;
	gebotst |= klap;
	const BaanSpel::Samen& s = *b.baan.samen;
	if (s.fase != BaanSpel::Samen::VAREN) return;
	if (!getoeterd && b.env.sim_time >= s.start_t) {
		getoeterd = true;
		if (s.kijker) b.baan.zeg("let_op", "Deze wedstrijd is al bezig. Bij de volgende ronde doe je mee.");
		else if (b.env.sim_time - s.start_t > LAAT) b.baan.zeg("let_op", "De start is al geweest. Vaar snel over de startlijn!");
		else b.baan.zeg("goed", "Start! Vaar over de startlijn.");
	}
	const BaanLoop& l = b.baan.verloop();
	kijk_t -= STAP;
	if (kijk_t <= 0.0 && !l.af()) {
		kijk_t = KIJK;
		const std::vector<Vaartuig> anderen_ = vaartuigen();
		std::vector<std::string> geraakt;
		for (const Vaartuig& v : anderen_) if (gebotst && v.plek.distance_to(plek) < RAAK) geraakt.push_back(v.naam);
		gebotst = false;
		for (const Oordeel& o : scheids.kijk({"Jij", plek, vaart, b.vlet.yaw}, anderen_, b.env.wind_vec(), geraakt)) b.baan.zeg(o.soort == Oordeel::GOED ? "goed" : "hard", o.zin, getoeterd ? o.straf : 0.0);
		b.baan.samen->raad = scheids.raad;
		b.baan.samen->raad_wijken = scheids.raad_wijken;
	}
	if (l.af()) b.baan.samen->raad.clear();
	meld_t -= STAP;
	if (getoeterd && ((!l.af() && meld_t <= 0.0) || gemeld != static_cast<int>(l.volgende) * 4 + static_cast<int>(l.stand))) meld();
}

}  // namespace vletspel
