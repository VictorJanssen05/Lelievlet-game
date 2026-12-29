// Op de Thor: van de steiger aan boord, door de deur naar het stuur, wegvaren, uitdrijven en ondertussen naar buiten lopen.
#include <cmath>
#include <cstdio>

#include "vlet_spel.h"

using namespace vletspel;

int test_dek(VletSpel& s) {
	constexpr int THOR = 2;
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s Thor, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	const auto lok = [&] {      // waar hij staat, in de assen van het schip
		const Houding& h = s.motorboten()[THOR].boot;
		const Punt p = s.loper();
		const double x = p.x - h.plek.x, y = p.y - h.plek.y, z = p.z - h.plek.z;
		return Punt{x * h.x.x + y * h.x.y + z * h.x.z, x * h.y.x + y * h.y.y + z * h.y.z, x * h.z.x + y * h.z.y + z * h.z.z};
	};
	const auto loop = [&](double x, double z, double tijd) {
		for (int i = 0; i < static_cast<int>(tijd * 60.0); i++) {
			const Punt l = lok();
			if (std::hypot(x - l.x, z - l.z) < 0.12) return true;
			const Houding& h = s.motorboten()[THOR].boot;
			const double dx = (x - l.x) * h.x.x + (z - l.z) * h.z.x, dz = (x - l.x) * h.x.z + (z - l.z) * h.z.z;
			Invoer in;
			in.lopen.vooruit = 0.6;
			in.lopen.kijk = std::atan2(dz, -dx);
			s.verder(1.0 / 60.0, in);
		}
		return false;
	};
	Invoer niets, wissel, gas;
	wissel.in_uit = true;
	gas.gas = 1.0;
	s.neem_motorboot(THOR);
	s.verder(1.0 / 60.0, niets);
	const Punt box = s.motorboten()[THOR].boot.plek;
	s.verder(1.0 / 60.0, wissel);
	Punt l = lok();
	meld(s.te_voet() && s.meters().op_dek && s.meters().in_kajuit && s.meters().bij_wiel, "stuur losgelaten: in de kajuit (langs, hoogte)", l.x, l.y);
	meld(!loop(0.25, -1.9, 2.0) && s.meters().in_kajuit, "niet door de zijwand", lok().x, lok().z);
	const bool uit = loop(0.25, -0.68, 5.0) && loop(-0.75, -0.68, 6.0);
	meld(uit && !s.meters().in_kajuit && s.meters().op_dek, "door de deur naar de kuip (langs, hoogte)", lok().x, lok().y);
	loop(-0.75, 0.6, 5.0);
	meld(!loop(0.2, 0.75, 2.0) && !s.meters().in_kajuit, "niet door de achterwand naast de deur", lok().x, lok().z);
	loop(-0.75, -0.68, 5.0);
	const bool wal = loop(-3.0, -0.68, 8.0) && loop(-4.7, -0.68, 8.0);
	meld(wal && !s.meters().op_dek && !s.meters().zwemt, "over het zwemplateau de steiger op (langs, hoogte)", lok().x, s.loper().y);
	const bool terug = loop(-3.0, -0.68, 8.0) && loop(-0.75, -0.68, 8.0) && loop(0.25, -0.68, 5.0) && loop(0.27, -0.45, 5.0);
	meld(terug && s.meters().bij_wiel && s.meters().kan_motorboot == "Thor", "en weer naar het stuur (langs, dwars)", lok().x, lok().z);
	s.verder(1.0 / 60.0, wissel);
	meld(s.aan_stuur() == THOR, "stuur gepakt", 0.0, 0.0);
	s.zet_start(-283.0, -351.0, 73.0);      // op de plas, daar is ruimte
	s.neem_sleper(THOR);
	for (int i = 0; i < 60 * 12; i++) s.verder(1.0 / 60.0, gas);
	const Punt los = s.motorboten()[THOR].boot.plek;
	const double v = s.meters().vaart_ms;
	s.verder(1.0 / 60.0, wissel);
	const bool buiten = loop(0.25, -0.68, 5.0) && loop(-0.75, -0.68, 6.0);
	const Punt nu = s.motorboten()[THOR].boot.plek;
	const double weg = std::hypot(nu.x - los.x, nu.z - los.z);
	meld(buiten && s.meters().op_dek && v > 1.5 && weg > 2.0, "op het dek terwijl hij doorvaart (m per s, m gevaren)", v, weg);
	for (int i = 0; i < 60 * 8; i++) s.verder(1.0 / 60.0, niets);
	const Punt verder = s.motorboten()[THOR].boot.plek;
	for (int i = 0; i < 60; i++) s.verder(1.0 / 60.0, niets);
	const double na = std::hypot(s.motorboten()[THOR].boot.plek.x - verder.x, s.motorboten()[THOR].boot.plek.z - verder.z);
	meld(na > 0.7 * v, "hij blijft varen zoals de hendel stond (m per s ervoor en erna)", v, na);
	double glij = 0.0;
	l = lok();
	for (int i = 0; i < 120; i++) s.verder(1.0 / 60.0, niets);
	glij = std::hypot(lok().x - l.x, lok().z - l.z);
	meld(glij < 0.25 && s.meters().op_dek, "hij beweegt mee met het schip (m verschoven op het dek, hoogte)", glij, lok().y);
	loop(-3.0, -0.68, 8.0);
	loop(-6.0, -0.68, 4.0);
	for (int i = 0; i < 60; i++) s.verder(1.0 / 60.0, niets);
	meld(!s.meters().op_dek && s.meters().zwemt && s.motorboten()[THOR].boot.plek.x != box.x, "overboord: je zwemt", lok().z, s.loper().y);
	return mis;
}
