// Lijnen horen bij de boten en niet bij wie erin zit (slepen.h): overstappen, een sleep aan een ander schip overgeven, en de knop om los te gooien.
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"

namespace vletspel {

namespace {
constexpr double TIK_S = 0.35, LOS_S = 1.0;      // s: korter is een tik, en zo lang houd je de knop in om los te gooien
constexpr double GEEF_S = 10.0, GEEF_V = 3.0;      // s dat de lijn na een tik klaarligt om over te geven, en m/s verschil waarbij dat lukt
constexpr double RUST_S = 5.0;      // s na het overgeven waarin een tweede tik niets doet
}

int VletSpel::Binnen::Slepen::ik() const {
	if (b.aan_stuur >= 0) return MOTOR + b.aan_stuur;
	if (!b.te_voet) return EIGEN;
	const Motorplek* m = b.schip();
	return m && m->dek->aan_boord ? MOTOR + static_cast<int>(m - b.motorboten.data()) : -1;
}

/// Een sleep losgooien gebeurt nooit in een tik. Zolang de knop ingedrukt blijft, telt hij; los is hij pas na een volle tel.
bool VletSpel::Binnen::Slepen::knop(double dt, bool druk, bool houdt) {
	const int id = ik();
	const bool lijnen = id >= 0 && (!leeg(id) || achter_wie(id) >= 0) && !(b.te_voet && b.meters.dek_sleep.empty());
	if (!lijnen) {
		houd_t = -1.0;
		return druk;
	}
	if (druk) {
		if (!houdt) return true;      // uit het keuzewiel
		houd_t = 0.0;
		return false;
	}
	if (houd_t < 0.0) return false;
	if (!houdt) {
		const bool tik = houd_t < TIK_S;
		houd_t = -1.0;
		return tik;
	}
	houd_t += dt;
	if (houd_t >= LOS_S) {
		houd_t = -1.0;
		zegt = achter_wie(id) >= 0 ? los_van(id) : los(id);
	} else if (houd_t > TIK_S) zegt = "Blijf vasthouden om los te gooien";
	return false;
}

void VletSpel::Binnen::Slepen::verhuis(const std::map<int, int>& om) {
	const auto nieuw = [&](int id) { const auto i = om.find(id); return i == om.end() ? id : i->second; };
	struct Lijn { int voor; boten::Sleep::Link link; bool om; };
	std::vector<Lijn> alle;
	const auto pak = [&](int voor, boten::Sleep& s) {
		if (s.links.empty()) return;
		alle.push_back({nieuw(voor), s.links[0], omgekeerd.count(voor) > 0});
		alle.back().link.id = nieuw(s.links[0].id);
		s.links.clear();
	};
	for (size_t i = 0; i < b.motorboten.size(); i++) pak(MOTOR + static_cast<int>(i), b.motorboten[i].sleep);
	for (auto& [voor, s] : zeilers) pak(voor, s);
	omgekeerd.clear(), schaduw.clear(), klem.clear(), weg_t.clear();
	for (const Lijn& l : alle) {
		lijn(l.voor).links.push_back(l.link);
		if (l.om) omgekeerd.insert(l.voor);
	}
	std::map<int, Langszij::Paar> paren;      // wat langszij ligt ook
	for (auto& [wie, p] : b.langszij->paren) {
		p.wie = nieuw(p.wie), p.id = nieuw(p.id);
		paren[p.wie] = p;
	}
	b.langszij->paren = paren;
	b.langszij->schimmen.clear();
	const int was = b.sleper;
	b.sleper = achter_wie(EIGEN);
	if (was >= 0 && b.sleper < 0) {
		b.vlet.trek = Variant::lijst({});
		b.invoer["free_helm"] = false;
	}
}

void VletSpel::Binnen::Slepen::eigen_weg() {
	los_lijn(EIGEN);
	laat_los(EIGEN);
	b.langszij->maak_vrij(EIGEN);
	if (hulp.doet == Hulp::KOMT || hulp.doet == Hulp::SLEEPT) stop_hulp();
}

void VletSpel::Binnen::Slepen::vergeet_eigen() {
	ontkoppel(EIGEN);
	for (const int voor : slepers(EIGEN)) ontkoppel(voor);
	std::erase_if(b.langszij->paren, [](const auto& q) { return q.first == EIGEN || q.second.id == EIGEN; });
}

int VletSpel::Binnen::Slepen::zoek_overnemer(int id, bool ook_licht) const {
	if (leeg(id) || achter_wie(id) >= 0 || b.bezig()) return -1;
	boten::Sleepling s;
	Vector3 v;
	if (!haal(kind(id), s, v, true)) return -1;
	const Vector3 oog = s.stand * s.boeg + s.plek;
	int beste = -1;
	double ver = 1e8;
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		const int schip = MOTOR + static_cast<int>(i), eind = staart(schip);
		const Motorplek& m = b.motorboten[i];
		if (m.weg || achter_wie(schip) >= 0 || in_sleep(id, schip) || in_sleep(id, eind) || stuurt(static_cast<int>(i))) continue;
		if (leeg(schip) && !m.hut && !b.samen->iemand_in(schip)) continue;      // een lege motorboot aan de kant is geen sleper
		if (telt(schip) + telt(erachter(id)) > KETEN) continue;
		if (!ook_licht && id >= MOTOR && id < VRIJ) {      // met een tik gaat een sleep nooit naar een lichter schip: anders is de Avontuur haar rij kwijt aan wie hem net bracht
			const double ik_kg = b.langszij->massa_van(id).langs, zijn = b.langszij->massa_van(schip).langs;
			if (zijn < 0.95 * ik_kg || (zijn < 1.05 * ik_kg && telt(schip) < telt(id))) continue;
		}
		if (const double d = af(eind, oog); d < ver) ver = d, beste = eind;
	}
	return beste;
}

void VletSpel::Binnen::Slepen::geef_straks() {
	gaf_t = maxf(gaf_t - STAP, 0.0);
	if (gaf_aan >= 0 && gaf_t <= 0.0) {
		boten::Sleepling s;
		Vector3 v;
		if (!haal(gaf_wie, s, v) || af(staart(gaf_aan), s.stand * s.boeg + s.plek) > 1e8) gaf_aan = -1;
	}
	if (geef_t <= 0.0) return;
	geef_t -= STAP;
	const int id = ik(), daar = id >= 0 ? zoek_overnemer(id, geef_licht) : -1;
	if (daar < 0) return;
	const double nog = geef_t;
	const std::string zin = geef_over(id, daar);
	if (geef_t > 0.0) geef_t = nog;
	else zegt = zin;
}

std::string VletSpel::Binnen::Slepen::geef_over(int id, int achterste) {
	const int na = kind(id);
	boten::Sleepling s, q;
	Vector3 v, was;
	if (!haal(na, s, v, true) || !haal(achterste, q, was)) return "Die boot kan niet aan de lijn";
	Vector3 dv = was - v;
	dv.y = 0.0;
	const Vector3 oog = s.stand * s.boeg + s.plek;
	if (dv.length() > GEEF_V) {      // de lijn ligt klaar, en gaat over zodra het rustig genoeg gaat
		geef_t = GEEF_S;
		return "Vaar langzaam langs " + naam(achterste) + ", dan gaat de lijn over";
	}
	geef_t = 0.0;
	const double lang = lijn(id).links[0].lang;
	los_lijn(id);
	const std::string zin = haak(achterste, na, GEEF_V);
	if (slepers(na).empty()) {      // niet gelukt: dan houd je hem zelf
		koppel(id, na % ACHTER, na >= ACHTER, lang);
		b.samen->vraag_lijn(id, na % ACHTER, na >= ACHTER, lang);
		return zin;
	}
	gaf_t = RUST_S, gaf_wie = id, gaf_aan = kop(achterste);
	std::string wie = naam(na);
	wie[0] = static_cast<char>(std::toupper(static_cast<unsigned char>(wie[0])));
	return wie + " hangt nu achter " + naam(achterste);
}

}  // namespace vletspel
