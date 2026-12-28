// Maakt zelf een parkoers: punten neerzetten en vergelijken met de editor van Godot, klikken en slepen op de kaart, uitproberen, opslaan en weer openen.
#include <cmath>
#include <cstdio>
#include <functional>

#include "../wedstrijd/ontwerp.h"
#include "vlet_spel.h"

using namespace vletspel;
using namespace wedstrijd;

/// Dezelfde stappen als gereedschap/meet_ontwerp.gd; de regels eronder komen daaruit.
static int naast_godot(const std::function<void(bool, const char*)>& kijk) {
	const Vector2 a(-511.6, 16.6);
	const auto op = [&](double graden, double ver) { return a + richting_van(deg_to_rad(graden)) * ver; };
	Ontwerp o;
	o.start = a;
	o.zet(Poort::POORT, op(118, 150));
	o.zet(Poort::FINISH, op(125, 390));
	o.zet(Poort::START, op(125, 35));
	const int boei = o.zet(Poort::BOEI, op(128, 270));
	kijk(boei == 2 && o.punten.size() == 4 && o.punten[0].soort == Poort::START && o.punten[3].soort == Poort::FINISH, "de start komt vooraan, de finish achteraan, een boei daarvoor");
	o.zet(Poort::START, op(125, 40));
	o.zet(Poort::FINISH, op(126, 395));
	kijk(o.punten.size() == 4, "een tweede start of finish verplaatst de eerste");
	o.zet(Poort::POORT, op(100, 60), 0);
	std::string regel;
	const auto schrijf = [&] {
		const Baan b = o.baan(a, nullptr);
		const Ontwerp::Tijden s = o.tijden();
		char t[96];
		for (const Poort& p : b.poorten) {
			std::snprintf(t, sizeof t, "%.1f,%.1f,%.1f ", getal(p.midden.x - a.x), getal(p.midden.y - a.y), rad_to_deg(kompas_van(p.richting)));
			regel += t;
		}
		std::snprintf(t, sizeof t, "| %.0f %.0f %.0f | %.1f\n", s.drie, s.twee, s.een, b.lengte());
		regel += t;
	};
	schrijf();
	o.draai(2, 30.0);
	o.draai(4, -45.0);
	o.andersom(3);
	o.breder(1, 200.0);
	schrijf();
	o.vanzelf_recht(2);
	o.weg(1);
	schrijf();
	static const char* const GODOT =
#include "test_bouwen_godot.inc"
		;
	if (regel != GODOT) std::printf("nu:\n%sGodot:\n%s", regel.c_str(), GODOT);
	kijk(regel == GODOT, "plekken, richtingen, sterrentijden en lengte zijn gelijk aan Godot");
	kijk(o.pak(op(118, 150) + Vector2(3, 0), 10.0) == 1 && o.pak(op(10, 300), 10.0) == -1, "vlak naast een poortje klikken kiest het");
	Ontwerp p;
	const bool kan = p.neem(o.baan(a, nullptr));
	p.id = o.id;
	kijk(kan && p.punten[1].naam.empty() && p.punten[2].bakboord == o.punten[2].bakboord && std::abs(p.punten[1].breed - o.punten[1].breed) < 0.1, "een bestaand parkoers openen geeft dezelfde punten terug");
	return 0;
}

/// Steigers en drenkelingen: neerzetten, veranderen en weer inlezen.
static void steigers(const std::function<void(bool, const char*)>& kijk) {
	const Vector2 a(-511.6, 16.6);
	Ontwerp o;
	o.start = a;
	o.wind_van = 270.0;
	o.zet(Poort::START, a + Vector2(30, 0));
	const double kaal = o.tijden().drie;
	const int man = o.zet(Poort::DRENKELING, a + Vector2(60, 0)), wal = o.zet(Poort::AANLEG, a + Vector2(120, 30));
	Baan b = o.baan(a, nullptr);
	kijk(b.fout.empty() && b.poorten[man].soort == Poort::DRENKELING && b.poorten[wal].wal == "hoger" && b.steigers.size() == 1, "een nieuwe steiger ligt aan hoger wal");
	kijk(o.tijden().drie > kaal + 100.0, "aanleggen en oppikken geven meer tijd");
	const Vector2 water = b.poorten[wal].normaal;
	o.andersom(wal);
	kijk(o.baan(a, nullptr).poorten[wal].normaal.dot(water) < -0.99 && o.baan(a, nullptr).poorten[wal].wal == "lager", "de andere kant is lager wal");
	o.breder(wal, 100.0);
	o.breder(man, 5.0);
	o.draai(man, 15.0);
	o.draai(wal, 15.0);
	Ontwerp p;
	const bool kan = p.neem(o.baan(a, nullptr));
	p.id = o.id;
	kijk(kan && p.punten[wal].breed == Ontwerp::STEIGER_MAX && p.json(a) == p.baan(a, nullptr).fout + p.json(a) && p.punten[wal].naam.empty(), "een steiger van hooguit 20 m");
	const Baan q = p.baan(a, nullptr), r = o.baan(a, nullptr);
	kijk(q.steigers.size() == 1 && q.steigers[0].a.distance_to(r.steigers[0].a) < 0.1 && q.steigers[0].b.distance_to(r.steigers[0].b) < 0.1 && q.poorten[wal].beide_kanten && q.poorten[wal].max_hoek == 35.0, "openen geeft dezelfde steiger terug");
	kijk(o.pak(r.poorten[wal].rechts, 3.0) == wal, "klikken op het eind van de aanlegplek kiest hem");
}

int test_bouwen(VletSpel& s) {
	int mis = 0;
	const std::function<void(bool, const char*)> kijk = [&](bool goed, const char* wat) {
		if (!goed) mis++;
		std::printf("%s zelf een parkoers maken: %s\n", goed ? "[GOED]" : "[FOUT]", wat);
	};
	naast_godot(kijk);
	steigers(kijk);
	const auto beeld = [&](const SchermInvoer& in) { return s.scherm(1920, 1.0 / 60.0, in, false, 1, 0); };
	const auto staat_er = [&](const std::string& zoek) {
		std::string alles;
		for (const MeterDing& d : beeld({})) alles += d.tekst + " ";
		return alles.find(zoek) != std::string::npos;
	};
	const auto waar = [&](const std::string& naam) {
		std::pair<double, double> p{-1.0, -1.0};
		for (const MeterDing& d : beeld({})) if (p.first < 0.0 && d.tekst.rfind(naam, 0) == 0) p = {d.punten[0], d.punten[1]};
		return p;
	};
	const auto druk = [&](double x, double y) {
		SchermInvoer in;
		in.x = x;
		in.y = y;
		in.klik = in.vast = true;
		beeld(in);
		in.klik = in.vast = false;
		beeld(in);
	};
	const auto klik = [&](const std::string& naam) { const auto p = waar(naam); druk(p.first, p.second + 8.0); };
	const auto vaar = [&](double seconden) {
		for (int i = 0; i < seconden * 60 && !s.scherm_open(); i++) {
			s.verder(1.0 / 60.0, {});
			beeld({});
		}
	};
	const auto inhoud = [&] {
		int versie = 0;
		const auto& alle = s.eigen_parkoersen(versie);
		return alle.empty() ? std::string() : alle.begin()->second;
	};
	int versie = 0;
	s.zet_eigen_parkoersen({});
	s.zet_voortgang("|T1-02=2/300.5");
	s.open_parkoersen();
	klik("Zelf");
	kijk(staat_er("Hier komen de parkoersen"), "het blad met eigen parkoersen is nog leeg");
	klik("Zelf een parkoers maken");
	kijk(s.scherm_open() && staat_er("Er staan nog geen boeien") && staat_er("Jouw boot"), "een nieuw parkoers");
	klik("Uitproberen");
	kijk(s.scherm_open() && staat_er("Dat kan nog niet"), "zonder boeien kun je het niet uitproberen");
	double bx = 0.0, by = 0.0;
	for (const MeterDing& d : beeld({})) if (d.tekst == "Jouw boot" && d.punten[0] > 614.0f) { bx = d.punten[0]; by = d.punten[1] - 32.0; }
	druk(bx + 60, by + 20);                   // de startlijn; daarna vanzelf poortjes
	druk(bx + 200, by + 60);
	druk(bx + 330, by + 60);
	klik("Finish");
	druk(bx + 460, by + 100);
	kijk(staat_er("4 punten") && staat_er("Nog niet opgeslagen") && staat_er("Poortje 2"), "vier keer klikken op het water");
	klik("Verplaatsen");
	SchermInvoer sleep;
	sleep.x = bx + 330;
	sleep.y = by + 60;
	sleep.klik = sleep.vast = true;
	beeld(sleep);
	sleep.klik = false;
	sleep.y = by + 20;
	beeld(sleep);
	sleep.vast = false;
	beeld(sleep);
	sleep.y = by + 200;                       // losgelaten: hij blijft liggen
	beeld(sleep);
	kijk(std::abs(waar("3  Poortje 2").first - (bx + 330)) < 700.0 && staat_er("18 m breed"), "een poortje slepen en kiezen");
	klik("Breder");
	kijk(staat_er("20 m breed"), "breder maken");
	SchermInvoer zoom;
	zoom.x = bx + 330;
	zoom.y = by + 20;
	zoom.zoom = 3.0;
	beeld(zoom);
	druk(bx + 330, by + 20);
	kijk(staat_er("20 m breed"), "inzoomen laat het poortje onder de muis liggen");
	zoom.zoom = -3.0;
	beeld(zoom);
	SchermInvoer weg;
	weg.weg = true;
	beeld(weg);
	kijk(staat_er("3 punten"), "Delete haalt het gekozen punt weg");
	klik("Poortje");
	druk(620, 200);                           // links op de kaart is de stad
	kijk(staat_er("ligt op het land"), "een poortje op het land wordt gemeld");
	klik("Opslaan");
	kijk(staat_er("Opslaan kan nog niet") && s.eigen_parkoersen(versie).empty(), "en dan kun je niet opslaan");
	beeld(weg);
	klik("Naam en wind");
	klik("Naam en wind");      // nog eens: hij blijft open
	const auto veld = waar("Mijn parkoers");
	druk(veld.first, veld.second + 8.0);
	kijk(s.typt(), "de naam intypen");
	SchermInvoer letters;
	letters.wis = 40;
	letters.getypt = "Rondje \"\xC3\xA9\xC3\xA9n\"";
	beeld(letters);
	letters = {};
	letters.ok = true;
	beeld(letters);
	kijk(!s.typt() && staat_er("Rondje \"\xC3\xA9\xC3\xA9n\""), "met een streepje op de e en aanhalingstekens");
	klik("Sterrentijden");
	klik("+");
	kijk(staat_er("zelf kiezen"), "zelf de sterrentijden kiezen");
	klik("Uitproberen");
	kijk(!s.scherm_open() && s.in_les() && staat_er("1 van 3"), "uitproberen: je vaart het meteen");
	vaar(2);
	s.pauzeer_les();
	klik("Verder maken");
	kijk(s.scherm_open() && !s.in_les() && staat_er("Rondje"), "terug naar het maken, met hetzelfde parkoers");
	klik("Opslaan");
	kijk(staat_er("Opgeslagen") && s.eigen_parkoersen(versie).count("eigen_01.json") == 1 && versie > 0, "opslaan");
	const std::string eerst = inhoud();
	klik("Terug");
	kijk(staat_er("Rondje") && staat_er("Nog niet gevaren"), "het staat in de lijst");
	s.zet_eigen_parkoersen({{"eigen_01.json", eerst}, {"kapot.json", "{"}, {"t9_x.json", "[]"}});
	s.zet_voortgang("|EIGEN-01=3/99.5");
	klik("Terug");
	s.open_parkoersen();
	klik("Zelf");
	kijk(staat_er("Beste tijd 1:39,5"), "na opnieuw starten staat het er nog, en een kapot bestand kan geen kwaad");
	klik("Rondje");
	klik("Veranderen");
	klik("Opslaan");
	kijk(inhoud() == eerst && s.voortgang().find("EIGEN-01") != std::string::npos, "openen en opslaan verandert niets, je tijd blijft");
	klik("Linksom");
	klik("Opslaan");
	kijk(inhoud() != eerst && s.voortgang().find("EIGEN-01") == std::string::npos, "na een wijziging begint de tijd opnieuw");
	SchermInvoer stick;                       // met de controller: het kruis naar rechts, en daar een boei neerzetten
	klik("Boei");
	stick.wijs_x = 1.0;
	for (int i = 0; i < 20; i++) beeld(stick);
	stick = {};
	stick.ok = stick.vast = true;
	beeld(stick);
	beeld({});
	kijk(staat_er("4 punten"), "een boei neerzetten met de controller");
	klik("Terug");
	kijk(staat_er("Verder met je parkoers"), "wat nog niet bewaard is, blijft klaarstaan");
	klik("Varen");
	klik("Slalom");
	klik("Namaken");
	klik("Opslaan");
	kijk(s.eigen_parkoersen(versie).count("eigen_02.json") == 1 && staat_er("Opgeslagen"), "een vast parkoers namaken");
	klik("Terug");
	klik("Rondje");
	klik("Zelf varen");
	vaar(1);
	kijk(s.in_les() && staat_er("1 van 3"), "je eigen parkoers varen");
	s.pauzeer_les();
	klik("Ander parkoers");
	klik("Terug");
	kijk(!s.lessen_open(), "terug naar gewoon varen");
	s.open_parkoersen();
	klik("Varen");
	klik("Zelf");
	klik("Zelf een parkoers maken");
	klik("Nieuw");
	klik("Nieuw");
	druk(bx + 90, by - 10);                   // halve wind weg, en dan aan de wind naar de steiger
	klik("Drenkeling");
	druk(bx + 270, by - 30);
	klik("Steiger");
	druk(bx + 207, by + 79);
	kijk(staat_er("hoger wal") && staat_er("3 punten"), "een drenkeling en een steiger op de kaart");
	klik("Opslaan");
	kijk(s.eigen_parkoersen(versie).count("eigen_03.json") == 1, "en opslaan");
	klik("Uitproberen");
	s.laat_voordoen();
	for (int i = 0; i < 50 && !staat_er("3 van 3"); i++) vaar(10);      // soms is een tweede poging nodig
	kijk(staat_er("3 van 3"), "de computer doet het voor en pikt de drenkeling op");      // hoe vaak het aanleggen lukt, staat in wedstrijd/test_aanleg.cpp
	s.pauzeer_les();
	klik("Verder maken");
	klik("Terug");
	klik("Terug");
	s.open_parkoersen();
	klik("Zelf");
	klik("Rondje");
	klik("Weggooien");
	kijk(s.eigen_parkoersen(versie).count("eigen_01.json") == 1 && staat_er("Zeker weten?"), "weggooien vraagt het eerst nog een keer");
	klik("Terug");
	klik("Rondje");
	kijk(!staat_er("Zeker weten?"), "en is dat vergeten als je iets anders doet");
	klik("Weggooien");
	klik("Zeker weten?");
	kijk(s.eigen_parkoersen(versie).count("eigen_01.json") == 0 && s.eigen_parkoersen(versie).count("eigen_02.json") == 1 && s.scherm_open() && !s.in_les() && !staat_er("Rondje"), "daarna is het weg, en de andere staat er nog");
	klik("Terug");
	s.zet_eigen_parkoersen({});
	s.zet_voortgang("");
	return mis;
}
