// Langszij vastmaken bij samen zeilen. Wie de motorboot vaart die vastmaakte, rekent de lijnen en het tegen elkaar drukken uit, en stuurt aan wie
// het andere schip vaart hoe hard dat duwt. Zit er in dat schip niemand, dan rekent hij het helemaal zelf uit. De server houdt bij wat er langs wat ligt.
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"

namespace vletspel {

/// Zeg de server dat deze motorboot nu langszij vastligt, of los is (-1). Tot hij antwoordt geldt wat wij al deden.
void VletSpel::Binnen::Samen::vraag_langs(int id, int motor) {
	constexpr double ANTWOORD = 1.0;      // s, zoals bij een sleeplijn
	const int slot = slot_van(id);
	const net::Vaartuig* v = vaartuig(slot);
	if (!v) return;
	b.langszij->open[id] = {motor, nu() + ANTWOORD};
	lijn_vraag = klant.vaartuigen_versie;
	if (motor >= 0 && v->schipper == 0) gevraagd.insert(slot);
	klant.wens({net::Wens::LANGS, slot, static_cast<double>(motor), 0.0, 0});
}

/// Maakt de paren gelijk aan die op de server. Legt een ander iets naast jou vast of gooit hij los, dan zie je dat.
void VletSpel::Binnen::Langszij::volg_server() {
	Samen& s = *b.samen;
	if (s.race()) return;
	const int mijn = b.aan_stuur >= 0 ? Slepen::MOTOR + b.aan_stuur : Slepen::EIGEN, was = maat(mijn);
	const std::string wie = was >= 0 ? b.slepen->naam(was) : "";
	std::map<int, int> wil;      // het schip, en de motorboot ernaast
	const auto& vaart = s.klant.vaartuigen;
	for (int slot = 0; slot < static_cast<int>(vaart.size()); slot++) if (const int id = s.id_van(slot); id >= 0 && vaart[static_cast<size_t>(slot)].langs >= 0) wil[id] = vaart[static_cast<size_t>(slot)].langs;
	for (auto i = open.begin(); i != open.end();) {
		const auto w = wil.find(i->first);
		if ((w == wil.end() ? -1 : w->second) == i->second.motor || s.nu() > i->second.tot) {
			i = open.erase(i);
			continue;
		}
		if (i->second.motor < 0) wil.erase(i->first);
		else wil[i->first] = i->second.motor;
		++i;
	}
	std::erase_if(paren, [&](const auto& q) { const auto w = wil.find(q.second.id); return w == wil.end() || w->second != q.first; });
	for (const auto& [id, motor] : wil) {
		boten::Ligt2 q;
		if (motor >= static_cast<int>(b.motorboten.size()) || van(id) == motor || !ligt(id, q) || !ligt(Slepen::MOTOR + motor, q)) continue;
		if (id >= Slepen::LIGGER && id < Slepen::SPELER && !b.ligplaatsen->te_zien(id - Slepen::LIGGER)) continue;
		paren[motor] = maak(motor, id);
	}
	if (const int nu = maat(mijn); nu != was) s.meld(nu < 0 ? "Los van " + wie : b.slepen->naam(nu) + " ligt langszij vast. Vastmaken gooit de lijnen los");
}

/// De schim van een schip dat een ander uitrekent. Zijn echte plek komt een tel te laat binnen om strakke lijnen aan te hangen.
void VletSpel::Binnen::Langszij::volg_schim(Paar& p) {
	constexpr double BIJ = 0.5, SPRONG = 4.0;      // s; m
	boten::Ligt2 echt;
	Vector3 v;
	if (!ligt(p.id, echt, &v)) return;
	const Vector2 snel(v.x, v.z);
	if (!p.schim || p.nu.plek.distance_to(echt.plek) > SPRONG) {
		p.schim = true;
		p.nu = echt;
		p.vaart = snel;
		p.koers_echt = echt.koers;
		p.draait = p.moment = p.stoot_draai = 0.0;
		p.kracht = p.stoot = Vector2();
		p.massa = massa_van(p.id);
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
	const auto i = paren.find(van(id));
	if (i == paren.end() || !i->second.schim) return false;
	Paar& p = i->second;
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

bool VletSpel::Binnen::Langszij::sla_over(int motor) const {
	const Paar* p = bij(motor);
	return p && b.samen->reken_ik(p->id) && !b.samen->reken_ik(Slepen::MOTOR + motor);
}

void VletSpel::Binnen::Langszij::zeg_duw(std::vector<net::Staat::Duw>& uit) const {
	for (const auto& [motor, p] : paren) if (p.schim) uit.push_back({b.samen->slot_van(p.id), p.kracht.x, p.kracht.y, p.moment});
}

/// Mijn schip, met de motorboot van een ander eraan: die zegt hoe hard hij duwt.
void VletSpel::Binnen::Langszij::neem_duw(const Paar& p) {
	const int nr = b.samen->slot_van(p.id);
	for (const Samen::Ander& a : b.samen->anderen) {
		if (!a.er) continue;
		for (const net::Staat::Duw& d : a.nu.duw) {
			if (d.nr != nr) continue;
			trek_aan(p.id, Vector2(), Vector2(d.x, d.z));
			draai_aan(p.id, d.draai);
			return;
		}
	}
}

}  // namespace vletspel
