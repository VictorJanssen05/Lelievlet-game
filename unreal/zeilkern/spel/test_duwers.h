// Meet voor test_loods.cpp of wie de kar duwt zijn handen echt tegen de boot heeft. Zelf gemeten, los van spel/duwers.cpp: hoe ver elke handpalm van de huid af is.
#pragma once
#include <algorithm>
#include <map>

#include "../eigen/romp.h"
#include "stand3.h"
#include "test_klusser.h"

namespace klusproef {

struct DuwProef {
	eigen::Romp romp;
	double verst = 0.0, dichtst = 9.0, sprong = 0.0;
	int telt = 0, beelden = 0, los = 0, meest = 0;
	struct Toen { double s = 0.0; Vector3 palm[2]; };
	std::map<const Lijf*, Toen> bezig;
	explicit DuwProef(const std::string& glb) { romp.lees_glb(glb); }

	void een(const VletSpel& s, const Lijf& l, const Punt& voeten, double koers) {
		const Stand3 mens{draai_y(GD_PI * 0.5 - koers), Vector3(voeten.x, voeten.y, voeten.z)}, boot = stand(s.boot());
		const Basis om = boot.basis.inverse();
		Toen& toen = bezig[&l];
		toen.s += 1.0 / 60.0;
		for (int kant = 0; kant < 2; kant++) {
			const std::array<double, 3> p = l.palm_in(l.stand_nu(), kant);
			const Vector3 eigen_palm(p[0], p[1], p[2]), palm = om * (mens * eigen_palm - boot.plek), voor = om * mens.basis.kolom(0), opzij = om * mens.basis.kolom(2);
			if (toen.s > 1.0) sprong = std::fmax(sprong, (eigen_palm - toen.palm[kant]).length());
			toen.palm[kant] = eigen_palm;
			if (toen.s < 0.8) continue;      // zijn handen zijn er nog naar onderweg
			if (++telt % 7) continue;      // een kijklijn is duur
			double af = 9.0;      // naar voren en schuin naar voren, want de spiegel en het boord staan schuin
			for (const double u : {-0.8, -0.4, 0.0, 0.4, 0.8}) for (const double w : {-0.8, -0.4, 0.0, 0.4, 0.8}) {
				const Vector3 heen = (voor + opzij * u + Vector3(0.0, w, 0.0)).normalized(), van = palm - heen * 0.4;
				const eigen::Romp::Raak q = romp.raak({van.x, van.y, van.z}, {heen.x, heen.y, heen.z}, 1.0);
				if (q.er) af = std::fmin(af, std::hypot(q.punt.x - van.x, q.punt.y - van.y, q.punt.z - van.z) - 0.4);
			}
			beelden++;
			if (af > 1.0) { los++; continue; }
			verst = std::fmax(verst, af);
			dichtst = std::fmin(dichtst, af);
		}
	}
	void meet(const VletSpel& s) {
		int nu = 0;
		const auto kijk = [&](const Lijf& l, const Punt& voeten, double koers) {
			if (l.doet() != LijfStand::DUW) { bezig.erase(&l); return; }
			nu++;
			een(s, l, voeten, koers);
		};
		kijk(s.lijf(), {s.loper().x, s.loper().y, s.loper().z}, s.loper_koers());
		for (const AndereLoper& l : s.andere_lopers()) kijk(*l.lijf, l.plek, l.koers);
		meest = std::max(meest, nu);
	}
};

}  // namespace klusproef
