// Legt de computer aan bij een steiger die een speler zelf neerzet? Acht keer per ligging, elke keer vanaf een andere kant.
// De plek is open water midden op de Kralingse Plas, met de echte berekening van de boot.
//   test_aanleg <map van het spel> <windkracht> <graden van de wind> <hoger|lager> <zo vaak moet het lukken>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>

#include "../spel/plas.h"
#include "baanloop.h"
#include "stuurautomaat.h"

using namespace wedstrijd;

static constexpr double WIND = 250.0;      // graden, waar hij vandaan komt
static constexpr double AFSTAND_START = 110.0, DT = 1.0 / 60.0;

static std::string lees(const std::string& pad) {
	std::ifstream f(pad, std::ios::binary);
	std::ostringstream s;
	s << f.rdbuf();
	return s.str();
}

/// Een parkoers met een startlijn en een steiger, in het formaat van data/courses. De start ligt op `peiling` graden van de steiger.
static std::string parkoers(int kracht, double hoek, bool lager, double peiling) {
	const double p = deg_to_rad(peiling), dwars = std::cos(deg_to_rad(peiling + 180.0 - WIND - 90.0)) >= 0.0 ? 90.0 : -90.0;
	const double koers = fposmod(WIND + dwars, 360.0), k = deg_to_rad(koers);
	char uit[1500];
	std::snprintf(uit, sizeof uit,
			R"({"id":"X","name":"x","tier":9,"order":0,"description":"","anchor":"start","wind":{"from_deg":%f,"bft":%d,"seed":1},)"
			R"("start":{"x":0,"z":0,"heading_deg":%f},"gates":[{"type":"start","x":%f,"z":%f,"heading_deg":%f,"width":28},)"
			R"({"type":"dock","x":%f,"z":%f,"heading_deg":%f,"side":"%s","length":8,"max_angle_deg":25,"bow_either_way":false}],)"
			R"("penalties":{"buoy_hit_s":5},"stars":{"3":100,"2":200,"1":600},"time_limit_s":600})",
			WIND, kracht, koers, std::sin(k) * 13.0, -std::cos(k) * 13.0, koers, -std::sin(p) * AFSTAND_START, std::cos(p) * AFSTAND_START,
			fposmod(WIND + hoek, 360.0), (hoek > 0.0) != lager ? "port" : "starboard");
	return uit;
}

static bool vaart(const Baan& baan, Plas& plas, const Variant& model_fys, ModelData& model, double& tijd) {
	EnvState env;
	env.wind_base_from = env.wind_from = baan.wind_van;
	env.wind_speed = baan.wind;
	env.reset_rng(1);
	env.gust_enabled = false;
	plas.koppel(env);
	BoatPhysics boot;
	boot.load_config(model_fys);
	boot.init_geometry(model);
	for (const Steiger& s : baan.steigers) boot.obstacles.append(Variant::boek({{"a", s.a}, {"b", s.b}, {"r", s.r}}));
	boot.reset_state(baan.start.x, baan.start.y, baan.koers);
	BaanLoop loop(baan, [](const std::string&, const std::string&) {});
	Stuurautomaat schipper;
	const double duur = baan.wind < 3.5 ? 600.0 : 400.0;      // s; bij windkracht 2 haalt hij maar 0,75 m/s
	for (tijd = 0.0; !loop.af() && tijd < duur;) {
		env.wind_from = env.wind_base_from + 0.07 * std::sin(env.sim_time / 47.0) + 0.04 * std::sin(env.sim_time / 13.7 + 1.0);
		const int64_t klappen = boot.impact_count;
		boot.step(schipper.stuur(loop.doel(), Vector2(boot.pos.x, boot.pos.z), boot, env, DT), env, &plas, DT);
		if (boot.impact_count > klappen) loop.klap(boot.impact_speed, boot.impact_kind, boot.impact_point);
		env.sim_time += DT;
		tijd += DT;
		const Vector3 voor = boot.get_forward_xz();
		loop.volg(Vector2(boot.pos.x, boot.pos.z), Vector2(voor.x, voor.z), tijd);
	}
	return loop.stand == BaanLoop::BINNEN;
}

int main(int argc, char** argv) {
	if (argc < 6) return 2;
	const std::string spel = argv[1];
	const int kracht = std::atoi(argv[2]), nodig = std::atoi(argv[5]);
	const double hoek = std::atof(argv[3]);
	const bool lager = std::string(argv[4]) == "lager";
	Plas plas;
	plas.lees(lees(spel + "/data/plas.json"));
	ModelData model;
	model.lees(lees(spel + "/data/lelievlet.json"));
	const Variant fys = Variant::lees_json(lees(spel + "/data/vlet_physics.json"));
	int gelukt = 0;
	std::string tijden;
	for (int i = 0; i < 8; i++) {
		const double peiling = i * 45.0, p = deg_to_rad(peiling);
		const Baan baan = Baan::lees(Variant::lees_json(parkoers(kracht, hoek, lager, peiling)), Vector2(std::sin(p), -std::cos(p)) * AFSTAND_START, &plas);
		if (!baan.fout.empty()) {
			std::printf("FOUT: %s\n", baan.fout.c_str());
			return 1;
		}
		double tijd = 0.0;
		const bool goed = vaart(baan, plas, fys, model, tijd);
		gelukt += goed;
		tijden += goed ? " " + std::to_string(int(tijd)) : " -";
	}
	std::printf("%s aanleggen, windkracht %d, %s wal, %.0f graden van de wind: %d van 8 (seconden:%s)\n", gelukt >= nodig ? "GOED" : "FOUT", kracht,
			lager ? "lager" : "hoger", hoek, gelukt, tijden.c_str());
	return gelukt >= nodig ? 0 : 1;
}
