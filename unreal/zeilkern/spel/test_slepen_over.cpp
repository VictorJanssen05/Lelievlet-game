// Lijnen horen bij de boten: overstappen, uitstappen en het menu gooien niets los, een boot die vaart vaart door, en losgooien gaat nooit per ongeluk.
//   test_slepen_over <map van het spel> [motor|zeilboot|knop|trekkers|geven]
#include "test_slepen.h"

namespace {
Punt plek(const VletSpel& s, int k) { return s.motorboten()[static_cast<size_t>(k)].boot.plek; }
int touwen(const std::vector<Houding>& v) {
	int n = 0;
	for (const Houding& h : v) n += h.zichtbaar ? 1 : 0;
	return n;
}

/// De Avontuur met de Thor en de Baldur erachter, op een rij en al aan de lijn.
void rij(Proef& p) {
	VletSpel& s = p.s;
	s.leg_motorboot(BALDUR, -28.0, 60.0, 90.0);
	s.leg_motorboot(THOR, -20.0, 60.0, 90.0);
	s.leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	p.tijd(0.2);
	if (s.meters().motor_vast) p.knop(&Invoer::vastmaken);
	for (int k = 0; k < 2; k++) p.druk([](Invoer& i) { i.sleep = 1; });
	kijk(s.meters().sleep_wie == "de Thor en de Baldur", "de Avontuur sleept " + s.meters().sleep_wie);
}

/// Varend van boord, in een andere motorboot en weer terug: de eerste vaart door met alles erachter.
void motor(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.zet_start(0.0, 0.0, 90.0);
	s.leg_motorboot(RIB, 0.0, 100.0, 90.0);
	rij(p);
	p.sleep(20.0);
	p.in.gas = 0.0;
	const Punt a = plek(s, AVONTUUR), b = plek(s, BALDUR);
	s.stap_over(RIB);
	p.tijd(10.0);
	kijk(s.aan_stuur() == RIB && ver(plek(s, AVONTUUR), a) > 10.0 && ver(plek(s, BALDUR), b) > 10.0, "in de RIB: de Avontuur vaart door met zijn sleep (m, en de laatste)", ver(plek(s, AVONTUUR), a), ver(plek(s, BALDUR), b));
	kijk(touwen(s.motorboten()[AVONTUUR].touwen) >= 10 && touwen(s.motorboten()[THOR].touwen) >= 10, "beide lijnen zijn te zien");
	p.in.gas = 0.5;
	p.tijd(3.0);
	p.in.gas = 0.0;
	const Punt r = plek(s, RIB);
	s.stap_over(-1);
	p.tijd(5.0);
	kijk(ver(plek(s, RIB), r) > 5.0, "in je zeilboot: de RIB vaart ook door (m)", ver(plek(s, RIB), r));
	s.neem_motorboot(AVONTUUR);
	p.tijd(0.3);
	kijk(s.meters().sleep_wie == "de Thor en de Baldur" && ver(plek(s, AVONTUUR), plek(s, BALDUR)) < 45.0, "uit het menu terug naar de Avontuur: hij ligt waar hij was, met " + s.meters().sleep_wie);
	s.stap_over(THOR);
	p.stap(3);
	kijk(s.meters().gesleept == "Avontuur" && s.meters().sleep_wie == "de Baldur", "in de Thor: achter de " + s.meters().gesleept + ", met " + s.meters().sleep_wie);
}

/// Overstappen naar een andere zeilboot die ook aan een sleep hangt: alle lijnen blijven aan dezelfde boten zitten.
void zeilboot(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.vul_haven(true);
	s.zet_start_steiger();
	p.stap(5);
	int nr = -1;
	for (int i = 0; i < 6; i++) if (s.ligplaats_te_zien(i)) nr = i;
	const Houding h = s.ligplaats_boot(nr).boot;
	s.leg_motorboot(BALDUR, 0.0, 100.0, 90.0);
	s.leg_motorboot(THOR, h.plek.x + h.x.x * 8.0 - h.x.z * 4.5, h.plek.z + h.x.z * 8.0 + h.x.x * 4.5, std::atan2(h.x.x, -h.x.z) * GRADEN + 90.0);
	p.stap(3);
	p.knop(&Invoer::slepen);
	for (int i = 0; i < VletSpel::ligplaatsen(); i++) if (s.ligplaats_te_zien(i) && s.meters().sleep_wie == "de " + std::string(boten::VLOOT[i % 9].naam)) nr = i;
	p.sleep(20.0);
	p.tijd(15.0);
	const std::string hem = s.meters().sleep_wie;
	const Houding c = s.ligplaats_boot(nr).boot;
	const int oud = s.boot_nr();
	const Punt q{c.plek.x + c.x.x * 7.5, 0.0, c.plek.z + c.x.z * 7.5};
	s.zet_start(q.x, q.z, std::atan2(c.x.x, -c.x.z) * GRADEN);
	p.stap(3);
	s.leg_motorboot(THOR, c.plek.x + c.x.x * 15.5, c.plek.z + c.x.z * 15.5, std::atan2(c.x.x, -c.x.z) * GRADEN);      // zet_start maakte alles los
	p.stap(3);
	for (int k = 0; k < 2; k++) p.druk([](Invoer& i) { i.sleep = 1; });
	kijk(s.meters().sleep_wie == "je eigen boot en " + hem, "de Thor sleept " + s.meters().sleep_wie);
	s.stap_over(-1);
	p.stap(3);
	p.knop(&Invoer::in_uit);
	p.tijd(1.0);
	kijk(s.te_voet() && !s.meters().sleper.empty(), "je springt eruit en de lijn blijft vast");
	for (int i = 0; i < 2400 && s.te_voet(); i++) {
		const Punt d = s.ligplaats_boot(nr).boot.plek;
		p.in.lopen.kijk = std::atan2(d.z - s.loper().z, -(d.x - s.loper().x));
		p.in.lopen.vooruit = 1.0;
		p.stap();
		if (ver(s.loper(), d) < 1.6) p.in.lopen = {}, p.knop(&Invoer::in_uit), p.stap(5);
	}
	p.in.lopen = {};
	p.tijd(1.0);
	kijk(!s.te_voet() && s.boot_nr() == nr && nr != oud, "je zwemt naar " + hem + " en klimt erin (nummer)", s.boot_nr(), nr);
	kijk(s.meters().sleper == boten::VLOOT[oud % 9].naam, "die hangt nog achter je vorige boot, de " + s.meters().sleper);
	const Punt was = s.ligplaats_boot(oud).boot.plek;
	s.stap_over(THOR);
	p.sleep(20.0);
	kijk(s.ligplaats_te_zien(oud) && ver(s.ligplaats_boot(oud).boot.plek, was) > 10.0 && ver(s.ligplaats_boot(oud).boot.plek, s.boot().plek) < 14.0, "de Thor vaart weg met allebei (m, en m ertussen)", ver(s.ligplaats_boot(oud).boot.plek, was), ver(s.ligplaats_boot(oud).boot.plek, s.boot().plek));
}

/// Een tik gooit nooit iets los, en vastmaken uit het keuzewiel ook niet; vasthouden wel.
void knop(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.zet_start(0.0, 0.0, 90.0);
	rij(p);
	const auto heel = [&](const std::string& wat) { kijk(s.meters().sleep_wie == "de Thor en de Baldur", wat + ": " + s.meters().bericht); };
	for (int k = 0; k < 6; k++) {
		p.in.vast_houd = true;
		p.knop(&Invoer::vastmaken);
		p.tijd(0.1);
		p.in.vast_houd = false;
		p.tijd(0.1);
	}
	heel("zes tikken achter elkaar");
	p.knop(&Invoer::vastmaken);
	heel("vastmaken in het keuzewiel");
	p.knop(&Invoer::slepen);
	heel("de knop voor een boot erbij");
	p.in.vast_houd = true;
	p.knop(&Invoer::vastmaken);
	p.tijd(0.7);
	const std::string zin = s.meters().bericht;
	p.in.vast_houd = false;
	p.tijd(0.5);
	heel("te kort vastgehouden (" + zin + ")");
	p.houd();
	kijk(s.meters().sleep_wie.empty(), "een tel vasthouden: " + s.meters().bericht);
	s.stap_over(THOR);
	p.stap(3);
	kijk(s.meters().sleep_wie == "de Baldur", "de rest hangt nog aan elkaar, achter de Thor: " + s.meters().sleep_wie);
}

/// Twee sleepboten aan de voorkant van de Avontuur; de eerste trekt door terwijl jij de tweede vaart.
void trekkers(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.zet_start(0.0, 0.0, 90.0);
	s.leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	p.tijd(0.2);
	s.leg_motorboot(THOR, 18.5, 57.0, 80.0);
	p.tijd(0.2);
	p.knop(&Invoer::vastmaken);
	kijk(s.meters().sleep_wie.find("Avontuur") != std::string::npos, "de Thor trekt " + s.meters().sleep_wie);
	s.leg_motorboot(BALDUR, 18.0, 63.0, 100.0);
	p.tijd(0.2);
	const std::string bied = s.meters().haak_wie;
	p.knop(&Invoer::vastmaken);
	kijk(s.meters().sleep_wie.find("Avontuur") != std::string::npos, "de Baldur ook: " + s.meters().bericht + " [" + bied + "]");
	const Punt was = plek(s, AVONTUUR);
	p.sleep(20.0);
	const double een = ver(plek(s, AVONTUUR), was);
	s.stap_over(THOR);
	p.stap(3);
	kijk(s.meters().sleep_wie.find("Avontuur") != std::string::npos, "de Thor heeft zijn lijn nog");
	const Punt later = plek(s, AVONTUUR);
	p.sleep(20.0);
	kijk(een > 2.0 && ver(plek(s, AVONTUUR), later) > een, "samen trekken ze harder (m in 20 s, met de Baldur en met allebei)", een, ver(plek(s, AVONTUUR), later));
	kijk(touwen(s.motorboten()[THOR].touwen) >= 10 && touwen(s.motorboten()[BALDUR].touwen) >= 10, "beide lijnen zijn te zien");
	p.houd();
	s.stap_over(BALDUR);
	p.stap(3);
	kijk(s.meters().sleep_wie.find("Avontuur") != std::string::npos, "de Thor los, de Baldur nog vast");
}

/// Een tik geeft je sleep nooit aan een lichter schip, neemt geen lege motorboot mee, en doet vlak na het overgeven niets.
void geven(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.zet_start(0.0, 0.0, 90.0);
	rij(p);      // de Avontuur met de Thor en de Baldur
	const Punt a = plek(s, AVONTUUR);
	s.leg_motorboot(RIB, a.x - 4.0, a.z + 5.5, 90.0);
	s.stap_over(AVONTUUR);
	p.tijd(0.3);
	kijk(s.meters().geef_wie.empty(), "een lege RIB ernaast: geen aanbod om de sleep te geven");
	p.knop(&Invoer::vastmaken);
	kijk(s.meters().sleep_wie == "de Thor en de Baldur" && s.meters().gesleept.empty(), "een tik neemt de RIB niet mee: " + s.meters().bericht);
	s.zet_start(0.0, 0.0, 90.0);
	Proef q(map);      // de Baldur brengt een RIB naar de Avontuur
	VletSpel& t = q.s;
	t.zet_start(0.0, 0.0, 90.0);
	t.leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	t.leg_motorboot(RIB, -48.0, 64.5, 90.0);
	t.leg_motorboot(BALDUR, -40.0, 64.5, 90.0);
	q.tijd(0.2);
	q.druk([](Invoer& i) { i.sleep = 1; });
	kijk(t.meters().sleep_wie == "de RIB", "de Baldur sleept " + t.meters().sleep_wie);
	q.in.gas = 0.3;
	for (int i = 0; i < 4000 && t.meters().geef_wie.empty(); i++) q.stap();
	q.in.gas = 0.0;
	kijk(t.meters().geef_wie == "de Avontuur", "en kan hem geven aan " + t.meters().geef_wie);
	q.knop(&Invoer::vastmaken);
	q.in.gas = -0.4;      // remmen
	for (int i = 0; i < 1200 && !t.meters().sleep_wie.empty(); i++) q.stap();
	q.in.gas = 0.0;
	kijk(t.meters().sleep_wie.empty(), "een tik: " + t.meters().bericht);
	for (int k = 0; k < 4; k++) {
		q.tijd(0.3);
		kijk(!t.meters().kan_haken && t.meters().haak_zin.empty() && !t.meters().tik_langs, "daarna geen nieuw aanbod: " + t.meters().haak_zin);
		q.knop(&Invoer::vastmaken);
	}
	kijk(t.meters().sleep_wie.empty() && t.meters().gesleept.empty() && t.meters().langszij.empty(), "nog vier tikken veranderen niets: " + t.meters().bericht);
	q.tijd(6.0);
	kijk(t.meters().haak_zin.empty(), "ook later biedt hij niet aan om achter de sleep te hangen " + t.meters().haak_zin);
	t.stap_over(AVONTUUR);
	q.tijd(0.3);
	kijk(t.meters().sleep_wie == "de RIB" && t.meters().geef_wie.empty(), "de Avontuur sleept " + t.meters().sleep_wie + " en biedt niet aan die terug te geven");
	q.knop(&Invoer::vastmaken);
	q.tijd(0.5);
	kijk(t.meters().sleep_wie == "de RIB" && t.meters().gesleept.empty(), "een tik daar ook niet: " + t.meters().bericht);
}

/// Naast een sleepboot die al trekt: een tik maakt je aan het schip vast en niet aan die sleepboot.
void naast(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.zet_start(0.0, 0.0, 90.0);
	s.leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	p.tijd(0.2);
	s.leg_motorboot(THOR, 18.5, 59.0, 90.0);
	p.tijd(0.2);
	p.knop(&Invoer::vastmaken);
	kijk(s.meters().sleep_wie.find("Avontuur") != std::string::npos, "de Thor trekt " + s.meters().sleep_wie);
	s.leg_motorboot(BALDUR, 18.5, 61.9, 90.0);
	p.tijd(0.2);
	kijk(!s.meters().kan_langs.empty(), "de Baldur ligt vlak naast " + s.meters().kan_langs);
	kijk(s.meters().haak_zin == "Ook de Avontuur trekken", "de tip: " + s.meters().haak_zin);
	p.knop(&Invoer::vastmaken);
	kijk(s.meters().sleep_wie.find("Avontuur") != std::string::npos && s.meters().langszij.empty(), "een tik: " + s.meters().bericht);
}
}  // namespace

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string deel = argc > 2 ? argv[2] : "";
	if (deel.empty() || deel == "motor") motor(argv[1]);
	if (deel.empty() || deel == "zeilboot") zeilboot(argv[1]);
	if (deel.empty() || deel == "knop") knop(argv[1]);
	if (deel.empty() || deel == "trekkers") trekkers(argv[1]);
	if (deel.empty() || deel == "geven") geven(argv[1]);
	if (deel.empty() || deel == "naast") naast(argv[1]);
	std::printf("%s\n", mis == 0 ? "ALLES GOED" : "MIS");
	return mis == 0 ? 0 : 1;
}
