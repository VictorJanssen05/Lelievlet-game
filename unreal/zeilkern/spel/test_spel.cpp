// Legt VletSpel naast het Godot-spel (unreal/gereedschap/meetspel.gd): elk onderdeel, beide zeilen en het water.
//   test_spel <map van het spel> <map met spel_godot.json>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <map>
#include <sstream>

#include "../bron/gd.h"
#include "geluid.h"
#include "lees_los.h"
#include "test_bemanning.h"
#include "test_rijder.h"
#include "vlet_spel.h"

using namespace vletspel;

static std::string lees(const std::string& naam) {
	std::ifstream f(naam, std::ios::binary);
	std::stringstream s;
	s << f.rdbuf();
	return s.str();
}

static void erbij(std::vector<double>& r, const Punt& p) { r.insert(r.end(), {p.x, p.y, p.z}); }
static std::vector<double> rij(const Houding& h) {
	std::vector<double> r;
	for (const Punt& p : {h.x, h.y, h.z, h.plek}) erbij(r, p);
	return r;
}

/// De vaart van vergelijk, zonder iets na te kijken: de tests hierna beginnen waar hij eindigt.
static void vaar_uit(VletSpel& s) {
	for (int i = 0; i <= 600; i++) {
		Invoer in;
		in.automaat = true;
		in.koers_doel = 80.0;
		in.hijs_groot = in.zwaard = i == 300;
		s.verder(1.0 / 60.0, in);
	}
}

/// Vaart 10 s met de stuurautomaat en legt drie standen naast die van Godot. Geeft het aantal verschillen.
int vergelijk(VletSpel& s, const zeil::Variant& goud) {
	const double grens = 1e-4;      // m
	int mis = 0;
	int64_t nr = 0;
	for (int i = 0; i <= 600; i++) {
		Invoer in;
		in.automaat = true;
		in.koers_doel = 80.0;
		in.hijs_groot = in.zwaard = i == 300;
		s.verder(1.0 / 60.0, in);
		if (s.laatste_stappen() != 1) { std::printf("[FOUT] %d stappen in een beeld\n", s.laatste_stappen()); return 1; }
		if (i != 300 && i != 341 && i != 600) continue;      // het beeld loopt een stap achter op de berekening
		std::map<std::string, std::vector<double>> ik;
		ik["boot"] = rij(s.boot());
		for (int d = GIEK; d <= VAAN; d++) if (!s.model(static_cast<Deel>(d)).empty()) ik[DEEL_NAAM[d]] = rij(s.deel(static_cast<Deel>(d)));
		for (size_t k = 0; k < 4; k++) ik["lijn" + std::to_string(k)] = rij(s.lijnen()[k]);
		for (const Punt& p : s.zeil(0).punten) erbij(ik["grootzeil"], p);
		for (const Punt& p : s.zeil(1).punten) erbij(ik["fok"], p);
		for (int k = 0; k < 20; k++) ik["water"].push_back(s.waterhoogte(-250.0 + k * 17.0, -300.0 + k * 11.0));
		for (const auto& e : ik) {
			const zeil::Variant& g = goud["standen"][nr][e.first.c_str()];
			double erg = g.size() == static_cast<int64_t>(e.second.size()) ? 0.0 : 1e9;
			for (int64_t k = 0; k < g.size() && erg < 1e9; k++) erg = std::fmax(erg, std::fabs(zeil::getal(g[k]) - e.second[static_cast<size_t>(k)]));
			if (!(erg <= grens)) mis++;
			std::printf("%s stand %d %-10s %.1e\n", erg <= grens ? "[GOED]" : "[FOUT]", static_cast<int>(nr), e.first.c_str(), erg);
		}
		nr++;
	}
	return mis;
}

int test_doek(const std::string& spel);      // test_doek.cpp
int test_schoot(const std::string& spel);
int test_vlaggen(const std::string& spel, const std::string& uit);
int test_aanleggen(VletSpel& s);      // test_aanleggen.cpp
int test_lesscherm(VletSpel& s);      // test_lesscherm.cpp
int test_baanscherm(VletSpel& s);     // test_baanscherm.cpp
int test_bouwen(VletSpel& s);         // test_bouwen.cpp
int test_wedstrijd(VletSpel& s);      // test_wedstrijd.cpp
int test_wijzer();                    // test_wijzer.cpp
int test_wal(VletSpel& s, const std::string& spel);      // wal/test_wal.cpp
int test_groei(const VletSpel& s, const std::string& plaat);      // wal/test_groei.cpp
int test_motorvaart(VletSpel& s);
int test_sleep(VletSpel& s);
int test_dek(VletSpel& s);
int test_helling(VletSpel& s, const std::string& map);
int test_walscouts(VletSpel& s); int test_buurman(VletSpel& s); int test_praters(VletSpel& s);
int test_drenkeling(VletSpel& s); int test_loefkant(VletSpel& s); int test_botsen(VletSpel& s); int test_duwen(VletSpel& s);
int test_voordoen(VletSpel& s, const std::string& les);
int test_wachtschip(VletSpel& s); int test_ankeren(VletSpel& s); int test_uitleg(const std::string& spel);
int test_instellen(VletSpel& s);
int test_bedienen(VletSpel& s); int test_tips(VletSpel& s);
int test_minikaart(VletSpel& s);
int test_vrij(VletSpel& s);
int test_zwanen(const std::string& spel);
int test_sluisgast(const std::string& spel);
int test_sluisram(const std::string& spel);
int test_sluiskijkers(const std::string& spel);
int test_sluislijnen(const std::string& spel);
int test_overboord(const std::string& spel); int test_altijd(VletSpel& s);
int test_wrikken(const std::string& spel);
int test_roeien(const std::string& spel); int test_hozen(const std::string& spel); int test_zwaardhand(const std::string& spel); int test_stootwillen(const std::string& spel); int test_gewicht(const std::string& spel, int welke);
int test_avontuursluis(const std::string& spel);
int test_uitwijken(), test_ribgevoel(VletSpel& s);
int test_effect(VletSpel& s, const std::string& plaat);
int test_pad(VletSpel& s);           // test_pad.cpp
int test_wiel_muis(VletSpel& s);     // test_wiel_muis.cpp
int test_pad_ander();                // test_pad_ander.cpp
int test_harderhaven(const std::string& spel);
int test_klanken(const std::string& spel);
int test_hekschuif(Hekgolf h);            // test_hekschuif.cpp
int test_vlagen(VletSpel& s, const std::string& spel), test_hemel();
int test_onderweg(const std::string& spel);
int test_sluis(const std::string& spel);
int test_pontons(const std::string& spel, const std::string& alleen);
int test_film(const std::string& spel);
int test_schouw(VletSpel& s, const std::string& spel, const std::string& map);

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	const std::string spel = argv[1];
	VletSpel s;
	if (argc > 3 && std::string(argv[3]) == "harderhaven") return test_harderhaven(spel);
	if (argc > 3 && std::string(argv[3]) == "onderweg") return test_onderweg(spel);
	if (argc > 3 && std::string(argv[3]) == "sluis") return test_sluis(spel);
	if (argc > 3 && std::string(argv[3]) == "pontons") return test_pontons(spel, argc > 4 ? argv[4] : "");
	if (argc > 3 && std::string(argv[3]) == "film") return test_film(spel);
	if (argc > 3 && std::string(argv[3]) == "vlaggen") return test_vlaggen(spel, std::string(argv[2]) + "/vlaggen.json");
	if (argc > 3 && std::string(argv[3]) == "doek") return test_doek(spel);
	if (argc > 3 && std::string(argv[3]) == "schoot") return test_schoot(spel);
	if (argc > 3 && std::string(argv[3]) == "uitleg") return test_uitleg(spel);
	if (argc > 3 && std::string(argv[3]) == "klank") return test_klanken(spel);
	const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); });
	if (!fout.empty()) { std::printf("niet gelezen: %s\n", fout.c_str()); return 2; }
	if (argc > 3 && std::string(argv[3]) == "motor") return test_motorvaart(s);
	if (argc > 3 && std::string(argv[3]) == "sleep") return test_sleep(s);
	if (argc > 3 && std::string(argv[3]) == "dek") return test_dek(s);
	if (argc > 3 && std::string(argv[3]) == "helling") return test_helling(s, argv[2]);
	if (argc > 3 && std::string(argv[3]) == "avontuur") return test_wachtschip(s);
	if (argc > 3 && std::string(argv[3]) == "ankeren") return test_ankeren(s);
	if (argc > 3 && std::string(argv[3]) == "walscouts") return test_walscouts(s); if (argc > 3 && std::string(argv[3]) == "buurman") return test_buurman(s); if (argc > 3 && std::string(argv[3]) == "praters") return test_praters(s);
	if (argc > 3 && std::string(argv[3]) == "drenkeling") return test_drenkeling(s);
	if (argc > 3 && std::string(argv[3]) == "loefkant") return test_loefkant(s);
	if (argc > 3 && std::string(argv[3]) == "botsen") return test_botsen(s);
	if (argc > 3 && std::string(argv[3]) == "duwen") return test_duwen(s);
	if (argc > 4 && std::string(argv[3]) == "voordoen") return test_voordoen(s, argv[4]);
	if (argc > 3 && std::string(argv[3]) == "pad") return test_pad(s) + test_wiel_muis(s) + test_pad_ander();
	if (argc > 3 && std::string(argv[3]) == "effect") return test_effect(s, std::string(argv[2]) + "/schroefwater.ppm");
	if (argc > 3 && std::string(argv[3]) == "vrij") return test_vrij(s);
	if (argc > 3 && std::string(argv[3]) == "zwanen") return test_zwanen(spel);
	const struct { const char* naam; int (*test)(const std::string&); } los[] = {{"avontuursluis", test_avontuursluis}, {"sluisgast", test_sluisgast}, {"sluisram", test_sluisram}, {"sluiskijkers", test_sluiskijkers},
		{"sluislijnen", test_sluislijnen}, {"overboord", test_overboord}, {"wrikken", test_wrikken}, {"roeien", test_roeien}};
	if (argc > 3 && std::string(argv[3]) == "altijd") return test_altijd(s);
	for (const auto& l : los) if (argc > 3 && std::string(argv[3]) == l.naam) return l.test(spel);
	if (argc > 3 && std::string(argv[3]) == "hozen") return test_hozen(spel) + test_zwaardhand(spel) + test_stootwillen(spel); else if (argc > 3 && std::string(argv[3]) == "gewicht") return test_gewicht(spel, argc > 4 ? std::atoi(argv[4]) : 0);
	if (argc > 3 && std::string(argv[3]) == "tips") return test_tips(s) + test_ribgevoel(s) + test_minikaart(s);
	if (argc > 3 && std::string(argv[3]) == "instellen") return test_instellen(s) + test_bedienen(s);
	if (argc > 3 && std::string(argv[3]) == "bouwen") return test_bouwen(s);
	if (argc > 3 && std::string(argv[3]) == "schouw") return test_schouw(s, spel, argv[2]);
	if (argc > 3 && std::string(argv[3]) == "groei") return test_groei(s, std::string(argv[2]) + "/groei.ppm");
	if (argc > 3 && std::string(argv[3]) == "hemel") return test_hemel();
	if (argc > 3 && std::string(argv[3]) == "wal") return test_wal(s, spel);
	if (argc > 3) return test_lesscherm(s) + test_baanscherm(s) + test_bouwen(s) + test_wedstrijd(s) + test_wijzer();      // alleen de schermen
	const zeil::Variant goud = zeil::Variant::lees_json(lees(std::string(argv[2]) + "/spel_godot.json"));
	int mis = 0;
	{
		VletSpel recht(true);
		recht.laad([&](const char* n) { return lees_los(spel, n); });
		mis += vergelijk(recht, goud);
	}
	mis += test_doek(spel) + test_schoot(spel);
	mis += test_vlaggen(spel, "") + test_zwanen(spel) + test_hemel();
	vaar_uit(s);
	mis += test_vlagen(s, spel);
	mis += toets_rijder(spel + "/unreal/LelievletUnreal/Bron");
	mis += toets_bemanning(lees(spel + "/unreal/LelievletUnreal/Bron/aan_boord.json"), lees(spel + "/unreal/LelievletUnreal/Bron/aan_boord.bin"), lees(spel + "/unreal/LelievletUnreal/Bron/te_voet.json"), lees(spel + "/unreal/LelievletUnreal/Bron/te_voet.bin"), lees(spel + "/unreal/LelievletUnreal/Bron/gebaren.json"), lees(spel + "/unreal/LelievletUnreal/Bron/gebaren.bin"));
	// de golf achter de boot: zelfde bocht als in meetspel.gd, en het net moet gelijk zijn aan losse punten
	{
		Hekgolf hek;
		const zeil::Variant kop = zeil::Variant::lees_json(lees(spel + "/data/kielzog.json"));
		const zeil::Variant& v = kop["boten"]["vlet"];
		const auto g = [](const zeil::Variant& w) { return zeil::getal(w); };
		bool ok = hek.lees(lees(spel + "/data/kielzog.bin"), static_cast<int>(g(kop["nx"])), static_cast<int>(g(kop["ny"])), g(kop["x0"]), g(kop["dx"]), g(kop["stap"]),
				static_cast<int>(g(v["laag"])), static_cast<int>(g(v["lagen"])), g(v["v0"]));
		double x = 0.0, z = 0.0, t = 0.0, bx = 0.0, bz = 0.0, erg = 0.0, hoog = 0.0, net = 0.0;
		for (int i = 0; i < 1200; i++) {
			const double koers = 0.12 * t, vaart = t < 15.0 ? 2.4 : 1.3, vx = std::cos(koers) * vaart, vz = std::sin(koers) * vaart;
			hek.volg(x, z, vx, vz, t);
			bx = x; bz = z;
			x += vx / 60.0; z += vz / 60.0; t += 1.0 / 60.0;
		}
		const zeil::Variant& goed = goud["hekgolf"];
		ok = ok && goed.size() == 400;
		for (int k = 0; ok && k < 400; k++) {
			const double h = hek.hoogte(bx - 24.0 + (k % 20) * 1.7, bz - 16.0 + (k / 20) * 1.7);
			erg = std::fmax(erg, std::fabs(h - g(goed[k])));
			hoog = std::fmax(hoog, std::fabs(h));
		}
		hek.begin();
		const auto toen = std::chrono::steady_clock::now();
		for (int n = 0; n < Hekgolf::BLOKKEN; n++) hek.blok(n);
		hek.klaar();
		const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - toen).count();
		for (int j = 40; j < Hekgolf::N - 40; j += 7) {
			for (int i = 40; i < Hekgolf::N - 40; i += 7) {
				net = std::fmax(net, std::fabs(hek.veld()[static_cast<size_t>((j * Hekgolf::N + i) * 4)] - hek.hoogte(hek.hoek_x() + i * Hekgolf::TEXEL, hek.hoek_z() + j * Hekgolf::TEXEL)));
			}
		}
		mis += test_hekschuif(hek);
		// een tweede boot 8 m ernaast: op het net staan nu de golven van allebei
		Hekgolf ander;
		ander.neem_patroon(hek);
		for (int i = 0; i < 600; i++) ander.volg(bx + 8.0, bz + (i - 600) * 0.04, 0.0, 2.4, t - (600 - i) / 60.0);
		hek.zet_buren({&ander});
		hek.volg(bx, bz, 0.0, 0.0, t + 0.1);
		hek.begin();
		for (int n = 0; n < Hekgolf::BLOKKEN; n++) hek.blok(n);
		hek.klaar();
		double samen = 0.0, erbij = 0.0;
		for (int j = 40; j < Hekgolf::N - 40; j += 7) {
			for (int i = 40; i < Hekgolf::N - 40; i += 7) {
				const double px = hek.hoek_x() + i * Hekgolf::TEXEL, pz = hek.hoek_z() + j * Hekgolf::TEXEL, bij = ander.hoogte(px, pz);
				samen = std::fmax(samen, std::fabs(hek.veld()[static_cast<size_t>((j * Hekgolf::N + i) * 4)] - hek.hoogte(px, pz) - bij));
				erbij = std::fmax(erbij, std::fabs(bij));
			}
		}
		ok = ok && samen < 1e-4 && erbij > 0.01;
		std::printf("       met een boot ernaast: zijn golf %.3f m, verschil met de som %.1e m\n", erbij, samen);
		// naast de lange Avontuur begint de V bij de boeg: 6 m opzij van zijn voorste helft is het water nog vlak
		const zeil::Variant& av = kop["boten"]["avontuur"];
		ok = hek.lees(lees(spel + "/data/kielzog.bin"), static_cast<int>(g(kop["nx"])), static_cast<int>(g(kop["ny"])), g(kop["x0"]), g(kop["dx"]), g(kop["stap"]), static_cast<int>(g(av["laag"])), static_cast<int>(g(av["lagen"])), g(av["v0"])) && ok;
		hek.vergeet();
		hek.volg(0.0, 0.0, 2.8, 0.0, t);
		for (int k = 0; k < 40; k++) ok = ok && std::fabs(hek.hoogte(2.0 + 0.25 * k, 6.0)) < 0.02;
		ok = ok && erg < 5e-4 && net < 1e-4 && hoog > 0.01;
		if (!ok) mis++;
		std::printf("%s hekgolf: hoogste %.3f m, verschil met Godot %.1e m, net %.1e m, heel net %.1f ms op een kern\n", ok ? "[GOED]" : "[FOUT]", hoog, erg, net, ms);
	}
	// achter het startmenu vaart de vlet 60 s vanzelf: bij elke wind uit het menu droog en vrij van de wal
	for (int bft = 2; bft <= 6; bft++) {
		s.zet_windkracht(bft);
		s.zet_start(-283.0, -351.0, 73.0);
		bool vrij = true;
		double hard = 0.0;
		for (int i = 0; i < 60 * 60; i++) {
			Invoer in;
			in.automaat = true;
			in.koers_doel = 73.0;
			s.verder(1.0 / 60.0, in);
			vrij = vrij && !s.meters().aan_de_grond && !s.meters().vol;
			hard = std::fmax(hard, s.meters().vaart_kn);
		}
		vrij = vrij && hard > 0.8 && std::fabs(s.meters().windkracht - bft) < 1e-9;
		if (!vrij) mis++;
		std::printf("%s menu, windkracht %d: hoogstens %.1f knopen, %.0f kg water\n", vrij ? "[GOED]" : "[FOUT]", bft, hard, s.meters().water_kg);
	}
	s.zet_windkracht(4.0);
	mis += test_aanleggen(s) + test_groei(s, "") + test_motorvaart(s) + test_sleep(s) + test_dek(s) + test_helling(s, argv[2]) + test_wachtschip(s) + test_pad(s) + test_wiel_muis(s) + test_pad_ander() + test_uitleg(spel) + test_instellen(s) + test_bedienen(s) + test_tips(s) + test_ribgevoel(s) + test_minikaart(s) + test_uitwijken() + test_vrij(s);      // wal, harderhaven, klank, onderweg, walscouts en de sluizen draait test.sh ernaast
	mis += test_lesscherm(s);
	mis += test_baanscherm(s);
	mis += test_bouwen(s);
	mis += test_wedstrijd(s) + test_wijzer();
	// tegen de steiger van Maasgroep 18 varen: hij ligt stil met de boeg ertegen (daarna schuift hij erlangs)
	s.zet_start(-515.0, -62.0, 270.0);
	double west = 1e9, snelst = 0.0, hardst = 0.0;
	int klappen = 0;
	Geluid geluid;
	for (int i = 0; i < 60 * 12; i++) {
		Invoer in;
		in.automaat = true;
		in.koers_doel = 270.0;
		s.verder(1.0 / 60.0, in);
		west = std::fmin(west, s.boot().plek.x);
		snelst = std::fmax(snelst, s.meters().vaart_kn);
		geluid.volg(1.0 / 60.0, s.meters().schijn_ms, s.meters().vaart_ms, s.meters().klap_ms);
		hardst = std::fmax(hardst, s.meters().klap_ms);
		if (geluid.tik > 0.0 || geluid.dreun > 0.0) klappen++;
	}
	const bool goed = west > -531.0 && west < -522.0 && snelst > 1.5 && s.meters().vaart_kn < 1.0;
	if (!goed) mis++;
	std::printf("%s steiger: verste punt x %.1f, vaart hoogstens %.1f, na afloop %.1f knopen\n", goed ? "[GOED]" : "[FOUT]", west, snelst, s.meters().vaart_kn);
	const bool hoorbaar = hardst > 0.5 && klappen >= 1 && klappen <= 48 && geluid.wind > 0.0 && geluid.water > 0.0;
	if (!hoorbaar) mis++;
	std::printf("%s klap: hardste %.2f m/s, %d keer te horen in 12 s\n", hoorbaar ? "[GOED]" : "[FOUT]", hardst, klappen);
	// zo hard als in Godot (SailingAudio): wind, water, klap en het deel van de dreun
	double scheef = goud["geluid"].size() == 20 ? 0.0 : 1e9;
	for (int k = 0; k < 20 && scheef < 1.0; k++) {
		const double v = k * 0.8;
		const double ik[4] = {Geluid::wind_doel(v), Geluid::water_doel(v * 0.3), Geluid::klap_sterkte(v * 0.15), Geluid::dreun_deel(v * 0.15)};
		for (int n = 0; n < 4; n++) scheef = std::fmax(scheef, std::fabs(ik[n] - zeil::getal(goud["geluid"][k][n])));
	}
	if (scheef > 1e-6) mis++;
	std::printf("%s geluid: verschil met Godot %.1e\n", scheef <= 1e-6 ? "[GOED]" : "[FOUT]", scheef);
	std::printf("%d fout\n", mis);
	return mis > 0;
}
