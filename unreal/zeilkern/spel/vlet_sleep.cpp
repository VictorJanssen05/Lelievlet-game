// Slepen in beeld en in de meters: de sleeplijnen, en waar op elke motorboot ze vastzitten. Wie achter wie hangt: slepen.cpp.
#include "slepen.h"

namespace vletspel {

namespace {
constexpr double STRAAL = 0.010, GEWICHT = 1.8;      // m, en N per meter lijn
constexpr int STUKJES = 10;
constexpr double ZAK = 2.5;                          // m die een slappe lijn hooguit doorhangt

/// Van de modellen gemeten: waar een lijn aan de boeg vastzit. En wie geen beting in motorboten.json heeft, sleept aan zijn achterste bolders
/// (de Avontuur) of aan allebei de tubes (de RIB): een hanepoot, twee korte lijnen die achter de boot samenkomen. Daar trekt de sleeplijn, en
/// zo blijft de RIB recht varen. slip: harder houdt de slag om de bolder, of de hand, het niet; een aanname.
struct Maat { const char* sleutel; Vector3 oog; Vector3 beting; double hek_x, ea, slip; int hoogstens; Vector3 hanepoot; };
const Maat MATEN[] = {
	{"rib", {1.55, 0.45, 0.0}, {-1.70, 0.35, 0.0}, -1.34, 2.0e4, 500.0, 2, {-0.90, 0.40, 0.55}},
	{"baldur", {2.25, 0.50, 0.0}, {}, 0.0, 0.0, 0.0, 0, {}},
	{"thor", {3.90, 0.95, 0.0}, {}, 0.0, 0.0, 0.0, 0, {}},
	{"whaly", {2.85, 0.50, 0.0}, {}, 0.0, 0.0, 0.0, 0, {}},
	{"animal", {3.75, 0.55, 0.0}, {}, 0.0, 0.0, 0.0, 0, {}},
	{"jeugd", {2.01, 0.234, 0.0}, {}, 0.0, 0.0, 0.0, 0, {}},      // het sleepoog uit het model
	{"avontuur", {11.50, 1.93, 0.0}, {-12.60, 1.25, 0.0}, -11.80, 2.7e5, 5000.0, 8, {-10.20, 1.344, 1.45}},
};
}

void VletSpel::Binnen::Motorplek::sleepmaten(const Variant& maat) {
	for (const Maat& m : MATEN) {
		if (sleutel != m.sleutel) continue;
		oog_voor = m.oog;
		hanepoot = m.hanepoot;
		sleep.beting = m.beting;
		sleep.hek_x = m.hek_x;
		sleep.ea = m.ea;
		sleep.slip = m.slip;
		sleep.hoogstens = m.hoogstens;
	}
	if (maat.has("sleep")) sleep.lees(maat["sleep"]);
}

/// Een sleeplijn in stukjes, in de assen van de boot waar hij aan vastzit. lang en kracht: van de lijn zelf, of 0 als we die niet weten.
/// Slap hangt hij door, en dan drijft hij op het water.
void VletSpel::Binnen::span_lijn(std::vector<Houding>& uit, const Stand3& boot, const Vector3& oog, const Vector3& haakpunt, double lang, double kracht) {
	const Basis terug = boot.basis.inverse();
	const Vector3 a = boot * oog;
	const double d = a.distance_to(haakpunt), zak = minf(ZAK, maxf(std::sqrt(maxf(0.0, 0.375 * d * (lang - d))), GEWICHT * d * d / (8.0 * maxf(kracht, 60.0))));
	Vector3 vorige = oog;
	for (int i = 1; i <= STUKJES; i++) {
		const double t = static_cast<double>(i) / STUKJES;
		Vector3 p = a.lerp(haakpunt, t) - Vector3(0.0, 4.0 * zak * t * (1.0 - t), 0.0);
		p.y = maxf(p.y, plas.water_y(env, p.x, p.z, env.sim_time) + STRAAL);
		const Vector3 q = terug * (p - boot.plek);
		maak_lijn(uit, vorige, q, STRAAL);
		vorige = q;
	}
}

/// Altijd evenveel stukjes, want het beeld ligt tussen twee stappen in.
void VletSpel::Binnen::maak_sleeplijn(std::vector<Houding>& uit) {
	const int nr = sleper >= 0 ? motorboten[sleper].sleep.plek(Slepen::EIGEN) : -1;
	if (nr < 0) {
		for (int i = 0; i < STUKJES; i++) maak_lijn(uit, Vector3(), Vector3(), STRAAL);
		return;
	}
	const Motorplek& m = motorboten[sleper];
	const boten::Sleep::Link& l = m.sleep.links[static_cast<size_t>(nr)];
	const Stand3 ik{vlet.get_boat_basis(), vlet.pos};
	span_lijn(uit, ik, boeg, slepen->haakpunt(sleper, static_cast<size_t>(nr), 1.0), l.lang, l.f);
}

void VletSpel::Binnen::Slepen::teken(int motor, const Stand3& st, double t, std::vector<Houding>& uit) const {
	const Motorplek& m = b.motorboten[static_cast<size_t>(motor)];
	const Basis terug = st.basis.inverse();
	for (size_t i = 0; i < m.sleep.links.size(); i++) {
		const boten::Sleep::Link& l = m.sleep.links[i];
		boten::Sleepling s;
		Vector3 v;
		if (!haal(l.id, s, v)) return;
		const Vector3 oog = stand_op(l.id, t) * s.boeg, van = i == 0 ? st * m.sleep.beting : haakpunt(motor, i, t);
		const Vector3 hier = terug * (van - st.plek);
		if (i == 0 && m.hanepoot.z > 0.0) for (const double kant : {-1.0, 1.0}) maak_lijn(uit, Vector3(m.hanepoot.x, m.hanepoot.y, m.hanepoot.z * kant), hier, STRAAL);
		if (const Motorplek* w = l.id >= MOTOR && l.id < VRIJ ? &b.motorboten[static_cast<size_t>(l.id - MOTOR)] : nullptr; w && w->hanepoot.z > 0.0 && aan_achter(l.id)) {
			for (const double kant : {-1.0, 1.0}) maak_lijn(uit, terug * (stand_op(l.id, t) * Vector3(w->hanepoot.x, w->hanepoot.y, w->hanepoot.z * kant) - st.plek), terug * (oog - st.plek), STRAAL);
		}
		if (l.id != EIGEN) b.span_lijn(uit, st, hier, oog, l.lang, l.f);      // die van jouw boot hoort bij die boot
	}
}

void VletSpel::Binnen::meters_sleep() {
	meters.sleper = meters.sleep_wie = meters.haak_wie = meters.dek_sleep = meters.gesleept = meters.hang_wie = "";
	meters.sleep_n = 0.0;
	meters.kan_haken = false;
	meters.hulp = slepen->hulp_tip();
	meters.hulp_er = slepen->hulp.doet == Slepen::Hulp::KOMT || slepen->hulp.doet == Slepen::Hulp::SLEEPT;
	const Motorplek* dek = te_voet ? schip() : nullptr;
	const int op = dek && dek->dek->aan_boord ? static_cast<int>(dek - motorboten.data()) : aan_stuur;
	if (op >= 0) {
		const Motorplek& m = motorboten[op];
		const int voor = slepen->achter_wie(Slepen::MOTOR + op);
		const bool leeg = m.sleep.links.empty();
		const Slepen::Keus hier = leeg && voor < 0 ? slepen->kies(op, false) : Slepen::Keus(), nog = slepen->kies(op, true);
		if (voor >= 0) meters.gesleept = motorboten[voor].naam;
		meters.sleep_wie = slepen->sleept(op);
		if (nog.id >= 0) (nog.motor == op ? meters.haak_wie : meters.hang_wie) = nog.motor == op ? slepen->kant(nog.id) : motorboten[nog.motor].naam;
		if (!m.sleep.links.empty()) meters.sleper = m.naam, meters.sleep_n = m.sleep.links[0].f;      // ook te voet aan dek
		if (aan_stuur >= 0) {
			meters.kan_haken = hier.id >= 0 && !m.boot->vast;
			if (const boten::Wachtschip* w = m.boot->wachtschip(); w && (w->trossen.aantal_vast() > 0 || ligging(m).kant != 0.0)) meters.kan_haken = false;      // langs de kant gaan de landvasten voor
		} else meters.dek_sleep = !leeg ? "Sleep losgooien" : voor >= 0 ? "Lijn losgooien" : hier.id < 0 ? "" : hier.motor == op ? "Sleep vastmaken" : "Achter de " + motorboten[hier.motor].naam + " hangen";
	} else if (sleper >= 0) {
		const Motorplek& m = motorboten[sleper];
		meters.sleper = m.naam;
		meters.sleep_n = m.sleep.links[static_cast<size_t>(m.sleep.plek(Slepen::EIGEN))].f;
	} else if (!te_voet && vast == 0 && slepen->hulp.doet != Slepen::Hulp::KOMT) {
		const int bij = slepen->zoek_sleper(Slepen::EIGEN, false);
		meters.kan_haken = bij >= 0;
		if (bij >= 0) meters.haak_wie = motorboten[bij].naam;
	}
}

}  // namespace vletspel
