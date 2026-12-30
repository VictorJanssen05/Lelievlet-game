// Proefvaarten met zeeschouw Aphrodite onder zeil: snelheid en helling per koers, hoe hoog ze aan de wind loopt, wat het zwaard doet, en hijsen en strijken.
//   test_zeiltuig <map van het spel>
#include <cstdio>

#include "../spel/lees_los.h"
#include "zeeschouw.h"

using namespace zeil;
using namespace boten;

namespace {
int fouten = 0;
void kijk(bool goed, const char* wat, double a, double b = 0.0) {
	if (!goed) fouten++;
	std::printf("%s %s (%.2f, %.2f)\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
}
double verschil(double a, double b) { return std::atan2(std::sin(a - b), std::cos(a - b)); }

/// Vaart een vaste koers met de wind uit het noorden; de bemanning zet de schoten.
struct Tocht {
	Zeeschouw boot;
	EnvState env;
	double naar, som = 0.0, roer = 0.0;
	Tocht(const Variant& m, double wind, double graden, double zwaard) : boot(m), naar(deg_to_rad(graden)) {
		env.wind_base_from = env.wind_from = 0.0;
		env.wind_speed = wind;
		env.gust_enabled = false;
		env.rebuild_waves();
		boot.leg(0.0, 0.0, naar);
		boot.vast = false;
		boot.zeilen_op = true;
		boot.trimt = false;
		boot.tuig.wens.zwaard = zwaard;
	}
	void vaar(double s) {
		for (double t = 0.0; t < s; t += Motorboot::STAP) {
			boot.tuig.trim(boot.schijnbaar());
			const double f = verschil(boot.koers(), naar);
			som = clampf(som + f * 0.3 * Motorboot::STAP, -1.0, 1.0);
			MotorInvoer in;
			in.neutraal = true;
			in.roer_naar = roer = -clampf(f * 2.0 + boot.draait() * 3.0 + som, -1.0, 1.0);
			boot.stap(in, true, 0.0, env, nullptr);
			env.sim_time += Motorboot::STAP;
		}
	}
	double helling() const { return rad_to_deg(std::asin(clampf(-boot.houding().kolom(2).y, -1.0, 1.0))); }      // + = naar stuurboord
	/// Gemiddeld over 40 s: km per uur over de grond, km per uur recht tegen de wind in, en graden verlijeren.
	Vector3 meet() {
		vaar(120.0);
		const Vector3 a = boot.plek();
		vaar(40.0);
		const Vector3 d = boot.plek() - a;
		return Vector3(std::hypot(d.x, d.z) / 40.0 * 3.6, -d.z / 40.0 * 3.6, rad_to_deg(absf(verschil(std::atan2(static_cast<double>(d.x), -static_cast<double>(d.z)), naar))));
	}
};
}  // namespace

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	const Variant m = Variant::lees_json(vletspel::lees_los(argv[1], "motorboten.json"))["aphrodite"];
	if (!m.has("zeilen")) return 2;

	const Vector2 vol = Zeiltuig::grijpt(deg_to_rad(25.0)), los = Zeiltuig::grijpt(0.0), plat = Zeiltuig::grijpt(GD_PI * 0.5);
	kijk(vol.x > 1.2 && vol.x < 1.6 && absf(los.x) < 0.01 && absf(plat.x) < 0.1 && plat.y > 1.0, "een zeil trekt het hardst op 25 graden, en niet als het wappert", vol.x, plat.y);

	double hardst = 0.0, hoogst = 0.0;
	for (const double koers : {55.0, 75.0, 90.0, 120.0, 150.0, 175.0}) {
		Tocht t(m, 6.7, koers, koers > 140.0 ? 0.0 : 1.0);
		const Vector3 q = t.meet();
		hardst = maxf(hardst, q.x), hoogst = maxf(hoogst, q.y);
		char wat[120];
		std::snprintf(wat, sizeof wat, "windkracht 4, koers %.0f van de wind: km/u en helling", koers);
		kijk(q.x > 5.5 && q.x < 11.5 && absf(t.helling()) < 20.0 && absf(t.roer) < 0.6, wat, q.x, t.helling());
	}
	kijk(hardst < 11.5 && hoogst > 1.8, "rompsnelheid niet voorbij, en ze wint hoogte tegen de wind in, km/u", hardst, hoogst);

	Tocht zacht(m, 3.0, 90.0, 1.0), hard(m, 9.5, 90.0, 1.0);
	const double vz = zacht.meet().x, vh = hard.meet().x;
	kijk(vz > 2.5 && vz < 6.5 && vh > vz, "halve wind bij windkracht 2 en 5, km/u", vz, vh);

	Tocht met(m, 5.0, 60.0, 1.0), zonder(m, 5.0, 60.0, 0.0);
	const double a = met.meet().z, b = zonder.meet().z;
	kijk(a < b - 1.0 && a < 14.0, "met het zwaard neer verlijert ze minder, graden met en zonder", a, b);

	// links en rechts om gaat het hetzelfde; bij weinig wind, want hogere golven komen schuin in en maken de ene boeg wat langzamer
	Tocht bb(m, 3.0, 80.0, 1.0), sb(m, 3.0, -80.0, 1.0);
	const Vector3 qb = bb.meet(), qs = sb.meet();
	kijk(absf(qb.x - qs.x) < 0.1 && bb.helling() * sb.helling() < 0.0 && bb.boot.tuig.zeil(0).hoek * sb.boot.tuig.zeil(0).hoek < 0.0, "over beide boegen even hard, giek en helling naar lij", qb.x, qs.x);

	// strijken: de kracht is weg en ze loopt uit; zonder bemanning gaan de zeilen vanzelf omlaag
	kijk(sb.boot.hijst() == 1.0 && sb.boot.tuig.zeil(2).op == 1.0, "alle drie gehesen", sb.boot.hijst());
	sb.boot.zeilen_op = false;
	sb.vaar(51.0);
	kijk(!sb.boot.tuig.staat() && sb.boot.tuig.kracht.length() < 1.0, "na 50 s zijn alle zeilen omlaag, N", sb.boot.tuig.kracht.length());
	for (int i = 0; i < 60 * 51; i++) bb.boot.stap({}, false, 0.0, bb.env, nullptr);
	kijk(!bb.boot.tuig.staat(), "ook als er niemand meer aan boord is", bb.boot.tuig.zeil(0).op);

	// gijpen: de giek gaat over, en ze blijft overeind
	Tocht gijp(m, 6.7, 160.0, 0.0);
	gijp.vaar(80.0);
	const double kant = gijp.boot.tuig.zeil(0).hoek;
	gijp.naar = deg_to_rad(200.0);
	double scheefst = 0.0;
	for (int i = 0; i < 40; i++) gijp.vaar(1.0), scheefst = maxf(scheefst, absf(gijp.helling()));
	kijk(kant * gijp.boot.tuig.zeil(0).hoek < 0.0 && scheefst < 25.0, "gijpen: giek naar de andere kant, grootste helling", rad_to_deg(gijp.boot.tuig.zeil(0).hoek), scheefst);
	// de bemanning trimt zelf, en laat het zwaard aan de wind neer
	Tocht zelf(m, 6.7, 60.0, 0.0);
	zelf.boot.trimt = true;
	const Vector3 qz = zelf.meet();
	kijk(qz.x > 5.5 && zelf.boot.tuig.zwaard() == 1.0, "de bemanning trimt zelf, km/u, en het zwaard staat neer", qz.x, zelf.boot.tuig.zwaard());
	Zeeschouw over(m);
	over.neem_tuig(1.0, 0.6);
	kijk(over.zeilen_op && over.tuig.zeil(1).op == 1.0 && over.tuig.zeil(0).hoek == 0.6, "wie haar overneemt krijgt haar met de zeilen op", over.hijst(), over.tuig.zeil(0).hoek);
	std::printf("%d fout\n", fouten);
	return fouten ? 1 : 0;
}
