// De Avontuur voor anker: de kettinglijn klopt, hij zwaait met zijn boeg in de wind, houdt bij harde wind en met de motor vol
// aan, krabt aan te korte ketting, en komt met de lier weer los.   test_anker <map van het spel>
#include <cstdio>
#include <fstream>
#include <functional>
#include <sstream>

#include "wachtschip.h"

using namespace zeil;
using boten::Anker;

static int fout = 0;
static void eis(const char* wat, double is, const char* maat, double van, double tot) {
	const bool goed = is >= van && is <= tot;
	fout += goed ? 0 : 1;
	std::printf("[%s] %-62s %8.2f %s (%g tot %g)\n", goed ? "GOED" : "FOUT", wat, is, maat, van, tot);
}

struct Bak : LakeData {
	double land_sdf(double, double) const override { return -500.0; }
	Vector2 land_grad(double, double) const override { return Vector2(1.0, 0.0); }
	void vaarwater(double, double, const Vector2&, double, double, double& d, double& b) const override { d = 2.4; b = 1000.0; }
};

struct Proef {
	EnvState env;
	Bak water;
	boten::Wachtschip w;
	boten::MotorInvoer in;
	double hardst = 0.0, trekt = 0.0, schuift = 0.0;
	bool bemand = true;
	Vector2 lag;
	Proef(const Variant& m, double wind) : w(m) {
		env.wind_speed = wind;
		env.wind_from = deg_to_rad(270.0);      // uit het westen
		env.rebuild_waves();
		w.leg(0.0, 0.0, 0.0);           // boeg naar het noorden, dwars op de wind
		w.wissel_alles(boten::Ligging());
	}
	void vaar(double s) {
		hardst = trekt = schuift = 0.0;
		lag = w.anker.plek;
		for (int i = 0; i < s * 60.0; i++) {
			w.stap(in, bemand, 0.0, env, &water);
			env.sim_time += 1.0 / 60.0;
			hardst = maxf(hardst, w.vaart());
			trekt = maxf(trekt, w.anker.trek);
		}
		schuift = lag.distance_to(w.anker.plek);
	}
	double van_wind() const { return absf(rad_to_deg(wrapf(w.koers() - deg_to_rad(270.0), -GD_PI, GD_PI))); }
	double tot_anker() const { return Vector2(w.plek().x, w.plek().z).distance_to(w.anker.plek); }
};

/// Tel de lengte en de hoogte van de getekende ketting na.
static void kettinglijn() {
	double mis = 0.0, scheef = 0.0;
	for (const double lang : {4.0, 12.0, 17.0, 40.0}) for (const double deel : {0.3, 0.8, 0.97, 0.999}) {
		const double hoog = 3.4, ver = maxf(lang - hoog, std::sqrt(lang * lang - hoog * hoog) * deel);
		const Anker::Boog b = Anker::boog(lang, hoog, ver);
		if (b.trek < 1.0) continue;
		const Vector2 onder = Anker::langs(b, lang);
		mis = maxf(mis, maxf(absf(onder.x - ver), absf(onder.y - hoog)));
		Vector2 p;
		double som = 0.0;
		for (int i = 1; i <= 400; i++) {
			const Vector2 q = Anker::langs(b, lang * i / 400.0);
			som += p.distance_to(q);
			p = q;
		}
		scheef = maxf(scheef, absf(som - lang));
	}
	eis("kettinglijn komt uit bij het anker, fout hooguit", mis, "m", 0.0, 0.05);
	eis("kettinglijn is zo lang als de ketting, fout hooguit", scheef, "m", 0.0, 0.05);
	const double w = 32.4;      // N/m
	const Anker::Boog b = Anker::boog(17.0, 3.4, 16.0);
	eis("trek volgens de formule (s2 - h2) w / 2h", b.trek / ((b.top * b.top - 3.4 * 3.4) * w / 6.8), "keer", 0.98, 1.02);
}

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	std::ifstream f(std::string(argv[1]) + "/unreal/LelievletUnreal/Bron/motorboten.json");
	std::stringstream s;
	s << f.rdbuf();
	const Variant m = Variant::lees_json(s.str())["avontuur"];
	kettinglijn();
	for (const double wind : {4.5, 12.3}) {      // 3 en 6 Beaufort
		Proef p(m, wind);
		p.w.anker.wissel();
		p.vaar(4.0);
		std::printf("wind %.1f m/s\n", wind);
		eis("na 4 s ligt het anker op de bodem", p.w.anker.grond, "", 1, 1);
		p.vaar(300.0);
		eis("ketting uit", p.w.anker.ketting, "m", 15.0, 20.0);
		eis("ligt aan zijn anker", p.w.anker.fase == Anker::LIGT, "", 1, 1);
		double scheef = 0.0, ver = 0.0;
		for (int i = 0; i < 10; i++) {
			p.vaar(30.0);
			scheef = maxf(scheef, p.van_wind());
			ver = maxf(ver, p.tot_anker());
		}
		eis("boeg uit de wind, hooguit", scheef, "graden", 0.0, wind < 6.0 ? 60.0 : 55.0);      // een lang plat schip giert voor anker
		eis("van het anker, hooguit", ver, "m", 5.0, 30.0);
		p.vaar(300.0);
		eis("anker verschoven in 5 minuten", p.schuift, "m", 0.0, 1.5);      // in de hardste vlagen kruipt het een beetje, krabben is iets anders
		std::printf("     hardste trek %.0f N, hardste vaart %.2f m/s\n", p.trekt, p.hardst);
		// de wind draait: hij zwaait mee
		p.env.wind_from = 0.0;
		p.vaar(400.0);
		eis("wind naar het noorden: boeg erheen", absf(rad_to_deg(wrapf(p.w.koers(), -GD_PI, GD_PI))), "graden", 0.0, 60.0);
		eis("en het anker bleef liggen", p.schuift, "m", 0.0, 3.0);
		// niemand aan boord: hij blijft aan zijn anker en niet stokstijf op zijn plek
		p.bemand = false;
		p.env.wind_from = deg_to_rad(90.0);
		p.vaar(300.0);
		eis("van boord: niet vastgezet, zwaait nog mee", p.hardst, "m/s", 0.02, 1.5);
		eis("van boord: ligt nog bij zijn anker", p.tot_anker(), "m", 0.0, 30.0);
		p.bemand = true;
		// de lier haalt het op
		p.w.anker.wissel();
		const double lier = p.w.anker.lier;
		p.vaar(p.w.anker.ketting / 0.2 + 5.0);
		eis("anker weer op", p.w.anker.fase == Anker::OP, "", 1, 1);
		eis("lier draaide", (lier - p.w.anker.lier) / GD_TAU, "keer", 30.0, 50.0);
		p.vaar(120.0);
		eis("daarna drijft hij weg", p.w.vaart(), "m/s", 0.1, 1.5);
	}
	{
		Proef p(m, 0.0);
		p.w.anker.wissel();
		p.vaar(60.0);
		p.in.gas = -1.0;
		p.vaar(120.0);
		eis("vol achteruit: het anker graaft zich in en houdt", p.schuift, "m", 0.0, 1.5);
		eis("harde trek", p.trekt, "N", 10000.0, 30000.0);
		eis("en het schip komt niet weg", p.tot_anker(), "m", 0.0, 35.0);
		p.in.gas = 1.0;
		p.vaar(120.0);
		eis("vol vooruit: het ligt er nog", p.schuift, "m", 0.0, 0.5);
	}
	{
		Proef p(m, 4.5);
		p.in.gas = 1.0;
		p.vaar(60.0);
		const double v = p.w.vaart();
		p.w.anker.wissel();
		p.vaar(4.0);
		eis("op volle vaart laten vallen, vaart", v, "m/s", 2.3, 3.2);
		eis("het ligt op 2 m", p.w.anker.bodem, "m", 2.0, 2.0);
		p.vaar(20.0);
		eis("het grijpt binnen", p.schuift, "m", 0.0, 1.5);
		eis("en het schip is bijna stil", p.w.vaart(), "m/s", 0.0, 1.2);
	}
	{
		Proef p(m, 12.3);      // te weinig ketting
		p.w.anker.wissel();
		p.vaar(4.0);
		p.w.anker.fase = Anker::LIGT;
		p.vaar(120.0);
		const double kort = p.schuift;
		eis("aan 5 m ketting krabt hij bij 6 Bft", kort, "m", 5.0, 200.0);
		for (int i = 0; i < 5; i++) p.w.anker.vier();
		p.vaar(180.0);
		p.vaar(120.0);
		eis("met meer ketting houdt hij weer", p.schuift, "m", 0.0, 1.0);
	}
	std::printf(fout ? "%d FOUT\n" : "Het anker werkt.\n", fout);
	return fout ? 1 : 0;
}
