// Vaart een parkoers uit data/courses met de stuurautomaat, op de echte plas en de echte berekening, zoals tests/test_tier1.gd
// en test_tier2.gd in Godot.   test_parkoers <map van het spel> <bestand zonder .json> [godot]
// Met godot erachter gelden de eenvoudige golven en de wind van de Godot-test, zodat de tijden naast elkaar te leggen zijn.
// Zonder: zoals in het spel (spel/baan_spel.cpp), altijd windkracht 5 en zonder vlagen of draaiende wind.
#include <cstdio>
#include <fstream>
#include <sstream>

#include "../spel/plas.h"
#include "baanloop.h"
#include "stuurautomaat.h"

using namespace wedstrijd;

static constexpr double SPEL_WIND = 10.5;      // m/s

static std::string lees(const std::string& pad) {
	std::ifstream f(pad, std::ios::binary);
	std::ostringstream s;
	s << f.rdbuf();
	return s.str();
}

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	const std::string spel = argv[1];
	Plas plas;
	const std::string kaart = lees(spel + "/data/plas.json");
	if (!plas.lees(kaart)) return 2;
	const Variant start = Variant::lees_json(kaart)["poi"]["vertrek"];
	const Baan baan = Baan::lees(Variant::lees_json(lees(spel + "/data/courses/" + argv[2] + ".json")), Vector2(getal(start[0]), getal(start[1])), &plas);
	if (!baan.fout.empty()) {
		std::printf("[FAIL] %s: %s\n", argv[2], baan.fout.c_str());
		return 1;
	}
	EnvState env;
	env.wind_base_from = env.wind_from = baan.wind_van;
	const bool godot = argc > 3;
	env.wind_speed = godot || baan.groep == 0 ? baan.wind : SPEL_WIND;      // groep 0 zijn proefparkoersen, die staan niet in het spel
	env.reset_rng(baan.toeval);
	env.gust_enabled = godot;
	plas.koppel(env);
	if (godot) {
		env.golf_map_cb = nullptr;
		env.golf_at_cb = nullptr;
		env.rebuild_waves();
	}
	ModelData model;
	model.lees(lees(spel + "/data/lelievlet.json"));
	BoatPhysics phys;
	phys.load_config(Variant::lees_json(lees(spel + "/data/vlet_physics.json")));
	phys.init_geometry(model);
	for (const Steiger& s : baan.steigers) phys.obstacles.append(Variant::boek({{"a", s.a}, {"b", s.b}, {"r", s.r}}));
	phys.reset_state(baan.start.x, baan.start.y, baan.koers);
	std::string verslag;
	BaanLoop loop(baan, [&](const std::string& soort, const std::string& zin) { verslag += "    " + soort + ": " + zin + "\n"; });
	Stuurautomaat automaat;
	automaat.zoals_godot = godot;
	const double dt = 1.0 / 60.0;
	double t = 0.0;
	while (!loop.af() && t < baan.limiet + 1.0) {
		if (godot) env.wind_from = env.wind_base_from + 0.07 * std::sin(env.sim_time / 47.0) + 0.04 * std::sin(env.sim_time / 13.7 + 1.0);
		const int64_t klappen = phys.impact_count;
		phys.step(automaat.stuur(loop.doel(), Vector2(phys.pos.x, phys.pos.z), phys, env, dt), env, &plas, dt);
		if (phys.impact_count > klappen) loop.klap(phys.impact_speed, phys.impact_kind, phys.impact_point);
		env.sim_time += dt;
		t += dt;
		const Vector3 f = phys.get_forward_xz();
		loop.volg(Vector2(phys.pos.x, phys.pos.z), Vector2(f.x, f.z), t);
	}
	const bool goed = loop.stand == BaanLoop::BINNEN && loop.sterren() >= 2 && loop.boeien_geraakt == 0;
	std::printf("[%s] %s: %s, %d sterren, tussentijden", goed ? "PASS" : "FAIL", baan.id.c_str(), tijd_tekst(loop.netto()).c_str(), loop.sterren());
	for (const double s : loop.tussentijden) std::printf(" %.1f", s);
	std::printf(", %d keer overstag, %d keer gegijpt\n%s", automaat.wendingen, automaat.gijpen, goed ? "" : verslag.c_str());
	return goed ? 0 : 1;
}
