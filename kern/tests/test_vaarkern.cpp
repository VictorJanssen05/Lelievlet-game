// Vaart de C++-kern precies zoals het vletspel? Vergelijkt met referentie/physics4_golden.json.
//   test_vaarkern <pad naar physics4_golden.json>
// Pas nooit de referentie of de grenzen aan om dit groen te krijgen.
#include "json_klein.h"
#include "vlet/vaarkern.h"

#include <algorithm>
#include <chrono>
#include <cmath>

using namespace vlet;

static int fouten = 0;

static void check(bool goed, const std::string& tekst) {
	std::printf("  [%s] %s\n", goed ? "PASS" : "FAIL", tekst.c_str());
	if (!goed) ++fouten;
}

static bool dichtbij(double a, double b, double rel, double abs) { return std::fabs(a - b) <= std::max(abs, rel * std::fabs(b)); }

static FokStand fokstand(const std::string& s) {
	if (s == "auto") return FokStand::Auto;
	if (s == "hoisted_none") return FokStand::Weg;
	if (s == "backed_bb") return FokStand::BakBakboord;
	if (s == "backed_sb") return FokStand::BakStuurboord;
	if (s == "whisker_bb") return FokStand::BoomBakboord;
	if (s == "whisker_sb") return FokStand::BoomStuurboord;
	std::printf("onbekende fokstand: %s\n", s.c_str());
	std::exit(2);
}

static void test_krachten(const Json& g) {
	for (const Json& geval : g["forces"].lijst) {
		Toestand s{};
		for (size_t i = 0; i < s.size(); ++i) s[i] = geval["s"][i];
		const Json& zl = geval["sail"];
		const Json& ct = geval["ctl"];
		const ZeilStand zeil{zl["deltaMain"].getal, zl["omegaMain"].getal, zl["deltaJib"].getal, zl["omegaJib"].getal};
		Stuurstand stand;
		stand.tiller = ct["tillerAngle"].getal;
		stand.main_sheet_max = ct["mainSheetMax"].getal;
		stand.jib_sheet_max = ct["jibSheetMax"].getal;
		stand.jib_mode = fokstand(ct["jibMode"].tekst);
		stand.board_depth = ct["boardDepth"].getal;
		Omgeving omg;
		omg.wind_x = geval["wind"][0];
		omg.wind_y = geval["wind"][1];
		if (geval.heeft("fleet"))
			for (const Json& b : geval["fleet"].lijst) omg.fleet.push_back({b["X"].getal, b["Y"].getal, b["psi"].getal});
		const Krachten f = krachten(s, zeil, stand, omg);
		const Json& o = geval["out"];
		const std::pair<double, double> paren[] = {{f.sum_fx, o["fx"].getal}, {f.sum_fy, o["fy"].getal}, {f.sum_k, o["k"].getal},
			{f.sum_n, o["n"].getal}, {f.tau_main, o["tauMain"].getal}, {f.tau_jib, o["tauJib"].getal}};
		bool goed = dichtbij(f.gamma_aw, o["gamma"].getal, 1e-5, 1e-6);
		double ergst = 0.0;
		for (const auto& w : paren) {
			goed = goed && dichtbij(w.first, w.second, 1e-4, 1e-3);
			ergst = std::max(ergst, std::fabs(w.first - w.second));
		}
		char regel[160];
		std::snprintf(regel, sizeof regel, "krachten '%s': grootste verschil %.2e", geval["name"].tekst.c_str(), ergst);
		check(goed, regel);
	}
}

static void test_tochten(const Json& g) {
	for (const Json& tocht : g["runs"].lijst) {
		Vlet boot;
		boot.psi = tocht["psi0"].getal;
		boot.u = 1.2;
		Bediening bediening;
		Omgeving omg;
		omg.wind_x = tocht["windX"].getal;
		omg.wind_y = tocht["windY"].getal;
		const bool overstag = tocht["schedule"].tekst == "tack";
		const double dt = 1.0 / 60.0;
		double ergst = 0.0;
		const int beelden = static_cast<int>(tocht["secs"].getal) * 60;
		for (int i = 1; i <= beelden; ++i) {
			const double t = i / 60.0;
			Invoer in;
			in.sheet = overstag ? 0.12 : 0.5;
			in.jib_sheet = overstag ? 0.15 : 0.45;
			in.rudder = overstag && t > 4.0 && t < 14.0 ? -1.0 : 0.0;
			boot.vooruit(bediening.zet_om(in, boot.phi, boot.meting(), dt), omg, dt);
			if (i % 60 != 0) continue;
			const Json& h = tocht["samples"].lijst.at(static_cast<size_t>(i / 60 - 1));
			const std::pair<double, const char*> waarden[] = {{boot.X, "X"}, {boot.Y, "Y"}, {boot.psi, "psi"}, {boot.phi, "phi"}, {boot.u, "u"},
				{boot.v, "v"}, {boot.p, "p"}, {boot.r, "r"}, {boot.zeil.delta_main, "dm"}, {boot.zeil.delta_jib, "dj"}};
			for (const auto& w : waarden) ergst = std::max(ergst, std::fabs(w.first - h[w.second].getal));
		}
		char regel[160];
		std::snprintf(regel, sizeof regel, "tocht '%s' (%.0f s): grootste verschil %.2e", tocht["name"].tekst.c_str(), tocht["secs"].getal, ergst);
		check(ergst < 2e-3, regel);
	}
}

// Dingen die het spel nodig heeft en die niet in de referentie staan.
static void test_spel() {
	const auto vaar = [](Omgeving omg, double seconden) {
		Vlet b;
		Bediening bd;
		b.psi = rad(90.0);
		for (int i = 0; i < static_cast<int>(seconden * 60.0); ++i) b.vooruit(bd.zet_om({}, b.phi, b.meting(), 1.0 / 60.0), omg, 1.0 / 60.0);
		return b;
	};
	Omgeving vrij;
	vrij.wind_x = -5.2;  // uit het noorden
	const Vlet a = vaar(vrij, 30.0), a2 = vaar(vrij, 30.0);
	check(a.X == a2.X && a.Y == a2.Y && a.psi == a2.psi, "dezelfde invoer geeft precies dezelfde tocht (nodig voor internet)");
	char regel[160];
	std::snprintf(regel, sizeof regel, "halve wind uit stilstand: %.2f m/s na 30 s, helling %.0f graden over stuurboord", a.u, graden(a.phi));
	check(a.u > 1.0 && a.u < 2.5 && a.phi > 0.0, regel);

	Omgeving sleep;  // geen wind, alleen een lijn die 200 N vooruit trekt
	sleep.ext.x = 200.0;
	const Vlet s = vaar(sleep, 20.0);
	std::snprintf(regel, sizeof regel, "enterhaak: 200 N trekt een stilliggende vlet naar %.2f m/s", s.u);
	check(s.u > 0.5 && s.u < 2.5, regel);

	// willekeurige standen, ook gijpen, deinzen en bijna omslaan: er mag nooit onzin uitkomen
	unsigned zaad = 7;
	const auto toeval = [&zaad](double van, double tot) {
		zaad = zaad * 1103515245u + 12345u;
		return van + (tot - van) * ((zaad >> 16) & 0x7fff) / 32767.0;
	};
	bool eindig = true;
	const auto begin = std::chrono::steady_clock::now();
	const int stappen = 400 * 300;
	for (int n = 0; n < 400; ++n) {
		Vlet b;
		Bediening bd;
		b.stap = 1.0 / 30.0;
		b.psi = toeval(-kPi, kPi);
		b.phi = toeval(-1.1, 1.1);
		b.u = toeval(-1.0, 3.0);
		b.v = toeval(-0.6, 0.6);
		b.r = toeval(-0.5, 0.5);
		b.zeil.delta_main = toeval(-1.4, 1.4);
		b.zeil.omega_main = toeval(-4.0, 4.0);
		Omgeving omg;
		omg.wind_x = toeval(-9.0, 9.0);
		omg.wind_y = toeval(-9.0, 9.0);
		omg.fleet.push_back({toeval(-20.0, 20.0), toeval(-20.0, 20.0), toeval(-kPi, kPi)});
		Invoer in;
		in.rudder = toeval(-1.0, 1.0);
		in.sheet = toeval(0.0, 1.0);
		in.jib_mode = n % 5 == 0 ? Invoer::Fok::Bak : Invoer::Fok::Gewoon;
		for (int i = 0; i < 300; ++i) b.vooruit(bd.zet_om(in, b.phi, b.meting(), 1.0 / 30.0), omg, 1.0 / 30.0);
		for (double w : {b.X, b.Y, b.psi, b.phi, b.u, b.v, b.p, b.r, b.zeil.delta_main, b.zeil.delta_jib}) eindig = eindig && std::isfinite(w);
		eindig = eindig && std::fabs(b.u) < 10.0 && std::fabs(b.v) < 10.0;
	}
	const double us = std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now() - begin).count() / stappen;
	check(eindig, "400 willekeurige standen, elk 10 s: nooit onzin");
	std::printf("         snelheid hier: %.1f microseconde per stap van 1/30 s\n", us);
}

int main(int argc, char** argv) {
	const Json g = Json::lees_bestand(argc > 1 ? argv[1] : "referentie/physics4_golden.json");
	std::printf("=== Vaarkern tegen het vletspel ===\n");
	test_krachten(g);
	test_tochten(g);
	std::printf("=== Voor het spel ===\n");
	test_spel();
	std::printf("Resultaat: %s (%d fout)\n", fouten == 0 ? "GROEN" : "ROOD", fouten);
	return fouten == 0 ? 0 : 1;
}
