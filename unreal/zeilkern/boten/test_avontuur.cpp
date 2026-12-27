// Legt de Avontuur naast Godot (motorboten_meting.json, gemaakt met gereedschap/meet_motorboten.gd): 90 s varen, afvaren op de voorspring,
// en 6000 plekken op het dek.   test_avontuur <map van het spel>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "../bron/wachtschip_physics.h"
#include "../wal/avontuurdek.h"
#include "trossen.h"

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

static void lucht(EnvState& env, double wind) {
	env.wind_from = env.wind_base_from = deg_to_rad(225.0);
	env.wind_speed = wind;
	env.gust_enabled = false;
	env.rebuild_waves();
}

/// Hoe ver deze rij van Godot af ligt; toeren, kracht en spanning zijn grote getallen. Een lijn trekt al 1 N harder als het schip 0,02 mm
/// verder ligt, en Godot rekent de plek in halve precisie: daar mag 1 N verschil in zitten.
static double verschil(const std::vector<double>& nu, const Variant& goud, double t) {
	double ergst = 0.0;
	for (size_t k = 0; k < nu.size(); k++) {
		const double g = getal(goud[static_cast<int64_t>(k)]), af = absf(nu[k] - g) / (k >= 12 && k < 16 ? 50.0 : 1.0 + absf(g) / 50.0);
		if (af > 0.02 && ergst <= 0.02) std::printf("na %.1f s: getal %d is %g, in Godot %g\n", t, static_cast<int>(k), nu[k], g);
		ergst = maxf(ergst, af);
	}
	return ergst;
}

static std::vector<double> rij(const WachtschipPhysics& b) {
	return {b.pos.x, b.pos.z, b.yaw, b.u, b.v, b.r, b.roll, b.pitch, b.heave, b.rpm, b.thrust, static_cast<double>(b.impact_count)};
}

static bool vaar(const Variant& maten, const Variant& goud) {
	EnvState env;
	lucht(env, 6.0);
	WachtschipPhysics b;
	b.zet(maten);
	b.reset_state(0.0, 0.0, 0.0);
	b.start_engine();
	b.obstacles = Variant::lijst({Variant::boek({{"a", Vector2(-7.0, -30.0)}, {"b", Vector2(-5.0, -30.0)}, {"r", 0.3}})});
	Wal wal;
	double ergst = 0.0, snelst = 0.0;
	for (int i = 0; i < 90 * 60; i++) {
		const double t = i / 60.0;
		b.lever = t < 1.0 ? 0.0 : t < 40.0 ? 1.0 : t < 65.0 ? -1.0 : 0.5;
		b.rudder_cmd = t > 15.0 && t < 22.0 ? 1.0 : t > 25.0 && t < 31.0 ? -0.6 : t > 70.0 && t < 80.0 ? -1.0 : 0.0;
		b.hut_f = clampf((t - 20.0) / 8.0, 0.0, 1.0);
		b.step(env, &wal, 1.0 / 60.0);
		env.sim_time += 1.0 / 60.0;
		snelst = maxf(snelst, b.speed);
		if (i % 30 == 29) ergst = maxf(ergst, verschil(rij(b), goud[i / 30], t));
	}
	std::printf("avontuur: grootste verschil met Godot %g, topsnelheid %.1f km/u\n", ergst, snelst * 3.6);
	return ergst < 0.02;
}

static bool afvaren(const Variant& maten, const Variant& goud) {
	EnvState env;
	lucht(env, 5.0);
	WachtschipPhysics b;
	b.zet(maten);
	b.reset_state(40.0, -20.0, 0.3);
	boten::Trossen l;
	l.lees(maten["lijnen"], b.pos, b.yaw);
	b.start_engine();
	for (const int i : {0, 2, 3}) l.zet(i, false, b);
	double ergst = 0.0;
	for (int i = 0; i < 60 * 60; i++) {
		const double t = i / 60.0;
		b.lever = t < 25.0 ? 0.2 : 0.0;
		b.rudder_cmd = t < 25.0 ? 1.0 : 0.0;
		if (i == 35 * 60) for (int k = 0; k < 4; k++) l.zet(k, true, b);
		b.lijn_kracht = l.kracht(b, l.alles_vast() && std::hypot(b.pos.x - 40.0, b.pos.z + 20.0) < 3.0, 1.0 / 60.0);
		b.step(env, nullptr, 1.0 / 60.0);
		env.sim_time += 1.0 / 60.0;
		if (i % 30 != 29) continue;
		std::vector<double> nu = rij(b);
		int vast = 0;
		for (int k = 0; k < 4; k++) {
			nu.push_back(l.lijnen[static_cast<size_t>(k)].spanning);
			vast |= l.lijnen[static_cast<size_t>(k)].vast ? 1 << k : 0;
		}
		nu.push_back(vast);
		ergst = maxf(ergst, verschil(nu, goud[i / 30], t));
	}
	std::printf("afvaren op de voorspring: grootste verschil met Godot %g\n", ergst);
	return ergst < 0.02;
}

static bool dek(const Variant& maten, const Variant& goud) {
	vletspel::Avontuurdek d(getal(maten["steiger"]));
	d.zet(Basis(), Vector3());
	int fout = 0, n = 0;
	for (const Variant& q : goud) {
		const int stand = static_cast<int>(geheel(q[2]));
		d.deur[0] = d.deur[1] = stand & 1 ? 1.0 : 0.0;
		d.hut = stand & 2 ? 1.0 : 0.0;
		d.plank = (stand & 4) != 0;
		const double x = getal(q[0]), z = getal(q[1]), h = d.top(x * d.MAAT_X, z * d.MAAT_Z);
		const bool buiten = q[3].soort == Variant::NIETS;
		const double g = buiten ? 0.69 : getal(q[3]);
		const bool kan = d.mag(Vector3(x * d.MAAT_X, g, z * d.MAAT_Z), Vector3(getal(q[4]) * d.MAAT_X, g, getal(q[5]) * d.MAAT_Z), false);
		n++;
		if (d.plank && z > 2.2) continue;      // de loopplank is even lang gebleven, dus tegenover het smallere schip langer
		if (std::isnan(h) == buiten && (buiten || absf(h - g) < 1e-4) && kan == (geheel(q[6]) == 1)) continue;
		if (fout++ < 5) std::printf("dek op %.3f, %.3f (stand %d): %g en %d, in Godot %g en %d\n", x, z, stand, h, kan, buiten ? NAN : g, static_cast<int>(geheel(q[6])));
	}
	std::printf("dek: %d van %d plekken anders dan in Godot\n", fout, n);
	return n == 6000 && fout == 0;
}

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	const std::string map = argv[1];
	const Variant maten = lees(map + "/unreal/LelievletUnreal/Bron/motorboten.json")["avontuur"], goud = lees(map + "/unreal/zeilkern/boten/motorboten_meting.json");
	if (!goud.has("avontuur") || goud["avontuur"].size() != 180) return 2;
	const Variant& oud = maten["in_godot"];      // de maten van Godot: het schip in het spel is op ware grootte
	const bool a = vaar(oud, goud["avontuur"]), b = afvaren(oud, goud["avontuur_lijnen"]), c = dek(maten, goud["avontuur_dek"]);
	return a && b && c ? 0 : 1;
}
