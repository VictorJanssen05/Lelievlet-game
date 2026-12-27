// Drukke proef voor uitwijken: drie boten op kruisende rondjes en een speler die stilligt, vanaf acht verschillende beginstanden.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <random>

#include "../boten/schipper.h"
#include "../wedstrijd/uitwijken.h"

using namespace zeil;
using namespace wedstrijd;

static constexpr double DT = 1.0 / 60.0, KIJK_S = 0.1;
static constexpr int BOTEN = 3, BEGINSTANDEN = 8, SECONDEN = 600;

struct Uitkomst { double dichtst = 1e9, vaart = 0.0; int ontmoetingen = 0; };

static void proef(unsigned zaad, double wind, Uitkomst& uit) {
	std::mt19937 toeval(zaad);
	const auto tussen = [&](double a, double b) { return a + (b - a) * (toeval() / 4294967296.0); };
	EnvState env;
	env.wind_speed = wind;
	env.wind_base_from = env.wind_from = tussen(0.0, GD_TAU);
	env.reset_rng(static_cast<int>(zaad));
	env.gust_enabled = false;
	std::array<boten::Schipper, BOTEN> s;
	for (int i = 0; i < BOTEN; i++) {
		const double x = tussen(-40, 40), z = tussen(-40, 40), r = tussen(50, 90), begin = tussen(0.0, GD_TAU), kant = i % 2 ? 1.0 : -1.0;
		std::vector<Vector2> route;
		for (int k = 0; k < 6; k++) route.push_back({x + std::cos(begin + kant * k * GD_TAU / 6.0) * r, z + std::sin(begin + kant * k * GD_TAU / 6.0) * r});
		const Vector2 hier = route.back(), langs = route.front() - hier;
		s[i].boot.rekenstap = DT;
		s[i].boot.leg(hier.x, hier.y, std::atan2(getal(langs.x), -getal(langs.y)));
		s[i].boot.u = 1.0;
		s[i].kijkt_uit = 2.5 * KIJK_S;
		s[i].route(route);
	}
	std::vector<Vaartuig> alle(BOTEN + 1);
	alle[BOTEN] = {"Jij", Vector2(0, 0), Vector2(0, 0), 1.0};
	bool dichtbij[BOTEN + 1][BOTEN + 1] = {};
	for (int n = 0; n < 60 * SECONDEN; n++) {
		env.sim_time += DT;
		std::vector<double> sturen;
		for (int i = 0; i < BOTEN; i++) {
			alle[i] = {"", s[i].boot.plek(), s[i].boot.snelheid(), s[i].boot.yaw()};
			sturen.push_back(s[i].stuurt);
		}
		if (n % 6 == 0) for (int i = 0; i < BOTEN; i++) s[i].wijk_koers = ruim_uitwijken(alle, i, {s[i].gewenst, s[i].wijk_koers, env.wind_from, sturen});
		for (int i = 0; i < BOTEN; i++) {
			std::vector<boten::Buur> buren;
			for (int j = 0; j <= BOTEN; j++) if (j != i) buren.push_back({alle[j].plek.x, alle[j].plek.y, alle[j].yaw});
			s[i].stap(env, nullptr, buren, DT);
			uit.vaart += s[i].boot.snelheid().length() / (60.0 * SECONDEN * BOTEN * BEGINSTANDEN);
		}
		if (n < 60 * 60) continue;      // de eerste minuut: ze kunnen vlak bij elkaar begonnen zijn
		for (int i = 0; i <= BOTEN; i++) for (int j = 0; j < i; j++) {
			const double d = alle[i].plek.distance_to(alle[j].plek);
			uit.dichtst = std::min(uit.dichtst, d);
			uit.ontmoetingen += d < 25.0 && !dichtbij[i][j];
			dichtbij[i][j] = d < 25.0;
		}
	}
}

int test_uitwijken() {
	int mis = 0;
	for (const double wind : {5.0, 7.0, 10.5}) {
		Uitkomst u;
		for (unsigned k = 0; k < BEGINSTANDEN; k++) proef(k, wind, u);
		const bool goed = u.dichtst > 4.0 && u.ontmoetingen > 25 && u.vaart > 1.0;
		mis += !goed;
		std::printf("%s uitwijken bij %.1f m/s wind: %d ontmoetingen, nooit dichterbij dan %.2f m, vaart %.2f m/s\n", goed ? "[GOED]" : "[FOUT]", wind, u.ontmoetingen, u.dichtst, u.vaart);
	}
	return mis;
}
