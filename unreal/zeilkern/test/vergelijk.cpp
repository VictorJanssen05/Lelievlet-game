// Vaart de meetvaarten uit vaarten.json in C++ en legt ze naast wat Godot ervan maakte (unreal/gereedschap/meetvaarten.gd).
//   vergelijk <map van het spel> <map met de vaarten van Godot>
#include <chrono>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "boat_physics.h"

using namespace zeil;

static const char* NAMEN[] = {"x", "hoogte", "z", "koers", "stampen", "helling", "vaart", "verlijeren", "gieren", "rollen", "deinen", "stampsnelheid",
		"roer", "giek", "fokhoek", "zwaard", "grootzeil N", "fok N", "grootschoot N", "fokkenschoot N", "water kg", "onder water m3", "steiger N", "rif",
		"schijnbare wind", "vlaag"};
static constexpr int N = 26;
// Zoveel mag elk getal hooguit afwijken: ruim onder wat je kunt zien of voelen.
static const double GRENS[N] = {0.02, 0.005, 0.02, 0.002, 0.002, 0.005, 0.01, 0.01, 0.005, 0.02, 0.01, 0.01, 0.01, 0.005, 0.005, 0.001, 5, 5, 10, 10, 0.5, 0.005, 20, 0.001,
		0.01, 0.001};

struct Wal : LakeData {
	double wal = 0.0;
	double land_sdf(double x, double) const override { return -x - wal; }
	Vector2 land_grad(double, double) const override { return Vector2(-1.0, 0.0); }
	bool heeft_diepte() const override { return true; }
	double bodem_op(double, double, double s) const override { return maxf(-2.6, s * 0.25); }
};

static std::string lees(const std::string& naam) {
	std::ifstream f(naam, std::ios::binary);
	std::stringstream s;
	s << f.rdbuf();
	return s.str();
}

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	const std::string spel = argv[1], goud = argv[2];
	ModelData model;
	if (!model.lees(lees(spel + "/data/lelievlet.json"))) { std::puts("lelievlet.json niet gelezen"); return 2; }
	const Variant cfg = Variant::lees_json(lees(spel + "/data/vlet_physics.json"));
	const Variant vaarten = Variant::lees_json(lees(spel + "/unreal/zeilkern/test/vaarten.json"));
	const double van = deg_to_rad(225.0), dt = 1.0 / 60.0;
	int mis = 0;
	for (int64_t n = 0; n < vaarten.size(); n++) {
		const Variant& w = vaarten[n];
		const std::string ruw = lees(goud + "/vaart_" + std::to_string(n) + ".f64");
		const double* g = reinterpret_cast<const double*>(ruw.data());
		EnvState env;
		env.wind_from = env.wind_base_from = van;
		env.wind_speed = w["wind"];
		env.gust_enabled = w["vlagen"].ja();
		if (w.has("golf")) {
			const Vector2 gf(getal(w["golf"][0]), getal(w["golf"][1]));
			env.golf_map_cb = [gf](double, double) { return Vector2(gf.y * 0.8, gf.y * 1.1); };
			env.golf_at_cb = [gf](double x, double) { return Vector2(gf.x * (1.0 + 0.2 * std::sin(x * 0.05)), gf.y); };
		}
		env.rebuild_waves();
		BoatPhysics b;
		b.load_config(cfg);
		b.init_geometry(model);
		Wal wal;
		LakeData* lake = nullptr;
		if (w.has("wal")) { wal.wal = w["wal"]; lake = &wal; }
		if (w.has("steiger")) {
			const Variant &s = w["steiger"], &p = w["paal"];
			b.obstacles = Variant::lijst({Variant::boek({{"a", Vector2(getal(s[0][0]), getal(s[0][1]))}, {"b", Vector2(getal(s[1][0]), getal(s[1][1]))}, {"r", s[2]}})});
			const Vector2 q(getal(p[0][0]), getal(p[0][1]));
			b.static_obstacles = Variant::lijst({Variant::boek({{"a", q}, {"b", q}, {"r", p[1]}})});
		}
		Variant inp = w["begin"].duplicate();
		double koers = w["koers"];
		Variant roer;
		b.crew_count = geheel(inp.get("crew_count", 2));
		b.reset_state(0.0, 0.0, van + deg_to_rad(koers));
		double som = 0.0, erg[N] = {};
		int64_t volgende = 0, stappen = geheel(w["secs"]) * 60, eerste = -1;
		if (static_cast<int64_t>(ruw.size()) != stappen * N * 8) { std::printf("vaart %d: geen (goede) meting van Godot\n", static_cast<int>(n)); mis++; continue; }
		const Variant& acties = w["acties"];
		const auto t0 = std::chrono::steady_clock::now();
		for (int64_t i = 0; i < stappen; i++) {
			while (volgende < acties.size() && i >= geheel(acties[volgende][0]) * 60) {
				for (const auto& a : *acties[volgende][1].bk) {
					if (a.first == "koers") koers = a.second;
					else if (a.first == "roer") roer = a.second;
					else inp[a.first.c_str()] = a.second;
				}
				volgende++;
			}
			double fout = van + deg_to_rad(koers) - b.get_compass_heading();
			fout = std::atan2(std::sin(fout), std::cos(fout));
			som = clampf(som + fout * dt, -0.6, 0.6);
			inp["rudder"] = roer.soort != Variant::NIETS ? getal(roer) : b.pilot_helm(fout * 2.6 + som * 1.1 + b.r * 1.4);
			const Variant r = b.step(inp, env, lake, dt);
			env.sim_time += dt;
			const double nu[N] = {b.pos.x, b.pos.y, b.pos.z, b.yaw, b.pitch, b.phi, b.u, b.v, b.r, b.p_roll, b.vy, b.q_pitch, b.rudder, b.boom, b.jib, b.board, b.main_f,
					b.jib_f, b.main_cloth.main_sheet_tension_N, b.jib_cloth.jib_sheet_tension_N, b.hydro.water_in_boat_kg, b.hydro.submerged_volume, b.contact_force, b.rif,
					r["apparent"], r["gust"]};
			for (int k = 0; k < N; k++) {
				const double d = std::fabs(nu[k] - g[i * N + k]);
				if (!(d == 0.0) && eerste < 0) eerste = i;
				if (!(d <= erg[k])) erg[k] = d;
			}
		}
		const double us = std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now() - t0).count() / static_cast<double>(stappen);
		int slecht = 0;
		for (int k = 0; k < N; k++) slecht += !(erg[k] <= GRENS[k]);
		std::printf("%s %-50s %4.0f us per stap, %s", slecht ? "[FOUT]" : "[GOED]", w["naam"].tekst().c_str(), us, eerste < 0 ? "tot op de laatste bit gelijk\n" : "");
		if (eerste >= 0) {
			std::printf("eerste verschil na %.2f s; grootste: x %.2g m, helling %.2g rad, vaart %.2g m/s, grootzeil %.2g N\n", static_cast<double>(eerste) * dt, erg[0], erg[5], erg[6], erg[16]);
			for (int k = 0; k < N; k++)
				if (!(erg[k] <= GRENS[k])) std::printf("         %s: %g (mag %g)\n", NAMEN[k], erg[k], GRENS[k]);
		}
		mis += slecht > 0;
	}
	std::printf("%d van de %d vaarten fout\n", mis, static_cast<int>(vaarten.size()));
	return mis > 0;
}
