// Legt de Thor, Baldur, Whaly en Animal naast Godot: 60 s gas, bochten, een ruk aan de sleeplijn, achteruit en een paal
// (motorboten_meting.json, gemaakt met gereedschap/meet_motorboten.gd).   test_motorboten <map van het spel>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "../bron/baldur_physics.h"

using namespace zeil;

struct Wal : LakeData {
	double land_sdf(double x, double) const override { return -x - 90.0; }
	Vector2 land_grad(double, double) const override { return Vector2(-1.0, 0.0); }
};

static Variant lees(const std::string& pad) {
	std::ifstream in(pad);
	std::stringstream s;
	s << in.rdbuf();
	return Variant::lees_json(s.str());
}

static std::vector<double> stand(const ThorPhysics& b) {
	return {b.pos.x, b.pos.z, b.yaw, b.u, b.v, b.r, b.roll, b.pitch, b.heave, b.rpm, b.thrust, static_cast<double>(b.impact_count)};
}
static std::vector<double> stand(const BaldurPhysics& b) {
	const Vector3 x = b.basis.kolom(0);
	return {b.pos.x, b.pos.y, b.pos.z, b.vel.x, b.vel.y, b.vel.z, x.x, x.y, x.z, b.basis.kolom(2).y, b.rpm, b.hang, static_cast<double>(b.impact_count)};
}
static void sleep(ThorPhysics&, bool) {}
static void sleep(BaldurPhysics& b, bool aan) { b.sleept = aan; }

template <class Boot> static bool vaar(const char* naam, const Variant& maten, const Variant& goud) {
	EnvState env;
	env.wind_from = env.wind_base_from = deg_to_rad(225.0);
	env.wind_speed = 6.0;
	env.gust_enabled = false;
	env.rebuild_waves();
	Boot b;
	b.zet(maten[naam]);
	b.reset_state(0.0, 0.0, 0.0);
	b.start_engine();
	b.obstacles = Variant::lijst({Variant::boek({{"a", Vector2(-7.0, -30.0)}, {"b", Vector2(-5.0, -30.0)}, {"r", 0.3}})});
	Wal wal;
	double ergst = 0.0;
	for (int i = 0; i < 60 * 60; i++) {
		const double t = i / 60.0;
		const bool lijn = t > 24.0 && t < 28.0;
		b.lever = t < 1.0 ? 0.0 : t < 32.0 ? 1.0 : t < 42.0 ? -1.0 : 0.5;
		b.rudder_cmd = t > 11.0 && t < 14.0 ? 1.0 : t > 17.0 && t < 21.0 ? -0.6 : t > 44.0 && t < 50.0 ? -1.0 : 0.0;
		b.trek = lijn ? Variant::lijst({Variant::lijst({Vector3(-1.0, 0.5, 0.0), Vector3(150.0, 40.0, 300.0)})}) : Variant::lijst({});
		sleep(b, lijn);
		b.step(env, &wal, 1.0 / 60.0);
		env.sim_time += 1.0 / 60.0;
		if (i % 30 != 29) continue;
		const std::vector<double> nu = stand(b);
		for (size_t k = 0; k < nu.size(); k++) {
			const double g = getal(goud[naam][i / 30][static_cast<int64_t>(k)]), af = absf(nu[k] - g) / (1.0 + absf(g) / 50.0);      // toeren zijn grote getallen
			if (af > 0.02 && ergst <= 0.02) std::printf("%s: eerste verschil na %.1f s: getal %d is %g, in Godot %g\n", naam, t, static_cast<int>(k), nu[k], g);
			ergst = maxf(ergst, af);
		}
	}
	std::printf("%s: grootste verschil met Godot %g, %d keer gebotst\n", naam, ergst, static_cast<int>(b.impact_count));
	return ergst < 0.02;
}

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	const std::string map = argv[1];
	const Variant maten = lees(map + "/unreal/LelievletUnreal/Bron/motorboten.json"), goud = lees(map + "/unreal/zeilkern/boten/motorboten_meting.json");
	if (!goud.has("thor") || goud["thor"].size() != 120) return 2;
	bool goed = vaar<ThorPhysics>("thor", maten, goud);
	for (const char* s : {"baldur", "whaly", "animal"}) goed = vaar<BaldurPhysics>(s, maten, goud) && goed;
	return goed ? 0 : 1;
}
