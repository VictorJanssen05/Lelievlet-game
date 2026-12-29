// Jezelf met een motorboot achter een andere hangen, elke achter elke.
//   test_slepen_zelf <map van het spel>
#include "test_slepen.h"

namespace {
/// Jezelf achter een andere motorboot hangen, overstappen en hem laten trekken; elke motorboot achter elke andere, en achter het schip aan de steiger.
void zelf(const std::string& map) {
	constexpr double BOEG[] = {1.6, 2.3, 3.9, 11.5}, BETING[] = {1.7, 1.2, 2.1, 12.6};
	for (int ik = 0; ik < 4; ik++) for (int voor = 0; voor < 4; voor++) {
		if (ik == voor) continue;
		Proef p(map);
		VletSpel& s = p.s;
		s.zet_start(0.0, 0.0, 90.0);
		s.leg_motorboot(voor, BOEG[ik] + BETING[voor] + 3.0, 60.0, 90.0);
		if (voor == AVONTUUR) p.knop(&Invoer::vastmaken);      // de landvasten los
		s.leg_motorboot(ik, 0.0, 60.0, 90.0);
		if (ik == AVONTUUR) p.knop(&Invoer::vastmaken);
		p.tijd(0.2);
		const std::string wat = std::string(NAAM[ik]) + " achter de " + NAAM[voor];
		const bool bied = s.meters().hang_wie == NAAM[voor] && s.meters().kan_haken;
		p.knop(&Invoer::vastmaken);
		kijk(bied && s.meters().gesleept == NAAM[voor] && s.meters().sleep_wie.empty(), wat + ": " + s.meters().bericht);
		const auto plek = [&](int k) { return s.motorboten()[static_cast<size_t>(k)].boot.plek; };
		const Punt was = plek(ik);
		s.stap_over(voor);
		p.stap(3);
		if (voor == AVONTUUR && s.meters().motor_vast) p.knop(&Invoer::vastmaken);      // een schip zonder stuurman ligt vast
		p.tijd(0.5);
		p.sleep(30.0);
		kijk(!s.meters().sleep_wie.empty() && ver(plek(ik), was) > 4.0 && ver(plek(ik), plek(voor)) < BOEG[ik] + BETING[voor] + 13.0, wat + ": overgestapt, en hij komt mee (m gevaren, m ertussen)", ver(plek(ik), was), ver(plek(ik), plek(voor)));
		s.stap_over(ik);
		p.tijd(0.5);
		const bool nog = s.meters().gesleept == NAAM[voor];
		p.knop(&Invoer::vastmaken);
		kijk(nog && s.meters().gesleept.empty(), wat + ": weer los, " + s.meters().bericht);
	}
	Proef p(map);
	VletSpel& s = p.s;
	s.zet_start(0.0, 0.0, 90.0);
	const Houding a = s.motorboten()[AVONTUUR].boot;
	s.leg_motorboot(BALDUR, 0.0, 60.0, 90.0);
	s.leg_motorboot(RIB, a.plek.x - a.x.x * 17.0, a.plek.z - a.x.z * 17.0, std::atan2(a.x.x, -a.x.z) * GRADEN);
	p.tijd(0.2);
	p.knop(&Invoer::slepen);
	kijk(s.meters().gesleept == "Avontuur", "de RIB achter het schip aan zijn eigen steiger: " + s.meters().bericht);
}
}  // namespace

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	zelf(argv[1]);
	std::printf("%s\n", mis == 0 ? "ALLES GOED" : "MIS");
	return mis == 0 ? 0 : 1;
}
