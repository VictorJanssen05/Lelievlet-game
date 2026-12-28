// Het fokkenpakketje: de gestreken fok, van de schoothoek af opgerold tegen de voorstag en dichtgebonden met de fokkenschoot (scripts/render/fok_pakket.gd).
#include "doekrand.h"
#include "opdoek.h"
#include "vlet_binnen.h"

namespace vletspel {

namespace fokpak {

constexpr double HALF = 0.33, SLAGEN = 3.3;              // m, halve lengte van de rol (dwarsscheeps), en zo vaak om zichzelf heen
constexpr double R0 = 0.020, R1 = 0.112;                 // m, binnenkant en buitenkant
constexpr int STUKJES = 26, BREED = 16;                  // vakken per slag en over de lengte
constexpr int HOEK_LANGS = 8, HOEK_BREED = 4;            // vakken van de tophoek
constexpr double TOUW = 0.0065;                          // m, straal van de schoot
constexpr double DOEK_V = 0.80, MIDDEN = 0.245;          // hier begint het stuk van het plaatje van de fok: gewoon doek, zonder rand of merk
constexpr double NAAR_TOP[2] = {0.067, 0.277};           // zoveel loopt het midden van de fok in dat plaatje opzij: vlet, schouw

static double trap(double van, double tot, double x) {
	const double t = clampf((x - van) / (tot - van), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

/// Alle lagen vervormen hetzelfde, dan blijven ze netjes op elkaar liggen.
static Vector3 vorm(double om, double r, double z) {
	const double deel = r / R1;
	double knijp = (1.0 - 0.36 * std::exp(-std::pow(z / 0.05, 2.0))) * (1.0 + 0.14 * trap(0.10, 0.28, absf(z)));      // de schoot trekt het midden in
	const double bobbel = std::sin(om + 7.0 * z + 0.4) * std::sin(13.0 * z + 1.1) + 0.6 * std::sin(2.0 * om - 17.0 * z + 2.0);
	knijp *= 1.0 + 0.055 * deel * bobbel;
	knijp *= 1.0 + deel * 0.055 * std::sin(om * 6.0 + 9.0 * z) * std::exp(-std::pow((absf(z) - 0.09) / 0.07, 2.0));      // plooien die vanaf het touw uitwaaieren
	return Vector3(std::cos(om) * 1.06 * r * knijp, std::sin(om) * 0.94 * r * knijp - 0.45 * z * z + 0.012 * std::sin(z * 9.0), z);      // de einden hangen iets door
}

/// Nooit helemaal recht.
static Vector3 scheef(const Vector3& p) { return Basis(Vector3(0.0, 1.0, 0.0), 0.12) * (Basis(Vector3(1.0, 0.0, 0.0), 0.10) * p); }

struct Net {
	std::vector<Vector3> v;
	ZeilVorm vorm;
	double naar_top = 0.0;
	void punt_erbij(const Vector3& p, double langs, double dwars) {
		v.push_back(p);
		vorm.uv_bb.push_back(static_cast<float>(MIDDEN + naar_top * (1.0 - DOEK_V + langs) + dwars));
		vorm.uv_bb.push_back(static_cast<float>(DOEK_V - langs));
	}
	void vak(int a, int b, int c, int d) {      // a-b en c-d zijn twee opeenvolgende rijen
		for (const int q : {a, b, c, b, d, c}) vorm.driehoeken_bb.push_back(q);
	}
};

static void rol(Net& net) {
	const int n = static_cast<int>(SLAGEN * STUKJES), rond = 2 * (BREED + 1);
	const double steek = (R1 - R0) / SLAGEN;
	for (int i = 0; i <= n; i++) {
		const double slag = static_cast<double>(i) / STUKJES, om = GD_TAU * slag + 0.4;
		const double dicht = trap(0.0, 0.10, slag) * (1.0 - trap(SLAGEN - 0.12, SLAGEN, slag));      // begin en eind lopen dun uit
		const double dik = steek * 0.47 * (0.25 + 0.75 * dicht), r = R0 + steek * slag;
		// de zigzagplooien zijn niet even lang: elke slag steekt anders uit
		const double links = HALF + 0.030 * std::sin(slag * 4.1 + 0.6) + 0.022 * std::sin(slag * 9.7);
		const double rechts = HALF + 0.034 * std::sin(slag * 3.3 + 2.2) + 0.020 * std::sin(slag * 8.9 + 1.0);
		for (const double kant : {1.0, -1.0}) {
			for (int j = 0; j <= BREED; j++) {
				double t = (2.0 * j / BREED - 1.0) * kant;
				t = signf(t) * std::pow(absf(t), 0.75);                                        // meer punten bij de randen
				const double rand = std::sqrt(maxf(0.0, 1.0 - std::pow(absf(t), 14.0)));      // omgevouwen, dus een ronde rand
				net.punt_erbij(scheef(vorm(om, r + kant * dik * rand, t * (t > 0.0 ? rechts : links))), slag * 0.10, t * 0.08);
			}
		}
	}
	for (int i = 0; i < n; i++) {
		for (int j = 0; j < rond; j++) net.vak(i * rond + j, i * rond + (j + 1) % rond, (i + 1) * rond + j, (i + 1) * rond + (j + 1) % rond);
	}
}

/// De tophoek: een punt doek van onder het touw omhoog langs de voorstag, naar de val. voor: zo ver voor het hart van de rol loopt het voorlijk.
static void tophoek(Net& net, double voor, double helling) {
	for (const double kant : {1.0, -1.0}) {      // aan twee kanten te zien
		const int eerste = static_cast<int>(net.v.size());
		for (int i = 0; i <= HOEK_LANGS; i++) {
			const double f = static_cast<double>(i) / HOEK_LANGS, breed = lerpf(0.075, 0.008, std::pow(f, 0.8)), y = R1 * 0.55 + 0.30 * f;
			const double x = (voor - helling * y) * trap(0.0, 0.4, f);
			for (int j = 0; j <= HOEK_BREED; j++) {
				const double t = 2.0 * j / HOEK_BREED - 1.0;
				net.punt_erbij(Vector3(x + 0.022 * (1.0 - f) * std::cos(t * 4.0) + kant * 0.0025, y, t * breed), 0.075 * f, 0.018 * t);
			}
		}
		for (int i = 0; i < HOEK_LANGS; i++) {
			for (int j = 0; j < HOEK_BREED; j++) {
				const int a = eerste + i * (HOEK_BREED + 1) + j, c = a + HOEK_BREED + 1;
				if (kant > 0.0) net.vak(a, a + 1, c, c + 1);
				else net.vak(a + 1, a, c + 1, c);
			}
		}
	}
}

static void buis(Net& net, const std::vector<Vector3>& lijn) {
	constexpr int ROND = 6;
	const int eerste = static_cast<int>(net.v.size()), n = static_cast<int>(lijn.size());
	for (int i = 0; i < n; i++) {
		const Vector3 d = (lijn[static_cast<size_t>(std::min(i + 1, n - 1))] - lijn[static_cast<size_t>(std::max(i - 1, 0))]).normalized();
		const Vector3 u = d.cross(absf(d.y) < 0.9 ? Vector3(0.0, 1.0, 0.0) : Vector3(1.0, 0.0, 0.0)).normalized(), w = d.cross(u);
		for (int k = 0; k < ROND; k++) net.punt_erbij(lijn[static_cast<size_t>(i)] + (u * std::cos(GD_TAU * k / ROND) + w * std::sin(GD_TAU * k / ROND)) * TOUW, 0.0, 0.0);
	}
	for (int i = 0; i + 1 < n; i++) {
		for (int k = 0; k < ROND; k++) {
			const int a = eerste + i * ROND + k, b = eerste + i * ROND + (k + 1) % ROND;
			net.vak(b, a, b + ROND, a + ROND);
		}
	}
}

/// De fokkenschoot: een paar slagen om het midden, een knoop en twee losse einden.
static void schoot(Net& net) {
	const double slagen[4][2] = {{-0.030, 0.10}, {0.004, -0.02}, {0.034, -0.14}, {0.0, 0.42}};      // plek, en hoe schuin
	for (const auto& s : slagen) {
		std::vector<Vector3> lijn;
		for (int i = 0; i <= 28; i++) {
			const double om = GD_TAU * i / 28.0;
			lijn.push_back(scheef(vorm(om, R1 * 1.05 + 0.004, s[0] + s[1] * 0.14 * std::cos(om))));
		}
		buis(net, lijn);
	}
	const Vector3 k = scheef(vorm(1.9, R1 * 1.08, 0.01));
	std::vector<Vector3> knoop;
	for (int i = 0; i <= 24; i++) knoop.push_back(k + Vector3(0.016 * std::cos(GD_TAU * i / 12.0), 0.010 + 0.0006 * i, 0.016 * std::sin(GD_TAU * i / 12.0)));
	buis(net, knoop);
	for (const double kant : {-1.0, 1.0}) {      // de einden vallen achter de rol langs naar beneden
		std::vector<Vector3> eind;
		for (int i = 0; i <= 12; i++) {
			const double f = i / 12.0;
			eind.push_back(k + Vector3(-0.115 * std::sin(minf(1.0, f * 2.2) * GD_PI * 0.5) - 0.02 * f, 0.02 * std::sin(f * 9.0) * (1.0 - f) - 0.27 * f * f, kant * (0.012 + 0.05 * f)));
		}
		buis(net, eind);
	}
}

}  // namespace fokpak

/// Het pakketje van een vlet of een schouw, met zijn hart in de oorsprong en de boeg naar +x. Het verandert nooit.
FokPak VletSpel::Binnen::maak_fokpak(bool is_schouw) {
	const double helling = doekrand::STAG[is_schouw ? 1 : 0].helling;
	fokpak::Net doek, touw;
	doek.naar_top = fokpak::NAAR_TOP[is_schouw ? 1 : 0];
	fokpak::rol(doek);
	fokpak::tophoek(doek, opdoek::PAK_ACHTER + opdoek::PAK_ONDER * helling, helling);
	fokpak::schoot(touw);
	FokPak uit;
	zeil_af(uit.doek, doek.v, doek.vorm);
	zeil_af(uit.touw, touw.v, touw.vorm);
	uit.doek_vorm = std::move(doek.vorm);
	uit.touw_vorm = std::move(touw.vorm);
	return uit;
}

/// Waar het pakketje ligt. Tijdens het strijken wordt het steeds groter; gaat de mast plat, dan kantelt de tophoek mee naar achteren.
Houding VletSpel::Binnen::fokpak_stand(const Vector3& hals, double hijs, double plat, bool is_schouw) {
	const double dicht = opdoek::dicht(hijs), s = lerpf(0.30, 1.0, std::sqrt(dicht));
	Houding h = houding({draai_z(1.2 * plat) * basis_schaal(Vector3(s, s, s)), opdoek::pak_hart(hals, plat, is_schouw)});
	h.zichtbaar = dicht > 0.01;
	return h;
}

const FokPak& VletSpel::fokpak(bool schouw) {
	static const FokPak pak[2] = {Binnen::maak_fokpak(false), Binnen::maak_fokpak(true)};
	return pak[schouw ? 1 : 0];
}

}  // namespace vletspel
