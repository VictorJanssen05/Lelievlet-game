// Langszij vastmaken bij samen zeilen. Wie de motorboot vaart die vastmaakte, rekent de lijnen en het tegen elkaar drukken uit, en stuurt aan wie
// het andere schip vaart hoe hard dat duwt. Zit er in dat schip niemand, dan rekent hij het helemaal zelf uit. De server houdt bij wat er langs wat ligt.
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"

namespace vletspel {

void VletSpel::Binnen::Samen::vraag_langs(int id, int motor) {
	if (!aan()) return;
	if (id >= Slepen::SPELER) return klant.wens({net::Wens::LANGS, net::Wens::EEN_SPELER, static_cast<double>(motor), 0.0, id - Slepen::SPELER});
	const int slot = Slepen::slot_van(id);
	const net::Vaartuig* v = vaartuig(slot);
	if (!v) return;
	lijn_vraag = klant.vaartuigen_versie;
	if (motor >= 0 && v->schipper == 0) gevraagd.insert(slot);
	klant.wens({net::Wens::LANGS, slot, static_cast<double>(motor), 0.0, 0});
}

/// Maakt de paren gelijk aan wat de server en de andere zeilboten zeggen. Mijn eigen zeilboot regel ik zelf. nieuws: de server heeft alles gezien wat ik vroeg.
void VletSpel::Binnen::Langszij::volg_server(bool nieuws) {
	Samen& s = *b.samen;
	const int motors = static_cast<int>(b.motorboten.size());
	const auto leg = [&](int motor, int id) {
		boten::Ligt2 q;
		if (motor < 0 || motor >= motors || van(id) == motor || !ligt(id, q) || !ligt(Slepen::MOTOR + motor, q)) return;
		if (id >= Slepen::LIGGER && id < Slepen::SPELER && !b.ligplaatsen->te_zien(id - Slepen::LIGGER)) return;
		paren[motor] = maak(motor, id);
		if (id == Slepen::MOTOR + b.aan_stuur) s.meld("De " + b.motorboten[static_cast<size_t>(motor)].naam + " ligt langszij vast. Vastmaken gooit hem los");
	};
	const auto& vaart = s.klant.vaartuigen;
	std::erase_if(paren, [&](const auto& q) {
		const int id = q.second.id;
		if (id == Slepen::EIGEN) return false;
		if (id >= Slepen::SPELER) return !std::any_of(s.anderen.begin(), s.anderen.end(), [&](const Samen::Ander& a) { return a.er && a.id == id - Slepen::SPELER && a.nu.langs == q.first; });
		const int slot = Slepen::slot_van(id);
		return nieuws && (slot < 0 || slot >= static_cast<int>(vaart.size()) || vaart[static_cast<size_t>(slot)].langs != q.first);
	});
	for (int slot = 0; nieuws && slot < static_cast<int>(vaart.size()); slot++) if (vaart[static_cast<size_t>(slot)].langs >= 0 && (slot >= net::MOTORBOTEN || slot < motors)) leg(vaart[static_cast<size_t>(slot)].langs, Slepen::id_van(slot));
	for (const Samen::Ander& a : s.anderen) if (a.er && a.nu.langs >= 0) leg(a.nu.langs, Slepen::SPELER + a.id);
	for (; !s.klant.langs.empty(); s.klant.langs.pop_front()) {      // tegen mij: iemand legt zijn boot langs mijn zeilboot
		const auto [wie, motor] = s.klant.langs.front();
		const net::Speler* p = s.klant.zoek(wie);
		if (!p || s.race() || motor >= motors) continue;
		if (motor < 0) {
			if (const int was = in_boot(); was >= 0) paren.erase(was), s.meld(p->naam + " gooide de lijnen los");
		} else if (!vast(Slepen::EIGEN)) {
			leg(motor, Slepen::EIGEN);
			if (in_boot() >= 0) s.meld(p->naam + " ligt langszij vast. Vastmaken gooit hem los");
		}
	}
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
	for (const auto& [motor, p] : paren) if (p.schim) uit.push_back({p.id >= Slepen::SPELER ? net::BOTEN + p.id - Slepen::SPELER : Slepen::slot_van(p.id), p.kracht.x, p.kracht.y, p.moment});
}

/// Mijn schip, met de motorboot van een ander eraan: die zegt hoe hard hij duwt.
void VletSpel::Binnen::Langszij::neem_duw(const Paar& p) {
	const int nr = p.id == Slepen::EIGEN ? net::BOTEN + b.samen->klant.welkom.id : Slepen::slot_van(p.id);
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
