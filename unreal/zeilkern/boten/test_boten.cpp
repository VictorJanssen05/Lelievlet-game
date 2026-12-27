// Legt de lichte boot naast Godot: vier vaarten van 30 s (rustig, hard met gijpen, vuile wind met vlagen, tegen de oever).
//   test_boten <map van het spel> <map met boten_godot.json>      (gereedschap/meetboten.gd maakt dat bestand)
#include <cstdio>

#include "../spel/lees_los.h"
#include "../spel/plas.h"
#include "lichte_boot.h"

using namespace zeil;
using namespace boten;

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	Plas plas;
	std::ifstream in(std::string(argv[2]) + "/boten_godot.json");
	std::stringstream tekst_;
	tekst_ << in.rdbuf();
	const Variant goud = Variant::lees_json(tekst_.str());
	if (!plas.lees(vletspel::lees_los(argv[1], "plas.json")) || goud.size() < 4) return 2;
	const char* const namen[] = {"x", "z", "koers", "helling", "u", "v", "draaien", "giek", "fok", "hoogte", "duik", "schijnbare wind", "kracht grootzeil"};
	const double grens[] = {0.01, 0.01, 1e-3, 1e-3, 1e-3, 1e-3, 1e-3, 1e-3, 1e-3, 1e-3, 1e-3, 1e-2, 0.5};
	int mis = 0;
	int64_t rij = 0;
	for (int proef = 0; proef < 4; proef++) {
		EnvState env;
		env.wind_base_from = env.wind_from = 0.7;
		env.wind_speed = (double[]){4.5, 10.5, 6.2, 4.5}[proef];
		env.gust_enabled = proef == 2;
		env.reset_rng(3);
		plas.koppel(env);
		env.golf_map_cb = nullptr;      // de Godot-meting gebruikt de eenvoudige golven
		env.golf_at_cb = nullptr;
		env.rebuild_waves();
		LichteBoot b;
		b.leg(-250.0, 0.0, 0.7 + (double[]){1.0, -2.6, 2.0, 1.2}[proef]);
		if (proef == 3) b.leg(-515.0, 0.0, -GD_PI * 0.5);
		std::vector<Buur> buren;
		if (proef == 2) buren = {{-240.0, -10.0, 1.0}, {-262.0, 3.0, -0.5}};
		double ergst[13] = {};
		for (int i = 0; i <= 1800; i++) {
			const double t = i / 60.0;
			Bediening c;
			c.roer = 0.5 * std::sin(t * 0.35);
			c.schoot = 0.3 + 0.25 * std::sin(t * 0.2);
			c.fokkenschoot = 0.35;
			c.bak = t > 18.0 && t < 21.0;
			c.zwaard = t < 25.0 ? 1.0 : 0.4;
			b.stap(c, env, &plas, buren, 1.0 / 60.0);
			env.sim_time += 1.0 / 60.0;
			if (i % 60 != 0) continue;
			const Variant& g = goud[rij++];
			if (i == 0) continue;      // de eerste rekenstap van 1/30 s komt pas in het volgende beeld
			const double ik[] = {b.plek().x, b.plek().y, b.psi, b.phi, b.u, b.v, b.r, b.giek, b.fok, b.hoogte, b.duik, b.schijn, b.groot_kracht};
			for (int k = 0; k < 13; k++) ergst[k] = maxf(ergst[k], absf(ik[k] - getal(g[k + 1])));
		}
		for (int k = 0; k < 13; k++) {
			if (ergst[k] <= grens[k]) continue;
			std::printf("[FOUT] vaart %d: %s scheelt %.5f\n", proef, namen[k], ergst[k]);
			mis++;
		}
	}
	std::printf(mis == 0 ? "De computerboten varen net als in Godot.\n" : "%d fout\n", mis);
	return mis == 0 ? 0 : 1;
}
