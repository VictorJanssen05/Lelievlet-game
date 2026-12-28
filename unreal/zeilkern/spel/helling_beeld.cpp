// Waar de kar, de deuren, de bokken, het touw en de helpers staan (scripts/world/helling_kar.gd, botenloods.gd en gameplay/helling_beeld.gd).
#include "../eigen/zeiler.h"
#include "helling.h"
#include "loods.h"

namespace vletspel {

using namespace helling;

namespace {
constexpr double TOUW_DIK = 0.010, TOUW_EIND = 2.5, VALT = 0.50;      // m; zoveel touw achter de laatste trekker, en zover achter hem raakt het de grond
constexpr double DEUR_TIJD = 1.25;                                          // s
double stuk(double van, double tot, double w) { return clampf((w - van) / (tot - van), 0.0, 1.0); }
}

/// Een stand op het terrein: hoogte boven het water, hoek om de y-as.
Stand3 VletSpel::Binnen::Helling::stel(const Plek& p, double hoogte, double hoek) const {
	double x = 0.0, z = 0.0;
	t.naar_kaart(p, x, z);
	return Stand3{Basis(Vector3(t.uit[0], 0.0, t.uit[1]), Vector3(0.0, 1.0, 0.0), Vector3(t.langs[0], 0.0, t.langs[1])), Vector3(x, hoogte, z)} * Stand3{draai_y(hoek), Vector3()};
}

/// Zijn handen op het touw, en onthouden waar ze zijn; na Lijf::volg. Even plaatsen staan rechts van het touw.
void VletSpel::Binnen::Helling::pak_vast(Lijf& l, int plaats, const Vector3& voeten, double koers) {
	const double kant = plaats % 2 == 0 ? -1.0 : 1.0;
	const Greep g = l.grijp(kant);
	const Stand3 mens{draai_y(GD_PI * 0.5 - koers), voeten};
	for (const Vector3& p : {Vector3(g.voor[0], g.voor[1], g.voor[2]), Vector3(g.achter[0], g.achter[1], g.achter[2]), Vector3(-0.05, g.achter[1] - 0.04, kant * 0.23)}) handen.push_back(mens * p);
}

/// Van het sleepoog door de handen van de trekkers, met een slag langs de vlaggenmast, of los op de grond.
void VletSpel::Binnen::Helling::maak_touw(const Stand3& kar_stand, double kar_d) {
	beeld.touw.clear();
	if (erf.vrij || ander.vrij) return;
	std::vector<Vector3> punten{kar_stand * Vector3(OOG_X, OOG_Y, 0.0)};
	const auto op_d = [&](const Vector3& p) { return t.naar_terrein(p.x, p.z).d; };
	const auto erbij = [&](double a, double d, double y) {
		double x = 0.0, z = 0.0;
		t.naar_kaart({a, d}, x, z);
		punten.emplace_back(x, maxf(y, slip_h(d) + TOUW_DIK + 0.015), z);
	};
	const double oog_d = op_d(punten[0]), oog_y = punten[0].y;
	if (ander.trekt) {      // zijn lijf staat in samen_anderen.cpp; zijn handen zijn ongeveer hier
		const Plek p = trekplek(0, ander.kar.d);
		erbij(p.a - 0.10, p.d + 0.10, KADE + 1.15);
		handen.push_back(punten.back());
		punten.pop_back();
	}
	std::sort(handen.begin(), handen.end(), [&](const Vector3& p, const Vector3& q) { return op_d(p) > op_d(q); });
	const bool bezet = !handen.empty();
	const double eerste = bezet ? op_d(handen[0]) : trekplek(0, kar_d).d + 0.62, eerste_a = bezet ? t.naar_terrein(handen[0].x, handen[0].z).a : SLIP_A + NAAST, eerste_y = bezet ? handen[0].y : -9.0;
	for (int i = bezet ? 1 : 0; i < 12; i++) {      // om de vlaggenmast heen als die ertussen staat
		const double d = lerpf(oog_d, eerste, i / 12.0), recht = (eerste_a - SLIP_A) * i / 12.0;
		const double mast = maxf(0.17, (eerste_a - SLIP_A) * (MAST_D - oog_d) / (eerste - oog_d));
		const bool om = MAST_D < oog_d && MAST_D > eerste;
		erbij(SLIP_A + (!om ? recht : d > MAST_D ? mast * stuk(oog_d, MAST_D, d) : lerpf(mast, eerste_a - SLIP_A, stuk(MAST_D, eerste, d))), d, bezet ? lerpf(oog_y, eerste_y, i / 12.0) : -9.0);
	}
	punten.insert(punten.end(), handen.begin(), handen.end());
	// het losse eind valt slap uit zijn hand en ligt dan met wat bochten op de grond
	const double laatste = bezet ? op_d(handen.back()) : eerste, laatste_a = bezet ? t.naar_terrein(handen.back().x, handen.back().z).a : SLIP_A + NAAST, hoog = bezet ? handen.back().y : 0.0;
	for (const double s : {0.0, 0.03, 0.07, 0.12, 0.18, 0.25, 0.33, 0.42, 0.52, 0.70, 0.90, 1.10, 1.30, 1.50, 1.70, 1.90, 2.10, 2.30, TOUW_EIND}) {
		if (bezet && s == 0.0) continue;
		const double d = laatste - s, grond = slip_h(d), ligt = clampf((s - 0.25) / 0.5, 0.0, 1.0);
		erbij(lerpf(laatste_a, SLIP_A + NAAST, ligt) + 0.13 * ligt * std::sin(s * 4.6), d, grond + maxf(0.0, hoog - grond) * std::pow(maxf(0.0, 1.0 - s / VALT), 2.4));
	}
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
	l.y = lerpf(l.y, t.hoogte(t.naar_terrein(l.x, l.z)), k);
	l.koers = t.koers(kijk_a, kijk_d);
	l.vaart = erf.duwt && snel > 0.2 ? 1.0 : 0.0;
	l.buk = 0.0;
	l.zwemt = l.lucht = false;
	const bool erbij = !erf.duwt || !erf.schuift() || (std::hypot(l.x - x, l.z - z) < 0.1 && afstand(t.naar_terrein(l.x, l.z), erf.duwplek(0)) < 0.35);      // bij het parkeren loop je vast naar je plek
	const double loopt = erbij ? 0.0 : minf(1.6, std::hypot(l.x - x, l.z - z) * 3.0);
	mijn_stand = {!erf.duwt ? LijfStand::TREK : erbij ? LijfStand::DUW : LijfStand::GANG, !erf.duwt ? minf(1.0, snel * 2.0) : erbij ? snel : loopt, touw_kracht};
	b.lijf.volg(dt, mijn_stand);
	if (erf.duwt && erbij) duw_vast(dt, b.lijf, 0, {l.x, l.y, l.z}, l.koers, stand(b.beeld.boot));
	else if (erf.duwt) tegen.erase(&b.lijf);
	else pak_vast(b.lijf, 0, {l.x, l.y, l.z}, l.koers);
}

void VletSpel::Binnen::Helling::zet_helpers(double dt) {
	hulp.verder(dt, [this](int i) { return plaats(i); }, erf.vrij ? erf.v : kar.v, [this](int i) { return erf.vrij ? erf.duwkijk(i) : Plek{0.0, 1.0}; });
	const Stand3 boot_stand = stand(b.beeld.boot);
	helpers.clear();
	lijven.resize(hulp.wie.size());
	for (size_t i = 0; i < hulp.wie.size(); i++) {
		const Helper& h = hulp.wie[i];
		if (!h.helpt()) continue;
		Lijf& l = lijf_van(i);
		const bool helpt = h.fase == Helper::BEZIG;
		l.volg(dt, {!helpt ? h.juicht ? LijfStand::JUICH : LijfStand::GANG : erf.vrij ? LijfStand::DUW : LijfStand::TREK, helpt ? minf(1.0, h.vaart * (erf.vrij ? 1.0 : 2.0)) : h.vaart, helpt ? touw_kracht : 0.0});
		double x = 0.0, z = 0.0;
		t.naar_kaart(h.p, x, z);
		const Grond g = b.kaart.op(x, z);
		const Vector3 voeten(x, g.water ? KADE : g.hoogte, z);
		const double koers = t.koers(h.kijk_a, h.kijk_d);
		if (!helpt) tegen.erase(&l);
		if (helpt && erf.vrij) duw_vast(dt, l, h.plaats, voeten, koers, boot_stand);
		else if (helpt) pak_vast(l, h.plaats, voeten, koers);
		helpers.push_back({{voeten.x, voeten.y, voeten.z}, koers, &l, h.zegt, b.boot_nr, eigen::iemand(static_cast<int>(i)), "", {}});
	}
	zet_hun_helpers(dt);
}

/// De scouts die een andere speler helpen; ze staan meteen op hun plek.
void VletSpel::Binnen::Helling::zet_hun_helpers(double dt) {
	Erf e;
	e.kar = ander.kar;
	const size_t eerste = hulp.wie.size();
	lijven.resize(eerste + static_cast<size_t>(ander.helpers));
	for (int i = 0; i < ander.helpers; i++) {
		std::unique_ptr<Lijf>& l = lijven[eerste + static_cast<size_t>(i)];
		if (!l) l = std::make_unique<Lijf>(b.lijf);
		l->word(700u + static_cast<uint32_t>(i));
		l->volg(dt, {ander.vrij ? LijfStand::DUW : LijfStand::TREK, ander.vaart, 0.6});
		const Plek p = ander.vrij ? e.duwplek(i + 1) : trekplek(i + 1, ander.kar.d), f = ander.vrij ? e.duwkijk(i + 1) : Plek{0.0, 1.0};
		double x = 0.0, z = 0.0;
		t.naar_kaart(p, x, z);
		if (!ander.vrij) pak_vast(*l, i + 1, {x, t.hoogte(p), z}, t.koers(f.a, f.d));
		helpers.push_back({{x, t.hoogte(p), z}, t.koers(f.a, f.d), l.get(), "", b.boot_nr, eigen::iemand(i), "", {}});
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
	if (vrij) k = stel({mix.los.a, mix.los.d}, kar_op(mix.los), mix.los.hoek);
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
		beeld.bok[i] = houding(stel({s.a, s.d}, KADE + LOODS_VLOER, s.hoek + ((q ? q->boeg_achter : tweede ? b.loods->tweede.boeg_achter : kar.boeg_land) ? 0.0 : GD_PI)));
		beeld.nummer[i] = houding(stel({s.a, s.d}, KADE + 0.056, s.hoek + GD_PI));
		beeld.bok[i].zichtbaar = q || tweede || erf.plek == i;
		beeld.nummer[i].zichtbaar = !beeld.bok[i].zichtbaar;
	}
	beeld.doel = erf.duwt && !erf.schuift() ? b.loods->vrije_plek() : -1;
	handen.clear();
	zocht = false;
	if (!erf.vrij) {
		tegen.clear();
		hout.fill({});
	}
	zet_helpers(dt);
	if (bezig()) zet_mij(dt, mix);
	maak_touw(k, mix.kar_d);
	tips();
}

const HellingBeeld& VletSpel::helling() const { return b->helling->beeld; }

}  // namespace vletspel
