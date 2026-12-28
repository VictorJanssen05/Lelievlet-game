// Poortjes tegen de wind in, zoals iemand ze zelf neerzet: de stuurautomaat moet ze allemaal halen zonder een boei te raken.
//   test_kruisen <map van het spel> <graden van de wind> <m tot het poortje> <m breed> <wind in m/s>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>

#include "../spel/plas.h"
#include "baanloop.h"
#include "stuurautomaat.h"

using namespace wedstrijd;

static std::string lees(const std::string& pad) {
	std::ifstream f(pad, std::ios::binary);
	std::ostringstream s;
	s << f.rdbuf();
	return s.str();
}

int main(int argc, char** argv) {
	if (argc < 6) return 2;
	const std::string spel = argv[1];
	const double hoek = std::atof(argv[2]), ver = std::atof(argv[3]), breed = std::atof(argv[4]), wind = std::atof(argv[5]);
	constexpr double WIND_UIT = 225.0, TIJD = 600.0;
	Plas plas;
	if (!plas.lees(lees(spel + "/data/plas.json"))) return 2;
	// halve wind over de startlijn, dan het poortje, en de finish in dezelfde richting erachter
	const Vector2 begin(-60.0, -40.0), start = begin + richting_van(deg_to_rad(WIND_UIT + 90.0)) * 35.0, heen = richting_van(deg_to_rad(WIND_UIT + hoek)), poort = start + heen * ver;
	const auto lijn = [&](const char* soort, const Vector2& p) { return Variant::boek({{"type", soort}, {"x", getal(p.x)}, {"z", getal(p.y)}, {"width", breed}}); };
	const Baan baan = Baan::lees(Variant::boek({{"id", "KRUIS"}, {"anchor", Variant::boek({{"x", 0.0}, {"z", 0.0}})}, {"start", Variant::boek({{"x", getal(begin.x)}, {"z", getal(begin.y)}, {"heading_deg", WIND_UIT + 90.0}})},
			{"wind", Variant::boek({{"from_deg", WIND_UIT}})}, {"gates", Variant::lijst({lijn("start", start), lijn("gate", poort), lijn("finish", poort + heen * 60.0)})},
			{"stars", Variant::boek({{"3", 300.0}, {"2", 400.0}, {"1", TIJD}})}, {"time_limit_s", TIJD}}), Vector2(), &plas);
	if (!baan.fout.empty()) {
		std::printf("[FAIL] %s\n", baan.fout.c_str());
		return 1;
	}
	EnvState env;
	env.wind_base_from = env.wind_from = baan.wind_van;
	env.wind_speed = wind;
	env.reset_rng(1);
	env.gust_enabled = false;
	plas.koppel(env);
	ModelData model;
	model.lees(lees(spel + "/data/lelievlet.json"));
	BoatPhysics phys;
	phys.load_config(Variant::lees_json(lees(spel + "/data/vlet_physics.json")));
	phys.init_geometry(model);
	phys.reset_state(baan.start.x, baan.start.y, baan.koers);
	BaanLoop loop(baan, [](const std::string&, const std::string&) {});
	Stuurautomaat automaat;
	const double dt = 1.0 / 60.0;
	double t = 0.0;
	while (!loop.af() && t < TIJD + 1.0) {
		phys.step(automaat.stuur(loop.doel(), Vector2(phys.pos.x, phys.pos.z), phys, env, dt), env, &plas, dt);
		env.sim_time += dt;
		t += dt;
		const Vector3 f = phys.get_forward_xz();
		loop.volg(Vector2(phys.pos.x, phys.pos.z), Vector2(f.x, f.z), t);
	}
	const bool goed = loop.stand == BaanLoop::BINNEN && loop.boeien_geraakt == 0;
	std::printf("%s poortje %.0f graden van de wind, op %.0f m, %.0f m breed, wind %.1f m/s: %.0f s, %d keer overstag, %d boeien geraakt\n", goed ? "GOED" : "[FAIL]", hoek, ver, breed, wind, t, automaat.wendingen, loop.boeien_geraakt);
	return goed ? 0 : 1;
}
