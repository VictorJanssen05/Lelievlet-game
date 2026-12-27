// Een spel op de server: berichten aannemen, controleren en doorgeven (scripts/net/net_server.gd).
#include "server.h"

namespace net {

namespace {
constexpr int MAX_PER_S = 150;                    // berichten per speler
constexpr double HALLO_BINNEN = 5.0;              // s om je voor te stellen
constexpr double SCHUTTIJD = 40.0;                // s, iets korter dan route::Sluizen::SCHUT
constexpr double LEEG_STOP = 60.0, EERSTE_BINNEN = 90.0, BEHEERDER_BINNEN = 60.0;
const char* const GEBLOKKEERD = "De beheerder heeft je van deze server gehaald. Probeer het later nog eens.";
}

bool Server::begin(const Instellingen& i, double nu) {
	inst = i;
	inst.hooguit = std::clamp(inst.hooguit, 1, MAX_SPELERS);
	spelers.clear();
	klanten.clear();
	verbinding_van.clear();
	vaartuigen.assign(MOTORBOTEN, {});
	sluizen.clear();
	kar = {};
	leider = WedloopLeider();
	leider.stand.soort = std::clamp(i.keus.soort, 0, WedloopLeider::BANEN - 1);
	leider.stand.aftellen = i.keus.aftellen;
	leider.stand.zelf_start = i.keus.zelf_start;
	begin_t = leeg_sinds = nu;
	stand_t = sluit_t = 0.0;
	ooit_iemand = ooit_beheerder = false;
	return lijn.luister(inst.poort, inst.hooguit + 2);      // twee over, om netjes te kunnen zeggen dat het vol is
}

void Server::stop() {
	lijn.sluit();
	spelers.clear();
	klanten.clear();
}

Speler* Server::zoek(int id) {
	for (Speler& s : spelers) if (s.id == id) return &s;
	return nullptr;
}
int Server::id_van(int verbinding) const {
	for (const auto& [id, v] : verbinding_van) if (v == verbinding) return id;
	return 0;
}

void Server::allen(const Bytes& b, bool vast) {
	for (const Speler& s : spelers) lijn.stuur(verbinding_van[s.id], b, vast);
}
void Server::zeg(int id, const std::string& zin) {
	const Bytes b = pak_zin(MELDING, zin);
	if (id == 0) allen(b);
	else if (verbinding_van.count(id)) lijn.stuur(verbinding_van[id], b, true);
}

void Server::verder(double nu) {
	if (!open()) return;
	for (const Gebeurtenis& g : lijn.haal()) {
		if (g.soort == Gebeurtenis::ERBIJ) {
			klanten[g.id] = {};
			klanten[g.id].sinds = nu;
			klanten[g.id].ip = lijn.adres(g.id);
		} else if (g.soort == Gebeurtenis::WEG) weg(g.id);
		else bericht(g.id, g.data, nu);
	}
	for (auto& [nr, k] : klanten) {
		if (k.weg_t == 0.0 && !k.binnen && nu - k.sinds > HALLO_BINNEN) k.weg_t = nu;
		if (k.weg_t > 0.0 && nu >= k.weg_t) {
			k.weg_t = nu + 1e9;
			lijn.verbreek(nr);
		}
	}
	if (sluit_t > 0.0 && nu >= sluit_t) return stop();
	bool beheerder = false;
	for (const Speler& s : spelers) beheerder = beheerder || s.beheerder;
	ooit_beheerder = ooit_beheerder || beheerder;
	if (inst.stop_zonder_beheerder && !beheerder && (ooit_beheerder || nu - begin_t > BEHEERDER_BINNEN)) return stop();
	if (!spelers.empty()) {
		ooit_iemand = true;
		leeg_sinds = nu;
	} else {
		if (inst.stop_als_leeg && nu - leeg_sinds > (ooit_iemand ? LEEG_STOP : EERSTE_BINNEN)) return stop();
		begin_t = nu;                   // niemand: de klok begint opnieuw, en de motorboten liggen weer thuis
		stand_t = 0.0;
		vaartuigen.assign(MOTORBOTEN, {});
		sluizen.clear();
		kar = {};
	}
	const double t = tijd(nu);
	if (inst.race) {
		leider.stap(t, spelers);
		if (leider.anders) allen(pak_wedloop(leider.stand));
		leider.anders = false;
	}
	if (t < stand_t) return;
	stand_t = std::max(stand_t + STAND_ELKE, t);
	rond();
}

void Server::rond() {
	Schrijver s;
	int n = 0;
	for (const Speler& p : spelers) n += klanten[verbinding_van[p.id]].heeft_staat;
	if (n < 1 || spelers.size() < 2) return;
	s.u8(STANDEN).u8(n);
	for (const Speler& p : spelers) {
		const Klant& k = klanten[verbinding_van[p.id]];
		if (!k.heeft_staat) continue;
		s.u8(p.id);
		pak(s, k.staat);
	}
	allen(s.b, false);
}

void Server::bericht(int van, const Bytes& b, double nu) {
	const auto i = klanten.find(van);
	if (i == klanten.end() || i->second.weg_t > 0.0 || b.empty()) return;
	Klant& k = i->second;
	if (nu - k.venster > 1.0) {
		k.venster = nu;
		k.berichten = k.passen = 0;
	}
	if (++k.berichten > MAX_PER_S) return;
	if (b[0] == HALLO && !k.binnen) return hallo(van, b, nu);
	if (b[0] == PEIL && b.size() == 9) {      // zijn klok terug, met de onze erbij
		Schrijver s;
		s.b = b;
		return lijn.stuur(van, s.f64(tijd(nu)).b, false);
	}
	const int id = id_van(van);
	if (!k.binnen || id == 0) return;
	if (b[0] == STAAT) return staat(k, id, b, nu);
	if (b[0] == PAS) return neem_pas(k, id, b);
	Wens w;
	if (b[0] == WENS && lees_wens(b, w)) verzoek(*zoek(id), w, nu);
}

void Server::staat(Klant& k, int id, const Bytes& b, double nu) {
	Lezer l(b);
	l.u8();
	Staat v;
	if (!lees(l, v) || !l.op() || std::fabs(v.t - tijd(nu)) > 3.0 || (k.heeft_staat && v.t <= k.staat.t)) return;
	if (v.motor >= 0) {
		Vaartuig& m = vaartuigen[static_cast<size_t>(v.motor)];
		if (m.schipper != id) v.motor = -1;      // hij denkt nog dat hij hem heeft
		else {
			m.staat = v.vaartuig;
			m.bekend = true;
		}
	}
	v.heeft_kar = v.heeft_kar && kar.wie == id;
	k.staat = v;
	k.heeft_staat = true;
}

std::string Server::vrije_naam(const std::string& basis, int behalve) const {
	std::string naam = basis;
	for (int n = 2;; n++) {
		bool bezet = false;
		for (const Speler& s : spelers) bezet = bezet || (s.id != behalve && s.naam == naam);
		if (!bezet) return naam;
		naam = basis + " " + std::to_string(n);
	}
}

/// De boot die hij wil als niemand anders daarin vaart, en anders de eerste vrije.
int Server::vrije_boot(int wens, int behalve) const {
	for (int i = 0; i < inst.boten; i++) {
		const int nr = (std::clamp(wens, 0, inst.boten - 1) + i) % inst.boten;
		bool bezet = false;
		for (const Speler& s : spelers) bezet = bezet || (s.id != behalve && s.boot == nr);
		if (!bezet) return nr;
	}
	return 0;
}

void Server::weiger(int van, const std::string& reden, double nu) {
	lijn.stuur(van, pak_zin(WEIGER, reden), true);
	klanten[van].weg_t = nu + 1.0;      // dan is de reden aangekomen
}

void Server::hallo(int van, const Bytes& b, double nu) {
	Hallo h;
	if (!lees_hallo(b, h) || h.versie != VERSIE || h.spelversie != inst.spelversie) return weiger(van, "Jullie hebben niet dezelfde versie van het spel. Werk het spel bij en probeer het nog eens.", nu);
	const std::string ip = klanten[van].ip;
	const auto blok = gedeeld.geblokkeerd.find(ip);
	if (blok != gedeeld.geblokkeerd.end() && nu < blok->second.tot) return weiger(van, GEBLOKKEERD, nu);
	if (sluit_t > 0.0) return weiger(van, "Dit spel gaat dicht.", nu);
	if (static_cast<int>(spelers.size()) >= inst.hooguit) return weiger(van, "Dit spel is vol. Probeer het later nog eens.", nu);
	Speler s;
	do {
		s.id = volgend_nr;
		volgend_nr = volgend_nr % 250 + 1;
	} while (verbinding_van.count(s.id));
	const std::string wens = nette_naam(h.naam), fout = gedeeld.keur ? gedeeld.keur(wens) : "";
	s.naam = vrije_naam(fout.empty() ? wens : "Zeiler", 0);
	s.boot = vrije_boot(h.boot, 0);
	s.beheerder = !inst.sleutel.empty() && h.sleutel == inst.sleutel;
	for (bool bezet = true; bezet;) {
		bezet = false;
		for (const Speler& p : spelers) bezet = bezet || p.plek == s.plek;
		if (bezet) s.plek++;
	}
	klanten[van].binnen = true;
	verbinding_van[s.id] = van;
	spelers.push_back(s);
	noteer(s.naam + " doet mee");
	lijn.stuur(van, pak_welkom({s.id, inst.gebied, inst.race, s.beheerder, inst.naam, inst.wind}), true);
	lijn.stuur(van, pak_vaartuigen(vaartuigen), true);
	lijn.stuur(van, pak_kar(kar), true);
	if (!sluizen.empty()) lijn.stuur(van, pak_sluizen(sluizen), true);
	allen(pak_spelers(spelers));
	alle_passen(van);
	if (!fout.empty()) zeg(s.id, fout + " Je heet nu " + s.naam + ".");
	if (inst.race) leider.erbij(s, tijd(nu));
}

void Server::laat_motor(int id, bool thuis) {
	bool anders = false;
	for (Vaartuig& v : vaartuigen) {
		if (v.schipper != id) continue;
		v.schipper = 0;
		if (thuis) v = {};
		anders = true;
	}
	if (anders) allen(pak_vaartuigen(vaartuigen));
}

/// De botenkar pakken of teruggeven. Vragen er twee tegelijk, dan heeft de eerste hem; de ander ziet dat aan het antwoord.
void Server::neem_kar(int id, const Wens& w) {
	if (inst.race || inst.gebied != 0) return;
	if (w.nr == 1 && kar.wie == 0) kar.wie = id;
	else if (w.nr != 1 && kar.wie == id) kar = {0, std::isfinite(w.a) ? std::clamp(w.a, -20.0, Kar().d) : Kar().d};
	else if (w.nr != 1) return;
	allen(pak_kar(kar));
}

void Server::weg(int van) {
	const int id = id_van(van);
	klanten.erase(van);
	if (id == 0) return;
	if (const Speler* s = zoek(id)) noteer(s->naam + " is weg");
	verbinding_van.erase(id);
	std::erase_if(spelers, [&](const Speler& s) { return s.id == id; });
	passen.erase(id);
	laat_motor(id);
	neem_kar(id, {Wens::KAR, 0, Kar().d});
	if (inst.race) leider.weg(id);
	allen(pak_spelers(spelers));
}

void Server::verzoek(Speler& s, const Wens& w, double nu) {
	switch (w.soort) {
		case Wens::BOOT:
			s.boot = vrije_boot(w.nr, s.id);
			if (s.boot != w.nr) zeg(s.id, "In die boot vaart al iemand anders.");
			return allen(pak_spelers(spelers));
		case Wens::WIND:
			if (!s.beheerder) return zeg(s.id, "De wind kiest wie het spel opende.");
			return zet_wind({w.a, w.b});
		case Wens::MOTOR: {
			if (inst.race || w.nr >= MOTORBOTEN) return;
			Vaartuig& v = vaartuigen[static_cast<size_t>(w.nr)];
			if (v.schipper != 0 && v.schipper != s.id) zeg(s.id, "Daar vaart al iemand anders in.");
			else {
				for (Vaartuig& ander : vaartuigen) if (ander.schipper == s.id) ander.schipper = 0;
				v.schipper = s.id;
			}
			return allen(pak_vaartuigen(vaartuigen));
		}
		case Wens::LAAT_MOTOR: return laat_motor(s.id, w.nr == 1);
		case Wens::SLUIS:
			if (w.nr >= SLUIZEN_MEEST) return;
			if (static_cast<int>(sluizen.size()) <= w.nr) sluizen.resize(static_cast<size_t>(w.nr) + 1, {0, -1000.0});
			// drukten er twee tegelijk, dan geldt de eerste; de ander krijgt die stand terug
			if (std::fabs(w.a - tijd(nu)) < 3.0 && w.a > sluizen[static_cast<size_t>(w.nr)].toen + SCHUTTIJD) sluizen[static_cast<size_t>(w.nr)] = {w.b > 0.5, w.a};
			return allen(pak_sluizen(sluizen));
		case Wens::KAR: return neem_kar(s.id, w);
		case Wens::MELD_NAAM: return meld_bootnaam(s, w.nr);
		case Wens::OEFEN: {      // hij begint, of begint aan een nieuwe ronde: dan sluit hij achteraan
			const bool mag = !inst.race && w.nr < OEFENPONTONS && w.a >= 0.0 && w.a < OEFENINGEN;
			if (!mag && s.ponton < 0) return;
			s.ponton = mag ? w.nr : -1;
			s.oefening = mag ? static_cast<int>(w.a) : 0;
			beurt = beurt % 65000 + 1;
			s.beurt = mag ? beurt : 0;
			return allen(pak_spelers(spelers));
		}
		case Wens::VOORTGANG:
			if (inst.race) leider.voortgang(s.id, w);
			return;
		default:
			if (s.beheerder) this->wens(w);
	}
}

}  // namespace net
