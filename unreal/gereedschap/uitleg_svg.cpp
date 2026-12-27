// Tekent de uitleg over het zeilen als svg, om hem zonder Unreal te bekijken: vaart een halve minuut en kijkt dan mee met een nagemaakte camera. In deze map:
// g++ -std=c++20 -O2 uitleg_svg.cpp $(ls ../zeilkern/*/*.cpp | grep -v test_) -o /tmp/uitleg && /tmp/uitleg ../.. 5 270 > /tmp/uitleg.svg
// Eerste getal: wat er aanstaat (Toon in uitleg.h, op te tellen). Tweede: de koers. Derde: vanaf hoeveel graden naast de boeg je kijkt.
#include <cmath>
#include <cstdlib>

#include "../zeilkern/spel/lees_los.h"
#include "../zeilkern/spel/meterbeeld.h"
#include "svg.h"

using namespace vletspel;

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	const std::string spel = argv[1];
	const auto toon = static_cast<uint32_t>(argc > 2 ? std::atoi(argv[2]) : 1);
	VletSpel s;
	if (!s.laad([&](const char* n) { return lees_los(spel, n); }).empty()) return 2;
	Invoer in;
	in.automaat = true;
	in.koers_doel = argc > 3 ? std::atof(argv[3]) : 80.0;
	in.toon = toon;
	for (int i = 0; i < 1800; i++) {
		s.verder(1.0 / 60.0, in);
		in.toon = 0;
	}
	// camera 9 m van de boot, 3,5 m hoog, beeldhoek 70 graden
	const double naast = (argc > 4 ? std::atof(argv[4]) : 140.0) * 0.01745329, brand = 960.0 / std::tan(35.0 * 0.01745329);
	const Houding b = s.boot();
	const double koers = std::atan2(b.x.z, b.x.x) + naast;
	const Punt oog{b.plek.x + 9.0 * std::cos(koers), 3.5, b.plek.z + 9.0 * std::sin(koers)};
	const double kx = -std::cos(koers), kz = -std::sin(koers);
	Oog kijk;
	kijk.rechts = {-kz, 0.0, kx};
	kijk.op_scherm = [&](const Punt& p, double& x, double& y) {
		const double dx = p.x - oog.x, dz = p.z - oog.z, diep = dx * kx + dz * kz;
		if (diep < 0.1) return false;
		x = 960.0 + (dx * -kz + dz * kx) / diep * brand;
		y = 540.0 - (p.y - oog.y + 0.8) / diep * brand;
		return true;
	};
	Doek d;
	const auto in_boot = [&](const Punt& p) { return Punt{b.plek.x + b.x.x * p.x + b.y.x * p.y + b.z.x * p.z, b.plek.y + b.x.y * p.x + b.y.y * p.y + b.z.y * p.z, b.plek.z + b.x.z * p.x + b.y.z * p.y + b.z.z * p.z}; };
	for (int z = 0; z < 2; z++) {      // de zeilen als vakjes, met hun kleur
		const Zeil& q = s.zeil(z);
		for (size_t j = 0; j < 12; j++) {
			for (size_t i = 0; i < 14; i++) {
				std::vector<float> vak;
				for (const size_t k : {j * 15 + i, j * 15 + i + 1, j * 15 + i + 16, j * 15 + i + 15}) {
					double x = 0.0, y = 0.0;
					kijk.op_scherm(in_boot(q.punten[k]), x, y);
					vak.push_back(static_cast<float>(x));
					vak.push_back(static_cast<float>(y));
				}
				d.vlak(vak, q.kleuren.empty() ? 0xB04A3AFF : q.kleuren[j * 15 + i]);
			}
		}
	}
	for (int kant = 0; kant < 2; kant++) {
		for (const auto& draad : s.uitleg().wol[kant]) {
			std::vector<float> l;
			for (const Punt& p : draad) {
				double x = 0.0, y = 0.0;
				kijk.op_scherm(in_boot(p), x, y);
				l.push_back(static_cast<float>(x));
				l.push_back(static_cast<float>(y));
			}
			d.lijn(l, kant == 0 ? 0xFF3833FF : 0x2EF261FF, 3.0);
		}
	}
	MeterVraag v;
	v.uitleg = true;
	for (const auto& deel : {uitlegbeeld(s.uitleg(), kijk), meterbeeld(s.meters(), v), meetpaneel(s.uitleg(), 1920.0)}) d.uit.insert(d.uit.end(), deel.begin(), deel.end());
	schrijf_svg(stdout, d.uit);
	return 0;
}
