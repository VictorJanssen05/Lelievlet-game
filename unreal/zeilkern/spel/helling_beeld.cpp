// Waar de kar, de deuren, de bokken, het touw en de helpers staan (scripts/world/helling_kar.gd, botenloods.gd en gameplay/helling_beeld.gd).
#include "helling.h"
#include "loods.h"

namespace vletspel {

using namespace helling;

namespace {
constexpr double TOUW_DIK = 0.010, TOUW_EIND = 1.6, HAND = KADE + 0.98;      // m; zoveel touw achter de laatste trekker; hoogte van de handen
constexpr double DEUR_TIJD = 1.25;                                          // s
double stuk(double van, double tot, double w) { return clampf((w - van) / (tot - van), 0.0, 1.0); }
}

/// Een stand op het terrein: hoogte boven het water, hoek om de y-as.
Stand3 VletSpel::Binnen::Helling::stel(const Plek& p, double hoogte, double hoek) const {
	double x = 0.0, z = 0.0;
	t.naar_kaart(p, x, z);
	return Stand3{Basis(Vector3(t.uit[0], 0.0, t.uit[1]), Vector3(0.0, 1.0, 0.0), Vector3(t.langs[0], 0.0, t.langs[1])), Vector3(x, hoogte, z)} * Stand3{draai_y(hoek), Vector3()};
}

/// Van het sleepoog door de handen van de trekkers, met een slag langs de vlaggenmast, of los op de grond.
void VletSpel::Binnen::Helling::maak_touw(const Stand3& kar_stand, double kar_d) {
	beeld.touw.clear();
	if (erf.vrij || ander.vrij) return;
	const Vector3 w = kar_stand * Vector3(OOG_X, OOG_Y, 0.0);
	const double oog_d = t.naar_terrein(w.x, w.z).d, oog_y = w.y, eerste = trekplek(0, kar_d).d + 0.62;
	const bool bezet = kar.trekt || ander.trekt || hulp.bezig() > 0;
	double laatste = trekplek(ander.helpers, kar_d).d;
	for (const Helper& h : hulp.wie) if (h.fase == Helper::BEZIG) laatste = minf(laatste, trekplek(h.plaats, kar_d).d);
	const double bij_mast = maxf(0.17, NAAST * (MAST_D - oog_d) / (eerste - oog_d));
	const auto opzij = [&](double d) {      // hoever naast het hart van de rails
		if (MAST_D >= oog_d || MAST_D <= eerste) return NAAST * stuk(oog_d, eerste, d);
		return d > MAST_D ? bij_mast * stuk(oog_d, MAST_D, d) : lerpf(bij_mast, NAAST, stuk(MAST_D, eerste, d));
	};
	std::vector<Vector3> punten;
	const auto erbij = [&](double d, double y) {
		double x = 0.0, z = 0.0;
		t.naar_kaart({SLIP_A + opzij(d), d}, x, z);
		punten.emplace_back(x, maxf(bezet ? y : -9.0, slip_h(d) + TOUW_DIK + 0.015), z);
	};
	for (int i = 0; i <= 12; i++) erbij(lerpf(oog_d, eerste, i / 12.0), lerpf(oog_y, HAND, i / 12.0));
	erbij(laatste + 0.3, HAND);
	for (int i = 1; i <= 4; i++) erbij(laatste - TOUW_EIND * i / 4.0, HAND * (1.0 - i / 3.0));
	for (size_t i = 1; i < punten.size(); i++) maak_lijn(beeld.touw, punten[i - 1], punten[i], TOUW_DIK);
}

/// Jij achter de kar of vooraan het touw, met je gezicht naar de boot.
void VletSpel::Binnen::Helling::zet_mij(double dt, const Toen& mix) {
	Loper& l = b.loper;
	double hoek = 0.0, k = 1.0;
	Plek p;
	double kijk_a = 0.0, kijk_d = 1.0, snel = std::fabs(kar.v);
	if (erf.duwt) {
		p = erf.eindplek(hoek);
		const Plek f = voorkant(hoek);
		if (erf.schuift()) k = minf(1.0, dt * 3.0);      // vast naar je plek lopen
		else {
			const Stand toen = erf.kar;
			erf.kar = mix.los;
			p = erf.duwplek(0);
			erf.kar = toen;
		}
		kijk_a = f.a;
		kijk_d = f.d;
		snel = std::fabs(erf.v);
	} else p = trekplek(0, mix.kar_d);
	double x = 0.0, z = 0.0;
	t.naar_kaart(p, x, z);
	l.x = lerpf(l.x, x, k);
	l.z = lerpf(l.z, z, k);
	l.y = KADE;
	l.koers = t.koers(kijk_a, kijk_d);
	l.vaart = erf.duwt && snel > 0.2 ? 1.0 : 0.0;
	l.buk = 0.0;
	l.zwemt = l.lucht = false;
	mijn_stand = {erf.duwt ? LijfStand::DUW : LijfStand::TREK, erf.duwt ? snel : minf(1.0, snel * 2.0), touw_kracht};
	b.lijf.volg(dt, mijn_stand);
}

void VletSpel::Binnen::Helling::zet_helpers(double dt) {
	double kijk_a = 0.0, kijk_d = 1.0, v = kar.v;
	if (erf.vrij) {
		const Plek f = voorkant(erf.kar.hoek);
		kijk_a = f.a;
		kijk_d = f.d;
		v = erf.v;
	}
	hulp.verder(dt, [this](int i) { return plaats(i); }, v, kijk_a, kijk_d);
	helpers.clear();
	lijven.resize(hulp.wie.size());
	for (size_t i = 0; i < hulp.wie.size(); i++) {
		const Helper& h = hulp.wie[i];
		if (h.fase == Helper::THUIS) continue;
		if (!lijven[i]) lijven[i] = std::make_unique<Lijf>(b.lijf);
		const bool helpt = h.fase == Helper::BEZIG;
		lijven[i]->volg(dt, {!helpt ? LijfStand::GANG : erf.vrij ? LijfStand::DUW : LijfStand::TREK, helpt ? minf(1.0, h.vaart * (erf.vrij ? 1.0 : 2.0)) : h.vaart, helpt ? touw_kracht : 0.0});
		double x = 0.0, z = 0.0;
		t.naar_kaart(h.p, x, z);
		const Grond g = b.kaart.op(x, z);
		helpers.push_back({{x, g.water ? KADE : g.hoogte, z}, t.koers(h.kijk_a, h.kijk_d), lijven[i].get(), h.zegt, b.boot_nr, {}, "", {}});
	}
	zet_hun_helpers(dt);
}

/// De scouts die een andere speler helpen; ze staan meteen op hun plek.
void VletSpel::Binnen::Helling::zet_hun_helpers(double dt) {
	Erf e;
	e.kar = ander.kar;
	const Plek f = ander.vrij ? voorkant(ander.kar.hoek) : Plek{0.0, 1.0};
	const size_t eerste = hulp.wie.size();
	lijven.resize(eerste + static_cast<size_t>(ander.helpers));
	for (int i = 0; i < ander.helpers; i++) {
		std::unique_ptr<Lijf>& l = lijven[eerste + static_cast<size_t>(i)];
		if (!l) l = std::make_unique<Lijf>(b.lijf);
		l->volg(dt, {ander.vrij ? LijfStand::DUW : LijfStand::TREK, ander.vaart, 0.6});
		const Plek p = ander.vrij ? e.duwplek(i + 1) : trekplek(i + 1, ander.kar.d);
		double x = 0.0, z = 0.0;
		t.naar_kaart(p, x, z);
		helpers.push_back({{x, KADE, z}, t.koers(f.a, f.d), l.get(), "", b.boot_nr, {}, "", {}});
	}
}

void VletSpel::Binnen::Helling::maak_beeld(double t_, double dt) {
	b.meters.tip.clear();
	b.meters.knoppen.clear();
	beeld.er = er;
	beeld.bezig = bezig();
	if (!er) return;
	roep_t = maxf(0.0, roep_t - dt);
	const double draai = std::remainder(nu.los.hoek - vorig.los.hoek, GD_TAU);
	Toen mix{lerpf(vorig.kar_d, nu.kar_d, t_), lerpf(vorig.gereden, nu.gereden, t_),
			{lerpf(vorig.los.a, nu.los.a, t_), lerpf(vorig.los.d, nu.los.d, t_), vorig.los.hoek + draai * t_}};
	const bool vrij = erf.vrij || ander.vrij;
	if (ander.vrij) mix = {kar.d, ander.gereden, ander.kar};

	Stand3 k;
	if (vrij) k = stel({mix.los.a, mix.los.d}, KADE, mix.los.hoek);
	else {
		const Assen h = assen(mix.kar_d);
		k = stel({SLIP_A, mix.kar_d}, (h.voor + h.achter) * 0.5, 0.0) * Stand3{draai_z(std::atan2(h.achter - h.voor, 2.0 * AS)), Vector3()};
	}
	beeld.kar = houding(k);
	const double rol = (vrij ? mix.gereden : 0.0) / WIEL_R - (mix.kar_d - D_ONDER) / WIEL_R;
	for (int i = 0; i < 4; i++) beeld.wiel[i] = houding(k * Stand3{draai_z(rol), Vector3(i < 2 ? -AS : AS, WIEL_R, i % 2 == 0 ? -SLIP_SPOOR : SLIP_SPOOR)});

	deur = move_toward(deur, t.deur_open ? 1.0 : 0.0, dt / DEUR_TIJD);
	const double breed = (DEUR_D1 - DEUR_D0) * 0.5;
	for (int i = 0; i < 2; i++) {
		const double kant = i == 0 ? -1.0 : 1.0;
		beeld.deur[i] = houding(stel({LOODS_A1 + 0.04, (DEUR_D0 + DEUR_D1) * 0.5 + kant * breed * (0.5 + smoothstep(0.0, 1.0, deur))}, KADE, 0.0));
	}
	for (int i = 0; i < PLEKKEN; i++) {
		const Stand& s = LOODS_PLEK[i];
		const bool tweede = i == b.loods->tweede.plek;
		const Buur* q = buur(i);
		beeld.bok[i] = houding(stel({s.a, s.d}, KADE + 0.05, s.hoek + ((q ? q->boeg_achter : tweede ? b.loods->tweede.boeg_achter : kar.boeg_land) ? 0.0 : GD_PI)));
		beeld.nummer[i] = houding(stel({s.a, s.d}, KADE + 0.056, s.hoek + GD_PI));
		beeld.bok[i].zichtbaar = q || tweede || erf.plek == i;
		beeld.nummer[i].zichtbaar = !beeld.bok[i].zichtbaar;
	}
	beeld.doel = erf.duwt && !erf.schuift() ? b.loods->vrije_plek() : -1;
	maak_touw(k, mix.kar_d);
	zet_helpers(dt);
	if (bezig()) zet_mij(dt, mix);
	tips();
}

const HellingBeeld& VletSpel::helling() const { return b->helling->beeld; }

}  // namespace vletspel
