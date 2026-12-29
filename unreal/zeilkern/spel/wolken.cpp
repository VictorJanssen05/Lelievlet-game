// Welke spraakwolken je ziet, en hoe ze eruitzien.
#include "wolken.h"

#include <algorithm>
#include <cmath>

#include "voorkeuren.h"

namespace vletspel {

namespace {
constexpr double KOMT = 0.15, GAAT = 0.25;                               // s
constexpr double MAAT = 27.0, NAAM = 20.0, BREED = 400.0;                // letters, en hoe breed een regel hooguit is
constexpr double RUIM = 18.0, STAART = 24.0, HALF = 11.0, ROND = 20.0;
constexpr double BOVEN = 130.0, ONDER = 1000.0, KANT = 14.0, TUSSEN = 10.0;      // boven in het midden staan de meldingen
constexpr double NAAM_LANG = 14;                                         // letters; een langer stuk voor de dubbele punt hoort bij de zin
constexpr uint32_t PAPIER = 0xFFFDF6F2, INKT = 0x14222EFF, WIE = 0x9A3B22FF, SCHADUW = 0x00000038;

uint32_t licht(uint32_t k, double f) { return (k & 0xFFFFFF00u) | static_cast<uint32_t>(std::lround((k & 255u) * std::clamp(f, 0.0, 1.0))); }

struct Vak { double x, y, b, h; };
bool raakt(const Vak& p, const Vak& q) { return p.x < q.x + q.b + TUSSEN && q.x < p.x + p.b + TUSSEN && p.y < q.y + q.h + TUSSEN && q.y < p.y + p.h + TUSSEN; }
}

void Wolken::zeg(const void* wie, const Punt& plek, const std::string& tekst, double bereik) {
	if (!tekst.empty()) vragen.push_back({{wie, plek, tekst, 0.0}, bereik});
}

void Wolken::verder(double dt, const zeil::Vector2& ik) {
	const auto ver = [&](const Wolk& w) { return ik.distance_to(zeil::Vector2(w.plek.x, w.plek.z)); };
	std::erase_if(vragen, [&](const Vraag& v) { return ver(v.w) > v.bereik; });
	for (Wolk& w : toont) {
		const auto nog = std::find_if(vragen.begin(), vragen.end(), [&](const Vraag& v) { return v.w.wie == w.wie; });
		if (nog == vragen.end()) {
			w.zicht -= dt / GAAT;
			continue;
		}
		w.plek = nog->w.plek;
		w.tekst = nog->w.tekst;
		w.zicht = std::min(1.0, w.zicht + dt / KOMT);
		vragen.erase(nog);
	}
	std::erase_if(toont, [](const Wolk& w) { return w.zicht <= 0.0; });
	std::sort(vragen.begin(), vragen.end(), [&](const Vraag& p, const Vraag& q) { return ver(p.w) < ver(q.w); });
	for (const Vraag& v : vragen) {
		if (toont.size() >= HOOGSTENS) break;
		toont.push_back(v.w);
		toont.back().zicht = std::clamp(dt / KOMT, 0.01, 1.0);
	}
	vragen.clear();
}

std::vector<MeterDing> spraakwolken(const std::vector<WolkPlek>& wie, double breed) {
	std::vector<MeterDing> uit;
	const double groot = 1.0 + 0.1 * wil(TEKST_MAAT), m = MAAT * groot, n = NAAM * groot, ruim = RUIM * groot;
	std::vector<Vak> bezet;
	for (const WolkPlek& w : wie) {
		if (w.x < -60.0 || w.x > breed + 60.0 || w.y < 0.0 || w.y > 1080.0 + 60.0) continue;      // hij staat buiten beeld
		std::string naam, zin = w.tekst;
		const size_t punt = zin.find(": ");
		if (punt != std::string::npos && punt <= NAAM_LANG) {
			naam = zin.substr(0, punt);
			zin = zin.substr(punt + 2);
		}
		const std::vector<std::string> regels = regels_van(zin, m, BREED * groot);
		double lang = naam.empty() ? 0.0 : tekst_breed(naam, n);
		for (const std::string& r : regels) lang = std::fmax(lang, tekst_breed(r, m));
		const double kop = naam.empty() ? 0.0 : n * 1.25;
		Vak v{0.0, 0.0, lang + ruim * 2.0, kop + m * REGEL_HOOG * static_cast<double>(regels.size()) + ruim * 1.3};
		v.x = std::clamp(w.x - v.b * 0.5, KANT, std::fmax(KANT, breed - v.b - KANT));
		v.y = std::clamp(w.y - STAART * groot - v.h, BOVEN, ONDER - v.h);
		for (size_t keer = 0; keer < bezet.size() + 1; keer++)
			for (const Vak& q : bezet) if (raakt(v, q)) {      // erboven, en past dat niet, dan ernaast
				if (q.y - TUSSEN - v.h - 1.0 >= BOVEN) v.y = q.y - TUSSEN - v.h - 1.0;
				else v.x = q.x + q.b * 0.5 < breed * 0.5 ? q.x + q.b + TUSSEN + 1.0 : q.x - v.b - TUSSEN - 1.0;
			}
		bezet.push_back(v);
		Doek d;
		const double midden = v.x + v.b * 0.5, zij = std::fmax(0.0, v.b * 0.5 - (ROND + HALF) * groot), voet = std::clamp(w.x, midden - zij, midden + zij), onder = v.y + v.h;
		d.vak(v.x + 3.0, v.y + 4.0, v.b, v.h, licht(SCHADUW, w.zicht), ROND * groot);
		if (w.y > onder + 4.0) d.vlak({static_cast<float>(voet - HALF * groot), static_cast<float>(onder), static_cast<float>(voet + HALF * groot), static_cast<float>(onder), static_cast<float>(w.x), static_cast<float>(w.y)}, licht(PAPIER, w.zicht));
		d.vak(v.x, v.y, v.b, v.h, licht(PAPIER, w.zicht), ROND * groot);
		double y = v.y + ruim * 0.55;
		if (!naam.empty()) d.tekst(v.x + ruim, y, naam, licht(WIE, w.zicht), n);
		y += kop;
		for (const std::string& r : regels) {
			d.tekst(naam.empty() ? midden : v.x + ruim, y, r, licht(INKT, w.zicht), m, naam.empty() ? 0 : -1);
			y += m * REGEL_HOOG;
		}
		uit.insert(uit.begin(), d.uit.begin(), d.uit.end());      // de volgende komt erachter, dan valt zijn staartje niet over deze tekst
	}
	return uit;
}

}  // namespace vletspel
