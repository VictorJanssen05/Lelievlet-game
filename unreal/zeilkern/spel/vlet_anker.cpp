// Het anker van de Avontuur in het spel: de knoppen, te voet bij de lier, de ketting in beeld, en wat je ervan hoort. De natuurkunde staat in boten/anker.cpp.
#include "samen.h"
#include "slepen.h"
#include "voordek.h"

namespace vletspel {

namespace {
constexpr double STEEK = 0.036;                          // m van schakel tot schakel; het model is avontuur_schakel (gereedschap/avontuur/dekspullen.py)
constexpr double LIER[2] = {10.92, -0.30}, BIJ_LIER = 1.5;      // m, in de assen van het schip: hier staat hij, en zo dichtbij kun je hem bedienen
const Vector3 DEK_VAN(11.13, 1.752, -0.32), DEK_TOT(11.36, 1.604, -0.32);      // over het kettingwiel naar de koker in het dek
constexpr double ONDER = 1.65, ANKER_ONDER = 2.4;        // m onder de kluis: dieper zie je de ketting en het anker niet meer door het water
constexpr size_t MEEST = 500;                            // schakels in beeld
constexpr double SPRONG = 0.5;                           // m ketting in een beeld: dan is het schip ergens anders neergezet

/// Een schakel op p, in de lengte langs r; om en om een kwartslag gedraaid.
Houding schakel(const Vector3& p, const Vector3& r, bool om) {
	const Vector3 z = r.cross(absf(r.y) < 0.9 ? Vector3(0.0, 1.0, 0.0) : Vector3(1.0, 0.0, 0.0)).normalized(), y = z.cross(r);
	return houding({om ? Basis(r, z, y * -1.0) : Basis(r, y, z), p});
}
}  // namespace

/// Laten zakken of ophalen (1), of meer ketting (2).
void VletSpel::Binnen::doe_anker(boten::Wachtschip& w, int wat) {
	if (wat == 1) meters.bericht = w.anker.wissel();
	else if (wat == 2) meters.bericht = w.anker.vier();
}

/// Sta je op het voordek bij de ankerlier? Het schip, of niets.
VletSpel::Binnen::Motorplek* VletSpel::Binnen::bij_lier() {
	Motorplek* const m = te_voet && !voordek->heeft() ? schip() : nullptr;      // met een tros in de hand doet die knop iets anders
	return m && m->hut && m->dek->aan_boord && m->wacht() && std::hypot(m->dek->lok.x - LIER[0], m->dek->lok.z - LIER[1]) < BIJ_LIER ? m : nullptr;
}

/// Hoe het anker en de lier staan, en de ketting: over het dek, en van de kluis tot onder water. Alles in de assen van het schip.
void VletSpel::Binnen::anker_beeld(const Motorplek& m, const Stand3& st, double t, double* w, std::vector<Houding>& uit) const {
	uit.clear();
	const boten::Anker& a = m.wacht()->anker;
	const double lang = a.ketting_op(t);
	w[B_ANKER] = lang;
	w[B_ANKER_WEG] = a.grond || lang > ANKER_ONDER ? 1.0 : 0.0;
	w[B_LIER] = a.lier_op(t);
	const double schuif = std::fmod(lang, 2.0 * STEEK), dek = DEK_VAN.distance_to(DEK_TOT);
	const Vector3 rd = (DEK_TOT - DEK_VAN) / dek;
	for (int i = 0; schuif + i * STEEK < dek; i++) uit.push_back(schakel(DEK_VAN + rd * (schuif + i * STEEK), rd, i % 2 != 0));
	if (lang <= STEEK) return;
	const Vector3 kluis(boten::Anker::KLUIS[0], boten::Anker::KLUIS[1], boten::Anker::KLUIS[2]), k = st.basis * kluis + st.plek;
	const Vector2 d(a.plek.x - k.x, a.plek.y - k.z);
	const double ver = a.grond ? d.length() : 0.0;
	const boten::Anker::Boog b = boten::Anker::boog(lang, a.grond ? maxf(a.bodem + k.y, 0.3) : lang + 1.0, ver);
	const Basis terug = st.basis.inverse();
	const Vector3 heen = ver > 1e-3 ? terug * Vector3(d.x / ver, 0.0, d.y / ver) : Vector3(), neer = terug * Vector3(0.0, -1.0, 0.0);
	Vector2 was = boten::Anker::langs(b, 0.0);
	for (int i = 0; uit.size() < MEEST; i++) {
		const double s = schuif + i * STEEK;
		if (s > lang) break;
		const Vector2 q = boten::Anker::langs(b, s), na = boten::Anker::langs(b, s + STEEK);
		if (q.y > ONDER) break;
		const Vector2 r = na - (i > 0 ? was : q);
		was = q;
		if (r.length() < 1e-6) break;
		uit.push_back(schakel(kluis + heen * q.x + neer * q.y, (heen * r.x + neer * r.y).normalized(), i % 2 != 0));
	}
}

void VletSpel::Binnen::meters_anker() {
	meters.lier.clear();
	meters.anker = 0;
	meters.ketting = 0.0;
	meters.krabt = false;
	const auto doe = [](const boten::Anker& a) { return a.fase == boten::Anker::ZAKT || a.fase == boten::Anker::LIGT ? "Anker ophalen" : "Anker laten zakken"; };
	if (const Motorplek* m = bij_lier()) meters.lier = doe(m->wacht()->anker);
	const boten::Wachtschip* w = aan_stuur >= 0 ? motorboten[aan_stuur].boot->wachtschip() : nullptr;
	if (!w) return;
	meters.anker = w->anker.fase;
	meters.ketting = w->anker.ketting;
	meters.ketting_op = w->anker.doel >= boten::Anker::MEEST;
	meters.krabt = w->anker.fase == boten::Anker::LIGT && w->anker.krabt > 0.08;
}

/// Ratelt de ketting van een van de schepen, en valt het anker in het water?
void VletSpel::Binnen::luister_anker(KlankStand& s, double dt) {
	s.anker = {};
	ketting_was.resize(motorboten.size(), 0.0);
	for (size_t i = 0; i < motorboten.size(); i++) {
		const Motorplek& m = motorboten[i];
		if (!m.hut || m.weg) continue;
		const double nu = m.wacht()->anker.ketting, d = nu - ketting_was[i], was = ketting_was[i];
		ketting_was[i] = nu;
		if (dt <= 0.0 || absf(d) > SPRONG) continue;
		const Vector3 p = vec(motor_beeld[i].boot.plek) + vec(motor_beeld[i].boot.x) * 11.1 + Vector3(0.0, 1.6, 0.0);
		s.anker = {maxf(d / dt, 0.0), maxf(-d / dt, 0.0), was < 1.0 && nu >= 1.0, punt(p)};
	}
}

// ------------------------------------------------------------------ samen zeilen

static_assert(boten::Anker::HAALT + 1 == net::ANKER_FASEN && boten::Anker::MEEST <= net::KETTING_MEEST, "zoals in net/afspraken.h");

void neem_anker(boten::Wachtschip* w, const net::AnkerStaat& a) {
	if (!w) return;
	boten::Anker n;
	n.fase = static_cast<boten::Anker::Fase>(a.fase);
	n.grond = a.grond;
	n.ketting = a.ketting;
	n.doel = a.doel;
	n.plek = Vector2(a.x, a.z);
	n.bodem = a.bodem;
	n.lier = a.fase == 0 ? w->anker.lier : a.lier;
	n.krabt = a.krabt;
	w->anker.neem(n);
}

/// Rekent een ander het schip uit, dan vragen we het hem. Is het van niemand, dan letten wij er voortaan op.
void VletSpel::Binnen::Samen::bij_lier(int nr) {
	const bool ander = van_ander(nr);
	if (aan() && !race() && nr != mijn_motor) {
		if (!ander && !van_mij(nr)) {
			gevraagd.insert(nr);
			lijn_vraag = klant.vaartuigen_versie;
		}
		if (ander || gevraagd.count(nr) > 0) klant.wens({net::Wens::ANKER, nr, 1.0, 0.0, 0});
	}
	if (!ander) return b.doe_anker(*b.motorboten[nr].wacht(), 1);
	const boten::Anker::Fase f = b.motorboten[nr].wacht()->anker.fase;
	b.meters.bericht = f == boten::Anker::ZAKT || f == boten::Anker::LIGT ? "Anker op" : "Anker zakt";
}

/// Een medespeler staat bij de lier van een schip dat wij uitrekenen.
void VletSpel::Binnen::Samen::volg_ankers() {
	for (; !klant.ankers.empty(); klant.ankers.pop_front()) {
		const int nr = klant.ankers.front();
		if (nr >= static_cast<int>(b.motorboten.size()) || b.motorboten[nr].volgt || race()) continue;
		if (boten::Wachtschip* w = b.motorboten[nr].boot->wachtschip()) b.aan_stuur == nr ? meld(w->anker.wissel()) : void(w->anker.wissel());
	}
}

}  // namespace vletspel
