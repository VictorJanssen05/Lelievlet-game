// Klikt zich door de parkoersen: kiezen, uitleg, laten voordoen, een rit tot de uitslag, bewaren en weer terug.
#include <cmath>
#include <cstdio>

#include "vlet_spel.h"

using namespace vletspel;

int test_baanscherm(VletSpel& s) {
	int mis = 0;
	const auto kijk = [&](bool goed, const char* wat) {
		if (!goed) mis++;
		std::printf("%s parkoersen: %s\n", goed ? "[GOED]" : "[FOUT]", wat);
	};
	const auto staat_er = [&](const std::string& zoek) {
		std::string alles;
		for (const MeterDing& d : s.scherm(1920, 0.0, {}, false, 1, 0)) alles += d.tekst + " ";
		return alles.find(zoek) != std::string::npos;
	};
	const auto klik = [&](const std::string& naam) {
		SchermInvoer in;
		in.klik = true;
		for (const MeterDing& d : s.scherm(1920, 0.0, {}, false, 1, 0)) {
			if (d.tekst.rfind(naam, 0) != 0) continue;
			in.x = d.punten[0];
			in.y = d.punten[1] + 10.0;
		}
		s.scherm(1920, 1.0 / 60.0, in, false, 1, 0);
	};
	const auto vaar = [&](double seconden, const Invoer& in) {
		int i = 0;
		for (; i < seconden * 60 && !s.scherm_open(); i++) {
			s.verder(1.0 / 60.0, in);
			s.scherm(1920, 1.0 / 60.0, {}, false, 1, 0);
		}
		return i / 60.0;
	};
	s.zet_voortgang("W1-00=3|T1-02=2/300.5");
	const double wind = s.meters().windkracht;
	kijk(s.menu_stand(false) == "WSA 1: 1 van 12" && s.menu_stand(true) == "1 van 11", "het startmenu laat zien hoe ver je bent");
	s.open_parkoersen();
	kijk(s.scherm_open() && staat_er("Eerste rak") && staat_er("Beste tijd 5:00,5"), "de lijst gaat open, met je beste tijd");
	klik("Aanleggen");
	kijk(staat_er("hoger wal") && !staat_er("Eerste rak"), "het tweede tabblad");
	klik("Varen");
	klik("Eerste rak");
	kijk(staat_er("Zelf varen") && staat_er("wind"), "uitleg met een kaartje");
	const Houding lag = s.boot();
	s.verder(0.1, {});
	kijk(s.boot().plek.x == lag.plek.x, "tijdens de uitleg ligt de boot stil");
	Punt doel;
	kijk(s.doel(doel), "er is een doel voor de pijl");
	klik("Eerst de les");
	kijk(staat_er("Sturen") && staat_er("1 van 3") && s.doel(doel), "van een parkoers naar de les die erbij hoort");
	klik("Terug");
	klik("Terug");
	kijk(!s.lessen_open(), "en daar weer uit");
	s.zet_voortgang("W1-00=3 W1-01=3 W1-03=2|T1-02=2/300.5");
	s.open_parkoersen();
	klik("Eerste rak");
	kijk(!staat_er("Eerst de les") && staat_er("Namaken"), "na de lessen staat die knop er niet meer");
	klik("Terug");
	klik("Aanleggen");
	klik("Aanleggen aan hoger");
	klik("Doe het voor");
	vaar(300, {});
	kijk(s.scherm_open() && staat_er("Zelf varen"), "de computer laat het aanleggen zien");
	klik("Terug");
	klik("Varen");
	klik("Eerste rak");
	s.zet_voortgang("W1-00=3|T1-02=2/300.5");
	klik("Doe het voor");
	const double duur = vaar(480, {});
	kijk(s.scherm_open() && staat_er("Zelf varen") && s.voortgang().find("T1-01") == std::string::npos, "de computer vaart hem uit en dat telt niet mee");
	std::printf("       (%.0f s)\n", duur);
	klik("Zelf varen");
	vaar(2, {});
	kijk(!s.scherm_open() && staat_er("1 van 4") && s.meters().windkracht == 5.0, "zelf varen, bij windkracht 5");
	kijk(s.in_les() && s.kaartje(1920.0).empty(), "het kaartje met de vlagen is dan weg: een parkoers heeft er zelf een");
	const Houding weg = s.boot();
	Invoer in;
	in.opnieuw = true;
	s.verder(1.0 / 60.0, in);
	const double d = std::hypot(s.boot().plek.x - lag.plek.x, s.boot().plek.z - lag.plek.z);
	kijk(d < 0.2 && std::hypot(weg.plek.x - lag.plek.x, weg.plek.z - lag.plek.z) > d, "R zet je terug bij de start");
	vaar(600, {});      // niets doen: de tijd is op
	kijk(s.scherm_open() && staat_er("Nog een keer"), "ook zonder finish komt er een uitslag");
	klik("Kiezen");
	klik("Terug");
	int versie = 0;
	kijk(!s.lessen_open() && s.meters().windkracht == wind && s.voorwerpen(versie).empty(), "terug naar gewoon varen, met de wind van eerst");
	kijk(s.voortgang() == "W1-00=3|T1-02=2/300.5", "de voortgang blijft bewaard");
	return mis;
}
