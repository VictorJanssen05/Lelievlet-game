// Slepen met je zeilboot: elke motorboot, een boot van de steiger en een vlet die rondvaart achter je aan, met hun echte gewicht.
//   test_slepen_zeil <map van het spel>
#include "test_slepen.h"

namespace {
/// Zeil een tijd met halve wind en geef de vaart aan het eind.
double zeil(Proef& p, double t, double koers, double schoot = 0.4) {
	for (int i = 0; i < static_cast<int>(t * 60.0); i++) {
		const Houding h = p.s.boot();
		const double fout = std::remainder(koers / GRADEN - std::atan2(h.x.x, -h.x.z), 6.283185307179586);
		p.in.roer = std::fabs(fout) < 0.03 ? 0.0 : fout > 0.0 ? 1.0 : -1.0;
		const auto trim = [&](double nu) { return std::fabs(nu - schoot) < 0.03 ? 0.0 : nu < schoot ? 1.0 : -1.0; };
		p.in.grootschoot = trim(p.s.meters().grootschoot);
		p.in.fokkenschoot = trim(p.s.meters().fokkenschoot);
		p.stap();
	}
	p.in.roer = p.in.grootschoot = p.in.fokkenschoot = 0.0;
	return p.s.meters().vaart_ms;
}
/// Een punt x meter voor (min: achter) je boot, en opzij naar stuurboord.
Punt bij(const Houding& h, double x) { return {h.plek.x + h.x.x * x, 0.0, h.plek.z + h.x.z * x}; }

void motorboten(const std::string& map) {
	constexpr double BOEG[] = {1.6, 2.3, 3.9, 11.5};
	double vaart[5] = {};
	for (int k = 0; k < 5; k++) {      // 4: zonder iets erachter
		Proef p(map);
		VletSpel& s = p.s;
		s.zet_windkracht(4.0);
		const double koers = s.meters().wind_uit - 100.0;
		s.zet_start(0.0, 0.0, koers);
		zeil(p, 25.0, koers + 55.0, 1.0);      // de schoten los, tot hij bijna stilligt
		const Houding h = s.boot();
		const Punt q = bij(s.boot(), k < 4 ? -(2.7 + BOEG[k] + 3.0) : 0.0);
		if (k < 4) {
			s.leg_motorboot(k, q.x, q.z, std::atan2(h.x.x, -h.x.z) * GRADEN);
			p.stap(2);
			if (k == AVONTUUR) p.knop(&Invoer::vastmaken);
			s.stap_over(-1);
			p.stap(2);
			const std::string wat = std::string("je zeilboot sleept de ") + NAAM[k];
			kijk(s.meters().kan_mee && s.meters().mee_wie.find(NAAM[k]) != std::string::npos, wat + ": hij biedt hem aan, " + s.meters().mee_wie);
			p.knop(&Invoer::vastmaken);
			kijk(s.meters().sleep_wie.find(NAAM[k]) != std::string::npos, wat + ": " + s.meters().bericht);
		}
		const Punt was = s.boot().plek;
		vaart[k] = zeil(p, 60.0, koers);
		if (k == 4) break;
		const MotorBeeld& m = s.motorboten()[static_cast<size_t>(k)];
		int stukjes = 0;
		for (const Houding& t : m.touwen) stukjes += t.zichtbaar ? 1 : 0;
		const std::string wat = std::string("de ") + NAAM[k] + " komt mee";
		kijk(ver(s.boot().plek, was) > 3.0 && ver(s.boot().plek, m.boot.plek) < 2.7 + BOEG[k] + 10.0 && stukjes >= 10, wat + " (m gevaren, m ertussen)", ver(s.boot().plek, was), ver(s.boot().plek, m.boot.plek));
		p.knop(&Invoer::vastmaken);
		kijk(s.meters().sleep_wie.empty(), wat + ": weer los, " + s.meters().bericht);
	}
	std::printf("m/s na een minuut: RIB %.2f, Baldur %.2f, Thor %.2f, Avontuur %.2f, alleen %.2f\n", vaart[0], vaart[1], vaart[2], vaart[3], vaart[4]);
	kijk(vaart[AVONTUUR] < vaart[THOR] && vaart[THOR] < vaart[RIB] && vaart[RIB] < vaart[4], "hoe zwaarder de sleep, hoe langzamer (m/s met de Avontuur, en alleen)", vaart[AVONTUUR], vaart[4]);
}

/// Een sleep van twee, een kring kan niet, en losgooien uit het keuzewiel.
void trein(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.zet_start(-60.0, 0.0, 90.0);
	p.tijd(0.2);
	const Punt a = bij(s.boot(), -8.0), b = bij(s.boot(), -15.0);
	s.leg_motorboot(BALDUR, b.x, b.z, 90.0);
	s.leg_motorboot(RIB, a.x, a.z, 90.0);
	s.stap_over(-1);
	p.stap(2);
	const auto wiel = [&](int wat) { p.druk([&](Invoer& i) { i.sleep = wat; }); };
	wiel(1);
	wiel(1);
	kijk(s.meters().sleep_wie == "de RIB en de Baldur", "twee achter elkaar: " + s.meters().sleep_wie);
	zeil(p, 30.0, 90.0);
	kijk(s.meters().sleep_wie == "de RIB en de Baldur", "na een halve minuut nog steeds");
	s.stap_over(RIB);
	p.stap(2);
	kijk(s.meters().gesleept == "zeilboot" && s.meters().hang_wie.empty() && s.meters().haak_wie != "je eigen boot", "in de RIB: je hangt achter de " + s.meters().gesleept);
	s.stap_over(-1);
	p.stap(2);
	wiel(2);
	kijk(s.meters().sleep_wie == "de RIB", s.meters().bericht);
	wiel(2);
	kijk(s.meters().sleep_wie.empty(), s.meters().bericht);
	wiel(1);
	s.zet_start(0.0, 0.0, 90.0);
	p.tijd(0.2);
	kijk(s.meters().sleep_wie.empty(), "opnieuw beginnen maakt alles los");
}

/// Een vlet die rondvaart strijkt de zeilen; vanzelf biedt het spel hem niet aan.
void rondvaarder(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.laat_rondvaren(true);
	s.zet_start(0.0, 0.0, 90.0);
	p.stap(2);
	const auto zet_ervoor = [&](double af) {
		const Houding a = s.anderen()[0].boot;
		const Punt q = bij(a, af);
		s.zet_start(q.x, q.z, std::atan2(a.x.x, -a.x.z) * GRADEN);
		p.stap(2);
		std::printf("af %.1f\n", ver(s.anderen()[0].boot.plek, s.boot().plek));
	};
	const auto wiel = [&] { p.druk([&](Invoer& i) { i.sleep = 1; }); };
	zet_ervoor(16.0);
	kijk(!s.meters().kan_mee && !s.meters().mee_wie.empty(), "alleen in het keuzewiel: " + s.meters().mee_wie);
	wiel();
	p.tijd(12.0);
	zet_ervoor(8.5);
	wiel();
	kijk(!s.meters().sleep_wie.empty(), s.meters().bericht);
	const Punt was = s.anderen()[0].boot.plek;
	const Houding h = s.boot();
	zeil(p, 40.0, std::atan2(h.x.x, -h.x.z) * GRADEN);
	int stukjes = 0;
	for (const Houding& t : s.anderen()[0].sleeplijn) stukjes += t.zichtbaar ? 1 : 0;
	kijk(!s.meters().sleep_wie.empty() && ver(s.anderen()[0].boot.plek, s.boot().plek) < 16.0 && stukjes >= 10, "hij hangt achter je (m gevaren, m ertussen)", ver(s.anderen()[0].boot.plek, was), ver(s.anderen()[0].boot.plek, s.boot().plek));
}
}  // namespace

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	motorboten(argv[1]);
	trein(argv[1]);
	rondvaarder(argv[1]);
	std::printf("%s\n", mis == 0 ? "ALLES GOED" : "MIS");
	return mis == 0 ? 0 : 1;
}
