// Waar de drenkeling aan boord komt: altijd aan loef, vlak achter het zijstag, van welke kant hij ook aan komt zwemmen, zonder door de romp of door iemand heen te gaan.
#include <cmath>
#include <cstdio>
#include <functional>
#include <map>
#include <memory>

#define private public      // hij wordt hier zelf naast de boot gelegd
#include "vlet_spel.h"
#undef private
#include "vlet_binnen.h"

using namespace vletspel;

int test_loefkant(VletSpel& s) {
	int mis = 0;
	constexpr double DT = 1.0 / 60.0, STAG[2] = {0.56, 0.62};      // m voor het midden: het oog van het zijstag, vlet en schouw
	const auto meld = [&](bool goed, const char* boot, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s aan loef, %s, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", boot, wat, a, b);
	};
	Invoer in;
	for (int soort = 0; soort < 2; soort++) {
		const char* const naam = soort ? "schouw" : "vlet";
		double langst = 0.0, voorst = -9.0, achterst = 9.0, romp = 9.0, dichtbij = 9.0, schok = 0.0;
		int fout_kant = 0, niet = 0, kanten = 0;
		for (int geval = 0; geval < 16; geval++) {
			const bool aan_lij = (geval & 1) != 0, stuurboord = (geval & 2) != 0;
			const double begin = std::array<double, 4>{-3.6, -1.5, 0.5, 2.4}[static_cast<size_t>(geval / 4)];
			s.begin_les("W1-02", false);
			auto& b = *s.b;
			if (b.schouw != (soort == 1)) b.neem_boot(soort ? 8 : 0);
			for (int i = 0; i < 200; i++) {
				b.vlet.yaw = stuurboord ? 0.0 : zeil::GD_PI;
				s.verder(DT, in), s.scherm(1920, DT, {}, false, 1, 0);
			}
			const int kant = b.beeld.kant;
			kanten |= 1 << kant;
			Drenkeling& d = b.drenkeling;
			d.over.stop();
			if (!d.lijf) d.lijf = std::make_unique<Lijf>(b.lijf);
			const auto plaats = [&](double x, double z) { return stand(b.beeld.boot) * zeil::Vector3(x, 0.0, z); };
			const zeil::Vector3 p = plaats(begin, (kant == 1 ? 1.0 : -1.0) * (aan_lij ? -2.2 : 2.2));
			d.hij = {};
			d.hij.plek = {p.x, s.waterhoogte(p.x, p.z) - 0.3, p.z};
			d.hij.lijf = d.lijf.get();
			d.fase = Drenkeling::LIGT;
			d.boot_was = zeil::Vector2(b.vlet.pos.x, b.vlet.pos.z);
			const auto lag = b.vlet.pos;
			double t = 0.0;
			bool over = false, was_er = false;
			zeil::Vector3 was;
			for (; t < 16.0 && d.fase != Drenkeling::ZIT && d.fase != Drenkeling::WEG; t += DT) {
				b.vlet.yaw = stuurboord ? 0.0 : zeil::GD_PI;      // de boot ligt stil
				b.vlet.pos.x = lag.x, b.vlet.pos.z = lag.z;
				s.verder(DT, in);
				s.scherm(1920, DT, {}, false, 1, 0);
				const Stand3 h = stand(b.beeld.boot);
				const zeil::Basis terug = h.basis.transposed();
				const auto& ik = b.mensen.wie[3];
				zeil::Vector3 heup;
				if (d.aan_boord() && ik.zichtbaar) {
					const auto q = ik.lijf->heup_in(ik.lijf->stand_nu());
					heup = zeil::Vector3(q[0], q[1], q[2]);
					for (size_t k = 0; k < 3; k++) {
						const auto a = b.mensen.wie[k].lijf->heup_in(b.mensen.wie[k].lijf->stand_nu()), kop = b.mensen.wie[k].lijf->hoofd_in(b.mensen.wie[k].lijf->stand_nu());
						const auto mijn = ik.lijf->hoofd_in(ik.lijf->stand_nu());
						dichtbij = std::fmin(dichtbij, std::fmin(std::hypot(a[0] - q[0], a[2] - q[2]), std::sqrt(std::pow(kop[0] - mijn[0], 2) + std::pow(kop[1] - mijn[1], 2) + std::pow(kop[2] - mijn[2], 2))));
					}
					if (!over && std::fabs(q[2]) < 0.9) {
						over = true;
						voorst = std::fmax(voorst, q[0]), achterst = std::fmin(achterst, q[0]);
						if ((q[2] > 0.0) != (kant == 1)) fout_kant++;
					}
				} else {
					heup = terug * (zeil::Vector3(d.hij.plek.x, d.hij.plek.y, d.hij.plek.z) - h.plek);
					if (std::fabs(heup.x) < 2.4) romp = std::fmin(romp, std::fabs(heup.z));
				}
				if (was_er && over) schok = std::fmax(schok, (heup - was).length());
				was = heup, was_er = true;
			}
			if (d.fase != Drenkeling::ZIT) niet++, std::printf("  geval %d kant %d fase %d na %.1f s\n", geval, kant, static_cast<int>(d.fase), t);
			langst = std::fmax(langst, t);
		}
		meld(niet == 0 && kanten == 3, naam, "hij komt altijd aan boord, over allebei de boegen; s dat het hoogstens duurt", langst, niet);
		meld(fout_kant == 0, naam, "keren aan de verkeerde kant", fout_kant, 0.0);
		meld(voorst < STAG[soort] && achterst > STAG[soort] - 0.7, naam, "m voor het midden, vlak achter het zijstag", achterst, voorst);
		meld(romp > 1.0, naam, "hij zwemt niet door de romp, m naast het midden", romp, 0.0);
		meld(dichtbij > 0.22, naam, "hij klimt niet door een ander heen, m", dichtbij, 0.0);
		meld(schok < 0.08, naam, "zijn heupen verspringen niet, m per beeld", schok, 0.0);
	}
	return mis;
}
