// De RIB voelt snel: vol gas geeft een breder beeld, een tijd van 0 naar 40, en een waarschuwing als het misgaat.
#include <cmath>
#include <cstdio>

#include "meterbeeld.h"

using namespace vletspel;

int test_ribgevoel(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s RIB, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	const double wind = s.meters().windkracht;
	s.zet_windkracht(2.0);
	s.zet_start(0.0, 0.0, 90.0);
	Invoer in;
	in.roep_motorboot = true;
	s.verder(1.0 / 60.0, in);
	in.roep_motorboot = false;
	for (int i = 0; i < 90; i++) s.verder(1.0 / 60.0, in);
	meld(s.meters().motor_soort == "rib" && s.meters().kijk_breder < 0.5 && s.meters().sprint_s == 0.0, "stil: gewoon beeld", s.meters().kijk_breder, s.meters().sprint_s);
	in.gas = 1.0;
	double tijd = 0.0, schud = 0.0, breed = 0.0, vaart = 0.0, sprong = 0.0, was = s.meters().kijk_breder;
	std::string klaar;
	int gewaarschuwd = 0;
	for (int i = 0; i < 60 * 14; i++) {
		s.verder(1.0 / 60.0, in);
		const Meters& m = s.meters();
		if (m.sprint_beste > 0.0 && tijd == 0.0) {
			tijd = m.sprint_s;
			klaar = sprint_tekst(m);
		}
		schud = std::fmax(schud, std::hypot(m.schud_opzij, m.schud_omhoog));
		breed = std::fmax(breed, m.kijk_breder);
		sprong = std::fmax(sprong, std::fabs(m.kijk_breder - was));
		was = m.kijk_breder;
		vaart = std::fmax(vaart, m.vaart_ms * 3.6);
		gewaarschuwd += m.rib_let_op != RibLetOp::NIETS;
	}
	std::printf("       %s, hoogste vaart %.0f km per uur\n", klaar.c_str(), vaart);
	meld(tijd > 1.0 && tijd < 15.0 && !klaar.empty(), "van 0 naar 40 (s)", tijd, vaart);
	meld(breed > 6.0 && breed < 22.0 && sprong < 1.2, "het beeld wordt vloeiend breder (graden, meeste per beeld)", breed, sprong);
	meld(schud > 0.001 && schud < 0.2, "het beeld trilt een beetje (m)", schud, 0.0);
	meld(gewaarschuwd < 120, "gewoon vol gas: hooguit even een waarschuwing (s)", gewaarschuwd / 60.0, 0.0);
	// de motor uitgetrimd en vol gas: dan gaat het mis
	in.motortrim_naar = 1.0;
	int fout[6] = {}, wissels = 0;
	RibLetOp toen = RibLetOp::NIETS;
	for (int i = 0; i < 60 * 14; i++) {
		in.roer = std::sin(i * 0.02);
		s.verder(1.0 / 60.0, in);
		fout[static_cast<int>(s.meters().rib_let_op)]++;
		wissels += s.meters().rib_let_op != toen;
		toen = s.meters().rib_let_op;
	}
	std::printf("       niets %d, gaat om %d, lucht %d, wiebelt %d, stampt %d, te steil %d, wissels %d\n", fout[0], fout[1], fout[2], fout[3], fout[4], fout[5], wissels);
	meld(fout[0] < 60 * 14 && wissels < 30, "waarschuwingen, en ze flikkeren niet", 60.0 * 14 - fout[0], wissels);
	s.zet_start(0.0, 0.0, 90.0);
	Invoer niets;
	s.verder(1.0 / 60.0, niets);
	meld(s.meters().kijk_breder == 0.0 && s.meters().rib_let_op == RibLetOp::NIETS, "uitgestapt: weer gewoon", s.meters().kijk_breder, 0.0);
	s.zet_windkracht(wind);
	return mis;
}
