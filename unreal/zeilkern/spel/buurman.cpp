// Hoe Jos over zijn steiger naar je toe rent, wat hij roept, en hoe hij zijn stootwil vasthoudt. In meters op het terrein (helling/terrein.h): a langs de kade, d het water op.
#include "buurman.h"

#include <algorithm>
#include <iterator>

namespace vletspel {

using namespace helling;

namespace {
constexpr Plek HUIS{37.6, -1.6};                              // op de kade aan het begin van zijn steiger
constexpr struct { Plek p, naar; } RONDE[] = {{{36.4, 9.0}, {28.0, 14.0}}, {{36.1, 27.0}, {28.0, 34.0}}, {{35.8, 46.0}, {31.0, 60.0}}, {{36.1, 27.0}, {46.0, 34.0}}};      // waar hij even blijft staan, en waar hij dan heen kijkt
constexpr double A0 = 24.0, A0_KADE = 30.0, D_KADE = 6.0;     // vlak bij de kade begint het verder, want daar ligt de Baldur
constexpr double A1 = 78.0, D0 = -0.5, D1 = 58.0;   // zijn twee steigers met alles wat eraan ligt
constexpr double WAL_A0 = 34.0, WAL_D0 = 0.8;                 // te voet begint het pas op zijn steiger: de kade is van iedereen
constexpr Vak WOONBOOT{37.9, 48.4, 0.4, 5.4};                 // het clubschip van Aeolus, daar loopt hij omheen
constexpr double MAAT = 0.25, VOET = 0.14;                    // m: een vakje van zijn route, en hoe breed hij op een vingersteiger staat
constexpr double DROOG = 0.12;                                  // m boven het water: lager is het modder
constexpr double REN = 6.2, LOOP = 1.3, OPTREK = 6.0;         // m/s, m/s2
constexpr double DRAAI = 6.5, TREDE = 2.0;                    // rad/s; m/s omhoog of omlaag bij een opstap
constexpr double NIEUW = 0.4, VERZET = 1.0;                   // s en m: pas dan zoekt hij een andere plek
constexpr double BIJ_JOU = 1.5, BEREIK = 2.5;                 // m: zo dicht komt hij als je loopt; is het boord van je boot zo dichtbij, dan houdt hij af
constexpr double VOORUIT = 8.0, MIK = 1.5, VAART = 0.4, HARDST = 10.0;      // s: zo ver kijkt hij vooruit of je zijn haven in vaart, en waar hij heen rent; m/s: langzamer drijf je maar wat, en harder telt niet mee
constexpr double RUST = 5.0, MOPPERT = 22.0;                  // s dat hij op zijn ronde stilstaat, en tussen twee keer mopperen
constexpr double KALM = 4.0;                                  // s nadat je weg bent gaat hij terug
constexpr double ZEGT = 3.2, STIL = 5.0, OOG = 1.6;           // s, s, m
constexpr double TAU = 6.283185307179586;

const char* const VAART_Z[] = {"Kijk uit je doppen, sukkel!", "Donder op met die schuit!", "Afhouden, stelletje prutsers!", "Ben je helemaal besodemieterd?", "Rot op met die drijvende badkuip!",
	"Een zak aardappels stuurt nog beter!", "Verdorie, moet je mij weer hebben?", "Heb je dat diploma bij de snackbar gehaald?", "Wegwezen, klungels!"};
const char* const LOOPT[] = {"Oprotten van mijn steiger!", "Heb je stront in je oren? Wegwezen!", "Moet ik je het water in flikkeren?", "Wat moet je hier, pannenkoek?", "Donder op naar je eigen steiger!", "Weg jij, voor ik deze stootwil gooi!"};
const char* const KLAP[] = {"Mijn boot, stomme kluns!", "Dat ga je betalen, sukkel!", "Een kras! Idioot die je bent!", "Verdomme! Kun je niet kijken?"};
const char* const WEG[] = {"En blijf weg, stelletje prutsers!", "Opgeruimd staat netjes!", "Altijd gedonder met die vletten.", "Rot maar lekker op!"};
const char* const MOPPER[] = {"Laat ze maar komen, die prutsers.", "Vandaag blijft iedereen van mijn boten af.", "Pff. Weer van die padvinders.", "Als ik er een te pakken krijg..."};
/// Het punt op je boot dat het dichtst bij q ligt.
Plek op_boot(const Buurman::Ziet& z, const Plek& q) {
	const double a = z.voor.a - z.achter.a, d = z.voor.d - z.achter.d, l = a * a + d * d;
	const double f = l > 0.0 ? std::clamp(((q.a - z.achter.a) * a + (q.d - z.achter.d) * d) / l, 0.0, 1.0) : 0.0;
	return {z.achter.a + a * f, z.achter.d + d * f};
}
}

bool Buurman::bij_hem(const Plek& q, bool te_voet) {
	return q.a > (te_voet ? WAL_A0 : q.d < D_KADE ? A0_KADE : A0) && q.a < A1 && q.d > (te_voet ? WAL_D0 : D0) && q.d < D1;
}

bool Buurman::loopbaar(const Terrein& t, const Plek& q) {
	if (q.a > WOONBOOT.a0 && q.a < WOONBOOT.a1 && q.d > WOONBOOT.d0 && q.d < WOONBOOT.d1) return false;
	for (const Plek& w : {Plek{0.0, 0.0}, {VOET, 0.0}, {-VOET, 0.0}, {0.0, VOET}, {0.0, -VOET}}) {
		double x = 0.0, z = 0.0;
		t.naar_kaart({q.a + w.a, q.d + w.d}, x, z);
		const vletspel::Grond g = t.kaart->op(x, z);
		if (g.water || g.hoogte < DROOG || t.kaart->houdt_tegen(x, z)) return false;
	}
	return true;
}

void Buurman::begin(const Terrein& t) {
	const Weg::Vakken v{112, -16, 200, 248, MAAT, 6};      // a van 28 tot 78, d van -4 tot 58
	weg = std::make_unique<Weg>(v, [&t](const Plek& q) { return loopbaar(t, q); });
	weg->rooster();
	const auto midden = [&](int k) { return Plek{(k % v.na + v.a0) * MAAT, (k / v.na + v.d0) * MAAT}; };
	std::vector<bool> gezien(static_cast<size_t>(v.na * v.nd), false);      // alles waar hij vanaf huis kan komen
	std::vector<int> rij = {(static_cast<int>(std::lround(HUIS.d / MAAT)) - v.d0) * v.na + static_cast<int>(std::lround(HUIS.a / MAAT)) - v.a0};
	while (!rij.empty()) {
		const int k = rij.back(), a = k % v.na, d = k / v.na;
		rij.pop_back();
		if (gezien[static_cast<size_t>(k)] || !loopbaar(t, midden(k))) continue;
		gezien[static_cast<size_t>(k)] = true;
		plekken.push_back(midden(k));
		if (a > 0) rij.push_back(k - 1);
		if (a < v.na - 1) rij.push_back(k + 1);
		if (d > 0) rij.push_back(k - v.na);
		if (d < v.nd - 1) rij.push_back(k + v.na);
	}
	p = doel = RONDE[0].p;
	const Plek& naar = RONDE[0].naar;
	const double ver = afstand(p, naar);
	kijk_a = (naar.a - p.a) / ver;
	kijk_d = (naar.d - p.d) / ver;
	rust = RUST;
	er = true;
}

bool Buurman::komt_eraan(const Ziet& z) const {
	const double v = std::hypot(va, vd);
	if (z.te_voet || v < VAART) return false;
	for (double t = 1.0; t <= VOORUIT; t += 1.0) if (bij_hem({z.voor.a + va * t, z.voor.d + vd * t}, false) || bij_hem({z.achter.a + va * t, z.achter.d + vd * t}, false)) return true;
	return false;
}

/// Waar hij het dichtst bij je boot kan staan als die zo ver opschuift, of vlak voor je als je loopt.
const Plek& Buurman::dichtste(const Ziet& z, double sa, double sd) const {
	const double minstens = z.te_voet ? BIJ_JOU : 0.0;
	const Plek* beste = &HUIS;
	double ver = 1e9;
	for (const Plek& q : plekken) {
		const double l = std::fabs(afstand({q.a - sa, q.d - sd}, op_boot(z, {q.a - sa, q.d - sd})) - minstens) + (z.te_voet ? 0.3 : 0.02) * afstand(q, p);      // het liefst niet te ver, en niet langs jou heen
		if (l < ver) ver = l, beste = &q;
	}
	return *beste;
}

void Buurman::ga(const Plek& naar) {
	doel = naar;
	pad = weg->pad(p, naar);
}

void Buurman::draai(double da, double dd, double dt) {
	const double nu = std::atan2(kijk_d, kijk_a), af = std::remainder(std::atan2(dd, da) - nu, TAU), h = nu + std::clamp(af, -DRAAI * dt, DRAAI * dt);
	kijk_a = std::cos(h);
	kijk_d = std::sin(h);
}

/// Langs zijn route. In een scherpe bocht houdt hij in, en voor het eind ook.
void Buurman::loop(double dt, double snel) {
	double rest = 0.0;
	Plek van = p;
	for (const Plek& q : pad) rest += afstand(van, q), van = q;
	if (!pad.empty()) {
		if (afstand(p, pad[0]) > 0.02) draai(pad[0].a - p.a, pad[0].d - p.d, dt);
		const double af = std::remainder(std::atan2(pad[0].d - p.d, pad[0].a - p.a) - std::atan2(kijk_d, kijk_a), TAU);
		snel *= std::clamp(1.25 - std::fabs(af), 0.12, 1.0);
	}
	const double wil = pad.empty() ? 0.0 : std::fmin(snel, std::sqrt(2.0 * OPTREK * rest) + 0.3);
	vaart += std::clamp(wil - vaart, -2.5 * OPTREK * dt, OPTREK * dt);
	double nog = vaart * dt;
	while (nog > 0.0 && !pad.empty()) {
		const double ver = afstand(p, pad[0]);
		if (ver > nog) {
			p.a += (pad[0].a - p.a) / ver * nog;
			p.d += (pad[0].d - p.d) / ver * nog;
			break;
		}
		nog -= ver;
		p = pad[0];
		pad.erase(pad.begin());
	}
	if (pad.empty()) vaart = 0.0;
}

void Buurman::roep(const char* const* zinnen, int aantal, double rust) {
	zegt = zinnen[beurt++ % aantal];
	zegt_t = ZEGT;
	stil_t = ZEGT + rust;
}

void Buurman::stap(double dt, const Terrein& t, const Ziet& z) {
	if (!er) {
		begin(t);
		klappen = z.klappen;
		was = z.jij;
	}
	if (dt > 0.0) {
		const double na = (z.jij.a - was.a) / dt, nd = (z.jij.d - was.d) / dt, v = std::hypot(na, nd), mee = std::fmin(1.0, dt * 3.0);
		const bool echt = z.boot == boot && v < 45.0;      // anders ben je ergens anders neergezet of overgestapt
		const double f = v > HARDST ? HARDST / v : 1.0;
		va = echt ? va + (na * f - va) * mee : 0.0;
		vd = echt ? vd + (nd * f - vd) * mee : 0.0;
	}
	was = z.jij;
	const bool last = z.telt && (bij_hem(z.jij, z.te_voet && !z.zwemt) || komt_eraan(z)), klap = z.boot == boot && z.klappen > klappen;
	klappen = z.klappen;
	boot = z.boot;
	stil_t -= dt;
	if ((zegt_t -= dt) <= 0.0) zegt.clear();
	weg_t = last ? 0.0 : weg_t + dt;
	const bool bezig = doet == RENT || doet == BOOS || doet == HOUDT_AF;

	if (last) {
		zoek_t -= dt;
		if (!bezig || zoek_t <= 0.0) {
			zoek_t = NIEUW;
			const Plek naar = dichtste(z, z.te_voet ? 0.0 : va * MIK, z.te_voet ? 0.0 : vd * MIK);
			if (!bezig || afstand(naar, doel) > VERZET) {
				ga(naar);
				doet = RENT;
			}
		}
		if (klap) roep(KLAP, static_cast<int>(std::size(KLAP)), STIL);
		else if (stil_t <= 0.0) z.te_voet ? roep(LOOPT, static_cast<int>(std::size(LOOPT)), STIL) : roep(VAART_Z, static_cast<int>(std::size(VAART_Z)), STIL);
	} else if (bezig && weg_t > KALM) {
		doet = TERUG;
		punt = 0;
		for (int i = 1; i < static_cast<int>(std::size(RONDE)); i++) if (afstand(p, RONDE[i].p) < afstand(p, RONDE[punt].p)) punt = i;
		ga(RONDE[punt].p);
		roep(WEG, static_cast<int>(std::size(WEG)), STIL);
	}

	if (doet == WACHT && pad.empty() && (rust -= dt) <= 0.0) {
		punt = (punt + 1) % static_cast<int>(std::size(RONDE));
		rust = RUST;
		ga(RONDE[punt].p);
		if (stil_t <= 0.0) roep(MOPPER, static_cast<int>(std::size(MOPPER)), MOPPERT);
	}
	const bool liep = !pad.empty();
	loop(dt, doet == TERUG || doet == WACHT ? LOOP : REN);
	if (!liep) {
		const Plek boot_plek = op_boot(z, p);
		const bool naast = !z.te_voet && last && afstand(p, boot_plek) < z.half + BEREIK;
		if (doet == TERUG) {
			doet = WACHT;
			rust = RUST;
		} else if (doet != WACHT) doet = naast ? HOUDT_AF : BOOS;
		if (doet == WACHT) draai(RONDE[punt].naar.a - p.a, RONDE[punt].naar.d - p.d, dt * 0.3);
		else draai(boot_plek.a - p.a, boot_plek.d - p.d, dt * 0.6);
	}
	double x = 0.0, y = 0.0;
	t.naar_kaart(p, x, y);
	hoog += std::clamp(t.kaart->op(x, y).hoogte - hoog, -TREDE * dt, TREDE * dt);
}

Stand3 Buurman::beweeg(double dt, const Terrein& t, const Ziet& z, const std::vector<float>& dicht) {
	tijd += dt;
	const auto naar = [&](double& f, bool ja) { f = std::clamp(f + (ja ? dt : -dt) * 2.5, 0.0, 1.0); };
	const auto zacht = [](double f) { return f * f * (3.0 - 2.0 * f); };
	naar(zwaai, doet == BOOS);
	naar(hurkt, doet == HOUDT_AF);
	lijf->volg(dt, {LijfStand::GANG, vaart, 0.0, doet == BOOS && !zegt.empty()});
	if (doet != WACHT && doet != TERUG && pad.empty()) lijf->kijk(0.0, std::clamp(std::atan2((z.te_voet && !z.zwemt ? OOG : 0.6) - OOG, std::fmax(0.8, afstand(p, z.jij))), -0.5, 0.2));
	if (hurkt > 0.0) lijf->hurk(zacht(hurkt), {0.42, 0.16, -0.12}, {0.50, 0.14, 0.10});      // de stootwil hangt over de rand

	// zijn rechterhand dicht om het touwtje; als hij boos is gaat die op en neer, met de stootwil eraan
	const std::vector<float> zo = lijf->stand_nu();
	Verzet v;
	for (int k = 0; k < 2; k++) {
		const std::array<double, 3> e = lijf->enkel_in(zo, k);
		std::copy(e.begin(), e.end(), v.enkel[k]);
	}
	const std::array<double, 3> hand = lijf->palm_in(zo, 1);
	const double f = zacht(zwaai), schud = std::sin(tijd * 9.0) * (zegt.empty() ? 0.35 : 1.0);
	const double hoger[3] = {0.46, 1.42 + 0.09 * schud, 0.24};
	v.hand[1].f = 1.0;
	for (size_t i = 0; i < 3; i++) v.hand[1].plek[i] = hand[i] + (hoger[i] - hand[i]) * f;
	v.hand[1].zoals = &dicht;
	v.hand[1].vingers = true;
	lijf->zet(lijf->verzet(zo, v));

	const double wil = std::sin(lijf->rondje() * TAU) * 0.10 * std::fmin(vaart, REN) - 0.05 * vaart + 0.35 * f * std::sin(tijd * 9.0 - 1.2);
	slinger += (wil - slinger) * std::fmin(1.0, dt * 10.0);
	const std::array<double, 3> q = lijf->palm_in(lijf->stand_nu(), 1);
	double x = 0.0, zk = 0.0;
	t.naar_kaart(p, x, zk);
	const Stand3 mens{draai_y(GD_PI * 0.5 - t.koers(kijk_a, kijk_d)), Vector3(x, hoog, zk)};
	return mens * Stand3{draai_z(slinger), Vector3(q[0], q[1], q[2])};
}

}  // namespace vletspel
