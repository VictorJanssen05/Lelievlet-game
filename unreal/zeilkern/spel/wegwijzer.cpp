// Welke plekken de wegwijzer noemt als je aan wal bent. Hoe hij eruitziet, staat in meterbeeld.cpp (wegwijzers).
#include "wegwijzer.h"

#include <cmath>

#include "helling.h"

namespace vletspel {

namespace {
constexpr double ER_BIJ = 6.0, TE_VER = 300.0;      // m: dan zie je het zelf wel, en verder loop je niet
}  // namespace

/// kijk: waar de camera staat, zoals LoopInvoer::kijk.
void VletSpel::Binnen::zoek_wegen(double kijk) {
	meters.wegen.clear();
	if (!te_voet || meters.op_dek || meters.mee_motor >= 0 || meters.klus || helling->bezig()) return;
	const double vooruit = std::atan2(-std::cos(kijk), -std::sin(kijk));      // kompas
	const auto erbij = [&](const std::string& naam, double x, double z) {
		const double dx = x - loper.x, dz = z - loper.z, ver = std::hypot(dx, dz);
		if (ver < ER_BIJ || ver > TE_VER) return;
		for (Wegwijs& w : meters.wegen) {
			if (w.naam != naam) continue;
			if (ver < w.ver) w = {naam, ver, wrapf(std::atan2(dx, -dz) - vooruit, -GD_PI, GD_PI)};
			return;
		}
		meters.wegen.push_back({naam, ver, wrapf(std::atan2(dx, -dz) - vooruit, -GD_PI, GD_PI)});
	};
	erbij("Je boot", vlet.pos.x, vlet.pos.z);      // steeds in dezelfde volgorde, anders verspringen de regels onder het lopen
	for (const Motorplek& m : motorboten) {
		if (m.weg) continue;
		const Vector3 p = m.boot->plek();
		erbij(m.naam, p.x, p.z);
	}
	if (helling->er) {
		double x = 0.0, z = 0.0;
		helling->t.naar_kaart({helling::LOODS_A1 + 1.0, (helling::DEUR_D0 + helling::DEUR_D1) * 0.5}, x, z);
		erbij("Botenloods", x, z);
	}
}

}  // namespace vletspel
