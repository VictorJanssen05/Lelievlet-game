// Proefvaarten met zeeschouw Aphrodite op de motor: topsnelheid, optrekken, uitlopen, afstoppen, draaicirkel, wind en golven, met grenzen die bij zo'n schip horen.
//   test_zeeschouw <map van het spel>
#include <cstdio>
#include <functional>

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

struct Vaart {
	Zeeschouw boot;
	EnvState env;
	explicit Vaart(const Variant& maten, double wind = 0.0) : boot(maten) {
		env.wind_base_from = env.wind_from = 0.0;      // uit het noorden
		env.wind_speed = wind;
		env.gust_enabled = false;
		env.rebuild_waves();
		boot.leg(0.0, 0.0, 0.0);
		boot.vast = false;
	}
	/// s seconden met dit gas en roer; stopt eerder als klaar() ja zegt. Geeft hoe lang het duurde.
	double vaar(double s, double gas, double roer, const std::function<bool()>& klaar = nullptr) {
		double t = 0.0;
		for (; t < s; t += Motorboot::STAP) {
			MotorInvoer in;
			in.gas = clampf((gas - boot.gas()) * 50.0, -1.0, 1.0);
			in.neutraal = gas == 0.0;
			in.roer_naar = roer;
			boot.stap(in, true, 0.0, env, nullptr);
			env.sim_time += Motorboot::STAP;
			if (klaar && klaar()) break;
		}
		return t;
	}
	double vooruit() const { return boot.snelheid().dot(boot.houding().kolom(0)); }
	Vector2 hier() const { return Vector2(boot.plek().x, boot.plek().z); }
	double helling() const { return rad_to_deg(std::asin(clampf(-boot.houding().kolom(2).y, -1.0, 1.0))); }      // + = naar stuurboord
};
}  // namespace

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	const Variant alle = Variant::lees_json(vletspel::lees_los(argv[1], "motorboten.json"));
	if (!alle.has("aphrodite")) return 2;
	const Variant& m = alle["aphrodite"];

	Vaart top(m);
	kijk(top.boot.metacenter() > 0.5 && top.boot.metacenter() < 1.6, "metacenterhoogte, m", top.boot.metacenter());
	top.vaar(3.0, 0.0, 0.0);
	kijk(absf(top.boot.plek().y) < 0.01, "ze ligt stil op haar waterlijn, m", top.boot.plek().y);
	const double t90 = top.vaar(60.0, 1.0, 0.0, [&] { return top.vooruit() > 0.9 * 3.05; });
	const double weg90 = top.hier().length();
	top.vaar(90.0, 1.0, 0.0);
	const double vol = top.vooruit(), pk = Zeeschouw::koppel(top.boot.toeren()) * top.boot.toeren() / 60.0 * GD_TAU / 735.5;
	kijk(vol * 3.6 > 10.5 && vol * 3.6 < 12.5, "topsnelheid, km/u, en stuwkracht in N", vol * 3.6, top.boot.stuwkracht());
	kijk(pk > 20.0 && top.boot.toeren() > 3000.0, "vermogen bij volle vaart, pk, en toeren", pk, top.boot.toeren());
	kijk(t90 > 8.0 && t90 < 35.0, "s en m tot 90 procent van 11 km/u", t90, weg90);
	const double boeg = rad_to_deg(std::asin(top.boot.houding().kolom(0).y));
	kijk(boeg > 0.2 && boeg < 3.0, "de boeg komt omhoog op volle vaart, graden, en ze zakt in, m", boeg, top.boot.plek().y);
	Vaart half(m);
	half.vaar(90.0, 0.55, 0.0);
	kijk(half.vooruit() * 3.6 > 7.0 && half.vooruit() * 3.6 < 10.5, "op kruissnelheid, km/u, en toeren", half.vooruit() * 3.6, half.boot.toeren());
	kijk(Zeeschouw::koppel(3400.0) * 3400.0 / 60.0 * GD_TAU / 735.5 > 23.5, "de motor is 24 pk", Zeeschouw::koppel(3400.0) * 3400.0 / 60.0 * GD_TAU / 735.5);

	Vector2 van = top.hier();
	Vaart uit = top;
	const double t_uit = uit.vaar(200.0, 0.0, 0.0, [&] { return uit.vooruit() < 0.5; });
	kijk(t_uit > 20.0 && t_uit < 120.0, "uitlopen in zijn vrij tot 1,8 km/u, s en m", t_uit, uit.hier().distance_to(van));
	Vaart stop = top;
	const double t_stop = stop.vaar(60.0, -1.0, 0.0, [&] { return stop.vooruit() < 0.0; });
	kijk(stop.hier().distance_to(van) > 8.0 && stop.hier().distance_to(van) < 40.0, "vol achteruit ligt ze stil na, s en m", t_stop, stop.hier().distance_to(van));
	stop.vaar(40.0, -1.0, 0.0);
	kijk(stop.vooruit() * 3.6 < -4.0 && stop.vooruit() * 3.6 > -10.0, "achteruit, km/u, en zoveel graden gedraaid", stop.vooruit() * 3.6, rad_to_deg(stop.boot.koers()));

	for (const double kant : {1.0, -1.0, 0.35}) {
		Vaart rond = top;
		const double k0 = rond.boot.koers();
		double hoek = 0.0, was = k0, hel = 0.0;
		Vector2 half_om;
		const double t = rond.vaar(200.0, 1.0, kant, [&] {
			hoek += wrapf(rond.boot.koers() - was, -GD_PI, GD_PI), was = rond.boot.koers();
			hel = absf(rond.helling()) > absf(hel) ? rond.helling() : hel;
			if (absf(hoek) < GD_PI) half_om = rond.hier();
			return absf(hoek) > GD_TAU;
		});
		const double breed = absf(half_om.x - van.x);
		kijk(hoek * kant > 0.0 && (kant == 0.35 ? breed > 14.0 && breed < 45.0 : t < 30.0 && breed > 5.0 && breed < 14.0), kant == 0.35 ? "een derde roer: s voor een rondje, en m breed" : kant > 0.0 ? "vol roer stuurboord: s voor een rondje, en m breed" : "vol roer bakboord: s voor een rondje, en m breed", t, breed);
		kijk(absf(hel) < 12.0 && hel * kant < 0.0, "ze helt naar buiten in die bocht, graden, en vaart nog, km/u", hel, rond.vooruit() * 3.6);
	}
	Vaart stoot(m);
	stoot.vaar(6.0, 0.6, 1.0);
	kijk(stoot.boot.koers() > deg_to_rad(8.0) && stoot.boot.koers() < GD_PI, "een stoot vooruit met vol roer draait haar op de plek, graden en m", rad_to_deg(stoot.boot.koers()), stoot.hier().length());
	Vaart recht(m);
	recht.vaar(120.0, 0.6, 0.0);
	kijk(absf(rad_to_deg(recht.boot.koers())) < 40.0, "roer midscheeps blijft ze ongeveer rechtdoor gaan, graden in 2 minuten", rad_to_deg(recht.boot.koers()), recht.boot.draait() * 57.3);

	Vaart drijf(m, 8.0);
	drijf.boot.leg(0.0, 0.0, GD_PI * 0.5);
	drijf.boot.vast = false;
	drijf.vaar(120.0, 0.0, 0.0);
	// haar scheg zit achter, dus de wind drukt de boeg weg en ze gaat er schuin voor uit lopen: harder dan een schip dat dwars blijft liggen
	kijk(drijf.boot.vaart() / 8.0 > 0.02 && drijf.boot.vaart() / 8.0 < 0.16, "ze drijft weg met 8 m/s wind, deel van de wind, en koers", drijf.boot.vaart() / 8.0, rad_to_deg(drijf.boot.koers()));
	double rol = 0.0, op = 0.0;
	Vaart golf(m, 10.0);
	golf.vaar(60.0, 0.8, 0.0, [&] { rol = maxf(rol, absf(golf.helling())), op = maxf(op, absf(golf.boot.plek().y)); return false; });
	kijk(rol < 15.0 && op < 0.5 && golf.vooruit() > 1.5, "5 Bft tegen: rollen in graden, en op en neer in m", rol, op);
	std::printf(fouten == 0 ? "Aphrodite vaart zoals het hoort.\n" : "%d fout\n", fouten);
	return fouten == 0 ? 0 : 1;
}
