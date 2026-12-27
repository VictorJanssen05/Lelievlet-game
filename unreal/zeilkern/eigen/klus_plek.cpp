// Klussen aan een plek: schuren, wassen, spoelen, drogen, gronden en verven op een raster.
#include "klus_plek.h"

#include <cmath>

#include "plaats.h"

namespace eigen {

namespace {
constexpr int N = KlusPlek::N;
constexpr double KWAST_R = 0.062;      // m, straal van wat je hand in één keer raakt
constexpr double GENOEG = 0.93;        // deel van de vakjes dat goed moet zijn om de stap af te ronden
constexpr double WATER_Y = 0.05;       // m boven de waterlijn: tot hier kun je de romp doen
constexpr double KAAL = 0.7;           // vanaf deze ernst zit je op blank staal: dan moet er eerst grondverf op
constexpr double GLAD = 0.7;           // ruwer dan dit zie je krassen door de blanke lak
/// haalt oude verf weg (per s), hoe glad het wordt (0..1), hoe erg goede verf eromheen slijt (0..1), en hoe snel (per s); K80 tot en met K240
constexpr double KORREL[4][4] = {{2.4, 0.15, 0.90, 1.6}, {1.7, 0.45, 0.50, 0.9}, {1.25, 0.80, 0.24, 0.5}, {0.75, 1.0, 0.0, 0.0}};
const char* const NAMEN[7] = {"Schuren", "Wassen", "Spoelen", "Drogen", "Verven", "Klaar", "Gronden"};
const char* const NAMEN_HOUT[7] = {"Schuren", "", "Stof afnemen", "Drogen", "Lakken", "Klaar", ""};
const char* const KLEUR[4] = {"rood", "geel", "beige", "lak"};

float naar(double was, double doel, double stap) { return static_cast<float>(std::fabs(doel - was) <= stap ? doel : was + (doel > was ? stap : -stap)); }
size_t nr(int i) { return static_cast<size_t>(i); }
}

KlusPlek::KlusPlek(const SchadePlek& van) : d(van) {
	d.n = een_lang(d.n);
	if (d.zone == GEEL || d.zone == BEIGE)      // ronde randen: recht van opzij werken
		d.n = std::hypot(d.n.x, d.n.z) > 0.2 ? een_lang({d.n.x, 0.0, d.n.z}) : Plaats{0.0, 0.0, d.p.z < 0.0 ? -1.0 : 1.0};
	const Plaats as = std::fabs(d.n.x) < 0.8 ? Plaats{1.0, 0.0, 0.0} : Plaats{0.0, 0.0, 1.0};      // op de spiegel loopt "langs" dwarsscheeps
	t = een_lang(as - d.n * punt(d.n, as));
	b = kruis(d.n, t);
	for (std::vector<float>* a : {&vorm, &schade, &fijn, &vuil, &sop, &nat, &verf}) a->assign(N * N, 0.0f);
}

void KlusPlek::uv(const Plaats& q, double& u, double& v) const {
	const Plaats w = q - d.p;
	u = punt(w, t) / (2.0 * d.r) + 0.5;
	v = punt(w, b) / (2.0 * d.r) + 0.5;
}

void KlusPlek::vul(const std::vector<uint8_t>& romp, const std::vector<float>& vast) {
	doet_mee.clear();
	const std::vector<float> vv = vast.empty() ? vorm_van(d.soort, d.hoek, d.zaad) : vast;
	begin = 0.0;
	kan = romp.empty() ? std::vector<uint8_t>(N * N, 1) : romp;
	for (int y = 0; y < N; y++) {
		for (int x = 0; x < N; x++) {
			const size_t i = nr(y * N + x);
			if (d.zone == ROOD && (d.p + t * ((2.0 * x / N - 1.0) * d.r) + b * ((2.0 * y / N - 1.0) * d.r)).y < WATER_Y) kan[i] = 0;      // daaronder wordt het onderwaterschip
			const float v = kan[i] ? vv[i] : 0.0f;
			vorm[i] = schade[i] = v;
			fijn[i] = 1.0f;
			if (v > 0.05f) {
				doet_mee.push_back(static_cast<int>(i));
				begin += v;
			}
		}
	}
	naar_stap(d.stap);
}

const char* KlusPlek::naam(int stap) const { return hout() ? NAMEN_HOUT[stap] : NAMEN[stap]; }

/// Alle vakjes zoals ze horen aan het begin van een stap, ook na het laden.
void KlusPlek::naar_stap(Stap s) {
	d.stap = s;
	veranderd = true;
	if (s == SCHUREN) return;
	zet(schade, 0.0);
	zet(vuil, s == WASSEN || (s == SPOELEN && hout()) ? 1.0 : 0.0);
	zet(sop, s == SPOELEN && !hout() ? 1.0 : 0.0);
	zet(nat, s == DROGEN ? 1.0 : 0.0);
	zet(verf, s == KLAAR ? 1.0 : 0.0);
	if (s == DROGEN) droog_t = DROOG_T;
}

bool KlusPlek::nodig(int spul) const {
	switch (d.stap) {
	case SCHUREN: return hout() ? spul == K150 || spul == K240 : spul >= K80 && spul <= K240;
	case WASSEN: return spul == AMMONIA;
	case SPOELEN: return spul == WATER;
	case VERVEN: return spul == VERF_ROOD + static_cast<int>(d.zone);
	case GRONDEN: return spul == GRONDVERF;
	default: return false;
	}
}

std::string KlusPlek::opdracht() const {
	switch (d.stap) {
	case SCHUREN:
		if (krassen() > 0.1) return "Krassen in het hout! Schuur ze weg met korrel 150 of fijner";
		if (hout()) return "Schuur de oude lak weg met korrel 150 of fijner";
		return std::string("Schuur de ") + (d.gaaf ? "oude" : "losse") + " verf weg. Kies één korrel: grof is snel, fijn is netjes";
	case WASSEN: return "Was stof en vet eraf met de spons en ammonia";
	case SPOELEN: return hout() ? "Neem het stof af met een natte spons" : "Spoel na met schoon water";
	case DROGEN: return "Even wachten: nog " + std::to_string(static_cast<int>(std::ceil(droog_t))) + " s nat";
	case GRONDEN: return "Blank staal! Zet er eerst grondverf op";
	case VERVEN: return hout() ? "Zet het in de blanke lak" : std::string("Verf eroverheen met ") + KLEUR[d.zone];
	default: return "Zo goed als nieuw!";
	}
}

std::string KlusPlek::bezwaar(int spul) const {
	const Stap s = d.stap;
	const SpulSoort soort = spul_soort(spul);
	if (s == KLAAR) return "Deze plek is klaar.";
	if (s == DROGEN) return soort != VERF ? "Laat het eerst drogen." : hout() ? "Nog nat! Lak hecht niet op nat hout." : "Nog nat! Verf hecht niet op een natte romp.";
	switch (soort) {
	case SCHUURPAPIER: return s == SCHUREN ? "" : "Het schuren is al klaar.";
	case SOP:
		if (hout()) return "Op hout geen ammonia. Een natte spons is genoeg.";
		return s == WASSEN ? "" : s == SCHUREN ? "Eerst schuren, dan pas wassen." : "Dit is al ontvet.";
	case SPONS:
		return s == SPOELEN ? "" : s == SCHUREN ? "Eerst schuren, dan pas wassen." : s == WASSEN ? "Alleen water haalt het vet niet weg: neem eerst de ammonia." : "Dit is al schoon.";
	case VERF:
		if (s == SCHUREN) return "Eerst schuren: op losse verf blijft niets zitten.";
		if (s == GRONDEN) return spul == GRONDVERF ? "" : "Hier zit blank staal: eerst grondverf, anders gaat het roesten.";
		if (spul == GRONDVERF) return s == VERVEN ? "De grondverf zit er al op." : "Eerst schoonmaken: op stof en vet hecht de grondverf niet.";
		if (s < VERVEN) return "Eerst schoonmaken: op stof en vet hecht de verf niet.";
		if (spul == VERF_ROOD + static_cast<int>(d.zone)) return "";
		if (hout()) return "Op houtwerk gaat blanke lak.";
		return spul == LAKVERF ? "Blanke lak is voor het houtwerk." : std::string("Verkeerde kleur: dit stuk is ") + KLEUR[d.zone] + ".";
	default: return "Daar kun je niet mee klussen.";
	}
}

KlusPlek::Uitkomst KlusPlek::werk(int spul, double u, double v, double dt) {
	if (!bezwaar(spul).empty()) return DOET_NIETS;
	const double cx = u * N, cy = v * N, straal = KWAST_R / (2.0 * d.r) * N;
	const bool schuur = spul_soort(spul) == SCHUURPAPIER;
	const double* korrel = schuur ? KORREL[spul - K80] : nullptr;
	int geraakt = 0;
	const auto van = [&](double c) { return std::max(0, static_cast<int>(std::floor(c - straal))); };
	const auto tot = [&](double c) { return std::min(N, static_cast<int>(std::ceil(c + straal))); };
	for (int y = van(cy); y < tot(cy); y++) {
		for (int x = van(cx); x < tot(cx); x++) {
			const int nummer = y * N + x;
			const size_t i = nr(nummer);
			const double af = std::hypot(x + 0.5 - cx, y + 0.5 - cy) / straal;
			if (af > 1.0) continue;
			const double k = dt * (1.0 - 0.45 * af);
			if (schuur && af < 0.30 + 0.75 * korrel[2]) slijt(nummer, x, y, korrel, k);      // fijn papier pakt alleen vlak onder je hand
			if (vorm[i] <= 0.05f) continue;
			geraakt++;
			const auto af_van = [&](std::vector<float>& a, double snel) { a[i] = static_cast<float>(std::max(0.0, a[i] - snel * k)); };
			const auto erop = [&](std::vector<float>& a, double snel) { a[i] = static_cast<float>(std::min(1.0, a[i] + snel * k)); };
			if (schuur) {
				af_van(schade, korrel[0]);
				erop(vuil, 1.5);
				fijn[i] = naar(fijn[i], korrel[1], (fijn[i] > korrel[1] ? 3.0 : 0.55 * korrel[0]) * k);
			} else if (d.stap == WASSEN) {
				af_van(vuil, 2.4);
				erop(sop, 3.0);
			} else if (d.stap == SPOELEN) {
				af_van(sop, 2.8);
				af_van(vuil, 2.8);
				erop(nat, 4.0);
			} else erop(verf, 2.2);
		}
	}
	if (geraakt == 0) return BEZIG;
	veranderd = true;
	if (rond_af()) return STAP_KLAAR;
	return schuur && hout() && korrel[1] < GLAD ? KRASSEN : BEZIG;
}

/// Goede verf naast de plek gaat mee met het schuren, met een ronde, rafelige rand: hoe grover, hoe meer.
void KlusPlek::slijt(int i, int x, int y, const double* korrel, double k) {
	const double q = std::hypot(x + 0.5 - N * 0.5, y + 0.5 - N * 0.5) / (N * 0.5) + 0.05 * (std::sin(x * 0.37 + d.zaad) + std::sin(y * 0.53 + x * 0.11));
	const double tot = korrel[2] * trap(0.90, 0.66, q);
	if (kan.empty() || !kan[nr(i)] || vorm[nr(i)] >= tot) return;
	const float was = vorm[nr(i)];
	vorm[nr(i)] = static_cast<float>(std::min(tot, was + korrel[3] * k));
	if (was <= 0.05f && vorm[nr(i)] > 0.05f) doet_mee.push_back(i);
}

template <class F> double KlusPlek::deel(F goed) const {
	int m = 0;
	for (const int i : doet_mee) if (goed(nr(i))) m++;
	return static_cast<double>(m) / std::max<size_t>(1, doet_mee.size());
}

bool KlusPlek::rond_af() {
	double klaar = 0.0;
	switch (d.stap) {
	case SCHUREN: klaar = deel([&](size_t i) { return schade[i] < 0.12f && (fijn[i] >= static_cast<float>(GLAD) || !hout()); }); break;
	case WASSEN: klaar = deel([&](size_t i) { return vuil[i] < 0.1f; }); break;
	case SPOELEN: klaar = deel([&](size_t i) { return std::max(sop[i], vuil[i]) < 0.1f; }); break;
	default: klaar = deel([&](size_t i) { return verf[i] > 0.9f; });
	}
	if (klaar < GENOEG) return false;
	naar_stap(d.stap == GRONDEN ? VERVEN : d.stap == SCHUREN && hout() ? SPOELEN : static_cast<Stap>(d.stap + 1));
	return true;
}

bool KlusPlek::wacht(double dt) {
	if (d.stap == KLAAR) klaar_t += dt;
	if (d.stap != DROGEN) return false;
	droog_t -= dt;
	if (droog_t > 0.0) return false;
	naar_stap(d.ernst >= KAAL && !d.gaaf ? GRONDEN : VERVEN);
	return true;
}

double KlusPlek::gemiddeld(const std::vector<float>& a) const {
	double s = 0.0;
	for (const int i : doet_mee) s += a[nr(i)];
	return s / std::max<size_t>(1, doet_mee.size());
}

double KlusPlek::voortgang() const {
	switch (d.stap) {
	case SCHUREN: return (1.0 - gemiddeld(schade) * grootte() / std::max(0.001, begin)) * (1.0 - 0.6 * krassen());
	case WASSEN: return 1.0 - gemiddeld(vuil);
	case SPOELEN: return 1.0 - std::max(gemiddeld(sop), gemiddeld(vuil));
	case DROGEN: return 1.0 - droog_t / DROOG_T;
	case VERVEN: case GRONDEN: return gemiddeld(verf);
	default: return 1.0;
	}
}

double KlusPlek::erbij() const { return gemiddeld(vorm) * grootte() / std::max(0.001, begin) - 1.0; }
double KlusPlek::krassen() const { return hout() && d.stap == SCHUREN ? deel([&](size_t i) { return fijn[i] < static_cast<float>(GLAD); }) : 0.0; }
bool KlusPlek::onaangeraakt() const { return d.gaaf && d.stap == SCHUREN && gemiddeld(schade) > 0.9 * gemiddeld(vorm); }

double KlusPlek::vorm_op(double u, double v) const {
	const auto vak = [](double w) { return std::clamp(static_cast<int>(std::floor(w * N)), 0, N - 1); };
	return vorm[nr(vak(v) * N + vak(u))];
}

void KlusPlek::beeld(int nummer, uint8_t uit[8]) const {
	const size_t i = nr(nummer);
	const auto zet_op = [&](int k, double w) { uit[k] = static_cast<uint8_t>(std::clamp(w, 0.0, 1.0) * 255.0); };
	for (int k = 0; k < 8; k++) uit[k] = 0;
	if (vorm[i] <= 0.0f) return;
	zet_op(0, d.gaaf ? 0.0 : schade[i]);
	zet_op(1, fijn[i]);
	zet_op(2, vuil[i]);
	zet_op(3, sop[i]);
	zet_op(4, nat[i]);
	zet_op(5, verf[i]);
	zet_op(6, d.gaaf && d.stap == SCHUREN ? vorm[i] - schade[i] : vorm[i]);      // op goede verf alleen waar je al geschuurd hebt
}

}  // namespace eigen
