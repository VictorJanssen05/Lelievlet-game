// Welke spraakwolken je ziet, en hoe ze eruitzien.
#include "wolken.h"

#include <algorithm>
#include <cmath>

#include "voorkeuren.h"

namespace vletspel {

namespace {
constexpr double KOMT = 0.15, GAAT = 0.25;                               // s
constexpr double MAAT = 27.0, NAAM = 20.0, BREED = 400.0;                // letters, en hoe breed een regel hooguit is
constexpr double RUIM = 18.0, STAART = 24.0, HALF = 11.0, ROND = 20.0, LANGST = 60.0;
constexpr double BOVEN = 130.0, ONDER = 1000.0, KANT = 14.0, TUSSEN = 10.0;      // boven in het midden staan de meldingen
constexpr double NAAM_LANG = 14;                                         // letters; een langer stuk voor de dubbele punt hoort bij de zin
constexpr uint32_t PAPIER = 0xFFFDF6F2, INKT = 0x14222EFF, WIE = 0x9A3B22FF, SCHADUW = 0x00000038;

uint32_t licht(uint32_t k, double f) { return (k & 0xFFFFFF00u) | static_cast<uint32_t>(std::lround((k & 255u) * std::clamp(f, 0.0, 1.0))); }

bool raakt(const SchermVak& p, const SchermVak& q) { return p.x < q.x + q.b + TUSSEN && q.x < p.x + p.b + TUSSEN && p.y < q.y + q.h + TUSSEN && q.y < p.y + p.h + TUSSEN; }

/// Schuift v naar de dichtstbijzijnde vrije plek: tegen een bezet vak aan. Naar beneden liever niet, daar staat wie praat.
bool zoek_plek(SchermVak& v, const std::vector<SchermVak>& bezet, double breed) {
	const auto vrij = [&](const SchermVak& p) { return std::none_of(bezet.begin(), bezet.end(), [&](const SchermVak& q) { return raakt(p, q); }); };
	if (vrij(v)) return true;
	constexpr double NET = TUSSEN + 0.5;
	std::vector<double> xs{v.x}, ys{v.y};
	for (const SchermVak& q : bezet) {
		for (const double x : {q.x - v.b - NET, q.x + q.b + NET}) if (x >= KANT && x + v.b <= breed - KANT) xs.push_back(x);
		for (const double y : {q.y - v.h - NET, q.y + q.h + NET}) if (y >= BOVEN && y + v.h <= ONDER) ys.push_back(y);
	}
	double best = 1e18;
	SchermVak goed = v;
	for (const double x : xs) for (const double y : ys) {
		const double over = std::hypot(x - v.x, y > v.y ? (y - v.y) * 2.0 : y - v.y);
		const SchermVak p{x, y, v.b, v.h};
		if (over >= best || !vrij(p)) continue;
		best = over, goed = p;
	}
	v = goed;
	return best < 1e18;
}
}

void bezet_door(const std::vector<MeterDing>& lijst, double breed, std::vector<SchermVak>& uit) {
	for (const MeterDing& d : lijst) {
		if (d.punten.size() < 2) continue;
		double l = d.punten[0], t = d.punten[1], r = l, o = t;
		if (d.soort == MeterDing::TEKST) {
			const double lang = tekst_breed(d.tekst, d.maat);
			l -= d.uitlijnen < 0 ? 0.0 : d.uitlijnen == 0 ? lang * 0.5 : lang;
			r = l + lang, o = t + d.maat * REGEL_HOOG;
		} else if (d.soort == MeterDing::VAK || d.soort == MeterDing::PLAATJE) {
			if (d.punten.size() > 2) r = l + d.punten[2], o = t + d.punten[d.punten.size() > 3 ? 3 : 2];
		} else {
			for (size_t i = 0; i + 1 < d.punten.size(); i += 2) {
				l = std::fmin(l, d.punten[i]), r = std::fmax(r, d.punten[i]);
				t = std::fmin(t, d.punten[i + 1]), o = std::fmax(o, d.punten[i + 1]);
			}
		}
		if (r - l > breed * 0.9 && o - t > 1080.0 * 0.9) continue;
		// de letters en knopjes in een paneel hoeven niet apart
		if (std::none_of(uit.begin(), uit.end(), [&](const SchermVak& q) { return l >= q.x && t >= q.y && r <= q.x + q.b && o <= q.y + q.h; })) uit.push_back({l, t, r - l, o - t});
	}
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

std::vector<MeterDing> spraakwolken(const std::vector<WolkPlek>& wie, double breed, const std::vector<SchermVak>& al) {
	std::vector<MeterDing> uit;
	const double groot = 1.0 + 0.1 * wil(TEKST_MAAT), m = MAAT * groot, n = NAAM * groot, ruim = RUIM * groot;
	std::vector<SchermVak> bezet = al;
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
		SchermVak v{0.0, 0.0, lang + ruim * 2.0, kop + m * REGEL_HOOG * static_cast<double>(regels.size()) + ruim * 1.3};
		v.x = std::clamp(w.x - v.b * 0.5, KANT, std::fmax(KANT, breed - v.b - KANT));
		v.y = std::clamp(w.y - STAART * groot - v.h, BOVEN, ONDER - v.h);
		if (!zoek_plek(v, bezet, breed)) continue;
		bezet.push_back(v);
		Doek d;
		const double midden = v.x + v.b * 0.5, zij = std::fmax(0.0, v.b * 0.5 - (ROND + HALF) * groot), voet = std::clamp(w.x, midden - zij, midden + zij), onder = v.y + v.h;
		d.vak(v.x + 3.0, v.y + 4.0, v.b, v.h, licht(SCHADUW, w.zicht), ROND * groot);
		const double ver = std::hypot(w.x - voet, w.y - onder), kort = ver > LANGST * groot ? LANGST * groot / ver : 1.0;      // ver opzij geschoven: het staartje wijst alleen zijn kant op
		const double px = voet + (w.x - voet) * kort, py = onder + (w.y - onder) * kort;
		const bool erover = std::any_of(al.begin(), al.end(), [&](const SchermVak& q) { return px > q.x && px < q.x + q.b && py > q.y && py < q.y + q.h; });      // de panelen zijn half doorzichtig
		if (w.y > onder + 4.0 && !erover) d.vlak({static_cast<float>(voet - HALF * groot), static_cast<float>(onder), static_cast<float>(voet + HALF * groot), static_cast<float>(onder), static_cast<float>(px), static_cast<float>(py)}, licht(PAPIER, w.zicht));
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
