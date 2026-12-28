// In de kolk houd je de lijnen in de hand: vieren als het water zakt, doorhalen als het stijgt. Met de toetsen van de grootschoot.
// Doe je niets, dan hangt de boot even aan zijn lijnen of drijft hij weg van de kant, en neemt de bemanning het over.
#include "vlet_binnen.h"

namespace vletspel {

namespace {
constexpr double HARD = 0.30;       // m/s hoogte die je met de hand bijhoudt; het water gaat hooguit 0,15
constexpr double LAAT = 0.40;       // m achter op het water: dan doet de bemanning het
constexpr double TOUW = 0.008;      // m, straal
constexpr double MERK = 0.06;       // m: zoveel te kort of te lang is te zien
}

/// Voor elke rekenstap, voor de kracht op de lijnen. boven[i]: hoe hoog de rand van de kade nu boven oog i zit (m).
void VletSpel::Binnen::houd_lijnen(const std::vector<double>& boven) {
	const route::Sluizen& s = plas.route->sluizen;
	const int nr = s.kolk(Vector2(vlet.pos.x, vlet.pos.z));
	const double loopt = nr < 0 ? 0.0 : s.stijging(nr, env.sim_time);
	meters.lijnen.clear();
	meters.lijn_toets = 0;
	if (absf(loopt) < 1e-4) {
		for (size_t i = 0; i < landvasten.size(); i++) landvasten[i].hand = boven[i];
		hulp_lijnen = false;
		return;
	}
	const double op = loopt < 0.0 ? 1.0 : -1.0;      // zakt het water, dan komt de kade hoger en moet er lijn bij
	double achter = 0.0;
	for (size_t i = 0; i < landvasten.size(); i++) achter = maxf(achter, (boven[i] - landvasten[i].hand) * op);
	const bool zelf = lijn_haal * op > 0.1;
	if (zelf) hulp_lijnen = false;
	else if (achter > LAAT) hulp_lijnen = true;
	for (size_t i = 0; i < landvasten.size(); i++) {
		double& hand = landvasten[i].hand;
		const double mis = (boven[i] - hand) * op;
		if (mis < 0.0) hand = boven[i];      // een golfje de andere kant op
		else if (zelf || hulp_lijnen) hand += op * minf(mis, HARD * STAP);
	}
	const bool zakt = op > 0.0;
	if (zelf) meters.lijnen = zakt ? "Goed zo, je viert de lijnen" : "Goed zo, je haalt de lijnen door";
	else if (hulp_lijnen) meters.lijnen = zakt ? "Je bemanning viert de lijnen" : "Je bemanning haalt de lijnen door";
	else {
		meters.lijnen = zakt ? (achter > MERK ? "De lijnen staan strak. Vieren" : "Vier de lijnen") : achter > MERK ? "De lijnen hangen slap. Doorhalen" : "Haal de lijnen door";
		meters.lijn_toets = zakt ? 1 : -1;
	}
}

void VletSpel::Binnen::kolk_lijnen(std::vector<Houding>& uit, const Stand3& boot, const Tuig& t) const {
	const route::Sluizen* s = plas.op_route(boot.plek.x) ? &plas.route->sluizen : nullptr;
	const int nr = s ? s->kolk(Vector2(boot.plek.x, boot.plek.z)) : -1;
	if (nr < 0) return;
	const route::Sluis& sl = s->lijst[static_cast<size_t>(nr)];
	const Vector2 muur = sl.q * (signf(s->opzij(nr, Vector2(boot.plek.x, boot.plek.z))) * sl.half);
	const Basis om = boot.basis.inverse();
	for (const Vector3& oog : {t.boeg, t.hek_oog}) {
		const Vector3 w = boot * oog;
		const double langs = clampf((Vector2(w.x, w.z) - sl.a).dot(sl.r), 0.0, sl.lang);
		const Vector3 bolder = s->bolder(sl.a + sl.r * langs + muur * 0.5);
		const Vector2 q = sl.a + sl.r * (Vector2(bolder.x, bolder.z) - sl.a).dot(sl.r) + muur;      // recht voor de bolder over de rand
		const Vector3 rand = om * (Vector3(q.x, route::Sluizen::KADE[nr] + 0.02, q.y) - boot.plek);
		maak_lijn(uit, rand, om * (bolder - boot.plek), TOUW);
		maak_lijn(uit, oog, rand, TOUW);
	}
}

}  // namespace vletspel
