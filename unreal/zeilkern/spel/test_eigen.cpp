// Jouw zeiler en Mijn Vlet: klikken en typen door de schermen, een afgekeurde naam, Terug, bewaren en teruglezen, en een kapot bestand.
//   test_eigen <map van het spel> [map met de metingen van gereedschap/naamplaat.gd proef=<map>]
#include <ctime>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <sstream>

#include "../eigen/naam_plaat.h"
#include "../eigen/ontvangst.h"
#include "../eigen/zeiler.h"
#include "../eigen/zeilnummer.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat) {
	if (!goed) mis++;
	std::printf("%s eigen: %s\n", goed ? "[GOED]" : "[FOUT]", wat.c_str());
}

std::string bestand(const std::string& pad) {
	std::ifstream f(pad, std::ios::binary);
	std::ostringstream t;
	t << f.rdbuf();
	return t.str();
}

struct Speler {
	VletSpel& s;
	const std::vector<MeterDing>& doe(const SchermInvoer& in, double dt = 0.02) { return s.scherm(1920, dt, in, false, 1, 0); }
	bool staat(const std::string& tekst) {
		std::string alles;
		for (const MeterDing& m : doe({})) alles += m.tekst + " ";
		return alles.find(tekst) != std::string::npos;
	}
	bool klik(const std::string& tekst) {
		SchermInvoer in;
		for (const MeterDing& m : doe({})) {
			if (m.tekst != tekst) continue;
			in.klik = true;
			in.x = m.punten[0] + 4.0;
			in.y = m.punten[1] + 10.0;
		}
		doe(in);
		return in.klik;
	}
	/// Het vakje met deze kleur; de laatste, want de broek staat onder het shirt.
	void kleur(uint32_t rgb) {
		SchermInvoer in;
		for (const MeterDing& m : doe({})) {
			if (m.soort != MeterDing::VAK || m.kleur != (rgb << 8 | 0xFF)) continue;
			in.klik = true;
			in.x = m.punten[0] + 10.0;
			in.y = m.punten[1] + 10.0;
		}
		doe(in);
	}
	void typ(const std::string& t, int wis = 0) {
		SchermInvoer in;
		in.getypt = t;
		in.wis = wis;
		doe(in);
	}
	void enter() { SchermInvoer in; in.ok = true; doe(in); }
	void escape() { SchermInvoer in; in.terug = true; doe(in); }
};

void vlet(VletSpel& s) {
	Speler ik{s};
	s.zet_boot(4);
	s.open_mijn_vlet();
	kijk(s.scherm_open() && s.eigen_open() && !s.typt() && ik.staat("Neem je vlet in ontvangst"), "de eerste keer neem je je vlet in ontvangst");
	kijk(s.eigen_beeld().nummer == "1528" && s.eigen_beeld().beslag == 0xF0BE00 && s.eigen_beeld().plek == 4, "met het nummer en beslag van de gekozen boot als voorstel");
	ik.klik("Neem je vlet in ontvangst");
	kijk(!s.profiel().vlet.er && ik.staat("minstens 2 letters"), "zonder naam gaat het niet door");
	ik.klik("Bijvoorbeeld Zilvermeeuw");
	kijk(s.typt() && s.eigen_beeld().kijk == EigenBeeld::NAAM, "typen in het vak van de naam, de camera naar de boeg");
	ik.typ("fuck");
	kijk(s.eigen_beeld().naam.empty() && !ik.staat("niet toegestaan"), "tijdens het typen nog geen oordeel");
	ik.doe({}, 0.5);
	kijk(ik.staat("bootnaam") && s.eigen_beeld().naam.empty(), "een scheldwoord wordt afgekeurd en komt niet op de boeg");
	ik.typ("", 4);
	ik.typ("Zé");
	ik.typ("", 1);
	ik.typ("ilver  meeuw ");
	ik.enter();
	kijk(s.typt() && s.eigen_beeld().naam == "Zilver meeuw" && s.eigen_beeld().kijk == EigenBeeld::NUMMER, "Enter ruimt spaties op en gaat naar het nummer");
	ik.typ("", 4);
	ik.typ("a");
	kijk(ik.staat("Alleen cijfers"), "letters in het nummer mogen niet");
	ik.typ("00712");
	ik.enter();
	kijk(!s.typt() && s.eigen_beeld().nummer == "0071", "hoogstens vier cijfers");
	ik.kleur(0x7A2A8C);
	kijk(s.eigen_beeld().beslag == 0x7A2A8C && s.eigen_beeld().kijk == EigenBeeld::BESLAG, "paars beslag");
	ik.klik("Neem je vlet in ontvangst");
	kijk(s.profiel().vlet.er && s.profiel().vlet.naam == "Zilver meeuw" && s.profiel().vlet.plek == 4 && ik.staat("Naam, nummer en beslag"), "in ontvangst genomen; daarna zie je het paspoort");
	kijk(s.profiel().vlet.id.size() == 32 && s.profiel().geheim.size() == 64 && ik.staat(eigen::dag_tekst(std::time(nullptr))) && eigen::dag_tekst(1798329600) == "27-12-2026", "met een eigen id, en in de vaart sinds vandaag");
	kijk(!ik.staat("Speldiploma"), "nog geen diploma op het paspoort");
	s.zet_voortgang("W1-01=2 W1-EX=3");
	ik.doe({});
	kijk(ik.staat("Speldiploma's") && ik.staat("WSA 1"), "na het examen wel");
	kijk(ik.staat("Als nieuw") && ik.staat("niets") && !ik.staat("onderhoudsbeurt"), "als nieuw, niets te doen");
	kijk(s.in_eigen_vlet(), "je vaart in je eigen vlet");
	ik.klik("Naam, nummer en beslag");
	ik.klik("Zilver meeuw");
	ik.typ("", 12);
	ik.typ("Kees");
	ik.escape();
	kijk(!s.typt() && s.eigen_open(), "Escape stopt eerst alleen het typen");
	ik.escape();
	kijk(s.profiel().vlet.naam == "Zilver meeuw" && s.eigen_beeld().naam == "Zilver meeuw", "Annuleren laat alles zoals het was");
	ik.klik("Naam, nummer en beslag");
	ik.kleur(0x1A9AA0);
	ik.klik("Bewaren");
	kijk(s.profiel().vlet.beslag == 11 && s.profiel().vlet.versie == 2, "veranderen en bewaren");
	ik.escape();
	kijk(!s.scherm_open(), "Escape sluit het paspoort");
	s.zet_boot(3);
	kijk(!s.in_eigen_vlet() && s.eigen_beeld().plek == 4, "in de Draak vaar je niet in je eigen vlet");
}

void zeiler(VletSpel& s) {
	Speler ik{s};
	s.open_zeiler();
	kijk(s.eigen_beeld().kijk == EigenBeeld::ZEILER && !s.profiel().zeiler.gekozen, "de camera kijkt naar jou");
	int toen = 0, nu = 0;
	s.profiel(&toen);
	ik.kleur(eigen::HUID[3]);
	s.profiel(&nu);
	kijk(s.profiel().zeiler.huid == 3 && s.profiel().zeiler.gekozen && nu > toen, "huidskleur gekozen, en er is iets te bewaren");
	ik.klik("Haar");
	ik.kleur(eigen::HAAR[4]);
	ik.klik("Kleding");
	ik.kleur(eigen::STOF[8]);
	kijk(s.profiel().zeiler.haar == 4 && s.profiel().zeiler.broek == 8 && s.profiel().zeiler.jas == 0, "haar en broek");
	const eigen::Zeiler voor = s.profiel().zeiler;
	ik.klik("Willekeurig");
	ik.klik("Terug");
	const eigen::Zeiler& na = s.profiel().zeiler;
	kijk(na.huid == voor.huid && na.haar == voor.haar && na.jas == voor.jas && na.broek == voor.broek, "Terug na Willekeurig");
	for (int i = 0; i < 5; i++) ik.klik("Terug");
	kijk(!s.profiel().zeiler.gekozen && s.eigen_open(), "helemaal terug: weer de kleren van het model");
	ik.klik("Willekeurig");
	ik.klik("Naam");
	ik.klik("Typ je naam");
	ik.typ("hitler");
	ik.enter();
	kijk(s.profiel().zeiler.naam.empty() && ik.staat("niet toegestaan"), "een afgekeurde naam wordt niet bewaard");
	ik.klik("hitler");
	ik.typ("", 6);
	ik.typ("Sanne met een heel lange naam");
	ik.enter();
	kijk(s.profiel().zeiler.naam == "Sanne met een", "hooguit veertien letters");
	ik.klik("Klaar");
	kijk(!s.scherm_open(), "Klaar sluit het scherm");
	s.open_samen();
	kijk(ik.staat("Sanne met een"), "je naam staat al klaar bij Samen zeilen");
	s.sluit_scherm();
}

void nieuweling(VletSpel& s) {
	const eigen::Zeiler zelf = s.profiel().zeiler;
	kijk(zelf.gekozen && !s.kleed_nieuweling(5) && s.profiel().zeiler == zelf, "wat je zelf koos blijft zo");
	VletSpel ander, derde;
	kijk(ander.kleed_nieuweling(1) && derde.kleed_nieuweling(2) && ander.profiel().zeiler != derde.profiel().zeiler, "twee nieuwe spelers zien er verschillend uit");
	const eigen::Zeiler z = ander.profiel().zeiler;
	VletSpel later;
	kijk(later.zet_profiel(ander.profiel_tekst()) && !later.kleed_nieuweling(7) && later.profiel().zeiler == z, "en de volgende keer nog net zo");
}

void bewaren(VletSpel& s) {
	const std::string t = s.profiel_tekst();
	VletSpel ander;
	kijk(ander.zet_profiel(t) && ander.profiel_tekst() == t, "bewaren en teruglezen geeft hetzelfde");
	std::string stuk = t;
	stuk[stuk.size() / 2] ^= 1;
	kijk(!ander.zet_profiel(stuk) && !ander.zet_profiel(t.substr(0, t.size() - 5)) && !ander.zet_profiel("") && ander.profiel_tekst() == t, "een kapot bestand verandert niets");
}

/// De naam op de boeg en de regels, zoals Godot het doet.
void naast_godot(const std::string& spel, const std::string& map) {
	eigen::NaamPlaat plaat;
	eigen::ZeilCijfers cijfers;
	const std::string bron = spel + "/unreal/LelievletUnreal/Bron/", ruw = bestand(bron + "naamplaat.bin");
	kijk(plaat.lees(ruw) && cijfers.lees(bestand(bron + "cijfers.bin")), "naamplaat.bin en cijfers.bin gelezen");
	kijk(!eigen::NaamPlaat().lees(ruw.substr(0, ruw.size() / 2)) && !eigen::NaamPlaat().lees(""), "een half bestand wordt geweigerd");
	kijk(plaat.vorm("").punten.empty() && plaat.beeld("Ab").breed > 100, "geen naam, geen plaat");
	const std::string proef = bestand(map + "/naamplaat_godot.bin");
	const std::vector<std::string> namen = {"Zilvermeeuw", "Ab", "De Vliegende Hollander", "Jörn-Åke 't Veld"};
	size_t i = 4;
	const auto getal = [&](auto w) { if (i + sizeof w <= proef.size()) std::memcpy(&w, proef.data() + i, sizeof w); i += sizeof w; return w; };
	for (const std::string& n : proef.empty() ? std::vector<std::string>() : namen) {
		const eigen::LetterBeeld b = plaat.beeld(n);
		const eigen::NaamVorm v = plaat.vorm(n);
		const int breed = getal(int32_t()), hoog = getal(int32_t());
		long scheelt = 0;
		const bool even = breed == b.breed && hoog == b.hoog;
		for (size_t k = 0; k < static_cast<size_t>(breed * hoog); k++) if (even && std::abs(static_cast<unsigned char>(proef[i + k]) - b.punten[k]) > 2) scheelt++;
		i += static_cast<size_t>(breed * hoog);
		const size_t punten = static_cast<size_t>(getal(int32_t()));
		double ergst = punten == v.punten.size() ? 0.0 : 99.0;
		for (size_t k = 0; k < punten; k++) {
			float w[8];
			for (float& q : w) q = getal(q);
			if (k >= v.punten.size()) continue;
			const eigen::Plaats &p = v.punten[k], &m = v.normalen[k];
			for (const double d : {w[0] - p.x, w[1] - p.y, w[2] - p.z, w[3] - m.x, w[4] - m.y, w[5] - m.z, static_cast<double>(w[6] - v.uv[k * 2]), static_cast<double>(w[7] - v.uv[k * 2 + 1])}) ergst = std::fmax(ergst, std::fabs(d));
		}
		char zin[160];
		std::snprintf(zin, sizeof zin, "%s op de boeg als in Godot: %d x %d en %d x %d, %ld punten anders, vorm %zu en %zu scheelt %.5f", n.c_str(), b.breed, b.hoog, breed, hoog, scheelt, v.punten.size(), punten, ergst);
		kijk(even && scheelt < breed * hoog / 50 && ergst < 0.002, zin);      // een letter mag een beeldpunt schuiven
	}
	net::NaamFilter filter;
	filter.laad([&](const char* naam) { return lees_los(spel, naam); });
	std::istringstream regels(bestand(map + "/bootnamen_godot.txt"));
	int alle = 0, anders = 0;
	for (std::string r; std::getline(regels, r); alle++) {
		const size_t a = r.find('\t'), b = r.find('\t', a + 1), c = r.rfind('\t');
		const std::string naam = r.substr(0, a);
		if (eigen::nette_bootnaam(naam) == r.substr(a + 1, b - a - 1) && eigen::bootnaam_oordeel(&filter, naam) == r.substr(b + 1, c - b - 1) && eigen::nummer_mag(naam) == (r.substr(c + 1) == "1")) continue;
		if (anders++ < 5) std::printf("  anders: %s -> %s\n", r.c_str(), eigen::bootnaam_oordeel(&filter, naam).c_str());
	}
	if (alle) kijk(anders == 0, std::to_string(alle) + " bootnamen en nummers, " + std::to_string(anders) + " anders dan Godot");
	std::istringstream kleuren(bestand(map + "/zeiler_godot.txt"));
	double ergst = 0.0;
	eigen::Zeiler z;
	alle = 0;
	while (kleuren >> z.huid >> z.haar >> z.jas >> z.broek) {
		for (int d = 0; d < eigen::MENSDELEN; d++, alle++) {
			double r = 0, g = 0, b = 0;
			kleuren >> r >> g >> b;
			if (d == eigen::HAARDOS) continue;      // het plaatje van het haar is hier lichter dan in Godot (maak_mens.py)
			const eigen::Tint t = eigen::tint(z, static_cast<eigen::MensDeel>(d));
			ergst = std::fmax(ergst, std::fmax(std::fabs(t.r - r), std::fmax(std::fabs(t.g - g), std::fabs(t.b - b))));
		}
	}
	if (alle) kijk(ergst < 0.001, "de verf van je zeiler als in Godot, scheelt " + std::to_string(ergst));
}
}

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	const std::string spel = argv[1], map = argc > 2 ? argv[2] : "";
	VletSpel s;
	const std::string weg = s.laad([&](const char* naam) { return lees_los(spel, naam); });
	kijk(weg.empty(), "het spel laadt " + weg);
	if (!weg.empty()) return 1;
	vlet(s);
	zeiler(s);
	nieuweling(s);
	bewaren(s);
	naast_godot(spel, map);
	std::printf(mis ? "FOUT: %d dingen bij Mijn Vlet kloppen niet\n" : "Mijn Vlet en Jouw zeiler kloppen.\n", mis);
	return mis != 0;
}
