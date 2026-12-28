// Computerboten naast de boot van de speler (scripts/gameplay/wedstrijd_mode.gd). Hun route staat in wedstrijd/race_route.cpp.
#include "race_spel.h"

#include "../boten/vuile_wind.h"

namespace vletspel {

using namespace zeil;
using namespace wedstrijd;

static constexpr double HALF_LANG = 2.75, HALF_BREED = 0.90;      // m, een vlet als hindernis
static constexpr double KIJK = 0.1;                               // s, zo vaak kijkt de scheidsrechter

BootStand stand_van(const boten::Schipper& s) {
	const auto& b = s.boot;
	return {b.plek(), b.yaw(), b.hoogte, b.duik, b.phi, b.giek, b.fok, s.stand.roer, b.schijn_hoek};
}

BootStand meng(const BootStand& a, const BootStand& b, double t) {
	BootStand u = b;
	u.plek = a.plek + (b.plek - a.plek) * t;
	u.yaw = a.yaw + wrapf(b.yaw - a.yaw, -GD_PI, GD_PI) * t;
	u.hoogte = lerpf(a.hoogte, b.hoogte, t);
	u.duik = lerpf(a.duik, b.duik, t);
	u.helling = lerpf(a.helling, b.helling, t);
	u.giek = lerpf(a.giek, b.giek, t);
	u.fok = lerpf(a.fok, b.fok, t);
	u.roer = lerpf(a.roer, b.roer, t);
	return u;
}

RaceSpel::RaceSpel(const Baan& baan, int aantal, BoatPhysics& boot, EnvState& weer, const LakeData& plas, int eigen_boot, double voorsprong) : race(baan, aantal, weer, &plas, eigen_boot), phys(boot), env(weer) {
	race.voorsprong = voorsprong;
	was = Vector2(phys.pos.x, phys.pos.z);
	vorig = nieuw = standen();
	leg_in_de_weg();
	phys.vuile_wind_cb = [this](double wx, double wz) {      // de kern van de boten rekent met noord en oost
		std::vector<boten::Buur> buren;
		for (const Tegenstander& a : race.boten) buren.push_back({a.schipper.boot.plek().x, a.schipper.boot.plek().y, a.schipper.boot.yaw()});
		const Vector2 w = boten::vuile_wind(-wz, wx, -phys.pos.z, phys.pos.x, phys.get_compass_heading(), buren);
		return Vector2(w.y, -w.x);
	};
}

RaceSpel::~RaceSpel() {
	phys.vuile_wind_cb = nullptr;
	phys.obstacles = Variant::lijst({});
}

std::vector<BootStand> RaceSpel::standen() const {
	std::vector<BootStand> uit;
	for (const Tegenstander& a : race.boten) uit.push_back(stand_van(a.schipper));
	return uit;
}

void RaceSpel::leg_in_de_weg() {
	phys.obstacles = Variant::lijst({});
	const Vector2 ik(phys.pos.x, phys.pos.z);
	for (const Vaartuig& v : race.vaartuigen()) {
		if (v.plek.distance_to(ik) > 20.0) continue;
		const Vector2 half = v.boeg() * (HALF_LANG - HALF_BREED);
		phys.obstacles.append(Variant::boek({{"a", v.plek - half}, {"b", v.plek + half}, {"r", HALF_BREED}, {"v", v.vaart}}));
	}
}

std::string RaceSpel::dichtstbij(double binnen) const {
	std::string wie;
	for (const Tegenstander& a : race.boten) {
		const double d = a.schipper.boot.plek().distance_to(Vector2(phys.pos.x, phys.pos.z));
		if (d >= binnen) continue;
		binnen = d;
		wie = a.naam;
	}
	return wie;
}

bool RaceSpel::raakt_boot() const { return !dichtstbij(6.5).empty(); }

std::vector<RaceSpel::Nieuws> RaceSpel::stap(double dt, bool klap) {
	std::vector<Nieuws> uit;
	const Vector2 plek(phys.pos.x, phys.pos.z);
	const Vector3 f = phys.get_forward_xz();
	const Vaartuig ik{"Jij", plek, (plek - was) / dt, std::atan2(-getal(f.z), getal(f.x))};
	was = plek;
	gebotst |= klap;
	race.stap(dt, ik);
	if (race.gestart() && !getoeterd) {
		getoeterd = true;
		uit.push_back({"goed", race.voorsprong > 0.0 ? "Start! De andere boten wachten nog even." : "Start! Vaar over de startlijn.", 0.0});
	}
	if (race.voorsprong > 0.0 && !los && race.tijd() >= race.voorsprong) {
		los = true;
		uit.push_back({"let_op", "Nu mogen de andere boten ook!", 0.0});
	}
	kijk_t -= dt;
	if (kijk_t <= 0.0) {
		kijk_t = KIJK;
		std::vector<std::string> geraakt;
		if (gebotst && raakt_boot()) geraakt.push_back(dichtstbij(6.5));
		gebotst = false;
		for (const Oordeel& o : scheids.kijk(ik, race.vaartuigen(), env.wind_vec(), geraakt))
			uit.push_back({o.soort == Oordeel::GOED ? "goed" : "hard", o.zin, o.straf});
	}
	vorig = nieuw;
	nieuw = standen();
	leg_in_de_weg();
	return uit;
}

int RaceSpel::plaats(const BaanLoop& speler) const {
	int n = 0;
	for (const Race::Regel& r : race.stand(speler, Vector2(phys.pos.x, phys.pos.z))) {
		n++;
		if (r.jij) break;
	}
	return n;
}

}  // namespace vletspel
