// Vaart een wedstrijd met alleen computerboten: past elke baan bij elke wind, starten ze na de toeter,
// blijven ze van elkaar af en komen ze binnen?
//   test_race <map van het spel> <baan 0..2> <wind in graden> [boten] [wind in m/s] [spoor]
#include <cstdio>

#include "../spel/lees_los.h"
#include "../spel/plas.h"
#include "race.h"
#include "race_baan.h"

using namespace wedstrijd;

static constexpr double DICHTST = 2.0;      // m tussen de middens: dichterbij is bijna een botsing

int main(int argc, char** argv) {
	if (argc < 4) return 2;
	const std::string spel = argv[1];
	Plas plas;
	if (!plas.lees(vletspel::lees_los(spel, "plas.json"))) return 2;
	std::vector<Steiger> vast;
	const Variant scene = Variant::lees_json(vletspel::lees_los(spel, "scene.json"));
	for (const Variant& v : scene["obstakels"])
		vast.push_back({Vector2(getal(v[0]), getal(v[1])), Vector2(getal(v[2]), getal(v[3])), getal(v[4])});
	const double van = deg_to_rad(std::atof(argv[3]));
	const Baan b = race_baan(static_cast<RaceSoort>(std::atoi(argv[2])), plas, [&](const Vector2& p) {
		for (const Steiger& s : vast) if (afstand_lijnstuk(p, s.a, s.b) < s.r + 8.0) return true;
		return false;
	}, plas.vertrek, van);
	if (!b.fout.empty()) {
		std::printf("[FOUT] %s bij wind %s: %s\n", argv[2], argv[3], b.fout.c_str());
		return 1;
	}
	EnvState env;
	env.wind_base_from = env.wind_from = van;
	env.wind_speed = argc > 5 ? std::atof(argv[5]) : 10.5;
	env.gust_enabled = false;
	env.reset_rng(3);
	plas.koppel(env);
	Race race(b, argc > 4 ? std::atoi(argv[4]) : 3, env, &plas);
	const Vaartuig weg{"Jij", Vector2(5000.0, 0.0), Vector2(), 0.0};
	double dichtst = 1e9, t = 0.0;
	const auto klaar = [&] {
		for (const auto& a : race.boten) if (!a.loop->af()) return false;
		return true;
	};
	for (int i = 0; t < 3600.0 && !klaar(); i++, t += 1.0 / 60.0) {
		race.stap(1.0 / 60.0, weg);
		env.sim_time += 1.0 / 60.0;
		for (size_t p = 0; p < race.boten.size(); p++)
			for (size_t q = 0; q < p; q++)
				if (!race.boten[p].loop->af() && !race.boten[q].loop->af()) dichtst = std::min(dichtst, race.boten[p].schipper.boot.plek().distance_to(race.boten[q].schipper.boot.plek()));
		if (argc > 6 && i % 900 == 0) {
			std::printf("%4.0f", t);
			for (const auto& a : race.boten) std::printf("  p%d (%.0f,%.0f) %.1f m/s%s", static_cast<int>(a.loop->volgende), getal(a.schipper.boot.plek().x), getal(a.schipper.boot.plek().y), a.schipper.boot.snelheid().length(), std::isfinite(a.schipper.wijk_koers) ? "!" : "");
			std::printf("\n");
		}
	}
	int binnen = 0;
	std::string tijden;
	for (const auto& a : race.boten) {
		binnen += a.tijd >= 0.0;
		tijden += "  " + a.naam + " " + (a.tijd >= 0.0 ? tijd_tekst(a.tijd) : "niet binnen, bij " + std::to_string(a.loop->volgende)) + " (straf " + std::to_string(static_cast<int>(a.loop->straf)) + ", start " + std::to_string(static_cast<int>(a.loop->begin_t)) + ")";
	}
	const bool goed = binnen == static_cast<int>(race.boten.size()) && dichtst >= DICHTST;
	std::printf("[%s] %s, wind %s: dichtste %.1f m%s\n", goed ? "GOED" : "FOUT", b.id.c_str(), argv[3], dichtst, tijden.c_str());
	return goed ? 0 : 1;
}
