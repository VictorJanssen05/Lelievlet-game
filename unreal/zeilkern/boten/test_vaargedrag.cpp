// Proefvaarten met de Avontuur op ware grootte: topsnelheid, optrekken, uitlopen, stoppen, draaien en wind, in diep en in ondiep water.
//   test_vaargedrag <map van het spel>
#include <cstdio>
#include <fstream>
#include <functional>
#include <sstream>

#include "wachtschip.h"

using namespace zeil;

static Variant lees(const std::string& pad) {
	std::ifstream in(pad);
	std::stringstream s;
	s << in.rdbuf();
	return Variant::lees_json(s.str());
}

struct Bak : LakeData {
	double diep, breed;
	Bak(double d, double b) : diep(d), breed(b) {}
	double land_sdf(double, double) const override { return -500.0; }
	Vector2 land_grad(double, double) const override { return Vector2(1.0, 0.0); }
	void vaarwater(double, double, const Vector2&, double, double, double& d, double& b) const override { d = diep; b = breed; }
};

struct Proef {
	EnvState env;
	Bak water;
	WachtschipPhysics b;
	boten::Vaarwater v;
	double t = 0.0, weg = 0.0;
	Proef(const Variant& maten, double diep, double breed, double wind = 0.0) : water(diep, breed) {
		env.wind_speed = wind;
		env.gust_enabled = false;
		env.rebuild_waves();
		b.zet(maten);
		v.schip(b, maten);
		b.start_engine();
	}
	/// Vaart zo door tot klaar() of hooguit s seconden, en geeft de tijd.
	double vaar(double hendel, double roer, double s, const std::function<bool()>& klaar = [] { return false; }) {
		double n = 0.0;
		for (; n < s && !klaar(); n += 1.0 / 60.0) {
			b.lever = hendel;
			b.rudder_cmd = roer;
			v.werk(b, &water, env, 1.0 / 60.0);
			b.step(env, &water, 1.0 / 60.0);
			env.sim_time += 1.0 / 60.0;
			weg += b.speed / 60.0;
		}
		return n;
	}
};

static int fout = 0;
static void eis(const char* wat, double is, const char* maat, double van, double tot) {
	const bool goed = is >= van && is <= tot;
	fout += goed ? 0 : 1;
	std::printf("[%s] %-46s %8.2f %s (%g tot %g)\n", goed ? "GOED" : "FOUT", wat, is, maat, van, tot);
}

/// Zoals je hem in het spel stuurt: laat je los, dan blijft het roer staan waar het staat, zonder na te lopen, en je stuurt het zelf weer terug.
static void stuur_los(const Variant& maten) {
	const auto graden = [](double r) { return rad_to_deg(r); };
	for (const double duur : {1.0, 10.0}) {
		Bak water(2.6, 1000.0);
		EnvState env;
		env.wind_speed = 0.0;
		env.gust_enabled = false;
		env.rebuild_waves();
		boten::Wachtschip w(maten);
		w.leg(0.0, 0.0, 0.0);
		w.wissel_alles(boten::Ligging());
		boten::MotorInvoer in;
		const auto vaar = [&](double gas, double stuur, double s, const std::function<void()>& na = [] {}) {
			in.gas = gas;
			in.stuur = stuur;
			for (int i = 0; i < s * 60.0; i++) {
				w.stap(in, true, 0.0, env, &water);
				env.sim_time += 1.0 / 60.0;
				na();
			}
		};
		const auto roer = [&] { return graden(w.los().w[boten::W_ROER]); };
		vaar(1.0, 0.0, 90.0);
		vaar(0.0, 1.0, duur);
		const double los = roer();
		double meest = los, minst = los;
		vaar(0.0, 0.0, 20.0, [&] {
			meest = maxf(meest, roer());
			minst = minf(minst, roer());
		});
		std::printf("%.0f s sturen en dan los: het roer stond op %.0f graden\n", duur, los);
		eis("vaart daarbij", w.vaart() * 3.6, "km/u", 5.0, 10.5);
		if (duur < 2.0) eis("roer na 1 s sturen", los, "graden", 11.0, 13.0);
		eis("roer draait door na loslaten", meest - los, "graden", 0.0, 0.2);
		eis("roer zakt terug na loslaten", los - minst, "graden", 0.0, 0.2);
		vaar(0.0, -1.0, minf(duur, 70.0 / 12.0));
		eis("even lang terugsturen: weer in het midden", roer(), "graden", -0.2, 0.2);
		vaar(0.0, 0.0, 12.0);      // zo lang heeft 45 ton nodig om recht te trekken
		const double k = w.koers();
		vaar(0.0, 0.0, 10.0);
		eis("schip draait daarna nog in 10 s", absf(graden(wrapf(w.koers() - k, -GD_PI, GD_PI))), "graden", 0.0, duur < 2.0 ? 1.8 : 3.8);      // na 70 graden roer duurt rechttrekken langer;
	}
}

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	const Variant m = lees(std::string(argv[1]) + "/unreal/LelievletUnreal/Bron/motorboten.json")["avontuur"];
	Proef plas(m, 2.6, 1000.0);
	eis("gewicht", plas.b.massa / 1000.0, "ton", 44.0, 46.0);
	eis("rollen, een keer heen en weer", GD_TAU / std::sqrt(plas.b.rol_veer), "s", 2.5, 4.5);
	const double op8 = plas.vaar(1.0, 0.0, 300.0, [&] { return plas.b.u > 8.0 / 3.6; });
	eis("optrekken tot 8 km/u", op8, "s", 10.0, 60.0);
	plas.vaar(1.0, 0.0, 300.0);
	const double top = plas.b.u * 3.6;
	eis("topsnelheid op de plas, 2100 toeren", top, "km/u", 9.7, 10.3);
	std::printf("toeren %.0f, stuwkracht %.1f kN, koppel %.0f van %.0f Nm, inzakken %.2f m\n", plas.b.rpm, plas.b.thrust / 1000.0, plas.b.engine_q, WachtschipPhysics::net_torque_nm(plas.b.rpm), plas.b.inzakken);
	Proef uit = plas;
	uit.weg = 0.0;
	const double tijd = uit.vaar(0.0, 0.0, 900.0, [&] { return uit.b.u < 1.0 / 3.6; });
	eis("uitlopen in zijn vrij tot 1 km/u", uit.weg, "m", 90.0, 700.0);
	std::printf("dat duurt %.0f s\n", tijd);
	Proef stop = plas;
	stop.weg = 0.0;
	stop.vaar(-1.0, 0.0, 200.0, [&] { return stop.b.u < 0.0; });
	eis("stoppen met volle kracht achteruit", stop.weg, "m", 15.0, 100.0);
	Proef bocht = plas;
	double x0 = 1e9, x1 = -1e9;
	// hij draait om zijn voorkant: meteen al ongeveer bij de mast (7 m voor het midden), later nog verder naar voren (Victor, 2026-12-29)
	for (const double diep : {2.6, 1.3}) {
		Proef weg(m, diep, 1000.0);
		weg.b.start_engine();
		weg.vaar(0.0, 1.0, 6.0);
		weg.vaar(0.5, 1.0, 3.0);
		eis("draaipunt voor het midden, net weg uit stilstand", -weg.b.v / weg.b.r, "m", 5.5, 8.0);
	}
	bocht.vaar(1.0, 1.0, 60.0);
	eis("draaipunt voor het midden, vol roer", -bocht.b.v / bocht.b.r, "m", 7.0, 13.5);
	// het roer vangt de helft van het schroefwater: opzij duwt het dus nooit harder dan de helft van de stuwkracht
	eis("schroefwater opzij, deel van de stuwkracht", -bocht.b.straal_y / bocht.b.thrust, "deel", 0.35, 0.5);
	bocht.vaar(1.0, 1.0, 240.0, [&] { x0 = minf(x0, bocht.b.pos.x); x1 = maxf(x1, bocht.b.pos.x); return false; });
	eis("draaicirkel, vol roer", x1 - x0, "m", 22.0, 80.0);
	std::printf("in de bocht %.1f km/u, %.1f graden per s\n", bocht.b.speed * 3.6, bocht.b.r * 57.3);

	Proef vaart(m, 1.5, 15.0), schie(m, 3.5, 34.0), diep(m, 50.0, 1000.0), kolk(m, 1.4, 4.0);
	for (Proef* p : {&vaart, &schie, &diep}) p->vaar(1.0, 0.0, 400.0);
	eis("topsnelheid in de Rotte (1,5 m diep, 15 m breed)", vaart.b.u * 3.6, "km/u", 5.0, 8.0);
	eis("topsnelheid in de Schie (3,5 m diep)", schie.b.u * 3.6, "km/u", 9.0, 10.8);
	eis("topsnelheid in diep water", diep.b.u * 3.6, "km/u", top + 0.1, 11.5);
	kolk.vaar(0.18, 0.0, 200.0);
	eis("stationair in de kolk", kolk.b.u * 3.6, "km/u", 0.7, 2.5);
	eis("vrij onder de kiel in de Rotte", vaart.v.onder_kiel, "m", 0.2, 0.6);
	Proef ondiep(m, 1.5, 1000.0);
	ondiep.vaar(1.0, 0.0, 200.0);
	x0 = 1e9, x1 = -1e9;
	ondiep.vaar(1.0, 1.0, 80.0);
	ondiep.vaar(1.0, 1.0, 400.0, [&] { x0 = minf(x0, ondiep.b.pos.x); x1 = maxf(x1, ondiep.b.pos.x); return false; });
	eis("draaicirkel in 1,5 m water", x1 - x0, "m", bocht.b.speed > 0.0 ? 22.0 : 0.0, 250.0);

	// scheef varend houdt de loefbijter het lateraalpunt voor het midden, en de stuurhut het windpunt erachter: de boeg komt naar de wind
	eis("lateraalpunt, 10 graden scheef", bocht.v.zijvlak.lateraalpunt(2.0, 0.35), "m", 0.5, 3.0);
	eis("windpunt, wind dwars", bocht.v.zijvlak.windpunt(0.0), "m", -2.0, 0.0);
	// drijven met de motor uit, wind dwars
	for (const double w : {5.0, 10.0}) {
		Proef drijf(m, 2.6, 1000.0, w);
		drijf.b.yaw = GD_PI - drijf.env.wind_from;      // wind dwars in
		drijf.vaar(0.0, 0.0, 300.0);
		std::printf("wind %.0f m/s: na 5 minuten drijft hij %.2f m/s, waarvan %.2f opzij, en is hij %.0f graden gedraaid, helling %.1f graden\n", w, drijf.b.speed, drijf.b.v, 57.3 * (drijf.b.yaw - (GD_PI - drijf.env.wind_from)), drijf.b.roll * 57.3);
		eis("wegwaaien", drijf.b.speed, "m/s", 0.05 * w, 0.07 * w);
	}
	Proef slinger(m, 2.6, 1000.0);
	slinger.b.roll = 0.05;
	slinger.vaar(0.0, 0.0, 20.0);
	eis("rollen dooft uit in 20 s", absf(slinger.b.roll) * 57.3, "graden", 0.0, 0.4);
	stuur_los(m);
	return fout == 0 ? 0 : 1;
}
