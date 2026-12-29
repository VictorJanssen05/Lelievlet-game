// Een lange sleep: elke boot vast aan de boot ervoor, netjes achter elkaar, en overal weer los.
//   test_slepen_lang <map van het spel> [steiger|gemengd]
#include "test_slepen.h"

namespace {
double dwars(const Punt& p, const Houding& bij) { return std::fabs((p.x - bij.plek.x) * -bij.x.z + (p.z - bij.plek.z) * bij.x.x); }

/// De Thor haalt boten van de steiger, de een na de ander, en vaart met de hele sleep de plas op.
void steiger(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.vul_haven(true);
	s.zet_start_steiger();
	p.stap(5);
	int nr = -1;
	for (int i = 0; i < 6; i++) if (s.ligplaats_te_zien(i)) nr = i;
	const Houding b = s.ligplaats_boot(nr).boot;
	const double voor = 8.0, opzij = 4.5;
	s.leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);      // de motorboten weg, anders gaan die ook mee
	s.leg_motorboot(BALDUR, 0.0, 100.0, 90.0);
	s.leg_motorboot(RIB, 0.0, 120.0, 90.0);
	s.leg_motorboot(THOR, b.plek.x + b.x.x * voor - b.x.z * opzij, b.plek.z + b.x.z * voor + b.x.x * opzij, std::atan2(b.x.x, -b.x.z) * GRADEN + 90.0);
	p.stap(3);
	std::vector<int> rij;
	const auto naam_van = [&](int i) { return "de " + std::string(boten::VLOOT[i % 9].naam); };
	for (int k = 0; k < 4; k++) {
		const std::string bied = s.meters().haak_wie;
		p.knop(&Invoer::slepen);
		std::printf("       %s\n", s.meters().bericht.c_str());
		for (int i = 0; i < VletSpel::ligplaatsen(); i++) if (s.ligplaats_te_zien(i) && naam_van(i) == bied) rij.push_back(i);
		if (bied == "je eigen boot") rij.push_back(-1);
		p.tijd(1.0);
	}
	kijk(rij.size() == 4, "vier boten van de steiger aan de sleep: " + s.meters().sleep_wie, static_cast<double>(rij.size()));
	p.in.gas = 0.5;      // rustig, en langs de steiger weg: recht vooruit liggen de palen van de buren
	p.in.roer = -0.12;
	p.tijd(21.0);
	p.in.roer = 0.0;
	p.tijd(17.0);
	p.in.gas = 0.0;
	Punt vorig = s.vaartuig().plek;
	double verst = 0.0, dichtst = 1e9;
	for (size_t k = 0; k < rij.size(); k++) {
		const Punt q = rij[k] < 0 ? s.boot().plek : s.ligplaats_boot(rij[k]).boot.plek;
		const double af = ver(q, vorig);
		std::printf("       %s: %.1f m achter de vorige, %.1f m achter de Thor\n", (rij[k] < 0 ? "je eigen boot" : naam_van(rij[k])).c_str(), af, ver(q, s.vaartuig().plek));
		verst = std::fmax(verst, af), dichtst = std::fmin(dichtst, af);
		vorig = q;
	}
	kijk(dichtst > 6.0 && verst < 15.0, "ze liggen achter elkaar, elk vlak achter de vorige (m, dichtst en verst)", dichtst, verst);
	p.knop(&Invoer::slepen);
	const std::string na = s.meters().sleep_wie;
	kijk(na.find(naam_van(rij[0])) == 0 && s.meters().bericht.find("los") != std::string::npos, "de laatste los, de rest blijft: " + na);
	p.knop(&Invoer::vastmaken);
	kijk(s.meters().sleep_wie.empty(), "alles los: " + s.meters().bericht);
}

/// De Avontuur met de Thor, de Baldur, de RIB en als laatste je eigen vlet; ook een bocht door.
void gemengd(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.zet_start(-60.0, 60.0, 90.0);
	s.leg_motorboot(RIB, -52.0, 60.0, 90.0);
	s.leg_motorboot(BALDUR, -44.5, 60.0, 90.0);
	s.leg_motorboot(THOR, -36.0, 60.0, 90.0);
	s.leg_motorboot(AVONTUUR, -15.0, 60.0, 90.0);
	p.knop(&Invoer::vastmaken);
	p.tijd(0.2);
	for (int k = 0; k < 4; k++) std::printf("       %s %.1f %.1f\n", NAAM[k], s.motorboten()[static_cast<size_t>(k)].boot.plek.x, s.motorboten()[static_cast<size_t>(k)].boot.plek.z);
	std::printf("       vlet %.1f %.1f\n", s.boot().plek.x, s.boot().plek.z);
	for (int k = 0; k < 3; k++) p.knop(&Invoer::slepen), std::printf("       %s\n", s.meters().bericht.c_str());
	const std::string rij = "de Thor, de Baldur en de RIB";
	kijk(s.meters().sleep_wie == rij, "drie achter elkaar: " + s.meters().sleep_wie);
	s.stap_over(-1);
	p.stap(3);
	p.druk([](Invoer& i) { i.sleep = 1; });
	kijk(s.meters().sleper == "RIB", "je vlet hangt achteraan, achter de " + s.meters().sleper + ": " + s.meters().bericht);
	s.stap_over(AVONTUUR);
	p.stap(3);
	if (s.meters().motor_vast) p.knop(&Invoer::vastmaken);
	kijk(s.meters().sleep_wie == "de Thor, de Baldur, de RIB en je eigen boot", s.meters().sleep_wie);
	const auto plek = [&](int k) { return k < 0 ? s.boot().plek : s.motorboten()[static_cast<size_t>(k)].boot.plek; };
	const auto af = [&](double* uit) {
		const int wie[] = {AVONTUUR, THOR, BALDUR, RIB, -1};
		for (int k = 0; k < 4; k++) uit[k] = ver(plek(wie[k]), plek(wie[k + 1]));
	};
	const Punt was = plek(-1);
	const double vaart = p.sleep(60.0);
	double d[4];
	af(d);
	const Houding schip = s.vaartuig();
	kijk(d[0] < 24.0 && d[1] < 14.0 && d[2] < 12.0 && d[3] < 12.0 && d[1] > 4.0 && d[2] > 4.0 && d[3] > 4.0, "op een rij: Thor en Baldur (m achter de vorige)", d[0], d[1]);
	kijk(dwars(plek(-1), schip) < 6.0 && ver(plek(-1), was) > 25.0, "recht achter het schip, RIB en vlet (m achter de vorige)", d[2], d[3]);
	kijk(vaart > 1.5, "en het schip loopt (m/s, m naast de lijn)", vaart, dwars(plek(-1), schip));
	p.in.roer = 0.5;
	p.sleep(60.0);
	p.in.roer = 0.0;
	af(d);
	bool recht = true;
	for (const MotorBeeld& m : s.motorboten()) recht = recht && m.boot.y.y > 0.8;
	kijk(d[0] < 24.0 && d[1] < 14.0 && d[2] < 12.0 && d[3] < 12.0 && recht && s.boot().y.y > 0.8, "ook door de bocht blijft elke boot vlak achter de vorige (m, verst)", std::fmax(std::fmax(d[0], d[1]), std::fmax(d[2], d[3])));
	s.stap_over(BALDUR);      // midden in de sleep: los naar voren, de rest blijft aan jou hangen
	p.stap(3);
	kijk(s.meters().gesleept == "Thor", "in de Baldur: je hangt achter de " + s.meters().gesleept);
	p.knop(&Invoer::slepen);
	kijk(s.meters().gesleept.empty() && s.meters().sleep_wie == "de RIB en je eigen boot", s.meters().bericht + ", en achter je hangt nog " + s.meters().sleep_wie);
	s.stap_over(AVONTUUR);
	p.stap(3);
	kijk(s.meters().sleep_wie == "de Thor", "achter het schip hangt nog " + s.meters().sleep_wie);
}
}  // namespace

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string deel = argc > 2 ? argv[2] : "";
	if (deel != "gemengd") steiger(argv[1]);
	if (deel != "steiger") gemengd(argv[1]);
	std::printf("%s\n", mis == 0 ? "ALLES GOED" : "MIS");
	return mis == 0 ? 0 : 1;
}
