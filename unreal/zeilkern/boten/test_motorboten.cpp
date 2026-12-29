// Legt de Thor, Baldur, Whaly en Animal naast Godot: 60 s gas, bochten, een ruk aan de sleeplijn, achteruit en een paal
// en een onbemande vlet slepen (motorboten_meting.json, gemaakt met gereedschap/meet_motorboten.gd).   test_motorboten <map van het spel>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "../bron/baldur_physics.h"
#include "../bron/boat_physics.h"
#include "motorboten.h"
#include "sleep.h"

using namespace zeil;

struct Wal : LakeData {
	double land_sdf(double x, double) const override { return -x - 90.0; }
	Vector2 land_grad(double, double) const override { return Vector2(-1.0, 0.0); }
};

static std::string tekst(const std::string& pad) {
	std::ifstream in(pad);
	std::stringstream s;
	s << in.rdbuf();
	return s.str();
}
static Variant lees(const std::string& pad) { return Variant::lees_json(tekst(pad)); }

static std::vector<double> stand(const ThorPhysics& b) {
	return {b.pos.x, b.pos.z, b.yaw, b.u, b.v, b.r, b.roll, b.pitch, b.heave, b.rpm, b.thrust, static_cast<double>(b.impact_count)};
}
static std::vector<double> stand(const BaldurPhysics& b) {
	const Vector3 x = b.basis.kolom(0);
	return {b.pos.x, b.pos.y, b.pos.z, b.vel.x, b.vel.y, b.vel.z, x.x, x.y, x.z, b.basis.kolom(2).y, b.rpm, b.hang, static_cast<double>(b.impact_count)};
}
static void recht(ThorPhysics&) {}
static void recht(BaldurPhysics& b) { b.klap = 0.0; }      // doorklappen vergroot elke afronding; zie klapt_door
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
	recht(b);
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

static Basis houding(const BaldurPhysics& b) { return b.basis; }
static Vector3 plek(const BaldurPhysics& b) { return b.pos; }
static Basis houding(const ThorPhysics& b) {
	return Basis(Vector3(0.0, 1.0, 0.0), b.yaw) * Basis(Vector3(0.0, 0.0, 1.0), b.pitch) * Basis(Vector3(1.0, 0.0, 0.0), -b.roll);
}
static Vector3 plek(const ThorPhysics& b) { return b.pos + Vector3(0.0, b.heave, 0.0); }

/// 40 s een vlet slepen: wegtrekken, een bocht, gas los.
template <class Boot> static bool sleep_vaart(const char* naam, double yaw, const std::string& map, const Variant& maten, const Variant& goud) {
	EnvState env;
	env.wind_from = env.wind_base_from = deg_to_rad(225.0);
	env.wind_speed = 4.0;
	env.gust_enabled = false;
	env.rebuild_waves();
	Boot b;
	b.zet(maten[naam]);
	b.reset_state(0.0, 0.0, yaw);
	b.start_engine();
	ModelData model;
	model.lees(tekst(map + "/data/lelievlet.json"));
	BoatPhysics v;
	v.load_config(lees(map + "/data/vlet_physics.json"));
	v.init_geometry(model);
	v.reset_state(0.0, 11.0, 0.0);
	v.main_hoist = v.jib_hoist = 0.0;
	boten::Sleep lijn;
	lijn.lees(maten[naam]["sleep"]);
	lijn.haak(0, 6.0);
	const Variant in = Variant::boek({{"rudder", 0.0}, {"free_helm", true}, {"sheet", 1.0}, {"jib_sheet", 1.0}, {"board", 1.0}, {"main_hoist", 0.0}, {"jib_hoist", 0.0},
			{"crew_count", 3}, {"auto_hike", true}});
	std::vector<boten::Sleep::Kracht> k;
	double ergst = 0.0;
	for (int i = 0; i < 40 * 60; i++) {
		const double t = i / 60.0;
		boten::Sleepling s{v.get_boat_basis(), v.pos};
		const Vector3 f = lijn.stap(houding(b), plek(b), {s}, k, 1.0 / 60.0);
		if (k.empty()) return false;
		v.trek = Variant::lijst({Variant::lijst({s.boeg, k[0].boeg})});
		b.trek = Variant::lijst({Variant::lijst({lijn.beting, f})});
		sleep(b, true);
		b.lever = t < 30.0 ? minf(t / 10.0, 0.5) : 0.0;
		b.rudder_cmd = t > 15.0 && t < 22.0 ? 0.5 : 0.0;
		v.step(in, env, nullptr, 1.0 / 60.0);
		b.step(env, nullptr, 1.0 / 60.0);
		env.sim_time += 1.0 / 60.0;
		if (i % 30 != 29) continue;
		const double nu[] = {b.pos.x, b.pos.z, v.pos.x, v.pos.z, v.yaw, lijn.links[0].f, lijn.links[0].lang};
		for (int64_t g = 0; g < 7; g++) {
			const double doel = getal(goud[(std::string("sleep_") + naam).c_str()][i / 30][g]);
			// de trekkracht springt als de lijn net strak komt: een afronding geeft daar al tienden van newtons, dus tot 1 N is goed
			const double scheelt = absf(nu[g] - doel) / (g == 5 ? 50.0 : 1.0);
			ergst = maxf(ergst, scheelt / (1.0 + absf(doel) / 50.0));
		}
	}
	std::printf("%s met een vlet erachter: grootste verschil met Godot %g\n", naam, ergst);
	return ergst < 0.02;
}

/// Schuin en hoger water van een andere boot: hij gaat precies zo ver omhoog en staat even schuin.
static bool golf(const char* soort, const Variant& maten) {
	const boten::Insteek water;
	const double HOOG = 0.1, LANGS = 0.05, DWARS = 0.08;
	double hoog = 0.0, dwars = 0.0, langs = 0.0;
	for (const double maal : {-1.0, 1.0}) {      // eerst op vlak water
		const auto boot = boten::maak_motorboot(soort, water, maten);
		EnvState env;
		env.wind_speed = 0.01;
		env.rebuild_waves();
		boot->leg(0.0, 0.0, 0.0);      // boeg naar het noorden, stuurboord naar het oosten
		for (int i = 0; i < 60 * 30; i++) {
			if (maal > 0.0) boot->golf = {HOOG, Vector2(DWARS, -LANGS)};
			boot->stap({}, false, 0.0, env, nullptr);
			env.sim_time += 1.0 / 60.0;
		}
		hoog += maal * boot->plek().y;
		dwars += maal * boot->houding().kolom(2).y;
		langs += maal * boot->houding().kolom(0).y;
	}
	const bool goed = absf(hoog - HOOG) < 0.01 && absf(dwars - DWARS) < 0.01 && absf(langs - LANGS) < 0.01;
	std::printf("%s %s op een golf van 10 cm: %.1f cm omhoog, helling %.3f opzij en %.3f langs (water %.3f en %.3f)\n", goed ? "GOED" : "FOUT", soort, hoog * 100.0, dwars, langs, DWARS, LANGS);
	return goed;
}

/// Een smalle strook land dwars voor de boeg: ook op vol gas komt hij er niet overheen, en hij schiet niet terug.
struct Eiland : LakeData {
	double land_sdf(double x, double) const override { return 1.5 - absf(x - 150.0); }
	Vector2 land_grad(double x, double) const override { return Vector2(x < 150.0 ? 1.0 : -1.0, 0.0); }
};
static bool strook(const char* soort, const Variant& maten) {
	const boten::Insteek water;
	const auto boot = boten::maak_motorboot(soort, water, maten);
	EnvState env;
	env.wind_speed = 0.01;
	env.rebuild_waves();
	Eiland land;
	boot->leg(0.0, 0.0, GD_PI * 0.5);      // boeg naar het oosten
	boten::MotorInvoer in;
	in.gas = 1.0;
	double ver = 0.0, hard = 0.0, terug = 0.0;
	int raak = -1;
	for (int i = 0; i < 60 * 90; i++) {
		boot->stap(in, true, 0.0, env, &land);
		env.sim_time += 1.0 / 60.0;
		ver = maxf(ver, boot->plek().x);
		hard = maxf(hard, boot->vaart());
		if (raak < 0 && boot->plek().x > 147.4) raak = i;
		if (raak >= 0 && i < raak + 120) terug = maxf(terug, -boot->snelheid().x);      // daarna draait hij zelf om en vaart hij weg
	}
	const bool goed = ver > 145.0 && ver < 148.7 && terug < 3.0;
	std::printf("%s %s vol gas op een strook land: %.1f m/s, komt tot %.2f (land vanaf 148,5), terug met %.1f m/s\n", goed ? "GOED" : "FOUT", soort, hard, ver, terug);
	return goed;
}

/// De Baldur vaart 36 km/u. Gashendel terug: hij valt meteen terug tot onder de rompsnelheid (8,5 km/u) en ligt daarna snel stil.
static bool van_het_gas(const Variant& maten) {
	const boten::Insteek water;
	const auto boot = boten::maak_motorboot("baldur", water, maten);
	EnvState env;
	env.wind_speed = 0.0;
	env.rebuild_waves();
	boot->leg(0.0, 0.0, 0.0);
	boten::MotorInvoer in;
	in.gas = 1.0;
	for (int i = 0; i < 60 * 30; i++) boot->stap(in, true, 0.0, env, nullptr);
	const double top = boot->vaart() * 3.6;
	const Vector3 van = boot->plek();
	double romp = 99.0, stil = 99.0;
	for (int i = 1; i < 60 * 45; i++) {
		in.gas = boot->gas() > 0.0 ? -1.0 : 0.0;
		boot->stap(in, true, 0.0, env, nullptr);
		if (boot->vaart() * 3.6 < 8.5) romp = minf(romp, i / 60.0);
		if (boot->vaart() * 3.6 < 1.0) stil = minf(stil, i / 60.0);
	}
	const bool goed = absf(top - 36.0) < 1.0 && romp < 3.0 && stil > 18.0 && stil < 35.0;
	std::printf("%s baldur %.1f km/u, gas eraf: rompsnelheid na %.1f s, bijna stil na %.1f s, %.0f m verder\n", goed ? "GOED" : "FOUT", top, romp, stil, (boot->plek() - van).length());
	return goed;
}

/// Achteruit: zachtjes blijft hij recht, en vanaf een km/u of 3 klapt hij door en draait hij om zijn achterdek (Victor, 2026-12-29).
static bool klapt_door(const Variant& maten) {
	const boten::Insteek water;
	EnvState env;
	env.wind_speed = 0.0;
	env.rebuild_waves();
	const auto draait = [&](double hendel, double roer, double lang) {
		const auto boot = boten::maak_motorboot("baldur", water, maten);
		boot->leg(0.0, 0.0, 0.0);
		double om = 0.0, was = boot->koers();
		for (int i = 0; i < 60 * lang; i++) {
			boten::MotorInvoer in;
			in.gas = boot->gas() > hendel ? -1.0 : 0.0;
			in.stuur = i > 180 ? roer : 0.0;
			boot->stap(in, true, 0.0, env, nullptr);
			om += wrapf(boot->koers() - was, -GD_PI, GD_PI);
			was = boot->koers();
		}
		return absf(rad_to_deg(om));
	};
	const double zacht = draait(-0.2, 0.0, 15.0), hard = draait(-1.0, 1.0, 9.0);
	const bool goed = zacht < 6.0 && hard > 180.0;
	std::printf("%s baldur achteruit: zachtjes %.0f graden van zijn koers, met gas en roer om %.0f graden in 6 s\n", goed ? "GOED" : "FOUT", zacht, hard);
	return goed;
}

/// Los en met de motor uit drijft hij met de wind mee, dwars met een paar procent van de wind (een open boot van 4 m: gemeten 2,5 tot 4 procent).
static bool waait_weg(const char* soort, const Variant& maten) {
	const boten::Insteek water;
	EnvState env;
	env.wind_speed = 4.4;
	env.gust_enabled = false;
	env.rebuild_waves();
	const Vector2 wind = env.wind_vec_at(0.0, 0.0, 0.0);
	const auto boot = boten::maak_motorboot(soort, water, maten);
	boot->leg(0.0, 0.0, std::atan2(wind.x, -wind.y) + GD_PI * 0.5);
	boot->vast = false;
	boot->drijft = true;
	Vector3 van;
	for (int i = 0; i < 60 * 60; i++) {
		if (i == 60 * 30) van = boot->plek();
		boot->stap({}, false, 0.0, env, nullptr);
		env.sim_time += 1.0 / 60.0;
	}
	const Vector3 weg = (boot->plek() - van) / 30.0;
	const double deel = (weg.x * wind.x + weg.z * wind.y) / env.wind_speed * 100.0;
	const bool goed = deel > 2.0 && deel < 9.0;
	std::printf("%s %s waait weg met %.1f procent van de wind\n", goed ? "GOED" : "FOUT", soort, deel);
	return goed;
}

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	const std::string map = argv[1];
	const Variant maten = lees(map + "/unreal/LelievletUnreal/Bron/motorboten.json"), goud = lees(map + "/unreal/zeilkern/boten/motorboten_meting.json");
	if (!goud.has("thor") || goud["thor"].size() != 120) return 2;
	bool goed = vaar<ThorPhysics>("thor", maten, goud);
	for (const char* s : {"baldur", "whaly", "animal"}) goed = vaar<BaldurPhysics>(s, maten, goud) && goed;
	goed = sleep_vaart<ThorPhysics>("thor", GD_PI * 0.5, map, maten, goud) && goed;
	goed = sleep_vaart<BaldurPhysics>("baldur", 0.0, map, maten, goud) && goed;
	goed = van_het_gas(maten) && goed;
	goed = klapt_door(maten) && goed;
	goed = golf("rib", maten) && goed;
	goed = golf("baldur", maten) && goed;
	goed = golf("thor", maten) && goed;
	for (const char* b : {"rib", "baldur", "whaly", "animal", "jeugd", "thor"}) goed = waait_weg(b, maten) && strook(b, maten) && goed;
	return goed ? 0 : 1;
}
