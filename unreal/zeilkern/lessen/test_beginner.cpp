// Vaart de lessen van WSA 1, 2 en 3 als een kind dat precies doet wat de instructeur zegt, en verder naar het doel stuurt. Komt dat
// kind niet aan het eind, dan klopt de uitleg niet.   test_beginner <map van het spel> <niveau 1-3 of les, bv. W1-05>
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <map>
#include <sstream>

#include "leerlijn.h"
#include "les_coach.h"
#include "les_loop.h"

using namespace lessen;

static constexpr double DT = 1.0 / 60.0, REACTIE = 0.8, TREK = 0.35, HOOGUIT = 400.0, EXAMEN = 600.0;      // s, s, schoot per s, s, s

static std::string lees(const std::string& pad) {
	std::ifstream f(pad, std::ios::binary);
	std::ostringstream s;
	s << f.rdbuf();
	return s.str();
}

/// Doet met een kleine vertraging wat er gezegd wordt; zegt niemand iets, dan geldt de tekst van de opdracht.
class Beginner {
public:
	/// Geeft het roer (-1..1) en trekt aan de schoten.
	double doe(const std::string& gezegd, const LesOpdracht& o, const LesStand& s, Variant& inp, double t) {
		if (gezegd != zin) {
			zin = gezegd;
			sinds = 0.0;
		}
		sinds += DT;
		if (sinds > REACTIE) doet = zin;
		const std::string wat = doet.empty() ? tekst(o.d["tekst"]) : doet;
		const auto hoort = [&](const char* stuk) { return wat.find(stuk) != std::string::npos; };
		const auto trek = [&](const char* touw, const char* aan, const char* los) {
			const double weg = (hoort(los) ? TREK : 0.0) - (hoort(aan) ? TREK : 0.0);
			inp[touw] = clampf(getal(inp[touw]) + weg * DT, 0.0, 1.0);
		};
		trek("sheet", "{schoot_aan}", "{schoot_los}");
		trek("jib_sheet", "{fok_aan}", "{fok_los}");
		bak_t -= DT;
		if (hoort("{fok_over}") && bak_t < 0.0) {
			bak = !bak;
			bak_t = 4.0;
			inp["jib_mode"] = bak ? "bak" : "normal";
		}
		if (hoort("{groot_strijk}")) inp["main_hoist"] = o.soort == "hijs" ? 1.0 : 0.0;
		if (hoort("{fok_strijk}")) inp["jib_hoist"] = 0.0;
		if (hoort("links") || hoort("rechts")) return hoort("rechts") ? 1.0 : -1.0;
		if (hoort("rechtdoor") || hoort("Houd deze")) return 0.0;
		const double afvallen = s.rel < 0.0 ? -1.0 : 1.0;
		double roer = hoort("één kant op") ? afvallen : 0.0;
		if (roer == 0.0 && o.heeft_doel()) {
			const double peiling = s.peiling(o.doel()), naast = wrapf(peiling - s.rel, -180.0, 180.0);
			if (absf(peiling) >= 50.0) roer = absf(naast) > 12.0 ? signf(naast) : 0.0;
			else roer = s.hoek < 48.0 ? afvallen : s.hoek > 60.0 ? -afvallen : 0.0;      // doel in de wind: schuin ernaast, zoals in de uitleg
		}
		return std::fmod(t, 1.0) > 0.6 ? 0.0 : roer;      // hij stuurt met tikjes
	}

private:
	std::string zin, doet;
	double sinds = 0.0, bak_t = 0.0;
	bool bak = false;
};

static bool vaar(const std::string& spel, const Variant& l, const Variant& oorzaken) {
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
			{"main_hoist", 1.0}, {"jib_hoist", 1.0}, {"crew_count", 3}, {"auto_hike", true}, {"free_helm", false}});
	loop.begin(phys, env, inp);
	LesCoach coach;
	Beginner kind;
	std::map<std::string, double> gehoord;      // s per zin
	const int tips = static_cast<int>(geheel(l["tips"]));
	double t = 0.0;
	while (!loop.af && t < (Leerlijn::is_examen(l) ? EXAMEN : HOOGUIT)) {
		if (loop.opdracht().mislukt) {
			loop.opnieuw(phys, env, inp);
			coach.reset();
		}
		const int nu = loop.nu;
		loop.hulp.voor(inp);
		loop.stand.lees(phys, env, loop.veld, inp);
		const std::string& zin = coach.stap(loop.opdracht(), loop.stand, loop.hulp, loop.tot_steiger(), tips, DT);
		gehoord[zin] += DT;
		const double kr = kind.doe(zin, loop.opdracht(), loop.stand, inp, t);
		inp["player"] = lerpf(getal(inp["player"]), kr, minf(1.0, DT * 4.0));
		inp["rudder"] = getal(inp["player"]);
		inp["free_helm"] = false;
		loop.hulp.na(inp, kr, loop.stand, phys, DT, loop.tot_steiger(), loop.stil_mag());
		const int64_t botsingen = phys.impact_count;
		phys.step(inp, env, nullptr, DT);
		if (phys.impact_count > botsingen) loop.stoot(phys.impact_speed);
		env.sim_time += DT;
		t += DT;
		loop.stap(phys, env, inp, DT);
		if (loop.nu != nu) coach.reset();
	}
	std::printf("  [%s] %s %s: %s in %.0f s\n", loop.af ? "PASS" : "FAIL", tekst(l["id"]).c_str(), tekst(l["titel"]).c_str(), loop.af ? "klaar" : "blijft steken", t);
	if (loop.af) return true;
	std::vector<std::pair<double, std::string>> meest;
	for (const auto& [zin, s] : gehoord) meest.push_back({s, zin});
	std::sort(meest.rbegin(), meest.rend());
	for (size_t i = 0; i < std::min<size_t>(4, meest.size()); i++) std::printf("      %4.0f s \"%s\"\n", meest[i].first, meest[i].second.c_str());
	return false;
}

/// In deze lessen van WSA 3 zwijgt de instructeur met opzet: wat je moet doen, leerde je in WSA 1 en 2.
static bool moet_je_kunnen(const std::string& id) { return id == "W3-02" || id == "W3-05" || id == "W3-06" || id == "W3-EX"; }

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	const std::string spel = argv[1], welke = argv[2];
	Leerlijn lijn;
	const std::string stuk = lijn.laad([&](const char* naam) { return lees(spel + "/data/leerlijn/" + naam); });
	if (!stuk.empty()) {
		std::printf("kan %s niet lezen\n", stuk.c_str());
		return 2;
	}
	int mis = 0;
	for (int n = 1; n <= 3; n++)
		for (const Variant& l : lijn.lessen_van(n))
			if (l.has("opdrachten") && ((welke == std::to_string(n) && !moet_je_kunnen(tekst(l["id"]))) || welke == tekst(l["id"]))) mis += !vaar(spel, l, lijn.oorzaken);
	std::printf("Klaar, %d fout\n", mis);
	return mis > 0;
}
