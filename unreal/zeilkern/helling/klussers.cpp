// Wie welk karwei doet, hoe lang, en wat hij zegt. Zelfde getallen als loods_klussers.gd.
#include "klussers.h"

#include <algorithm>

namespace helling {

namespace {
constexpr double PI = 3.14159265358979323846;
constexpr double LOOP_V = 1.1, DRAAI_V = 4.0;             // m/s, rad/s
const Karwei VAST[] = {
	{{4.75, -19.56}, {4.75, -19.92}, eigen::K150, -1},       // de werkbank
	{{6.05, -19.56}, {6.05, -19.92}, eigen::K240, -1},
	{{9.35, -19.82}, {9.35, -20.20}, eigen::VERF_BEIGE, -1}, // de giek op de schragen
	{{3.35, -11.98}, {3.35, -11.62}, eigen::NIETS_VAST, -1}, // de verfhoek
};
constexpr int ACHTER = 3;                                 // de eerste drie zijn uit de weg van de kar
const char* const PRAAT[] = {"Staal kan tegen korrel 80, hout niet!", "Op hout nooit grover dan 150.", "Eerst ontvetten, dan pas verven!", "Hou je kwast een beetje schuin.",
		"Niet verven als het nog nat is, hoor.", "Wie heeft korrel 120 gezien?", "Handschoenen aan bij de ammonia!", "Mooi rood is niet lelijk.", "Dit wordt weer een plaatje."};
constexpr int AAN_BOOT[4] = {eigen::K80, eigen::K150, eigen::VERF_ROOD, eigen::K240};

double richting(const Plek& van, const Plek& naar) { return std::atan2(naar.d - van.d, naar.a - van.a); }
}

Klussers::Klussers(const Terrein& terrein) : t(terrein), weg({4, -42, 24, 22, 0.5, 3}, [this](const Plek& p) { return loopbaar(p); }) {
	toeval.zet_seed(95);
	for (int i = 0; i < AANTAL; i++) {
		Klusser w;
		w.werk = VAST[i];
		w.p = w.werk.sta;
		w.hoek = richting(w.p, w.werk.hand);
		w.nog = tussen(12.0, 40.0);
		w.maat = i * 4.0;
		wie.push_back(w);
	}
}

bool Klussers::loopbaar(const Plek& p, double ruim) const {
	return p.a > LOODS_A0 && p.a < LOODS_A1 && p.d > LOODS_D0 && p.d < LOODS_D1 && !t.geblokt(p, ruim);
}

std::vector<Karwei> Klussers::karweien(const LoodsDrukte& nu) const {
	std::vector<Karwei> uit(std::begin(VAST), std::begin(VAST) + (nu.kar ? ACHTER : std::size(VAST)));
	for (int i = 0; i < PLEKKEN && !nu.kar; i++) {
		if (!nu.bezet[i]) continue;
		const Stand& s = LOODS_PLEK[i];
		const Plek langs{std::sin(s.hoek), -std::cos(s.hoek)}, dwars{-langs.d, langs.a};
		for (const int kant : {-1, 1}) for (const bool voor : {false, true}) {
			const double x = voor ? 0.7 : -0.9;
			const auto naast = [&](double ver) { return Plek{s.a + langs.a * x + dwars.a * kant * ver, s.d + langs.d * x + dwars.d * kant * ver}; };
			if (loopbaar(naast(1.32), 0.25)) uit.push_back({naast(1.32), naast(0.89), AAN_BOOT[(i + kant + (voor ? 2 : 0) + 1) % 4], i});
		}
	}
	return uit;
}

void Klussers::kies(Klusser& w, const LoodsDrukte& nu) {
	const auto weghalen = [](std::vector<Karwei>& l, const auto& niet) { l.erase(std::remove_if(l.begin(), l.end(), niet), l.end()); };
	std::vector<Karwei> kan = karweien(nu);
	weghalen(kan, [&](const Karwei& k) {      // niet waar al iemand staat of heen gaat, en niet waar jij staat
		return std::any_of(wie.begin(), wie.end(), [&](const Klusser& q) { return afstand(q.werk.sta, k.sta) < 0.9; }) || (nu.te_voet && afstand(nu.jij, k.sta) <= (nu.klust ? 2.0 : 1.0));
	});
	// niet met z'n drieën aan de vletten: er blijft altijd iemand bij de bank of de verfhoek
	if (std::count_if(wie.begin(), wie.end(), [&](const Klusser& q) { return &q != &w && q.werk.boot >= 0; }) >= 2) weghalen(kan, [](const Karwei& k) { return k.boot >= 0; });
	if (kan.empty()) {
		w.nog = 5.0;
		return;
	}
	std::vector<Karwei> boot = kan;
	weghalen(boot, [](const Karwei& k) { return k.boot < 0; });
	const std::vector<Karwei>& uit = !boot.empty() && toeval.randf() < 0.65 ? boot : kan;      // liefst aan een boot
	w.werk = uit[een_van(uit.size())];
	weg.rooster();
	w.pad = weg.pad(w.p, w.werk.sta);
	w.nog = w.werk.spul == eigen::NIETS_VAST ? tussen(6.0, 9.0) : tussen(18.0, 45.0);
}

void Klussers::zeg(Klusser& w, const std::string& wat) {
	w.zegt = wat;
	w.zegt_t = 3.5;
	praat = tussen(14.0, 26.0);
}

void Klussers::loop(Klusser& w, double dt, double v) {
	const Plek doel = w.pad.front();
	const double ver = afstand(w.p, doel), stap = v * dt;
	w.vaart = v;
	if (ver > 0.01) w.hoek += std::clamp(std::remainder(richting(w.p, doel) - w.hoek, 2.0 * PI), -DRAAI_V * dt, DRAAI_V * dt);
	if (ver > stap) {
		w.p.a += (doel.a - w.p.a) / ver * stap;
		w.p.d += (doel.d - w.p.d) / ver * stap;
		return;
	}
	w.p = doel;
	w.pad.erase(w.pad.begin());
}

void Klussers::aan_het_werk(Klusser& w, double dt, const LoodsDrukte& nu) {
	const double mis = std::remainder(richting(w.p, w.werk.hand) - w.hoek, 2.0 * PI);
	w.hoek += std::clamp(mis, -DRAAI_V * dt, DRAAI_V * dt);
	w.vaart = 0.0;
	w.nog -= dt;
	if (w.nog <= 0.0) return kies(w, nu);
	w.werkt = std::fabs(mis) < 0.3 && std::fmod(tijd + w.maat, 13.0) >= 1.8;      // af en toe even rechtop kijken hoe het wordt
}

void Klussers::verder(double dt, const LoodsDrukte& nu) {
	tijd += dt;
	for (Klusser& w : wie) {
		w.zegt_t -= dt;
		if (w.zegt_t <= 0.0) w.zegt.clear();
		w.werkt = false;
		const bool achter = std::any_of(std::begin(VAST), std::begin(VAST) + ACHTER, [&](const Karwei& k) { return afstand(k.sta, w.werk.sta) < 0.01; });
		const bool boot_weg = w.werk.boot >= 0 && !nu.bezet[w.werk.boot];
		if ((nu.kar && !achter) || boot_weg || (nu.klust && afstand(nu.jij, w.werk.sta) < 1.3)) kies(w, nu);
		if (w.pad.empty()) aan_het_werk(w, dt, nu);
		else loop(w, dt, LOOP_V * (nu.kar ? 1.8 : 1.0));
	}
	praat -= dt;
	const bool binnen = nu.te_voet && nu.jij.a > LOODS_A0 && nu.jij.a < LOODS_A1 && nu.jij.d > LOODS_D0 && nu.jij.d < LOODS_D1;
	if (binnen && !was_binnen) zeg(*std::min_element(wie.begin(), wie.end(), [&](const Klusser& x, const Klusser& y) { return afstand(nu.jij, x.p) < afstand(nu.jij, y.p); }), "Hoi! Kom je ook klussen?");
	else if (binnen && praat <= 0.0) zeg(wie[een_van(wie.size())], PRAAT[een_van(std::size(PRAAT))]);
	was_binnen = binnen;
}

}  // namespace helling
