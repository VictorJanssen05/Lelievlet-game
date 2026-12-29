// Legt de vaarroute in C++ naast Godot (route_meting.json, gemaakt met gereedschap/export_route.gd) en vaart door een sluis.  test_route <map van het spel>
#include <cstdio>

#include "../boten/motorboten.h"
#include "../bron/env_state.h"
#include "../spel/lees_los.h"
#include "../spel/plas.h"

using namespace zeil;

static int fout = 0;
static void kijk(const char* wat, double verschil, double grens) {
	const bool goed = verschil <= grens;
	if (!goed) fout++;
	std::printf("%s %-34s verschil %.5f (mag %.5f)\n", goed ? "GOED" : "FOUT", wat, verschil, grens);
}

static Variant json(const std::string& tekst) { return Variant::lees_json(tekst); }

/// Vaart de Thor van hartlijn naar hartlijn: hij moet het water van de plek volgen en op dichte deuren stoppen.
static void vaar(const std::string& spel, Plas& plas, EnvState& env) {
	const boten::Insteek geen;
	const auto boot = boten::maak_motorboot("whaly", geen, json(vletspel::lees_los(spel, "motorboten.json")));
	const route::Sluis& s = plas.route->sluizen.lijst[0];
	const Vector2 begin = (s.a + s.b) * 0.5;
	for (const bool open : {false, true}) {
		plas.route->sluizen.stand[0] = {open ? 0 : 1, -1000.0};
		const Vector2 weg = (s.a - begin).normalized();
		boot->leg(begin.x, begin.y, std::atan2(weg.x, -weg.y));
		env.sim_time = 500.0;
		boten::MotorInvoer in;
		in.gas = 0.25;
		boot->vast = false;
		double onder = 1e9, boven = -1e9, ver = 0.0;
		for (int i = 0; i < 60 * 30 && ver < s.lang; i++) {
			const Vector3 p = boot->plek();
			Variant om = Variant::lijst({});
			plas.deuren(p.x, p.z, env.sim_time, om);
			boot->stap(in, true, 0.0, env, &plas);
			std::vector<boten::Lichaam> l{boot->lichaam()};
			for (const Variant& d : om) l[0].muren.push_back({d["a"], d["b"], getal(d["r"])});
			double klap = -1.0;
			for (const boten::Raak& r : boten::bots(l, 1.0 / 60.0)) klap = maxf(klap, r.vn);
			boot->stoot(l[0], klap);
			env.sim_time += 1.0 / 60.0;
			const double diep = boot->plek().y - plas.peil(boot->plek().x, boot->plek().z, env.sim_time);
			if (i > 120) onder = minf(onder, diep), boven = maxf(boven, diep);
			ver = (Vector2(boot->plek().x, boot->plek().z) - begin).dot(weg);
		}
		std::printf("     deuren %s: %.1f m gevaren in een kolk van %.1f m\n", open ? "open" : "dicht", ver, s.lang);
		kijk(open ? "vaart de sluis uit (m te kort)" : "stopt op de deuren (m erdoor)", open ? s.lang - ver : ver - s.lang * 0.5, 0.0);
		kijk("ligt op het water van de sluis", maxf(absf(onder), absf(boven)), 0.6);
	}
}

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	const std::string spel = argv[1];
	const Variant m = json(vletspel::lees_los(spel, "route_meting.json"));
	Plas plas;
	if (!plas.lees(vletspel::lees_los(spel, "plas.json")) || !plas.lees_route(json(vletspel::lees_los(spel, "route.json")), vletspel::lees_los(spel, "route.bin"))) {
		std::puts("FOUT: de kaart is niet te lezen");
		return 1;
	}
	const double wind = deg_to_rad(225.0);
	EnvState env;
	env.wind_speed = 7.5;
	env.wind_from = env.wind_base_from = wind;
	plas.koppel(env);
	const Vector2 bereik = env.spec_tp;
	kijk("golftijd van de plas (s)", maxf(absf(bereik.x - getal(m["bereik"][0])), absf(bereik.y - getal(m["bereik"][1]))), 1e-4);
	const char* naam[] = {"oever (m)", "welk water", "waterstand (m)", "golfhoogte (m)", "golftijd (s)", "deining", "luwte", "onder een brug", "mast tegen brug (N)", "knop van de sluis"};
	double erg[10] = {};
	int bij_brug = 0, anders = 0;
	// het Kralingseverlaat is op ware grootte en zijn vaargeul is dieper (gereedschap/sluis/opmaat.py en vaargeul.py): daar klopt Godot niet meer mee
	const route::Sluis echt = plas.route->sluizen.lijst[0];
	constexpr double ROND = 75.0, GODOT_BERG = 3.02;      // m
	const double berg = plas.route->sluizen.lijst[1].half;
	plas.route->sluizen.lijst[1].half = GODOT_BERG;
	for (const Variant& p : m["plekken"]) {
		const double x = getal(p[0]), z = getal(p[1]);
		if (Vector2(x, z).distance_to((echt.a + echt.b) * 0.5) < ROND) {
			anders++;
			continue;
		}
		const Vector2 mast = plas.route->bruggen.mast_kracht(Vector2(x, z), Vector2(1.0, 0.5)), golf = plas.golf_at(x, z);
		const double mijn[] = {plas.land_sdf(x, z), static_cast<double>(plas.route->sluizen.gebied(x, z)), plas.route->sluizen.peil_vast(x, z), golf.x, golf.y, plas.amp_at(x, z, 0), plas.amp_at(x, z, 1),
				plas.route->bruggen.boven(Vector2(x, z)) ? 1.0 : 0.0, mast.x, mast.y, static_cast<double>(plas.route->sluizen.knop_bij(Vector2(x, z)))};
		if (mast.length() > 0.0) bij_brug++;
		// de knop van de Bergsluis doet het hier al vanaf de wachtplaats, tot 75 m; in Godot tot 30 m
		const bool wachtplaats = mijn[10] == 1.0 && getal(p[12]) < 0.0 && plas.route->sluizen.ver(Vector2(x, z)) >= 30.0;
		for (int i = 0; i < (wachtplaats ? 10 : 11); i++) {
			double& e = erg[i < 9 ? i : i - 1];
			e = maxf(e, absf(mijn[i] - getal(p[i + 2])));
		}
	}
	for (int i = 0; i < 10; i++) kijk(naam[i], erg[i], i == 1 || i == 7 || i == 9 ? 0.0 : i == 8 ? 0.5 : 2e-3);
	kijk("overgeslagen bij de sluis (deel)", static_cast<double>(anders) / static_cast<double>(m["plekken"].size()), 0.35);
	std::printf("     %d plekken, bij %d raakt de mast een brug\n", static_cast<int>(m["plekken"].size()), bij_brug);
	{      // de deuren zelf rekenen we na met de maten van Godot
		std::vector<route::Sluis>& l = plas.route->sluizen.lijst;
		l[0].a = Vector2(-839.7999877929688, 121.69999694824219);
		l[0].half = 2.2235679626464844;
		l[0].lang = l[0].a.distance_to(l[0].b);
		l[0].r = (l[0].b - l[0].a) / l[0].lang;
		l[0].q = Vector2(l[0].r.y, -l[0].r.x);
	}
	bool loopt = true;
	double kolk = 0.0, deur = 0.0, bezig = 0.0, plek = 0.0;
	int nr = 0;
	for (const Variant& t : m["tijden"]) {
		route::Sluizen& sl = plas.route->sluizen;
		if (t.size() == 2) {
			nr = static_cast<int>(geheel(t[0]));
			const Vector2 mid = (sl.lijst[nr].a + sl.lijst[nr].b) * 0.5;
			sl.schut(mid, 100.0, {mid});
			continue;
		}
		const double nu = getal(t[0]);
		// onderweg loopt het water zoals in het echt, in Godot gelijkmatig: alleen begin en eind horen gelijk te zijn
		const double sinds = nu - sl.stand[nr].toen;
		if (sinds < route::Sluizen::DICHT || sinds > route::Sluizen::DICHT + route::Sluizen::VUL) kolk = maxf(kolk, absf(sl.kolk_peil(nr, nu) - getal(t[1])));
		loopt = loopt && absf((sl.kolk_peil(nr, nu + 0.05) - sl.kolk_peil(nr, nu - 0.05)) * 10.0 - sl.stijging(nr, nu)) < 0.01;
		for (int k = 0; k < 2; k++) deur = maxf(deur, absf(sl.deur_open(nr, k, nu) - getal(t[2 + k])));
		bezig = maxf(bezig, absf(sl.bezig(nr, nu) - getal(t[4])));
		Variant d = Variant::lijst({});
		for (int k = 0; k < 2; k++) {
			const Vector2 p = k == 0 ? sl.lijst[nr].a : sl.lijst[nr].b;
			sl.deuren_bij(p.x, p.y + 4.0, nu, d);
		}
		if (d.size() * 4 != t[5].size()) {
			plek = 99.0;
			continue;
		}
		for (int i = 0; i < d.size(); i++) {
			const Vector2 a = d[i]["a"], b = d[i]["b"];
			const double w[4] = {a.x, a.y, b.x, b.y};
			for (int k = 0; k < 4; k++) plek = maxf(plek, absf(w[k] - getal(t[5][i * 4 + k])));
		}
	}
	kijk("water in de kolk (m)", kolk, 1e-4);
	kijk("stijging hoort bij het peil", loopt ? 0.0 : 1.0, 0.0);
	kijk("deuren open", deur, 1e-4);
	kijk("nog bezig (s)", bezig, 1e-4);
	kijk("plek van de deuren (m)", plek, 1e-3);
	plas.route->sluizen.lijst[0] = echt;
	plas.route->sluizen.lijst[1].half = berg;
	env.wind_speed = 3.0;
	plas.koppel(env);
	vaar(spel, plas, env);
	return fout;
}
