// In de kolk houd je de lijnen in de hand: vieren als het water zakt, doorhalen als het stijgt. Met de toetsen van de grootschoot.
// Je ziet het de fokkenmaat (voorste lijn) en de derde (achterste) doen: hand over hand.
// Doe je niets, dan hangt de boot even aan zijn lijnen of drijft hij weg van de kant, en neemt de bemanning het over.
#include "vlet_binnen.h"

namespace vletspel {

namespace {
constexpr double HARD = 0.30;       // m/s hoogte die je met de hand bijhoudt; het water gaat hooguit 0,15
constexpr double LAAT = 0.40;       // m achter op het water: dan doet de bemanning het
constexpr double TOUW = 0.008;      // m, straal
constexpr double PAKT = 0.7;        // s om de lijn op te pakken of neer te leggen
constexpr double VOOR_HEM[2] = {0.36, 0.22}, HOOG = 0.30, SLAG = 0.11, OP_EN_NEER = 0.05;      // m vanaf zijn heupen naar het oog toe en omhoog, en hoe ver een hand heen en weer gaat; de derde houdt hem dichter bij zich, want achter hem zit de stuurman
constexpr double VLOER = -0.10;     // m boven de as van de boot: daar ligt de rest van de lijn
constexpr std::ptrdiff_t ACHTERAAN = 14 + 10;      // stukken landvast (vlet_beeld.cpp) en sleeplijn (vlet_sleep.cpp): die blijven achteraan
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

/// Na Bemanning::volg: hun handen aan de lijnen, en de stukken lijn van het oog door hun handen naar de vloer. Altijd evenveel stukken.
void VletSpel::Binnen::teken_sluislijnen(double dt) {
	std::vector<Houding> uit;
	for (int i = 0; i < 2; i++) {
		const Landvast* l = nullptr;
		for (const Landvast& q : landvasten) if (q.vlak > 0.0 && (q.oog.x > 0.0) == (i == 0)) l = &q;
		const int wie = 1 + i;
		Opvarende& o = mensen.wie[static_cast<size_t>(wie)];
		SluisHand& h = sluis_hand[i];
		const bool kan = l && vast == 1 && o.zichtbaar && !mensen.gang(wie).onderweg();
		if (kan) {
			if (h.f <= 0.0) h.was = l->hand;
			h.loopt += ((dt > 0.0 ? (l->hand - h.was) / dt : 0.0) - h.loopt) * minf(1.0, dt * 4.0);
			h.was = l->hand;
			h.oog = l->oog;
			h.slag += h.loopt * dt * GD_PI / (2.0 * SLAG);      // een halve slag is een hand vol lijn
		}
		h.f = move_toward(h.f, kan ? 1.0 : 0.0, dt / PAKT);
		if (h.f <= 0.0 || !o.zichtbaar) {
			h.f = 0.0;
			for (int k = 0; k < 3; k++) maak_lijn(uit, Vector3(), Vector3(), 0.008);
			continue;
		}
		const auto heup = o.lijf->heup_in(o.lijf->stand_nu());
		const Vector3 zit(heup[0], heup[1], heup[2]);
		Vector3 heen = h.oog - zit;
		heen.y = 0.0;
		heen = heen.normalized();
		// de hand die het dichtst bij het oog is, pakt het verst
		const int kant = beeld.kant, voorste = (heen.x > 0.0) == (kant == 1) ? 1 : 0;
		std::array<double, 3> handen[2];
		Vector3 plek[2];
		for (int k = 0; k < 2; k++) {
			const double fase = h.slag + (k == voorste ? 0.0 : GD_PI);
			const Vector3 p = zit + Vector3(0.0, HOOG + OP_EN_NEER * std::sin(fase), kant == 1 ? -0.16 : 0.16) + heen * (VOOR_HEM[i] + SLAG * std::cos(fase) + (k == voorste ? 0.05 : -0.05));
			handen[k] = {p.x, p.y, p.z};
		}
		const AanBoord::Boot& stand = houdingen.boot[schouw ? 1 : 0];
		const std::vector<float>* const greep[2] = {&stand.maat[0][1], &stand.maat[0][0]};      // aan stuurboord houdt hij de fokkenschoot links vast, aan bakboord rechts
		o.lijf->houd(smoothstep(0.0, 1.0, h.f), handen, greep);
		for (int k = 0; k < 2; k++) {
			const auto p = o.lijf->palm_in(o.lijf->stand_nu(), k);
			plek[k] = Vector3(p[0], p[1], p[2]);
		}
		const int eerst = (plek[0] - h.oog).length() < (plek[1] - h.oog).length() ? 0 : 1;
		const bool heeft = h.f > 0.5;
		maak_lijn(uit, heeft ? h.oog : Vector3(), heeft ? plek[eerst] : Vector3(), 0.008);
		maak_lijn(uit, heeft ? plek[eerst] : Vector3(), heeft ? plek[1 - eerst] : Vector3(), 0.008);
		maak_lijn(uit, heeft ? plek[1 - eerst] : Vector3(), heeft ? Vector3(zit.x, VLOER, zit.z * 0.45) : Vector3(), 0.008);
	}
	beeld.lijnen.insert(beeld.lijnen.end() - ACHTERAAN, uit.begin(), uit.end());
}

}  // namespace vletspel
