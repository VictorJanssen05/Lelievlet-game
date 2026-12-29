// Bamischijven pakken en gooien: de knop, de arm, de spetters, en de worpen van anderen.
#include "frituur.h"

#include "helling.h"
#include "klus.h"
#include "ligplaatsen.h"
#include "loods.h"
#include "meevaren.h"
#include "samen.h"

namespace vletspel {

namespace {
constexpr double BIJ_PAN = 1.0;                    // m
constexpr double VOL = 1.3;                        // s vasthouden voor de verste worp
constexpr double ZWAAI = 0.15, TERUG = 0.35, LAAT_LOS = 0.12;      // s
constexpr double DRAAIT = 7.0;                     // rad/s, naar waar je kijkt
constexpr double PLONS_VER = 60.0;                 // m: zo ver hoor je hem nog
using P3 = std::array<double, 3>;
constexpr P3 HOUDT = {0.30, 1.12, 0.24}, ACHTER = {-0.18, 1.50, 0.40}, VOOR = {0.62, 1.42, 0.10};      // zijn handpalm: x vooruit, z rechts
P3 meng(const P3& a, const P3& c, double t) { return {lerpf(a[0], c[0], t), lerpf(a[1], c[1], t), lerpf(a[2], c[2], t)}; }
double zacht(double f) { return f * f * (3.0 - 2.0 * f); }
double afstand_bij(double kracht) { return lerpf(Bamibaan::DICHTST, Bamibaan::VERST, kracht); }
}

bool VletSpel::Binnen::Frituur::begin(const std::string& bin) {
	if (!b.helling->er) return true;
	if (!baan.lees(bin)) return false;
	er = true;
	balkon.t = &b.helling->t;
	om.grond = [this](double x, double z, double y) {
		const double dek = balkon.bij(x, z) ? balkon.vloer(x, z, y + 0.4, false) : NAN;
		if (!std::isnan(dek)) return dek;
		const Grond g = b.kaart.op(x, z);
		return g.water ? NAN : g.hoogte;
	};
	om.water = [this](double x, double z) { return b.plas.water_y(b.env, x, z, b.env.sim_time); };
	om.muur = [this](double x, double y, double z) { return muur(x, y, z); };
	return true;
}

bool VletSpel::Binnen::Frituur::muur(double x, double y, double z) const {
	if (er && y > helling::KADE + helling::Balkon::DEK - 0.3 && balkon.bij(x, z)) return balkon.gevel(x, z);
	return b.kaart.muur(x, z);
}

bool VletSpel::Binnen::Frituur::kan() const {
	return er && b.te_voet && !b.bezig() && !b.mee->zit() && !b.helling->bezig() && !b.klus->bezig() && !b.loper.zwemt && !b.overboord.bezig();
}

bool VletSpel::Binnen::Frituur::bedien(double dt, const Invoer& in) {
	if (!kan()) return false;
	if (gooit >= 0.0) return true;
	if (!vast) {
		if (!in.gebruiken || balkon.tot_pan(b.loper.x, b.loper.y, b.loper.z) > BIJ_PAN) return boven();
		vast = true;
		los = laadt = false;
		kracht = 0.0;
		return true;
	}
	const bool houd = in.gebruiken_houd;
	const auto werp = [&](double k) {
		ver = afstand_bij(k);
		naar = std::atan2(-std::cos(in.lopen.kijk), -std::sin(in.lopen.kijk));
		gooit = LAAT_LOS;
		armen[0].t = 0.0;
		vast = laadt = false;
	};
	if (!houd && laadt) werp(kracht);
	else if (!houd && in.gebruiken && los) werp(0.5);      // uit het keuzewiel
	else if (houd && los) {
		laadt = true;
		kracht = minf(1.0, kracht + dt / VOL);
	}
	if (!houd) los = true;
	if ((laadt || gooit >= 0.0) && std::hypot(in.lopen.vooruit, in.lopen.opzij) < 0.1) {      // hij draait mee met waar je kijkt
		const double wil = std::atan2(-std::cos(in.lopen.kijk), -std::sin(in.lopen.kijk));
		b.loper.koers += clampf(std::remainder(wil - b.loper.koers, GD_TAU), -DRAAIT * dt, DRAAIT * dt);
	}
	return true;
}

/// Alle boten waar hij op kan vallen, met een nummer dat bij die boot blijft.
void VletSpel::Binnen::Frituur::maak_wereld() {
	om.boten.clear();
	bool nodig = !baan.schijven.empty();
	for (const Bamibaan::Vlek& v : baan.vlekken) nodig = nodig || v.boot >= 0;
	if (!nodig) return;
	const auto erbij = [&](int nr, const std::string& soort, const Houding& h) {
		const auto v = baan.vorm.find(soort);
		if (v != baan.vorm.end()) om.boten.push_back({nr, &v->second, stand(h)});
	};
	const auto zeilboot = [](bool schouw) { return schouw ? "schouw" : "vlet"; };
	erbij(b.boot_nr, zeilboot(b.schouw), b.beeld.boot);
	for (size_t k = 0; k < b.motor_beeld.size(); k++) if (b.motor_beeld[k].zichtbaar) erbij(100 + static_cast<int>(k), b.motor_beeld[k].sleutel, b.motor_beeld[k].boot);
	for (size_t k = 0; k < b.anderen.size(); k++) erbij(200 + static_cast<int>(k), zeilboot(b.anderen[k].schouw), b.anderen[k].boot);
	if (b.loods->ligt()) erbij(300, zeilboot(b.loods->beeld.schouw), b.loods->beeld.boot);
	for (int k = 0; k < VletSpel::ligplaatsen(); k++) if (b.ligplaatsen->te_zien(k)) erbij(400 + k, zeilboot(b.ligplaatsen->boot(k).schouw), b.ligplaatsen->boot(k).boot);
	for (size_t k = 0; k < b.liggers.size(); k++) if (b.liggers[k].zichtbaar) erbij(500 + static_cast<int>(k), static_cast<int>(k) == b.aphrodite.nr ? "aphrodite" : "vlet", b.liggers[k]);
	for (size_t k = 0; k < b.schepen.size(); k++) erbij(600 + static_cast<int>(k), b.schepen[k].soort, b.schepen[k].boot);
}

void VletSpel::Binnen::Frituur::gooi() {
	const Vector2 w = b.env.wind_vec_at(palm.x, palm.z, b.env.sim_time) * (b.env.wind_speed * clampf(b.env.gust_raw(palm.x, palm.z, b.env.sim_time), 0.3, 1.8));
	const Bamibaan::Worp q{0, palm, Bamibaan::vertrek(ver, palm.y - b.plas.water_y(b.env, palm.x, palm.z, b.env.sim_time), naar), w};
	baan.gooi(q, om);
	geworpen++;
	if (b.samen->aan()) b.samen->klant.gooi({0, {q.plek.x, q.plek.y, q.plek.z}, {q.snel.x, q.snel.y, q.snel.z}, {w.x, w.y}});
}

/// Zijn rechterhand met de bamischijf, na zijn gewone beweging. Geeft waar die hand is, op de kaart.
Vector3 VletSpel::Binnen::Frituur::beweeg(Arm& a, Lijf& l, bool houdt, double laad, const Punt& voeten, double koers) {
	a.t += stap;
	a.laad += clampf(laad - a.laad, -4.0 * stap, 4.0 * stap);
	const std::vector<float> zo = l.stand_nu();
	P3 wil = meng(HOUDT, ACHTER, zacht(a.laad));
	if (a.t < ZWAAI + TERUG) {
		a.f = a.t < ZWAAI ? 1.0 : 1.0 - (a.t - ZWAAI) / TERUG;
		wil = meng(a.was, VOOR, zacht(minf(1.0, a.t / ZWAAI)));
		a.laad = 0.0;
	} else {
		a.f = clampf(a.f + (houdt ? stap : -stap) * 4.0, 0.0, 1.0);
		a.was = wil;
	}
	if (a.f > 0.0) {
		Verzet v;
		for (int k = 0; k < 2; k++) {
			const P3 e = l.enkel_in(zo, k);
			std::copy(e.begin(), e.end(), v.enkel[k]);
		}
		v.hand[1].f = 1.0;
		v.hand[1].plek = meng(l.palm_in(zo, 1), wil, zacht(a.f));
		v.hand[1].zoals = &b.houdingen.boot[0].maat[0][0];
		v.hand[1].vingers = true;
		l.zet(l.verzet(zo, v));
	}
	const P3 q = l.palm_in(l.stand_nu(), 1);
	return Stand3{draai_y(GD_PI * 0.5 - koers), vec(voeten)} * Vector3(q[0] + 0.045, q[1] + 0.015, q[2]);
}

void VletSpel::Binnen::Frituur::toon_in_hand(const Vector3& p, double koers) {
	beeld.schijven.push_back(houding({draai_y(GD_PI * 0.5 - koers) * draai_z(0.35), p}));
}

void VletSpel::Binnen::Frituur::arm_van(int id, Lijf& l, bool houdt, const Punt& voeten, double koers) {
	if (!er) return;
	const auto a = armen.find(id);
	if (!houdt && (a == armen.end() || (a->second.f <= 0.0 && a->second.t > ZWAAI + TERUG))) return;
	const Vector3 p = beweeg(armen[id], l, houdt, 0.0, voeten, koers);
	if (houdt) toon_in_hand(p, koers);
}

void VletSpel::Binnen::Frituur::verder(double dt) {
	if (!er) return;
	stap = dt;
	beeld.schijven.clear();
	beeld.vlekken.clear();
	if (!kan()) {
		vast = laadt = false;
		gooit = -1.0;
		armen[0] = {};
	} else {
		palm = beweeg(armen[0], b.lijf, vast || gooit >= 0.0, laadt ? kracht : 0.0, punt(Vector3(b.loper.x, b.loper.y, b.loper.z)), b.loper.koers);
		if (vast || gooit >= 0.0) toon_in_hand(palm, b.loper.koers);
		tips();
	}
	maak_wereld();
	if (gooit >= 0.0 && (gooit -= dt) < 0.0) {
		gooi();
		beeld.schijven.clear();
		maak_wereld();
	}
	if (b.samen->aan()) for (; !b.samen->klant.worpen.empty(); b.samen->klant.worpen.pop_front()) {
		const net::Worp& w = b.samen->klant.worpen.front();
		if (w.wie == b.samen->klant.welkom.id && w.oud < 1.0) continue;      // die zagen we al
		baan.gooi({w.wie, Vector3(w.p[0], w.p[1], w.p[2]), Vector3(w.v[0], w.v[1], w.v[2]), Vector2(w.wind[0], w.wind[1]), w.oud}, om);
		if (w.oud < 1.0) armen[w.wie].t = 0.0;
		if (om.boten.empty()) maak_wereld();
	}
	baan.verder(dt, om);
	for (const Bamibaan::Klap& k : baan.klappen) {
		if (!k.water) continue;
		b.spetters.gooi(k.plek, Vector3(0.0, 2.6, 0.0), 22.0);
		for (int i = 0; i < 6; i++) b.spetters.gooi(k.plek, Vector3(std::cos(i * GD_TAU / 6.0) * 0.9, 1.7, std::sin(i * GD_TAU / 6.0) * 0.9), 6.0);
	}
	for (const Bamibaan::Schijf& s : baan.schijven) beeld.schijven.push_back(Bamibaan::vliegt(s));
	for (const Bamibaan::Vlek& v : baan.vlekken) beeld.vlekken.push_back(Bamibaan::ligt(v, om));
}

void VletSpel::Binnen::Frituur::tips() {
	Meters& m = b.meters;
	if (!vast && !boven()) return;
	m.tip.clear();
	m.knoppen.clear();
	if (laadt) m.knoppen = {{"Loslaten: " + std::to_string(static_cast<int>(std::lround(afstand_bij(kracht)))) + " meter", GEBRUIKEN, "RB"}};
	else if (vast) m.knoppen = {{"Vasthouden om te gooien", GEBRUIKEN, "RB"}};
	else if (gooit < 0.0 && balkon.tot_pan(b.loper.x, b.loper.y, b.loper.z) < BIJ_PAN) m.knoppen = {{"Bamischijf pakken", GEBRUIKEN, "RB"}};
}

void VletSpel::Binnen::Frituur::luister(KlankStand& s) const {
	s.bami.clear();
	s.frituur = 0.0;
	if (!er) return;
	double x = 0.0, z = 0.0;
	balkon.t->naar_kaart({helling::Balkon::PAN_A, helling::Balkon::PAN_D}, x, z);
	s.frituur_plek = {x, helling::KADE + helling::Balkon::DEK + 0.9, z};
	s.frituur = 1.0;
	for (const Bamibaan::Klap& k : baan.klappen) if (k.plek.distance_to(vec(s.oor)) < PLONS_VER) s.bami.push_back({punt(k.plek), k.water});
}

const FrituurBeeld& VletSpel::frituur() const { return b->frituur->beeld; }
int VletSpel::bami_geworpen() const { return b->frituur->geworpen; }

}  // namespace vletspel
