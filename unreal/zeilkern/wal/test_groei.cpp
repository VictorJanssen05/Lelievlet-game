// Wat er groeit: leest de groeikaart, telt de planten rond een paar plekken en kijkt of alles op het land of in de rietkraag staat.
#include <chrono>
#include <cmath>
#include <cstdio>
#include <set>

#include "../spel/vlet_spel.h"

using namespace vletspel;

/// plaat: hier komt een kaartje van 200 bij 200 m als ppm, of leeg.
int test_groei(const VletSpel& s, const std::string& plaat) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s %s: %.3f, %.3f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	const Groei& g = s.groei();
	const double VER[GROEI_LAGEN] = {260.0, 80.0, 45.0, 200.0};
	// een rondje langs de hele kaart: hoeveel staat er hooguit tegelijk
	long totaal[GROEI_SOORTEN] = {}, vakken = 0;
	double traagst = 0.0, laag = 9.0, hoog = -9.0;
	Vakplanten uit;
	for (int l = 0; l < GROEI_LAGEN; l++) {
		const GroeiLaag L = static_cast<GroeiLaag>(l);
		const int n = static_cast<int>(1200.0 / Groei::maat(L)), stap = l == OEVER ? 1 : 3;
		for (int j = -n; j < n; j += stap) {
			for (int i = -n; i < n; i += stap) {
				if (!g.iets(L, i, j)) continue;
				const auto toen = std::chrono::steady_clock::now();
				g.vak(L, i, j, uit);
				traagst = std::fmax(traagst, std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - toen).count());
				vakken++;
				for (int q = 0; q < GROEI_SOORTEN; q++) {
					totaal[q] += static_cast<long>(uit[q].size());
					for (const Plant& p : uit[q]) {
						if (l == OEVER) laag = std::fmin(laag, p.y);      // de polders liggen lager dan de plas
						hoog = std::fmax(hoog, p.hoog);
					}
				}
			}
		}
	}
	for (int q = 0; q < GROEI_SOORTEN; q++) meld(totaal[q] > 0, GROEI_NAAM[q], static_cast<double>(totaal[q]));
	meld(traagst < 60.0, "een vak uitrekenen (ms traagst, aantal vakken)", traagst, static_cast<double>(vakken));
	meld(laag > -0.35 && hoog < 5.0, "laagste voet langs het water en hoogste plant (m)", laag, hoog);
	// de drukste plek: alles wat er in beeld kan zijn
	double meest = 0.0, mx = 0.0, mz = 0.0;
	for (int z = -1000; z <= 1000; z += 200) {
		for (int x = -1000; x <= 1000; x += 200) {
			double n = 0.0;
			const int r = 4;
			for (int j = z / 80 - r; j <= z / 80 + r; j++) {
				for (int i = x / 80 - r; i <= x / 80 + r; i++) {
					if (!g.iets(OEVER, i, j) || Groei::afstand(OEVER, i, j, x, z) > VER[OEVER]) continue;
					g.vak(OEVER, i, j, uit);
					for (const auto& u : uit) n += static_cast<double>(u.size());
				}
			}
			if (n > meest) { meest = n; mx = x; mz = z; }
		}
	}
	meld(meest > 1000.0 && meest < 400000.0, "meeste planten aan de oever tegelijk", meest);
	std::printf("       bij %.0f, %.0f\n", mx, mz);
	double wei = 0.0;
	for (int z = -1000; z <= 1000; z += 100) {
		for (int x = -1000; x <= 1000; x += 100) {
			double n = 0.0;
			const int r = 7;
			for (int j = z / 40 - r; j <= z / 40 + r; j++) {
				for (int i = x / 40 - r; i <= x / 40 + r; i++) {
					if (!g.iets(WEI, i, j) || Groei::afstand(WEI, i, j, x, z) > VER[WEI]) continue;
					g.vak(WEI, i, j, uit);
					for (int s = planten::WEIDE; s < GROEI_SOORTEN; s++) n += static_cast<double>(uit[s].size());
				}
			}
			wei = std::fmax(wei, n);
		}
	}
	meld(wei > 5000.0 && wei < 80000.0, "meeste pollen gras in de wei tegelijk", wei);
	// langs de vaarroute, voorbij de kaart: gras vlak bij de grond van het land daar
	double strook = 0.0, onder = 99.0, boven = -99.0;
	for (int q = -25; q < 82; q++) {
		for (int p = -149; p < -30; p++) {
			g.vak(WEI, p, q, uit);
			for (int s = planten::WEIDE; s < GROEI_SOORTEN; s++) strook += static_cast<double>(uit[s].size());
			for (int s = planten::WEIDE; s < GROEI_SOORTEN; s++) for (const Plant& w : uit[s]) { onder = std::fmin(onder, w.y); boven = std::fmax(boven, w.y); }
		}
	}
	meld(strook > 50000.0 && onder > -5.0 && boven < 14.0, "pollen gras langs de vaarroute, laagste en hoogste (m)", onder, boven);
	std::printf("       %.0f pollen\n", strook);
	// vakken om je heen: van dichtbij naar ver, elk vak een keer
	std::set<std::pair<int, int>> al;
	double vorige = 0.0;
	bool volgorde = true;
	int i = 0, j = 0;
	while (al.size() < 500 && g.volgende(OEVER, mx, mz, VER[OEVER], [&](int a, int b) { return al.count({a, b}) > 0; }, i, j)) {
		const double d = Groei::afstand(OEVER, i, j, mx, mz);
		volgorde = volgorde && d >= vorige;
		vorige = d;
		al.insert({i, j});
	}
	meld(volgorde && al.size() > 3 && al.size() < 200, "vakken van dichtbij naar ver (aantal, m tot de verste)", static_cast<double>(al.size()), vorige);
	g.vak(OEVER, i, j, uit);
	const Vakplanten eerst = uit;
	g.vak(OEVER, i, j, uit);
	bool zelfde = true;
	for (int q = 0; q < GROEI_SOORTEN; q++) zelfde = zelfde && eerst[q].size() == uit[q].size() && (uit[q].empty() || eerst[q].back().x == uit[q].back().x);
	meld(zelfde, "een vak is elke keer hetzelfde");
	if (!plaat.empty()) {
		const int M = 1000;      // 20 cm per punt
		std::vector<uint8_t> beeld(static_cast<size_t>(M) * M * 3, 235);
		const uint8_t kleur[GROEI_LAGEN][3] = {{150, 190, 90}, {30, 110, 40}, {200, 225, 170}, {120, 170, 60}};
		for (int l = GROEI_LAGEN - 1; l >= 0; l--) {
			const GroeiLaag L = static_cast<GroeiLaag>(l);
			const double m = Groei::maat(L);
			for (int b = static_cast<int>(std::floor((mz - 100) / m)); b * m < mz + 100; b++) {
				for (int a = static_cast<int>(std::floor((mx - 100) / m)); a * m < mx + 100; a++) {
					g.vak(L, a, b, uit);
					for (int q = 0; q < GROEI_SOORTEN; q++) {
						for (const Plant& p : uit[q]) {
							const int px = static_cast<int>((p.x - mx + 100.0) * 5.0), pz = static_cast<int>((p.z - mz + 100.0) * 5.0);
							if (px < 0 || pz < 0 || px >= M || pz >= M) continue;
							uint8_t* k = &beeld[(static_cast<size_t>(pz) * M + static_cast<size_t>(px)) * 3];
							for (int c = 0; c < 3; c++) k[c] = kleur[l][c];
							if (q == planten::RIET) { k[0] = 170; k[1] = 120; k[2] = 30; }
							if (q == planten::LELIE) { k[0] = 40; k[1] = 60; k[2] = 220; }
							if (q == planten::HAZELAAR || q == planten::VLIER) { k[0] = 200; k[1] = 30; k[2] = 30; }
						}
					}
				}
			}
		}
		FILE* f = std::fopen(plaat.c_str(), "wb");
		std::fprintf(f, "P6\n%d %d\n255\n", M, M);
		std::fwrite(beeld.data(), 1, beeld.size(), f);
		std::fclose(f);
	}
	return mis;
}
