// De vlagen op het water: verschil tussen ruw en rustig te zien, gelijk aan de vlaag die de boot voelt, en wat ze per beeld kosten.
#include <chrono>
#include <cmath>
#include <cstdio>
#include <vector>

#include "lees_los.h"
#include "vlet_binnen.h"

using namespace vletspel;

/// Een vlaag loopt elk beeld een stukje verder: nergens blijft het veld staan om daarna te springen, en het klopt met de vlaag op de boot.
static bool loopt_door(const std::string& spel) {
	VletSpel s;      // een eigen spel: de tests hierna rekenen op de klok en de plek van het andere
	s.laad([&](const char* naam) { return lees_los(spel, naam); });
	s.zet_windkracht(5.0);
	for (int i = 0; i < 5; i++) s.verder(1.0 / 60.0, Invoer());      // het eerste beeld van een nieuw spel staat stil
	std::vector<float> was = s.golven(0.0, 0.0).veld;
	double sprong = 0.0, gewoon = 0.0, stil = 1e9;
	for (int i = 0; i < 180; i++) {
		s.verder(1.0 / 60.0, Invoer());
		const std::vector<float>& nu = s.golven(0.0, 0.0).veld;
		double som = 0.0;
		for (size_t k = 2; k < nu.size(); k += 4) som += std::fabs(nu[k] - was[k]);
		som /= static_cast<double>(nu.size() / 4);
		sprong = std::fmax(sprong, som);
		stil = std::fmin(stil, som);
		gewoon += som / 180.0;
		was = nu;
	}
	const bool ok = gewoon > 1e-5 && sprong < 2.0 * gewoon && stil > 0.3 * gewoon;
	std::printf("%s vlagen lopen door: per beeld %.5f, kleinste %.5f, grootste %.5f\n", ok ? "[GOED]" : "[FOUT]", gewoon, stil, sprong);
	return ok;
}

/// Harder dan windkracht 6 gaat niet, en bij harde wind zijn de golven iets hoger dan de groeiformule zegt.
static bool harde_wind(const std::string& spel) {
	VletSpel s;
	s.laad([&](const char* naam) { return lees_los(spel, naam); });
	const auto hoog = [&](double bft) {
		s.zet_windkracht(bft);
		s.verder(1.0 / 60.0, Invoer());
		const std::vector<float>& v = s.golven(0.0, 0.0).veld;
		float h = 0.0f;
		for (size_t k = 0; k < v.size(); k += 4) h = std::fmax(h, v[k]);
		return static_cast<double>(h);
	};
	const double vier = hoog(4.0), vijf = hoog(5.0), zes = hoog(6.0), acht = hoog(8.0), hoogste = s.meters().windkracht;
	Invoer in;
	in.windkracht = 1;
	s.verder(1.0 / 60.0, in);
	s.verder(1.0 / 60.0, Invoer());
	const bool ok = vier > 0.10 && vijf > 1.3 * vier && zes > 1.3 * vijf && zes < 0.30 && acht == zes && hoogste == 6.0 && s.meters().windkracht == 6.0;
	std::printf("%s golven bij windkracht 4, 5 en 6: %.3f, %.3f en %.3f m; harder dan %.0f gaat niet\n", ok ? "[GOED]" : "[FOUT]", vier, vijf, zes, hoogste);
	return ok;
}

int test_vlagen(VletSpel& s, const std::string& spel) {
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
	const bool ok = laag >= 0.3 && laag < 0.8 && hoog > 1.2 && hoog <= 1.8 && w.versie - was == 161 && erg < 1e-6;
	std::printf("%s vlagen: van %.2f tot %.2f keer de wind, water %.2f ms per beeld, verschil met de vlaag op de boot %.0e\n", ok ? "[GOED]" : "[FOUT]", laag, hoog, ms, erg);
	return (ok ? 0 : 1) + (loopt_door(spel) ? 0 : 1) + (harde_wind(spel) ? 0 : 1);
}
