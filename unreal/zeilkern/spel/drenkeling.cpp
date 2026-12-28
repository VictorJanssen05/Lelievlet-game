// Een mens in het water in plaats van een pop. Waar hij ligt en wanneer je hem hebt, bepalen lessen/, wedstrijd/ en de pontons.
#include "drenkeling.h"

#include <cmath>

#include "../bron/gd.h"
#include "../eigen/zeiler.h"

namespace vletspel {

using namespace zeil;

namespace {
constexpr double ZICHT = 250.0;                       // m: verder weg zie je hem niet
constexpr double DIEP = 0.3;                          // m die zijn voeten onder nul zitten, als bij wie zelf zwemt (wal/loper.cpp)
constexpr double DRAAI = 0.9;                         // rad/s
constexpr double LANG = 2.9, BREED = 1.0, VRIJ = 0.35;      // m: de halve boot, en hoe ver hij van het boord blijft
constexpr double VANAF = 7.0, TOT = 120.0, ROEP = 60.0;      // m: daartussen zwaait hij, en zo ver hoor je hem
constexpr double NAAR_JE = 14.0;                      // m: dichterbij let hij alleen nog op de boot
constexpr double SPRONG = 1.0;                        // m: verder verschoven is het een nieuwe drenkeling
constexpr double HOGER = 0.8;                         // m: zoveel zit jij hoger dan zijn hoofd
constexpr int WIE = 40, ORANJE = 4;

/// Hoe ver hij opzij moet om niet in de boot te liggen.
Vector2 naast(const Vector2& p, const Vector2& boot, const Vector2& boeg) {
	const Vector2 dwars(-boeg.y, boeg.x), r = p - boot;
	const double langs = r.dot(boeg) / (LANG + VRIJ), zij = r.dot(dwars);
	if (std::fabs(langs) >= 1.0) return Vector2();
	const double rand = (BREED + VRIJ) * std::sqrt(1.0 - langs * langs);      // spitser naar voren en naar achteren
	return std::fabs(zij) >= rand ? Vector2() : dwars * ((zij < 0.0 ? -rand : rand) - zij);
}
}

bool Drenkeling::stap(double dt, double t, const std::vector<Voorwerp>& spullen, const Vector2& boot, const Vector2& boeg, const std::function<double(double, double)>& water, const Lijf& model, int vloot,
		std::vector<AndereLoper>& uit) {
	const Voorwerp* v = nullptr;
	for (const Voorwerp& q : spullen) if (q.soort == Voorwerp::DRENKELING) v = &q;
	if (!v || boot.distance_to(Vector2(v->plek.x, v->plek.z)) > ZICHT) {
		er = false;
		return false;
	}
	const Vector2 hier(v->plek.x, v->plek.z);
	if (!lijf) {
		lijf = std::make_unique<Lijf>(model);
		lijf->word(300u);
	}
	const Vector2 wil = naast(hier, boot, boeg);
	if (!er || hier.distance_to(plek) > SPRONG) {
		er = true;
		opzij = wil;
		koers = std::atan2(getal(boot.x - hier.x), getal(hier.y - boot.y));
		wacht = 1.5;
		zwaait = {};
	}
	plek = hier;
	opzij = opzij + (wil - opzij) * minf(1.0, dt * 5.0);
	const Vector2 p = plek + opzij, naar = boot - p;
	const double ver = naar.length();
	koers += clampf(std::remainder(std::atan2(getal(naar.x), -getal(naar.y)) - koers, GD_TAU), -DRAAI * dt, DRAAI * dt);
	lijf->volg(dt, {LijfStand::ZWEM, 0.0, 0.0});
	const bool ziet = ver > VANAF && ver < TOT;
	if (ziet && (wacht -= dt) <= 0.0) {
		zwaait.begin();
		wacht = 9.0 + 3.0 * std::sin(++keer * 2.4);
	}
	zwaait.stap(dt, ziet, static_cast<uint32_t>(keer), *lijf);
	if (ver < NAAR_JE) kijkt.let_op = true, kijkt.let_t = 1.0;
	kijkt.stap(dt, t, koers, naar, *lijf, HOGER);
	AndereLoper l;
	l.plek = {p.x, water(p.x, p.y) - DIEP, p.y};
	l.koers = koers;
	l.lijf = lijf.get();
	if (ver < ROEP && zwaait.t >= 0.0) l.naam = "Hier ben ik!";
	l.vloot = vloot;
	l.kleren = eigen::iemand(WIE);
	l.kleren.jas = ORANJE;      // van ver te zien
	l.zegt = true;
	uit.push_back(l);
	hij = l;
	return true;
}

}  // namespace vletspel
