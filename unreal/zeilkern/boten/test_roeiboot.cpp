// Het jeugdbestuursbootje: hoe hard vaart hij op zijn 5 pk en hoe hard roeit een man hem, stuurt hij de goede kant op, en ligt hij recht.
//   test_roeiboot <map van het spel>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "roeiboot.h"

using namespace zeil;

static int fout = 0;
static void kijk(bool goed, const char* wat, double w) {
	std::printf("%s %s: %.2f\n", goed ? "GOED" : "FOUT", wat, w);
	if (!goed) fout++;
}

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	std::ifstream in_(std::string(argv[1]) + "/unreal/LelievletUnreal/Bron/motorboten.json");
	std::stringstream tekst;
	tekst << in_.rdbuf();
	const Variant maten = Variant::lees_json(tekst.str());
	const boten::Insteek water;
	EnvState env;
	env.wind_speed = 0.0;
	env.rebuild_waves();
	boten::MotorInvoer in;
	const auto boot = boten::maak_motorboot("jeugd", water, maten);
	boten::Roeiboot* r = boot->roeiboot();
	if (!r) return 2;
	const auto vaar = [&](double s) { for (int i = 0; i < s * 60; i++, env.sim_time += boten::Motorboot::STAP) boot->stap(in, true, 0.0, env, nullptr); };
	const auto graden = [&] { return rad_to_deg(std::asin(boot->houding().kolom(0).y)); };
	const auto opnieuw = [&](double gas, double stuur, bool roeien, int mee) {
		boot->leg(0.0, 0.0, 0.0);
		boot->vast = false;
		r->roeien = roeien;
		boot->lading = Variant::lijst({});
		for (int k = 0; k < mee; k++) boot->lading.append(Variant::lijst({Vector3(1.05, 0.4, k ? 0.25 : -0.25), Vector3(0.0, -75.0 * 9.81, 0.0)}));
		in = {};
		vaar(3.0);
		in.gas = gas;
		in.stuur = stuur;
	};
	opnieuw(0.0, 0.0, false, 0);
	vaar(5.0);
	kijk(absf(boot->plek().y) < 0.03 && graden() > 0.0 && graden() < 5.0, "stil: boeg omhoog, graden", graden());
	for (int mee = 0; mee < 3; mee++) {
		opnieuw(1.0, 0.0, false, mee);
		vaar(25.0);
		std::printf("%d man: vol gas %.1f km/u, boeg %.1f graden, toeren %.0f\n", mee + 1, boot->vaart() * 3.6, graden(), boot->toeren());
		if (mee == 0) kijk(boot->vaart() * 3.6 > 9.0 && boot->vaart() * 3.6 < 14.0, "alleen op vol gas, km/u", boot->vaart() * 3.6);
	}
	kijk(boot->vaart() * 3.6 > 7.0 && boot->vaart() * 3.6 < 11.0, "met drie man op vol gas, km/u", boot->vaart() * 3.6);
	opnieuw(1.0, 1.0, false, 0);
	vaar(6.0);
	kijk(boot->draait() > 0.2 && absf(boot->houding().kolom(2).y) < 0.35, "motor naar stuurboord: draait, rad/s", boot->draait());

	opnieuw(1.0, 0.0, true, 0);
	kijk(boot->toeren() < 100.0, "bij het roeien staat de motor uit, toeren", boot->toeren());
	double snel = 0.0;
	int halen = 0;
	bool was = false;
	vaar(20.0);
	for (int i = 0; i < 60 * 30; i++) {
		vaar(1.0 / 60.0);
		snel += boot->vaart() / 1800.0;
		const bool nu = r->diep(0) > 0.0;
		halen += nu && !was;
		was = nu;
	}
	kijk(snel * 3.6 > 3.0 && snel * 3.6 < 5.5, "een man roeit, km/u", snel * 3.6);
	kijk(halen * 2 > 18 && halen * 2 < 40, "slagen per minuut", halen * 2.0);
	kijk(absf(boot->plek().x) < 1.5, "recht vooruit, m opzij", boot->plek().x);
	in.stuur = 1.0;
	const double koers = boot->koers();
	vaar(10.0);
	kijk(rad_to_deg(wrapf(boot->koers() - koers, -GD_PI, GD_PI)) > 40.0, "10 s stuurboord uit roeien, graden", rad_to_deg(wrapf(boot->koers() - koers, -GD_PI, GD_PI)));
	in.stuur = 0.0;
	in.gas = -1.0;
	vaar(20.0);
	kijk(boot->snelheid().dot(boot->houding().kolom(0)) < -0.5, "achteruit roeien, m/s", boot->snelheid().dot(boot->houding().kolom(0)));
	r->roeien = false;
	in.gas = 0.0;
	vaar(3.0);
	in.gas = 1.0;
	vaar(12.0);
	kijk(boot->vaart() * 3.6 > 9.0 && boot->toeren() > 3000.0, "motor weer in het water, km/u", boot->vaart() * 3.6);
	// aan de kant: ook met de riemen gooit hij los
	boot->leg(0.0, 0.0, 0.0);
	r->roeien = true;
	in = {};
	vaar(3.0);
	kijk(boot->vast, "ligt nog vast", 1.0);
	in.gas = 1.0;
	vaar(5.0);
	kijk(!boot->vast && boot->vaart() > 0.4, "roeit weg van de kant, m/s", boot->vaart());
	return fout ? 1 : 0;
}
