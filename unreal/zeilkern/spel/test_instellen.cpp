// De instellingen: toetsen wisselen zonder dat er twee dingen op een toets komen, bewaren, en klikken door het scherm.
#include <algorithm>
#include <cmath>
#include <cstdio>

#include "meterbeeld.h"
#include "toetsen.h"
#include "vlet_spel.h"
#include "voorkeuren.h"

using namespace vletspel;

int test_instellen(VletSpel& s) {
	int mis = 0;
	const auto kijk = [&](bool goed, const char* wat) {
		if (!goed) mis++;
		std::printf("%s instellingen: %s\n", goed ? "[GOED]" : "[FOUT]", wat);
	};
	const auto werkt = [](Actie a, const char* toets) {
		const auto l = toetsen_van(a);
		return std::find(l.begin(), l.end(), toets) != l.end();
	};
	lees_instellingen("");
	kijk(werkt(ROER_BB, "A") && werkt(ROER_BB, "Left") && instel_regel() == "| ", "de standaard: A en pijltje links");
	bool dubbel = false;
	for (int a = 0; a < ACTIES; a++) {
		dubbel = dubbel || actie_naam(static_cast<Actie>(a)).empty() || toets_van(static_cast<Actie>(a)).empty();
		const std::string was = toets_van(static_cast<Actie>(a));
		zet_toets(static_cast<Actie>(a), "PageUp");      // vrij
		dubbel = dubbel || !zet_toets(static_cast<Actie>(a), was).empty();
	}
	kijk(!dubbel, "elke actie heeft een eigen toets");
	auto anders = zet_toets(HOZEN, "Z");
	kijk(anders.size() == 1 && anders[0] == ZWAARD_OP_NEER && toets_van(ZWAARD_OP_NEER) == "L", "een bezette toets wisselt van plek");
	anders = zet_toets(GROOT_AAN, "SpaceBar");
	kijk(anders.size() == 1 && anders[0] == OEFENEN && toets_van(SPRINGEN) == "SpaceBar" && toets_van(LOOP_VOOR) == "W", "springen aan wal zit de grootschoot niet in de weg");
	anders = zet_toets(CAMERA_TOETS, "W");      // geldt overal: lopen, gas en oefenen hebben hem ook, en C is maar een keer vrij per plek
	kijk(anders.size() == 3 && toets_van(OEFENEN) == "C" && toets_van(LOOP_VOOR) == "C" && toets_van(GAS_VOORUIT) == "C", "een toets die overal geldt wisselt met elk vaartuig");
	zet_toets(HOZEN, "Left");
	kijk(!werkt(ROER_BB, "Left") && werkt(ROER_BB, "A"), "het pijltje doet niet twee dingen");
	kijk(zet_toets(HOZEN, "Escape").empty() && toets_van(HOZEN) == "Left", "Escape blijft van het menu");
	kijk(met_toetsen("Trek aan met {schoot_aan} en stuur met {sturen}.", false) == "Trek aan met Spatie en stuur met A en D.", "een les noemt de gekozen toets");
	Doek d;
	toets_hulp(d, s.meters(), false);
	kijk(std::any_of(d.uit.begin(), d.uit.end(), [](const MeterDing& m) { return m.tekst == "Spatie  S"; }), "de uitleg in beeld ook");

	zet_voorkeur(VOL_ALLES, 0.34);
	zet_voorkeur(KIJK_SNELHEID, 9.0);
	stap_voorkeur(HULP_KORT, 1);
	stap_voorkeur(HULP_KORT, 1);
	stap_voorkeur(HULP_KORT, 1);
	kijk(std::fabs(wil(VOL_ALLES) - 0.3) < 1e-9 && wil(KIJK_SNELHEID) == 2.0 && voorkeur_tekst(HULP_KORT) == "Uit", "schuiven blijven binnen hun bereik, keuzes lopen rond");
	const std::string regel = instel_regel();
	lees_instellingen("");
	const bool terug = wil(VOL_ALLES) == 1.0 && toets_van(GROOT_AAN) == "W";
	lees_instellingen(regel);
	kijk(terug && instel_regel() == regel && toets_van(GROOT_AAN) == "SpaceBar" && std::fabs(volume(VOL_MOTOR) - 0.3) < 1e-9, "bewaren en weer lezen");
	lees_instellingen("vol_alles=abc kijk_snelheid=-900 onzin=4 = | hozen= roer_bb=Escape niets=Q");
	kijk(wil(VOL_ALLES) == 0.0 && wil(KIJK_SNELHEID) == 0.4 && toets_van(HOZEN).empty() && toets_naam(HOZEN) == "Geen" && toets_van(ROER_BB) == "A", "rare regels doen geen kwaad");
	lees_instellingen("");
	double x = 1.0, y = 1.0;
	zet_voorkeur(KIJK_OMGEKEERD, 1.0);
	zet_voorkeur(KIJK_SNELHEID, 1.5);
	kijk_maat(x, y);
	kijk(std::fabs(x - 1.5) < 1e-9 && std::fabs(y + 1.5) < 1e-9, "rondkijken sneller en omgedraaid");
	lees_instellingen("");

	const bool gewoon = beeldhoek(0.0) == 75.0 && beeldhoek(16.0) == 95.0 && voorkeur_tekst(BEELDHOEK) == "75°";
	stap_voorkeur(BEELDHOEK, 1);
	const std::string hoek = instel_regel();
	lees_instellingen("");
	lees_instellingen(hoek);
	kijk(gewoon && beeldhoek(0.0) == 80.0, "de beeldhoek gaat per 5 graden en blijft bewaard");
	zet_voorkeur(BEELDHOEK, 500.0);
	const bool ruim = beeldhoek(0.0) == 110.0 && beeldhoek(21.0) == 120.0;
	lees_instellingen("beeldhoek=0");
	kijk(ruim && beeldhoek(0.0) == 60.0, "de beeldhoek blijft tussen 60 en 110, ook in de RIB hooguit 120");
	lees_instellingen("");

	ToetsHulp h;
	kijk(!h.volg(1.0, 0, false) && h.volg(0.1, 0, true), "standaard staan de toetsen niet in beeld, met H wel");
	h = ToetsHulp();
	zet_voorkeur(HULP_KORT, 1.0);
	bool goed = h.volg(1.0, 0, false);
	for (int i = 0; i < 40; i++) h.volg(1.0, 0, false);
	goed = goed && !h.volg(0.1, 0, false) && h.volg(0.1, 0, true) && h.volg(0.1, 0, false) && !h.volg(0.1, 0, true) && !h.volg(0.1, 0, false) && h.volg(0.1, 1, false);
	kijk(goed, "de uitleg gaat na een tijdje weg, H haalt hem terug, en bij instappen komt hij weer");

	// het scherm
	const auto beeld = [&](const SchermInvoer& in) { return s.scherm(1920, 0.02, in, false, 1, 0); };
	const auto klik = [&](const std::string& naam, double dx = 0.0) {
		SchermInvoer in;
		in.klik = true;
		for (const MeterDing& m : beeld({})) if (m.tekst == naam) in.x = m.punten[0] + dx, in.y = m.punten[1] + 10.0;
		beeld(in);
	};
	s.open_instellingen();
	kijk(s.scherm_open() && s.instellen() && !s.vraagt_toets(), "het scherm gaat open");
	klik("Fok over");
	kijk(s.vraagt_toets() && s.typt(), "op een toets klikken vraagt om een nieuwe");
	SchermInvoer in;
	in.toets = "T";
	beeld(in);
	kijk(!s.vraagt_toets() && toets_van(FOK_OVER) == "T" && toets_van(UITLEG_METEN) == "F", "en de volgende toets wordt het");
	klik("Fok over");
	in = {};
	in.terug = true;
	beeld(in);
	kijk(!s.vraagt_toets() && s.instellen() && toets_van(FOK_OVER) == "T", "Escape laat het zoals het was");
	klik("Standaard toetsen terug");
	kijk(toets_van(FOK_OVER) == "F", "standaard terug");
	klik("Sturen en kijken");
	klik("75°", 150.0);      // de tekst staat boven het midden van de schuif: helemaal rechts
	kijk(wil(BEELDHOEK) == 110.0, "de beeldhoek met de schuif");
	klik("Standaard terugzetten");
	kijk(wil(BEELDHOEK) == 75.0, "en weer standaard");
	klik("Geluid");
	klik("100%", -100.0);      // de tekst boven de laatste schuif: de radio in de loods
	kijk(wil(VOL_MUZIEK) < 0.4 && wil(VOL_EFFECT) == 1.0 && wil(VOL_ALLES) == 1.0, "klikken in een schuif");
	klik("In beeld");
	double onder = 0.0;
	for (const MeterDing& m : beeld({})) if (m.soort == MeterDing::VAK && m.punten[0] > 640.0f && m.punten[2] > 900.0f && m.punten[2] < 1300.0f) onder = std::fmax(onder, m.punten[1] + m.punten[3]);
	kijk(onder > 900.0 && onder <= 1080.0, "alle regels van In beeld passen op het scherm");
	klik("Knopen");
	kijk(wil_aan(SNELHEID_IN), "kilometers in plaats van knopen");
	klik("Terug");
	kijk(!s.scherm_open(), "en weer dicht");
	lees_instellingen("");
	return mis;
}
