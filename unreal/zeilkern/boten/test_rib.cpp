// Legt de RIB naast Godot: 50 s gas, bochten, een wheelie, achteruit en een paal (rib_meting.json, gemaakt met gereedschap/meet_rib.gd).
//   test_rib <map van het spel>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "../bron/rib_physics.h"

using namespace zeil;

struct Wal : LakeData {
	double land_sdf(double x, double) const override { return -x - 90.0; }
	Vector2 land_grad(double, double) const override { return Vector2(-1.0, 0.0); }
};

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	std::ifstream in(std::string(argv[1]) + "/unreal/zeilkern/boten/rib_meting.json");
	std::stringstream tekst_;
	tekst_ << in.rdbuf();
	const Variant goud = Variant::lees_json(tekst_.str());
	if (goud.size() != 100) return 2;
	EnvState env;
	env.wind_from = env.wind_base_from = deg_to_rad(225.0);
	env.wind_speed = 6.0;
	env.gust_enabled = false;
	env.rebuild_waves();
	RibPhysics rib;
	rib.reset_state(0.0, 0.0, 0.0);
	rib.obstacles = Variant::lijst({Variant::boek({{"a", Vector2(-7.0, -40.0)}, {"b", Vector2(-5.0, -40.0)}, {"r", 0.3}})});
	Wal wal;
	double ergst = 0.0;
	for (int i = 0; i < 50 * 60; i++) {
		const double t = i / 60.0;
		rib.throttle = t < 1.0 ? 0.0 : t < 30.0 ? 1.0 : t < 36.0 ? -1.0 : 0.6;
		rib.steer = t > 9.0 && t < 12.0 ? 1.0 : t > 15.0 && t < 19.0 ? -0.6 : t > 38.0 && t < 41.0 ? -1.0 : 0.0;
		rib.trim = t > 20.0 && t < 26.0 ? 1.0 : 0.4;
		rib.step(env, &wal, 1.0 / 60.0);
		env.sim_time += 1.0 / 60.0;
		if (i % 30 != 29) continue;
		const Vector3 vx = rib.basis.kolom(0), vz = rib.basis.kolom(2);
		const double nu[] = {rib.pos.x, rib.pos.y, rib.pos.z, rib.vel.x, rib.vel.y, rib.vel.z, vx.x, vx.y, vx.z, vz.y, rib.thrust, rib.vent, rib.wet_frac, rib.hang, static_cast<double>(rib.impact_count)};
		for (int k = 0; k < 15; k++) {
			const double af = absf(nu[k] - getal(goud[i / 30][k]));
			if (af > 0.02 && ergst <= 0.02) std::printf("eerste verschil na %.1f s: getal %d is %g, in Godot %g\n", t, k, nu[k], getal(goud[i / 30][k]));
			ergst = maxf(ergst, af);
		}
	}
	std::printf("RIB: grootste verschil met Godot %g, %d keer gebotst\n", ergst, static_cast<int>(rib.impact_count));
	return ergst < 0.02 ? 0 : 1;
}
