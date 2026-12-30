// Het anker grijpt echt, en het hoort bij het schip: vol gas helpt niet, en overstappen in een andere boot verandert er niets aan, ook niet met een sleep.
//   test_anker_vast <map van het spel> [gas|over|sleep]
#include <algorithm>

#include "test_slepen.h"

namespace {
const MotorBeeld& schip(const VletSpel& s) { return s.motorboten()[AVONTUUR]; }

void leg(Proef& p) {
	p.s.zet_start(0.0, 0.0, 90.0);
	p.s.leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	p.tijd(0.2);
	if (p.s.meters().motor_vast) p.knop(&Invoer::vastmaken);
}
void anker(Proef& p) { p.druk([](Invoer& i) { i.anker = 1; }); }

/// Laten vallen op volle vaart, en daarna twee minuten vol gas vooruit en achteruit.
void gas(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	leg(p);
	p.in.gas = 1.0;
	p.tijd(45.0);
	const double hard = s.meters().vaart_ms;
	anker(p);
	const Punt val = schip(s).boot.plek;
	p.tijd(2.5);
	kijk(s.meters().ketting < 6.0, "na 2,5 s is het anker beneden (m ketting, m/s)", s.meters().ketting, hard);
	double stil = 9.0, klap = 0.0, was = s.meters().vaart_ms;
	for (int i = 0; i < 25 * 60; i++) {
		p.stap();
		const double v = s.meters().vaart_ms;
		klap = std::fmax(klap, std::fabs(v - was) * 60.0);
		was = v;
		stil = std::fmin(stil, std::fabs(v));
	}
	kijk(hard > 2.3 && stil < 0.4 && klap < 1.0, "op volle vaart: het anker houdt hem tegen, zonder klap (laagste m/s, m/s2)", stil, klap);
	double ver_weg = 0.0;
	for (const double g : {1.0, -1.0}) {
		p.in.gas = g;
		for (int i = 0; i < 120; i++) p.tijd(1.0), ver_weg = std::fmax(ver_weg, ver(val, schip(s).boot.plek));
	}
	kijk(ver_weg < 65.0 && s.meters().anker == 2 && !s.meters().krabt, "vier minuten vol gas: hij komt niet weg (hooguit m van waar het viel, m ketting)", ver_weg, s.meters().ketting);
}

/// Naar de RIB, de Baldur en je zeilboot en weer terug; het anker blijft liggen en is te zien.
void over(const std::string& map, bool sleep) {
	Proef p(map);
	VletSpel& s = p.s;
	if (sleep) {
		s.zet_start(0.0, 0.0, 90.0);
		s.leg_motorboot(THOR, -20.0, 60.0, 90.0);
	}
	leg(p);
	if (sleep) {
		p.druk([](Invoer& i) { i.sleep = 1; });
		kijk(s.meters().sleep_wie == "de Thor", "met een sleep: " + s.meters().sleep_wie);
	}
	anker(p);
	p.tijd(60.0);
	const Punt daar = schip(s).boot.plek;
	const auto heel = [&](const std::string& wat) {
		kijk(s.motorboten()[AVONTUUR].zichtbaar && schip(s).ketting.size() > 25 && ver(daar, schip(s).boot.plek) < 32.0, wat + ": het schip ligt voor anker (schakels, m)", static_cast<double>(schip(s).ketting.size()), ver(daar, schip(s).boot.plek));
	};
	heel("aan het stuur");
	p.druk([](Invoer& i) { i.roep_motorboot = true; });
	p.tijd(1.0);
	kijk(s.aan_stuur() < 0, "de knop voor de RIB: eerst terug in je zeilboot");
	p.druk([](Invoer& i) { i.roep_motorboot = true; });
	p.in.gas = 1.0;
	p.tijd(20.0);
	kijk(s.meters().motor_soort == "rib", "je vaart de " + s.meters().motor_soort);
	heel("in de RIB");
	s.neem_motorboot(BALDUR);
	p.tijd(20.0);
	p.in.gas = 0.0;
	heel("in de Baldur");
	s.neem_motorboot(AVONTUUR);
	p.tijd(2.0);
	kijk(s.aan_stuur() == AVONTUUR && s.meters().anker == 2 && s.meters().ketting >= 12.0 && (!sleep || s.meters().sleep_wie == "de Thor"), "terug aan boord: nog voor anker (m ketting)" + (sleep ? ", met " + s.meters().sleep_wie : std::string()), s.meters().ketting);
	heel("terug");
	// met de motor in zijn werk van boord: ook dan houdt het
	p.in.gas = 1.0;
	p.tijd(4.0);
	p.in.gas = 0.0;
	s.stap_over(BALDUR);
	p.tijd(60.0);
	heel("overgestapt met de motor aan");
	s.stap_over(AVONTUUR);
	p.tijd(1.0);
	anker(p);
	p.tijd(200.0);
	kijk(s.meters().anker == 0, "het anker komt weer op");
}
}  // namespace

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IONBF, 0);
	if (argc < 2) return 1;
	const std::string deel = argc > 2 ? argv[2] : "";
	if (deel.empty() || deel == "gas") gas(argv[1]);
	if (deel.empty() || deel == "over") over(argv[1], false);
	if (deel.empty() || deel == "sleep") over(argv[1], true);
	std::printf("anker vast: %d fout\n", mis);
	return mis != 0;
}
