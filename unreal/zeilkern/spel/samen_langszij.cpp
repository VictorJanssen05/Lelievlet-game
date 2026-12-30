// Langszij vastmaken bij samen zeilen. Wie de boot vaart die aanlegde, rekent de lijnen en het tegen elkaar drukken uit, en stuurt aan wie
// het andere schip vaart hoe hard dat duwt. Zit er in dat schip niemand, dan rekent hij het helemaal zelf uit. De server houdt bij wat er langs wat ligt.
#include "langszij.h"

#include <algorithm>
#include "ligplaatsen.h"
#include "samen.h"

namespace vletspel {

/// Zeg de server dat deze boot nu langszij dat schip vastligt, of los is (-1). Tot hij antwoordt geldt wat wij al deden.
void VletSpel::Binnen::Samen::vraag_langs(int id, int schip) {
	constexpr double ANTWOORD = 1.0;      // s, zoals bij een sleeplijn
	const int slot = slot_van(id), daar = schip < 0 ? -1 : slot_van(schip);
	const net::Vaartuig* v = vaartuig(daar);
	if (!vaartuig(slot) || (schip >= 0 && !v)) return;
	b.langszij->open[id] = {schip, nu() + ANTWOORD};
	lijn_vraag = klant.vaartuigen_versie;
	if (v && v->schipper == 0) gevraagd.insert(daar);
	klant.wens({net::Wens::LANGS, slot, static_cast<double>(daar), 0.0, 0});
}

/// Maakt de paren gelijk aan die op de server. Legt een ander iets naast jou vast of gooit hij los, dan zie je dat.
void VletSpel::Binnen::Langszij::volg_server() {
	Samen& s = *b.samen;
	if (s.race()) return;
	const int mijn = b.aan_stuur >= 0 ? Slepen::MOTOR + b.aan_stuur : Slepen::EIGEN;
	const std::vector<int> was = buren(mijn);
	std::map<int, int> wil;      // de boot die aanlegde, en het schip
	const auto& vaart = s.klant.vaartuigen;
	for (int slot = 0; slot < static_cast<int>(vaart.size()); slot++) {
		const int wie = s.id_van(slot), schip = s.id_van(vaart[static_cast<size_t>(slot)].langs);
		if (wie >= 0 && schip >= 0) wil[wie] = schip;
	}
	for (auto i = open.begin(); i != open.end();) {
		const auto w = wil.find(i->first);
		if ((w == wil.end() ? -1 : w->second) == i->second.schip || s.nu() > i->second.tot) {
			i = open.erase(i);
			continue;
		}
		if (i->second.schip < 0) wil.erase(i->first);
		else wil[i->first] = i->second.schip;
		++i;
	}
	std::erase_if(paren, [&](const auto& q) { const auto w = wil.find(q.first); return w == wil.end() || w->second != q.second.id; });
	for (const auto& [wie, id] : wil) {
		boten::Ligt2 q;
		if (bij(wie) || !ligt(id, q) || !ligt(wie, q)) continue;
		if (id >= Slepen::LIGGER && id < Slepen::SPELER && !b.ligplaatsen->te_zien(id - Slepen::LIGGER)) continue;
		paren[wie] = maak(wie, id);
	}
	const std::vector<int> nu = buren(mijn);
	for (const int id : was) if (std::find(nu.begin(), nu.end(), id) == nu.end()) s.meld("Los van " + b.slepen->naam(id));
	for (const int id : nu) if (std::find(was.begin(), was.end(), id) == was.end()) s.meld(b.slepen->naam(id) + " ligt langszij vast" + (is_avontuur(mijn) ? "" : ". Vastmaken gooit de lijnen los"));
}

/// De schim van een schip dat een ander uitrekent. Zijn echte plek komt een tel te laat binnen om strakke lijnen aan te hangen.
void VletSpel::Binnen::Langszij::volg_schim(int id) {
	constexpr double BIJ = 0.5, SPRONG = 4.0;      // s; m
	boten::Ligt2 echt;
	Vector3 v;
	if (!ligt(id, echt, &v)) return;
	const Vector2 snel(v.x, v.z);
	const bool nieuw = schimmen.count(id) == 0;
	Schim& p = schimmen[id];
	if (nieuw || p.nu.plek.distance_to(echt.plek) > SPRONG) {
		p.nu = echt;
		p.vaart = snel;
		p.koers_echt = echt.koers;
		p.draait = p.moment = p.stoot_draai = 0.0;
		p.kracht = p.stoot = Vector2();
		p.massa = massa_van(id);
	}
	const double om = wrapf(echt.koers - p.koers_echt, -GD_PI, GD_PI) / STAP;
	p.koers_echt = echt.koers;
	p.was = p.nu;
	p.vaart += (snel - p.vaart) * (STAP / BIJ);
	p.draait += (om - p.draait) * (STAP / BIJ);
	p.nu.plek += p.vaart * STAP + (echt.plek - p.nu.plek) * (STAP / BIJ);
	p.nu.koers += p.draait * STAP + wrapf(echt.koers - p.nu.koers, -GD_PI, GD_PI) * (STAP / BIJ);
}

bool VletSpel::Binnen::Langszij::zet_schim(int id, boten::Lichaam& l, Botser::Klaar& klaar) {
	const auto i = schimmen.find(id);
	if (i == schimmen.end()) return false;
	Schim& p = i->second;
	l.rand = romp(id);
	l.van = p.was.plek;
	l.koers_van = p.was.koers;
	l.naar = p.nu.plek;
	l.koers = p.nu.koers;
	l.vaart = p.vaart;
	l.draait = p.draait;
	l.massa = p.massa;
	l.lijnen = 0.0;
	klaar = [&p](const boten::Lichaam& q) {
		const Vector2 langs(std::cos(p.nu.koers), std::sin(p.nu.koers)), dwars(-langs.y, langs.x);
		p.stoot = langs * (q.d_vaart.dot(langs) * p.massa.langs) + dwars * (q.d_vaart.dot(dwars) * p.massa.dwars);
		p.stoot_draai = q.d_draait * p.massa.draai;
		p.vaart += q.d_vaart;
		p.draait += q.d_draait;
		p.nu.plek += q.d_plek;
		p.nu.koers += q.d_koers;
	};
	return true;
}

bool VletSpel::Binnen::Langszij::sla_over(int id) const {
	const Paar* p = bij(id);
	return p && b.samen->reken_ik(p->id) && !b.samen->reken_ik(id);
}

void VletSpel::Binnen::Langszij::zeg_duw(std::vector<net::Staat::Duw>& uit) const {
	for (const auto& [id, s] : schimmen) uit.push_back({b.samen->slot_van(id), s.kracht.x, s.kracht.y, s.moment});
}

/// Mijn schip, met boten van anderen eraan: die zeggen ieder hoe hard ze duwen.
void VletSpel::Binnen::Langszij::neem_duw(int id) {
	const int nr = b.samen->slot_van(id);
	for (const Samen::Ander& a : b.samen->anderen) for (const net::Staat::Duw& d : a.nu.duw) {
		if (!a.er || d.nr != nr) continue;
		trek_aan(id, Vector2(), Vector2(d.x, d.z));
		draai_aan(id, d.draai);
	}
}

}  // namespace vletspel
