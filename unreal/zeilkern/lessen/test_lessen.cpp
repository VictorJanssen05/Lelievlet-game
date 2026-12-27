// Vaart elke les en elk examen met de robot, op de echte berekening, zoals tests/test_leerlijn.gd in Godot. Zelfde regels
// als uitvoer, zodat test.sh ze naast elkaar kan leggen.   test_lessen <map van het spel> <niveau 1-4 of les, bv. W1-05>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "leerlijn.h"
#include "les_coach.h"
#include "les_loop.h"
#include "les_robot.h"

using namespace lessen;

static constexpr double DT = 1.0 / 60.0;
static int mis = 0;

static void meld(bool goed, const std::string& wat) {
	std::printf("  [%s] %s\n", goed ? "PASS" : "FAIL", wat.c_str());
	if (!goed) mis++;
}

static std::string lees(const std::string& pad) {
	std::ifstream f(pad, std::ios::binary);
	std::ostringstream s;
	s << f.rdbuf();
	return s.str();
}

static void voortgang(Leerlijn& lijn) {
	meld(lijn.niveau_open(1) && !lijn.niveau_open(2), "je begint bij WSA 1, WSA 2 is dicht");
	const Variant examen = lijn.les("W1-EX");
	meld(!lijn.les_open(examen), "examen dicht tot je alle lessen hebt");
	for (const Variant& l : lijn.lessen_van(1))
		if (!Leerlijn::is_examen(l)) lijn.bewaar(l, 2, true);
	meld(lijn.les_open(examen) && Leerlijn::is_examen(lijn.volgende(1)), "alle lessen gehaald: examen open");
	meld(!lijn.bewaar(examen, 1, false) && !lijn.niveau_open(2), "gezakt: WSA 2 blijft dicht");
	meld(lijn.bewaar(examen, 2, true) && lijn.niveau_open(2) && lijn.bezig_met() == 2, "geslaagd: diploma, en WSA 2 gaat open");
	const std::string regel = lijn.voortgang();
	lijn.lees_voortgang("onzin W1-01=9 =");
	meld(lijn.bezig_met() == 1, "kapotte voortgang telt niet");
	lijn.lees_voortgang(regel);
	meld(lijn.bezig_met() == 2 && lijn.sterren("W1-01") == 2 && lijn.voortgang() == regel, "voortgang bewaren en teruglezen");
}

static void vaar(const std::string& spel, const Variant& l, const Variant& oorzaken) {
	ModelData model;
	model.lees(lees(spel + "/data/lelievlet.json"));
	BoatPhysics phys;
	phys.load_config(Variant::lees_json(lees(spel + "/data/vlet_physics.json")));
	phys.init_geometry(model);
	EnvState env;
	env.wind_speed = getal(l["wind"]);
	env.wind_from = env.wind_base_from = deg_to_rad(225.0);
	env.gust_enabled = ja(l.get("vlagen", false));
	env.reset_rng(7);
	env.rebuild_waves();
	LesLoop loop(l, Oefenveld(Vector2(), env.wind_base_from, 110.0), oorzaken);
	for (const auto& s : loop.steigers()) phys.obstacles.append(Variant::boek({{"a", s.a}, {"b", s.b}, {"r", 0.9}}));
	Variant inp = Variant::boek({{"rudder", 0.0}, {"player", 0.0}, {"sheet", 0.45}, {"jib_sheet", 0.45}, {"jib_mode", "normal"}, {"board", 1.0},
			{"main_hoist", 1.0}, {"jib_hoist", 1.0}, {"crew_count", 2}, {"auto_hike", true}, {"free_helm", false}});
	loop.begin(phys, env, inp);
	LesRobot robot;
	LesCoach coach;
	double t = 0.0, t0 = 0.0, verst = 0.0;
	int te_hard = 0;
	while (!loop.af && t < 700.0) {
		if (loop.opdracht().mislukt) {
			te_hard++;
			std::printf("    te hard bij %s, opnieuw\n", loop.opdracht().soort.c_str());
			loop.opnieuw(phys, env, inp);
		}
		const int i = loop.nu;
		loop.hulp.voor(inp);
		loop.stand.lees(phys, env, loop.veld, inp);
		const double kr = robot.stuur(inp, loop.poging, loop.opdracht(), loop.stand, phys, DT);
		inp["player"] = inp["rudder"] = kr;
		loop.hulp.na(inp, kr, loop.stand, phys, DT, loop.tot_steiger(), loop.stil_mag());
		coach.stap(loop.opdracht(), loop.stand, loop.hulp, loop.tot_steiger(), 3, DT);
		const int64_t botsingen = phys.impact_count;
		phys.step(inp, env, nullptr, DT);
		if (phys.impact_count > botsingen) loop.stoot(phys.impact_speed);
		env.sim_time += DT;
		t += DT;
		loop.stap(phys, env, inp, DT);
		verst = maxf(verst, loop.stand.p.length());
		if (loop.nu == i && !loop.af) continue;
		const LesOpdracht& o = loop.opdrachten[static_cast<size_t>(i)];
		std::string wat;
		for (const auto& f : o.fouten) wat += (wat.empty() ? "" : ", ") + f;
		std::printf("    %-10s %5.0f s  %d punten %s\n", o.soort.c_str(), t - t0, o.punten, (o.fouten.empty() ? o.tip : wat).c_str());
		if (!o.oorzaak.leeg()) std::printf("               oorzaak bij %s: %s %s\n", o.oorzaak.fout.c_str(), o.oorzaak.id.c_str(), o.oorzaak.wat.c_str());
		t0 = t;
	}
	const bool ok = loop.af && (!Leerlijn::is_examen(l) || loop.geslaagd());
	char buf[400];
	std::snprintf(buf, sizeof buf, "%s %s: %s in %.0f s, gemiddeld %.1f, %d keer te hard, tot %.0f m van het midden", tekst(l["id"]).c_str(), tekst(l["titel"]).c_str(),
			ok ? "gehaald" : "NIET gehaald", t, loop.gemiddeld(), te_hard, verst);
	meld(ok, buf);
	if (ok) meld(verst < 110.0, tekst(l["id"]) + " blijft binnen het oefenveld");
}

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	const std::string spel = argv[1], welke = argv[2];
	Leerlijn lijn;
	const std::string stuk = lijn.laad([&](const char* naam) { return lees(spel + "/data/leerlijn/" + naam); });
	if (!stuk.empty()) {
		std::printf("kan %s niet lezen\n", stuk.c_str());
		return 2;
	}
	if (welke == "voortgang") voortgang(lijn);
	for (int n = 1; n <= Leerlijn::NIVEAUS; n++)
		for (const Variant& l : lijn.lessen_van(n))
			if (l.has("opdrachten") && (welke == std::to_string(n) || welke == tekst(l["id"]))) vaar(spel, l, lijn.oorzaken);
	std::printf("Klaar, %d fout\n", mis);
	return mis > 0;
}
