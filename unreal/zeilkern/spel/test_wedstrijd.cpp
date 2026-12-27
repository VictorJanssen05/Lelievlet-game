// Klikt een wedstrijd open en vaart hem: aftellen, tegenstanders in beeld en in de weg, plaats en uitslag.
#include <cmath>
#include <cstdio>

#include "vlet_spel.h"

using namespace vletspel;

int test_wedstrijd(VletSpel& s) {
	int mis = 0;
	const auto kijk = [&](bool goed, const char* wat) {
		if (!goed) mis++;
		std::printf("%s wedstrijd: %s\n", goed ? "[GOED]" : "[FOUT]", wat);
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
	const auto vaar = [&](double seconden) {
		for (int i = 0; i < seconden * 60 && !s.scherm_open(); i++) {
			s.verder(1.0 / 60.0, {});
			s.scherm(1920, 1.0 / 60.0, {}, false, 1, 0);
		}
	};
	const std::string was = s.voortgang();
	s.open_parkoersen();
	klik("Wedstrijd");
	kijk(staat_er("Olympische driehoek") && staat_er("Up-and-down") && staat_er("Rondje"), "drie banen in de lijst");
	klik("Olympische driehoek");
	kijk(staat_er("Tegen 2 boten") && !staat_er("Doe het voor"), "uitleg met het aantal boten");
	klik("Tegen 2");
	kijk(staat_er("Tegen 3 boten") && s.anderen().empty(), "een tik geeft een boot erbij");
	klik("Zelf varen");
	vaar(1);
	kijk(s.anderen().size() == 3 && staat_er("tot de toeter"), "drie boten achter de lijn, en aftellen");
	bool los = true, heel = true;
	for (const AndereBoot& a : s.anderen()) {
		los &= std::hypot(a.boot.plek.x - s.boot().plek.x, a.boot.plek.z - s.boot().plek.z) > 5.0;
		for (const Zeil& z : a.zeil) for (const Punt& p : z.punten) heel &= std::isfinite(p.x) && std::fabs(p.x) < 4.0 && p.y > 0.2 && p.y < 7.0 && std::fabs(p.z) < 4.0;
	}
	kijk(los, "niemand ligt op een ander");
	kijk(heel, "hun zeilen hebben een gewone maat");
	// de eigen fok en de fok van een ander horen op dezelfde plek vast te zitten
	const Punt e = s.zeil(1).punten.front(), a = s.anderen()[0].zeil[1].punten.front();
	kijk(std::hypot(e.x - a.x, e.y - a.y) < 0.1, "de fok zit op dezelfde plek vast");
	const Punt eg = s.zeil(0).punten.back(), ag = s.anderen()[0].zeil[0].punten.back();
	std::printf("       top van het grootzeil: %.2f %.2f en %.2f %.2f\n", eg.x, eg.y, ag.x, ag.y);
	vaar(30);
	kijk(staat_er("1e") && staat_er("4e") && staat_er("Hercules"), "na de toeter staat de stand in beeld");
	Invoer weer;
	weer.opnieuw = true;
	s.verder(1.0 / 60.0, weer);
	kijk(s.anderen().size() == 3 && staat_er("tot de toeter"), "R begint de wedstrijd opnieuw");
	s.pauzeer_les();
	klik("Ander parkoers");
	klik("Terug");
	kijk(!s.lessen_open() && s.anderen().empty(), "terug naar gewoon varen, de boten zijn weg");
	kijk(s.voortgang() == was, "niet gefinisht telt niet");
	return mis;
}
