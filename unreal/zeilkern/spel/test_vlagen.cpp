// De vlagen op het water: verschil tussen ruw en rustig te zien, gelijk aan de vlaag die de boot voelt, en wat ze per beeld kosten.
#include <chrono>
#include <cmath>
#include <cstdio>

#include "vlet_binnen.h"

using namespace vletspel;

int test_vlagen(VletSpel& s) {
	const auto toen = std::chrono::steady_clock::now();
	const int was = s.golven(0.0, 0.0).versie;
	for (int i = 0; i < 160; i++) s.golven(0.0, 0.0);
	const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - toen).count() / 161.0;
	const Golfplaatjes& w = s.golven(0.0, 0.0);
	double laag = 9.0, hoog = 0.0;
	for (size_t i = 2; i < w.veld.size(); i += 4) {
		laag = std::fmin(laag, w.veld[i]);
		hoog = std::fmax(hoog, w.veld[i]);
	}
	EnvState env;
	float rij_[128];
	double erg = 0.0;
	for (int j = 0; j < 128; j++) {
		vlagenrij(env, -1190.625, 18.75, -1190.625 + j * 18.75, 700.0 * j, 128, rij_);
		for (int i = 0; i < 128; i++) erg = std::fmax(erg, std::fabs(rij_[i] - env.gust_raw(-1190.625 + i * 18.75, -1190.625 + j * 18.75, 700.0 * j)));
	}
	const bool ok = laag >= 0.3 && laag < 0.8 && hoog > 1.2 && hoog <= 1.8 && w.versie - was == 10 && erg < 1e-6;
	std::printf("%s vlagen: van %.2f tot %.2f keer de wind, water %.2f ms per beeld, verschil met de vlaag op de boot %.0e\n", ok ? "[GOED]" : "[FOUT]", laag, hoog, ms, erg);
	return ok ? 0 : 1;
}
