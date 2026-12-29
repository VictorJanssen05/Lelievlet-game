// De vlaggen: waaien ze met de wind mee, hangen ze slap bij weinig wind, en rekt het doek niet uit.
#include <cmath>
#include <cstdio>
#include <string>

#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

namespace {
constexpr int NU = VlagBeeld::NU, NV = VlagBeeld::NV;

double ver(const Punt& a, const Punt& b) { return std::sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y) + (a.z - b.z) * (a.z - b.z)); }
const Punt& hoek(const VlagBeeld& b, int i, int j) { return b.punten[static_cast<size_t>(j * (NU + 1) + i)]; }
}

/// uit: hier komen de vlaggen bij vier windsterktes als json, voor een voorproefje buiten Unreal; of leeg.
int test_vlaggen(const std::string& spel, const std::string& uit) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s vlaggen, %s: %.3f, %.3f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	std::FILE* f = uit.empty() ? nullptr : std::fopen(uit.c_str(), "w");
	if (f) std::fprintf(f, "[");
	double rek = 0.0, zak[4] = {}, mee[4] = {}, sprong = 0.0, slag = 0.0;
	const double sterk[4] = {0.5, 2.5, 6.0, 11.0};
	for (int k = 0; k < 4; k++) {
		Vlaggen v;
		v.begin(0);
		Punt was;
		for (int n = 0; n < 1200; n++) {
			v.verder([&](const Punt&) { return Punt{0.0, 0.0, sterk[k]}; }, 1.0 / 60.0);      // naar het zuiden
			const VlagBeeld& b = v.beeld()[0];
			const Vlaggen::Vlag& w = v.lijst()[0];
			for (int j = 0; j <= NV; j++) {
				double lang = 0.0;
				for (int i = 0; i < NU; i++) lang += ver(hoek(b, i, j), hoek(b, i + 1, j));
				rek = std::fmax(rek, std::fabs(lang / w.lang - 1.0));
			}
			const Punt &eind = hoek(b, NU, 0), &stok = hoek(b, 0, 0);
			zak[k] += (stok.y - eind.y) / w.lang / 1200.0;
			mee[k] += (eind.z - stok.z) / w.lang / 1200.0;
			if (n > 0 && k == 3) sprong = std::fmax(sprong, ver(eind, was));
			if (n > 0 && k == 2) slag += std::fabs(eind.x - was.x) / 20.0;
			was = eind;
			if (f && n == 700) {
				for (const VlagBeeld& q : v.beeld()) {
					if (!q.zichtbaar) continue;
					std::fprintf(f, "%s{\"wind\":%g,\"soort\":\"%s\",\"punten\":[", k + (&q - v.beeld().data()) > 0 ? "," : "", sterk[k], q.soort);
					for (size_t p = 0; p < q.punten.size(); p++) std::fprintf(f, "%s[%.4f,%.4f,%.4f]", p ? "," : "", q.punten[p].x, q.punten[p].y, q.punten[p].z);
					std::fprintf(f, "]}");
				}
			}
		}
	}
	if (f) {
		std::fprintf(f, "]");
		std::fclose(f);
	}
	meld(rek < 1e-4, "het doek rekt niet uit (deel)", rek);
	meld(zak[0] > 0.85 && zak[1] > 0.45, "bij bijna geen wind hangen ze langs de stok (deel van de lengte omlaag bij 0,5 en 2,5 m/s)", zak[0], zak[1]);
	meld(zak[3] < 0.15 && mee[3] > 0.75, "bij harde wind staan ze strak met de wind mee (omlaag en langs de wind)", zak[3], mee[3]);
	meld(zak[0] > zak[1] && zak[1] > zak[2] && zak[2] > zak[3], "meer wind tilt ze verder op", zak[2], mee[2]);
	meld(slag > 0.3 && sprong < 0.35, "het eind wappert zonder te verspringen (m/s opzij bij 6 m/s, m per beeld bij 11 m/s)", slag, sprong);
	for (int gebied = 0; gebied < 2; gebied++) {      // in het spel: allemaal te zien, en van de wind af
		VletSpel s;
		const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); }, gebied);
		if (!fout.empty()) {
			std::printf("[FOUT] vlaggen: %s niet gelezen\n", fout.c_str());
			return mis + 1;
		}
		for (int n = 0; n < 240; n++) {
			s.verder(1.0 / 60.0, Invoer());
			s.effecten({0.0, 3.0, 0.0});
		}
		const double van = s.meters().wind_uit * 3.14159265358979 / 180.0;
		int goed = 0;
		for (const VlagBeeld& b : s.vlaggen()) {
			if (!b.zichtbaar) continue;
			const Punt &a = hoek(b, 0, 0), &e = hoek(b, NU, 0);
			if (-(e.x - a.x) * std::sin(van) + (e.z - a.z) * std::cos(van) > 0.3 && ver(a, b.punten[0]) < 1e-9) goed++;
		}
		meld(goed == (gebied ? 4 : 5) && s.vlaggen().size() == (gebied ? 4u : 5u), gebied ? "in Harderhaven waaien ze alle vier van de wind af" : "op de plas waaien ze alle vijf van de wind af", goed);
	}
	return mis;
}
