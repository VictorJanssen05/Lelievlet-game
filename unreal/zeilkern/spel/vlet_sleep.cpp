// Je vlet of schouw achter een motorboot: aanhaken, losgooien, en de sleeplijn in beeld (scripts/gameplay/thor_mode.gd, baldur_mode.gd
// en sleep_beeld.gd). De krachten staan in boten/sleep.cpp.
#include "vlet_binnen.h"

namespace vletspel {

namespace {
constexpr int EIGEN = 0;                             // nummer van de eigen boot in de sleep
constexpr double STRAAL = 0.010, GEWICHT = 1.8;      // m, en N per meter lijn
constexpr int STUKJES = 10;
constexpr double ZAK = 2.5;                          // m die een slappe lijn hooguit doorhangt
}

/// Kan de boot die je vaart hem nu aanhaken? Te hard varen telt hier niet mee.
bool VletSpel::Binnen::kan_haken() {
	if (aan_stuur < 0 || sleper >= 0) return false;
	const Motorplek& m = motorboten[aan_stuur];
	return m.sleept && !m.boot->vast && boten::Sleep::kan(m.boot->houding() * m.sleep.beting + m.boot->plek(), vlet.get_boat_basis() * boeg + vlet.pos, Vector3());
}

void VletSpel::Binnen::sleep_los() {
	if (sleper < 0) return;
	motorboten[sleper].sleep.los(EIGEN);
	motorboten[sleper].boot->sleeplijn = Variant::lijst({});
	motorboten[sleper].boot->sleept = false;
	sleper = -1;
	vlet.trek = Variant::lijst({});
	invoer["free_helm"] = false;
}

void VletSpel::Binnen::wissel_sleep() {
	if (sleper >= 0) {
		sleep_los();
		meters.bericht = "Sleep losgegooid";
		return;
	}
	Motorplek& m = motorboten[aan_stuur];
	if (!m.sleept) meters.bericht = "Met de " + m.naam + " kun je niet slepen";
	else if (m.boot->vast) meters.bericht = "Vaar eerst weg";
	else if (!kan_haken()) meters.bericht = "Je boot ligt te ver weg. Vaar er vlak voor";
	else {
		const Vector3 haakpunt = m.boot->houding() * m.sleep.beting + m.boot->plek(), oog = vlet.get_boat_basis() * boeg + vlet.pos;
		Vector3 v = m.boot->snelheid() - vlet.get_world_velocity();
		v.y = 0.0;
		if (!boten::Sleep::kan(haakpunt, oog, v)) {
			meters.bericht = "Vaar eerst langzamer";
			return;
		}
		sleper = aan_stuur;
		m.sleep.haak(EIGEN, haakpunt.distance_to(oog));
		vast = 0;
		landvasten.clear();
		invoer["main_hoist"] = invoer["jib_hoist"] = 0.0;
		meters.bericht = "Je boot hangt aan de lijn. Geef rustig gas";
	}
}

/// Voor elke rekenstap, na de landvasten: wat de sleeplijn aan allebei de boten trekt.
void VletSpel::Binnen::trek_sleep() {
	if (sleper < 0) return;
	Motorplek& m = motorboten[sleper];
	if (vast != 0) return sleep_los();                 // hij is aan de kant vastgemaakt
	std::vector<boten::Sleep::Kracht> k;
	const Vector3 f = m.sleep.stap(m.boot->houding(), m.boot->plek(), {{vlet.get_boat_basis(), vlet.pos, boeg, hek_oog}}, k, STAP);
	if (k.empty()) return sleep_los();
	vlet.trek = Variant::lijst({Variant::lijst({boeg, k[0].boeg})});
	invoer["free_helm"] = aan_stuur >= 0 || te_voet;      // niemand aan het roer: hij kan gaan slingeren
	m.boot->sleept = !m.boot->vast;
	m.boot->sleeplijn = m.boot->vast ? Variant::lijst({}) : Variant::lijst({Variant::lijst({m.sleep.beting, f})});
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
	if (sleper < 0 || motorboten[sleper].sleep.links.empty()) {
		for (int i = 0; i < STUKJES; i++) maak_lijn(uit, Vector3(), Vector3(), STRAAL);
		return;
	}
	const Motorplek& m = motorboten[sleper];
	const boten::Sleep::Link& l = m.sleep.links[0];
	span_lijn(uit, {vlet.get_boat_basis(), vlet.pos}, boeg, m.boot->houding() * m.sleep.beting + m.boot->plek(), l.lang, l.f);
}

void VletSpel::Binnen::meters_sleep() {
	meters.kan_haken = kan_haken();
	meters.sleper = sleper >= 0 ? motorboten[sleper].naam : "";
	meters.sleep_n = sleper >= 0 && !motorboten[sleper].sleep.links.empty() ? motorboten[sleper].sleep.links[0].f : 0.0;
}

}  // namespace vletspel
