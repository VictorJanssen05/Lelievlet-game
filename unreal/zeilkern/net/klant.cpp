// De kant van de speler: berichten verwerken, de klok, en de standen van de anderen (scripts/net/net_client.gd).
#include "klant.h"

namespace net {

namespace {
constexpr double WACHT = 8.0;                 // s op een antwoord
constexpr double PEIL_ELKE = 0.5, PEIL_BEGIN = 0.05;
constexpr size_t PEILINGEN = 12;
}

bool Klant::verbind(const std::string& ip, int poort, const Hallo& h, double nu) {
	stop();
	hallo = h;
	poort_ = poort;
	waarom.clear();
	geweigerd = false;
	opende.clear();
	welkom = {};
	spelers.clear();
	vaartuigen.clear();
	ankers.clear();
	worpen.clear();
	landvasten.clear();
	sluizen.clear();
	kar = {};
	wedloop = {};
	standen.clear();
	passen.clear();
	pas_was.clear();
	pas_t = 0.0;
	peilingen.clear();
	meldingen.clear();
	sloepen = {};
	sloepen_versie = 0;
	begonnen = laatst = vorig_nu = nu;
	peil_t = stuur_t = 0.0;
	if (!lijn.verbind(ip, poort)) {
		waarom = "Dit adres bestaat niet.";
		return false;
	}
	stand = VERBINDEN;
	return true;
}

void Klant::stop() {
	lijn.sluit();
	stand = UIT;
}

void Klant::op(const std::string& reden) {
	if (stand == UIT) return;
	if (waarom.empty()) waarom = reden;
	stop();
}

void Klant::tros(const Tros& t) { if (stand == BINNEN) lijn.stuur(1, pak_tros(TROS, t), true); }
void Klant::gooi(const Worp& w) { if (stand == BINNEN) lijn.stuur(1, pak_worp(GOOI, w), true); }
void Klant::sloepen_uit(const SloepenStaat& v) { if (stand == BINNEN) lijn.stuur(1, pak_sloepen(SLOEPEN, v), false); }
void Klant::wens(const Wens& w) {
	if (stand == BINNEN) lijn.stuur(1, pak_wens(w), true);
}

void Klant::stuur(const Staat& s, double nu) {
	if (stand != BINNEN || !klok_klaar() || nu < stuur_t) return;
	stuur_t = std::max(stuur_t + STAND_ELKE, nu);
	Schrijver b;
	b.u8(STAAT);
	pak(b, s);
	lijn.stuur(1, b.b, false);
}

void Klant::verder(double nu) {
	if (stand == UIT) return;
	for (const Gebeurtenis& g : lijn.haal()) {
		if (g.soort == Gebeurtenis::ERBIJ) lijn.stuur(1, pak_hallo(hallo), true);
		else if (g.soort == Gebeurtenis::BERICHT) bericht(g.data, nu);
		else if (g.gestopt && stand == BINNEN) {
			geweigerd = true;
			return op((opende.empty() ? std::string("De ander") : opende) + " is gestopt met dit spel. Je vaart alleen verder.");
		} else return op(stand == BINNEN ? "De verbinding met het spel is weg." : "Dit spel geeft geen antwoord.");
		if (stand == UIT) return;
	}
	if (stand == VERBINDEN && nu - begonnen > WACHT) return op("Dit spel geeft geen antwoord.");
	if (stand != BINNEN) return;
	if (nu >= peil_t) {
		peil_t = nu + (peilingen.size() < 5 ? PEIL_BEGIN : PEIL_ELKE);
		Schrijver s;
		lijn.stuur(1, s.u8(PEIL).f64(nu).b, false);
	}
	stel_klok(nu - vorig_nu);
	stel_zicht(nu - vorig_nu);
	vorig_nu = nu;
}

/// De peiling met de kortste reis klopt het best. Kleine verschillen halen we langzaam in, dan loopt het water gewoon door.
void Klant::stel_klok(double dt) {
	if (peilingen.empty()) return;
	const Peiling* beste = &peilingen.front();
	for (const Peiling& p : peilingen) if (p.heen < beste->heen) beste = &p;
	rtt = beste->heen;
	const double fout = beste->verschil - verschil;
	verschil += std::fabs(fout) > 0.5 || peilingen.size() < 5 ? fout : std::clamp(fout, -0.05 * dt, 0.05 * dt);
}

void Klant::bericht(const Bytes& b, double nu) {
	laatst = nu;
	switch (b[0]) {
		case WELKOM:
			if (!lees_welkom(b, welkom)) return op("Jullie hebben niet dezelfde versie van het spel. Werk het allebei bij.");
			stand = BINNEN;
			break;
		case WEIGER:
			waarom = lees_zin(b);
			geweigerd = true;
			return op("Je kunt hier nu niet meedoen.");
		case SPELERS:
			if (std::vector<Speler> s; lees_spelers(b, s)) {
				spelers = s;
				for (const Speler& p : s) if (p.beheerder) opende = p.naam;
				spelers_versie++;
				std::erase_if(standen, [&](const auto& i) { return !zoek(i.first); });
				std::erase_if(passen, [&](const auto& i) { return !zoek(i.first); });
			}
			break;
		case WIND:
			if (Wind w; lees_wind(b, w)) {
				welkom.wind = w;
				wind_versie++;
			}
			break;
		case WEDLOOP:
			if (Wedloop w; lees_wedloop(b, w)) {
				wedloop = w;
				wedloop_versie++;
			}
			break;
		case VAARTUIGEN:
			if (std::vector<Vaartuig> v; lees_vaartuigen(b, v)) {
				vaartuigen = v;
				vaartuigen_versie++;
			}
			break;
		case SLUIZEN:
			if (std::vector<Sluisstand> v; lees_sluizen(b, v)) {
				sluizen = v;
				sluizen_versie++;
			}
			break;
		case KAR:
			if (Kar k; lees_kar(b, k)) {
				kar = k;
				kar_versie++;
			}
			break;
		case SLOEPEN_VAN:
			if (SloepenStaat v; lees_sloepen(b, v) && (sloepen_versie == 0 || v.t > sloepen.t)) {
				sloepen = v;
				sloepen_versie++;
			}
			break;
		case PAS_VAN: {
			Pas p;
			if (int id = 0; lees_pas(b, id, p) && zoek(id)) passen[id] = {p, ++pas_nr};
			break;
		}
		case ROEP_VAN:
			if (int id = 0, nr = 0; lees_roep(b, id, nr) && geroepen.size() < 20) geroepen.push_back({id, nr});
			break;
		case TROS_VAN:
			if (Tros t; lees_tros(b, t) && trossen.size() < 20) trossen.push_back(t);
			break;
		case GOOI_VAN:
			if (Worp w; lees_worp(b, w) && worpen.size() < WORPEN_MEEST) worpen.push_back(w);
			break;
		case ANKER_VAN:
			if (int id = 0, nr = 0; lees_anker(b, id, nr) && ankers.size() < 20) ankers.push_back(nr);
			break;
		case LANDVAST_VAN:
			if (int id = 0; lees_landvast(b, id) && landvasten.size() < 20) landvasten.push_back(id);
			break;
		case MELDING:
			if (const std::string z = lees_zin(b); !z.empty() && meldingen.size() < 20) meldingen.push_back(z);
			break;
		case PEIL: {
			Lezer l(b);
			l.u8();
			const double toen = l.f64(), daar = l.f64();
			if (!l.goed || toen > nu || nu - toen > 5.0) break;
			peilingen.push_back({nu - toen, daar + (nu - toen) * 0.5 - nu});
			if (peilingen.size() > PEILINGEN) peilingen.pop_front();
			break;
		}
		case STANDEN: {
			Lezer l(b);
			l.u8();
			for (int n = l.u8(); n > 0; n--) {
				const int id = l.u8();
				Staat s;
				if (!lees(l, s)) return;
				if (id == welkom.id || !zoek(id)) continue;
				neem_stand(id, s, nu);
			}
			break;
		}
		default: break;
	}
}

const Speler* Klant::zoek(int id) const {
	for (const Speler& s : spelers) if (s.id == id) return &s;
	return nullptr;
}

}  // namespace net
