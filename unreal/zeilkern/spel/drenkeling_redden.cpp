// Als je de drenkeling hebt: hij zwemt naar de loefkant vlak achter het zijstag, hijst zich daar over het boord en blijft als vierde zitten tot de les verdergaat of ophoudt.
#include "drenkeling.h"

#include <cmath>

#include "../eigen/zeiler.h"
#include "helling.h"
#include "loods.h"

namespace vletspel {

namespace {
constexpr int VIERDE = Bemanning::PLEKKEN - 1;
constexpr double DICHTBIJ = 7.0;                      // m van het midden van de boot: dan heb je hem echt opgepikt
constexpr double SPRONG = 3.0;                        // m in een beeld: de boot begint ergens anders opnieuw
constexpr double VAART = 1.1, VLUG = 1.6, DRAAI = 2.2;      // m/s, om de boeg heen, en rad/s
constexpr double NAAST = 0.75, ER = 0.25;             // m van het boord, en zo dicht bij die plek is goed genoeg
constexpr double RECHTOP = 0.8;                       // s om van zwemmen weer rechtop te komen, met zijn gezicht naar de boot
constexpr double HOOGUIT = 14.0;                      // s: dan klimt hij erin waar hij is
constexpr double DEUR[2] = {0.12, 0.30};              // m voor het midden, vlet en schouw: vlak achter het zijstag, tussen de fokkenmaat en de volgende
constexpr double OM_DE_BOEG = 0.7;                    // m ervoor langs
}

void VletSpel::Binnen::teken_drenkeling(double dt, const std::vector<Voorwerp>& spullen) {
	Drenkeling& d = drenkeling;
	const Vector2 boot(vlet.pos.x, vlet.pos.z), boeg(std::cos(vlet.yaw), -std::sin(vlet.yaw)), dwars(-boeg.y, boeg.x);
	const auto water = [this](double x, double z) { return getal(plas.water_y(env, x, z, beeld.tijd)); };
	const auto weg = [&] {
		if (d.aan_boord()) mensen.wie[VIERDE].kleren = eigen::iemand(boot_nr * Bemanning::PLEKKEN + VIERDE);
		d.over.stop();
		d.fase = Drenkeling::WEG;
	};
	const bool sprong = boot.distance_to(d.boot_was) > SPRONG;
	d.boot_was = boot;
	if (d.stap(dt, beeld.tijd, spullen, boot, boeg, water, lijf, boot_nr, loods->scouts)) {
		if (d.fase != Drenkeling::LIGT) weg();
		d.fase = Drenkeling::LIGT;
		return;
	}
	if (d.fase == Drenkeling::WEG) return;
	if (sprong || (!bezig() && (!ponton.bezig() || scouts == Bemanning::PLEKKEN)) || te_voet || aan_stuur >= 0 || helling->droog()) return weg();
	Vector2 p(d.hij.plek.x, d.hij.plek.z);
	if (d.fase == Drenkeling::LIGT) {
		if (boot.distance_to(p) > DICHTBIJ) return weg();
		d.fase = Drenkeling::ZWEMT;
		d.zwemt_t = d.stil_t = 0.0;
	}
	Opvarende& plaats = mensen.wie[VIERDE];
	if (d.aan_boord()) plaats.kleren = d.hij.kleren;
	if (d.fase == Drenkeling::ZIT) return;
	if (d.fase == Drenkeling::KLIMT && plaats.zichtbaar) {
		if (!d.over.bezig()) d.over.begin_bij({DEUR[schouw ? 1 : 0], d.bakboord ? -1.0 : 1.0});
		const Stand3 wal{draai_y(GD_PI * 0.5 - d.hij.koers), Vector3(d.hij.plek.x, d.hij.plek.y, d.hij.plek.z)};
		d.lijf->volg(dt, {LijfStand::ZWEM, 0.0, 0.0});
		stap_over(d.over, dt, -1, beeld.boot, schouw, plaats.lijf.get(), {}, *d.lijf, wal);
		if (!d.over.bezig()) d.fase = Drenkeling::ZIT;
		return;
	}

	// aan loef, daar zit de bemanning ook; ligt hij aan lij, dan zwemt hij eerst om de boeg heen
	const double langs = (p - boot).dot(boeg), zij = (p - boot).dot(dwars), half = tuigen[schouw ? 1 : 0].half_lang;
	if (d.zwemt_t <= 0.0) d.bakboord = beeld.kant == 0;
	const double kant = d.bakboord ? -1.0 : 1.0, ruim = tuigen[schouw ? 1 : 0].half_breed + NAAST;
	const double daar = DEUR[schouw ? 1 : 0], voorbij = half + OM_DE_BOEG;
	double naar_x = daar, naar_z = kant * ruim;
	const bool om_heen = zij * kant < ruim - 0.35 && !(langs < -half - 0.3);
	if (om_heen) {
		naar_x = voorbij;
		if (langs < voorbij - 0.3) naar_z = -kant * maxf(ruim, -zij * kant);      // eerst langs de romp naar voren
	} else if (zij * kant < ruim - 0.35) naar_x = -half - 0.6;                 // achter de boot: eerst opzij
	const Vector2 doel = boot + boeg * naar_x + dwars * naar_z, heen = doel - p;
	const bool er_bijna = !om_heen && naar_x == daar;
	const double ver = er_bijna ? heen.length() : heen.length() + 1.0, stap = minf(heen.length(), (om_heen ? VLUG : VAART) * dt);
	if (ver > 1e-6) p = p + heen * (stap / maxf(heen.length(), 1e-6));
	d.zwemt_t += dt;
	const Vector2 kijkt = ver > 2.0 * ER && d.stil_t <= 0.0 ? heen : dwars * -kant;
	const double om = std::remainder(std::atan2(getal(kijkt.x), -getal(kijkt.y)) - d.hij.koers, GD_TAU);
	d.hij.koers += clampf(om, -DRAAI * dt, DRAAI * dt);
	if (d.stil_t > 0.0 || ver < ER) d.stil_t += absf(om) < 0.3 || d.stil_t <= 0.0 ? dt : 0.0;
	d.hij.plek.y += water(p.x, p.y) - water(d.hij.plek.x, d.hij.plek.z);
	d.hij.plek.x = p.x;
	d.hij.plek.z = p.y;
	d.hij.naam.clear();
	d.lijf->volg(dt, {LijfStand::ZWEM, d.stil_t <= 0.0 ? VAART : 0.0, 0.0});
	if (d.fase == Drenkeling::ZWEMT && (d.stil_t > RECHTOP || d.zwemt_t > HOOGUIT)) d.fase = Drenkeling::KLIMT;
	loods->scouts.push_back(d.hij);
}

}  // namespace vletspel
