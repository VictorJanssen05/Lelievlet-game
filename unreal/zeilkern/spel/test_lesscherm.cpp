// Klikt zich door de schermen van de zeillessen: kiezen, uitleg, laten voordoen, zelf varen, vragen, pauze en weer terug.
#include <cstdio>

#include "vlet_spel.h"

using namespace vletspel;

int test_lesscherm(VletSpel& s) {
	int mis = 0;
	const auto kijk = [&](bool goed, const char* wat) {
		if (!goed) mis++;
		std::printf("%s zeillessen: %s\n", goed ? "[GOED]" : "[FOUT]", wat);
	};
	const auto staat_er = [&](const std::string& zoek) {
		std::string alles;      // regels van een blok staan los, dus met spaties ertussen
		for (const MeterDing& d : s.scherm(1920, 0.0, {}, false, 1, 0)) alles += d.tekst + " ";
		return alles.find(zoek) != std::string::npos;
	};
	// klikt op de knop waar deze tekst in staat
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
	s.zet_voortgang("");
	const double wind = s.meters().windkracht;
	s.open_lessen();
	kijk(s.scherm_open() && staat_er("WSA 1") && staat_er("Terug"), "de lijst gaat open");
	SchermInvoer ok;
	ok.ok = true;
	s.scherm(1920, 0.02, ok, false, 1, 0);
	kijk(staat_er("1 van "), "Enter opent de eerste les");
	for (int i = 0; i < 6 && !staat_er("Zelf varen") && !staat_er("Vragen"); i++) klik("Volgende");
	if (staat_er("Vragen")) {      // vragen: alles proberen tot het af is
		klik("Vragen");
		for (int i = 0; i < 60 && !staat_er("Andere les"); i++) {
			klik("A ");
			klik("Volgende vraag");
			klik("Klaar");
			klik("Zelf varen");
		}
		kijk(staat_er("Andere les") && s.voortgang().find("W1-") != std::string::npos, "vragen beantwoord en bewaard");
		klik("Andere les");
	} else {
		klik("Doe het voor");
	}
	// elke vaarles van WSA 1 laten voordoen en de eerste zelf mislukken
	s.zet_voortgang("W1-00=3");
	s.open_lessen();
	s.scherm(1920, 0.02, ok, false, 1, 0);
	for (int i = 0; i < 6 && !staat_er("Doe het voor"); i++) klik("Volgende");
	const Houding lag = s.boot();
	s.verder(0.05, {});
	kijk(s.in_les() && s.boot().plek.x == lag.plek.x && s.boot().plek.z == lag.plek.z, "tijdens de uitleg ligt alles stil");
	klik("Doe het voor");
	kijk(!s.scherm_open() && s.lessen_open() && staat_er("Nu zelf varen"), "de robot begint");
	int versie = 0;
	kijk(!s.voorwerpen(versie).empty() || versie > 0, "er liggen spullen op het water");
	const double duur = vaar(400, {});
	kijk(s.scherm_open() && staat_er("Zelf varen"), "de robot haalt de les, daarna mag jij");
	std::printf("       (%.0f s)\n", duur);
	klik("Zelf varen");
	Invoer in;
	in.opnieuw = true;
	in.windkracht = 1;
	const double lw = s.meters().windkracht;
	vaar(0.1, in);
	kijk(s.meters().windkracht == lw && !s.scherm_open(), "R doet de opdracht opnieuw, de wind blijft van de les");
	s.pauzeer_les();
	kijk(s.scherm_open() && staat_er("Verder varen"), "pauze");
	klik("Verder varen");
	kijk(!s.scherm_open(), "en weer verder");
	s.pauzeer_les();
	klik("Andere les");
	klik("Terug");
	kijk(!s.lessen_open() && s.meters().windkracht == wind && s.voorwerpen(versie).empty(), "terug naar gewoon varen, met de wind van eerst");
	// na een les naar het parkoers dat erbij past
	s.zet_voortgang("");
	kijk(s.menu_stand(false) == "Begin hier" && s.menu_stand(true).empty(), "wie nog niets deed, ziet waar hij kan beginnen");
	kijk(s.begin_les("W1-06", false), "de les over gijpen begint");
	s.laat_voordoen();
	vaar(400, {});
	kijk(staat_er("Volgende les") && staat_er("Parkoers"), "na die les kun je naar een parkoers");
	klik("Parkoers");
	kijk(staat_er("Gijpen om de boei") && staat_er("Zelf varen") && !staat_er("Eerst de les"), "en dat gaat over hetzelfde");
	klik("Terug");
	klik("Terug");
	kijk(!s.lessen_open(), "en weer terug");
	s.zet_voortgang("");
	return mis;
}
