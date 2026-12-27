// Zelfde getallen als scripts/gameplay/rib_feel.gd.
#include "rib_gevoel.h"

#include <cmath>
#include <cstdio>

#include "meterbeeld.h"
#include "pad_namen.h"
#include "toetsen.h"

namespace vletspel {

using namespace zeil;

static constexpr double BLIJFT = 1.2;           // s, zo lang staat een waarschuwing er minstens
static constexpr double SPRINT = 40.0;          // km per uur
static constexpr double SPRINT_MAX = 15.0, SPRINT_TOON = 4.0;      // s

RibLetOp RibGevoel::zoek(const RibPhysics& rib) {
	const double schuin = rad_to_deg(std::asin(clampf(rib.basis.kolom(2).y, -1.0, 1.0)));
	if (absf(schuin) > 28.0 && !rib.airborne) return RibLetOp::GAAT_OM;
	if (rib.vent > 0.3) return RibLetOp::LUCHT;
	if (rib.chine_walk > 0.35 && absf(schuin) > 7.0) return RibLetOp::WIEBELT;
	if (rib.porpoise > 0.4 && absf(rib.omega.dot(rib.basis.kolom(2))) > 0.5) return RibLetOp::STAMPT;
	if (rib.wheelie > deg_to_rad(50.0)) return RibLetOp::TE_STEIL;
	return RibLetOp::NIETS;
}

void RibGevoel::klok(double kmh, double gas, double dt) {
	toon_sprint = maxf(0.0, toon_sprint - dt);
	if (kmh < 2.0 && gas < 0.05) sprint = 0.0;      // klaar voor een start
	else if (sprint >= 0.0) {
		if (gas > 0.05) sprint += dt;
		if (kmh >= SPRINT) {
			laatste = sprint;
			beste = beste < 0.0 ? laatste : minf(beste, laatste);
			toon_sprint = SPRINT_TOON;
			sprint = -1.0;
		} else if (sprint > SPRINT_MAX || gas < -0.05) sprint = -1.0;
	}
}

void RibGevoel::stap(const RibPhysics& rib, double gas, double dt) {
	if (dt <= 0.0) return;
	tijd += dt;
	const double u = rib.vel.dot(rib.basis.kolom(0));
	versnelling = lerpf(versnelling, (u - vorige_u) / dt, minf(1.0, dt * 6.0));
	vorige_u = u;
	if (vorige_vy < -1.0 && rib.vel.y - vorige_vy > 1.2 && !rib.airborne) klap = minf(1.0, klap + clampf(-vorige_vy * 0.18, 0.0, 0.8));      // neergekomen na een sprong
	vorige_vy = rib.vel.y;
	if (versnelling > 5.0) klap = maxf(klap, clampf((versnelling - 5.0) * 0.05, 0.0, 0.25));      // een ruk bij vol gas
	klap = move_toward(klap, 0.0, dt * 1.8);
	klok(rib.speed * 3.6, gas, dt);
	const double v = clampf((rib.speed - 3.0) / 12.0, 0.0, 1.0);
	breder = lerpf(breder, 16.0 * v * v * (3.0 - 2.0 * v) + clampf(versnelling * 0.6, 0.0, 5.0), minf(1.0, dt * 3.0));
	const double tril = rib.airborne ? 0.0 : 0.012 * v + 0.035 * rib.chine_walk + 0.03 * rib.porpoise + 0.02 * rib.vent, uit = tril + 0.12 * klap * klap;
	opzij = uit * (std::sin(tijd * 31.0) * 0.6 + std::sin(tijd * 17.3 + 1.1) * 0.4);
	omhoog = uit * (std::sin(tijd * 27.0 + 0.5) * 0.6 + std::sin(tijd * 13.1) * 0.4);
	let_op_t -= dt;
	const RibLetOp nu = zoek(rib);
	if (nu != RibLetOp::NIETS) {
		let_op = nu;
		let_op_t = BLIJFT;
	} else if (let_op_t <= 0.0) let_op = RibLetOp::NIETS;
}

void RibGevoel::stop() {
	const double b = beste;
	*this = RibGevoel();
	beste = b;
}

void RibGevoel::vul(Meters& m) const {
	m.kijk_breder = breder;
	m.schud_opzij = opzij;
	m.schud_omhoog = omhoog;
	m.rib_let_op = let_op;
	m.sprint_s = toon_sprint > 0.0 ? laatste : sprint > 0.05 ? sprint : 0.0;
	m.sprint_beste = toon_sprint > 0.0 ? beste : 0.0;
}

std::string rib_tekst(const Meters& m, const MeterVraag& v) {
	const std::string recht = ": " + (v.controller ? pad_tekst("LB") : toets_naam(MOTOR_IN));
	switch (m.rib_let_op) {
		case RibLetOp::GAAT_OM: return "Hij slaat bijna om! Gas eraf";
		case RibLetOp::LUCHT: return "De schroef hapt lucht. Even gas terug";
		case RibLetOp::WIEBELT: return "Hij wiebelt te hard. Motor rechtop" + recht;
		case RibLetOp::STAMPT: return "De boeg stampt. Motor rechtop" + recht;
		case RibLetOp::TE_STEIL: return "Te steil! Gas terug";
		case RibLetOp::NIETS: break;
	}
	return "";
}

std::string sprint_tekst(const Meters& m) {
	if (m.sprint_s <= 0.0) return "";
	char t[80];
	if (m.sprint_beste <= 0.0) std::snprintf(t, sizeof t, "0 naar 40 km per uur: %.1f s", m.sprint_s);
	else if (m.sprint_s <= m.sprint_beste) std::snprintf(t, sizeof t, "0 naar 40 km per uur in %.1f s. Jouw record!", m.sprint_s);
	else std::snprintf(t, sizeof t, "0 naar 40 km per uur in %.1f s. Record: %.1f s", m.sprint_s, m.sprint_beste);
	for (char* c = t; *c; c++) if (*c == '.' && c[1] >= '0' && c[1] <= '9') *c = ',';
	return t;
}

}  // namespace vletspel
