// Wie waar zit als je het gewicht verplaatst (zitplan.h).
#include "zitplan.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"

namespace vletspel {

namespace {
constexpr double PI = 3.14159265358979;
constexpr double HEEN = 0.40, TERUG = 0.25;           // zo ver naar voren of achteren schuiven ze een bank op, en pas hieronder weer terug
constexpr double SCHUIFT = 1.4;                       // s om op te schuiven op de bank
constexpr double ONDER_GIEK = 0.35;                   // zoveel van de breedte van de bank gaat iemand opzij om niet gebukt te zitten
constexpr double BLIJFT = 0.04;                       // voor zo weinig gaat niemand verzitten
/// Van de bank naar het boord, gemeten aan vlet_romp.glb en schouw_romp.glb: naar voren, omhoog, naar buiten; per boot voor de voorste en de middelste bank.
constexpr double BOORD[2][2][3] = {{{0.28, 0.14, 0.17}, {0.30, 0.09, 0.17}}, {{0.24, 0.25, 0.13}, {0.30, 0.22, 0.17}}};
/// Plekken waar in aan_boord.bin niemand zit, gemeten aan dezelfde modellen: heupen (x, y, uit het midden), waar hij heen kijkt (rad, naar binnen toe) en zijn enkels (x, y).
struct Plek { double x, y, zij, kijkt, voet_x, voet_y; };
constexpr Plek ACHTERIN[2] = {{-1.56, 0.42, 0.45, 0.45, -1.14, 0.03}, {-1.73, 0.51, 0.49, 0.45, -1.32, -0.07}};
constexpr Plek VOORIN[2] = {{1.47, 0.43, 0.38, PI - 0.10, 1.04, -0.03}, {2.20, 0.54, 0.42, PI - 0.20, 1.78, -0.06}};
constexpr double BINNEN_VOOR = 0.26;                  // m uit het midden: de tweede op de voorste bank van de vlet, naast de giek
constexpr double TUSSEN = 0.56, TUSSEN_VOOR = 0.40;      // m tussen twee mensen op de middelste en de voorste bank
}

Bank Zitplan::thuis(int i, bool schouw) {
	if (i == 0) return ACHTERDEK;
	return i == (schouw ? 2 : 1) ? VOORSTE : MIDDELSTE;
}

int Zitplan::midden(int kant) const {
	int wie = -1;
	for (int i = 1; i < met; i++) if (naar[static_cast<size_t>(i)] == MIDDELSTE && (wie < 0 || naast_wil[i] * (kant == 1 ? 1.0 : -1.0) < 0.0)) wie = i;
	return wie;
}

void Zitplan::verdeel(bool schouw, int aantal, int kant) {
	const int voor = schouw ? 2 : 1, buur = schouw ? 1 : 2;      // wie thuis voorop zit, en wie op de middelste bank
	const double lij = kant == 1 ? -1.0 : 1.0;
	std::array<Bank, MENSEN> oud = naar;
	double was[MENSEN];
	std::copy(naast_wil, naast_wil + MENSEN, was);
	for (int i = 1; i < MENSEN; i++) {
		naar[static_cast<size_t>(i)] = thuis(i, schouw);
		naast_wil[i] = 0.0;
	}
	const auto zet = [&](int i, Bank b, double n = 0.0) { naar[static_cast<size_t>(i)] = b, naast_wil[i] = n; };
	const bool vier = aantal == MENSEN;
	if (stand > 0) {
		if (voor < aantal) zet(voor, VOORDEK);
		zet(buur, VOORSTE, vier && !schouw ? was[buur] : 0.0);
		if (vier) schouw ? zet(3, MIDDELSTE) : zet(3, VOORSTE, was[3]);      // in de schouw is er naast de mast maar plek voor een
	} else if (stand < 0) {
		// wie het dichtst bij lij zit gaat naar het achterdek: de stuurman zit aan loef
		if (vier) {
			const int gaat = was[3] == lij ? 3 : buur, blijft = 3 + buur - gaat;
			zet(gaat, ACHTERDEK);
			zet(blijft, MIDDELSTE, -lij);
			zet(voor, MIDDELSTE, lij);
		} else {
			if (buur < aantal && (schouw || aantal > 2)) zet(buur, ACHTERDEK);
			if (voor < aantal) zet(voor, MIDDELSTE);
		}
	} else if (vier) {
		const int van = oud[3] == ACHTERDEK ? 3 : oud[static_cast<size_t>(buur)] == ACHTERDEK ? buur : -1;
		const double drie = van < 0 ? (was[3] != 0.0 ? was[3] : 1.0) : van == 3 ? lij : -lij;      // wie van achteren komt gaat aan de kant van lij zitten
		zet(3, MIDDELSTE, drie);
		zet(buur, MIDDELSTE, -drie);
	}
}

void Zitplan::volg(double dt, const Gewicht& g, bool schouw, int aantal, int kant, bool rustig) {
	const double v = g.voor;
	const int wil = v > (stand > 0 ? TERUG : HEEN) ? 1 : v < (stand < 0 ? -TERUG : -HEEN) ? -1 : 0;
	const bool nieuw = soort != (schouw ? 1 : 0);
	if (nieuw || aantal != met || (rustig && wil != stand)) {
		if (nieuw) for (int k = 0; k < BANKEN; k++) for (int q = 0; q < 2; q++) buiten[static_cast<size_t>(k)][static_cast<size_t>(q)].clear();
		if (nieuw || aantal != met) for (double& n : naast_wil) n = 0.0;
		soort = schouw ? 1 : 0;
		const bool erbij = aantal > met;
		// een hele stap terug gaat over de gewone plaatsen: zo weet iedereen naast wie hij hoort
		stand = wil * stand < 0 ? 0 : wil;
		if ((nieuw || aantal != met) && stand != 0) {
			const int daar = stand;
			stand = 0;
			verdeel(schouw, aantal, kant);
			stand = daar;
		}
		verdeel(schouw, aantal, kant);
		if (nieuw) std::copy(naast_wil, naast_wil + MENSEN, naast_nu);
		else if (erbij) naast_nu[aantal - 1] = naast_wil[aantal - 1];
		met = aantal;
	}
	const auto vertrekt_nog = [&](Bank b) {      // eerst gaat die van zijn plaats af, dan pas schuift de ander op
		for (int j = 1; j < aantal; j++) if (op_bank[j] == b && naar[static_cast<size_t>(j)] != b) return true;
		return false;
	};
	for (int i = 1; i < MENSEN; i++) if (op_bank[i] == naar[static_cast<size_t>(i)] && !vertrekt_nog(op_bank[i])) naast_nu[i] += std::clamp(naast_wil[i] - naast_nu[i], -dt / SCHUIFT, dt / SCHUIFT);
}

/// De houdingen op het achterdek, het voordek en midden op de voorste bank, uit die van iemand die gewoon op een bank zit.
void Zitplan::maak(const AanBoord::Boot& b, bool schouw, Lijf& lijf) {
	const int s = schouw ? 1 : 0;
	const auto zo = [&](const Stand& van, double x, double y, double z, double kijkt, const double (&voet)[2][3], double buk = 0.0) {
		const std::array<double, 3> h = lijf.heup_in(van);
		Verzet v;
		v.schuif[0] = x - h[0], v.schuif[1] = y - h[1], v.schuif[2] = z - h[2];
		v.draai = std::remainder(kijkt - std::atan2(-van[8], van[6]), 2.0 * PI);
		v.buk = buk;
		for (int k = 0; k < 2; k++) std::copy(voet[k], voet[k] + 3, v.enkel[k]);
		return lijf.verzet(van, v);
	};
	for (size_t k = 0; k < 2; k++) {
		const double kant = k == 1 ? 1.0 : -1.0;
		const Stand& van = b.maat[1][k];
		for (const auto& [op, p] : {std::pair<Bank, Plek>{ACHTERDEK, ACHTERIN[s]}, {VOORDEK, VOORIN[s]}}) {
			const double kijkt = kant * p.kijkt, zij = kant * p.zij, lx = -std::sin(kijkt), lz = -std::cos(kijkt);      // links van hem
			const double midden = zij - kant * 0.10;
			const double voet[2][3] = {{p.voet_x + 0.09 * lx, p.voet_y, midden + 0.09 * lz}, {p.voet_x - 0.09 * lx, p.voet_y, midden - 0.09 * lz}};
			buiten[op][k] = zo(van, p.x, p.y, zij, kijkt, voet, op == VOORDEK ? 0.35 : 0.0);
		}
		if (schouw) continue;
		const Stand &los = b.maat[2][k], &bank = b.maat[0][k];
		const std::array<double, 3> h = lijf.heup_in(bank), l = lijf.enkel_in(bank, 0), r = lijf.enkel_in(bank, 1);
		const double z = kant * BINNEN_VOOR, voet[2][3] = {{l[0], l[1], z - 0.12}, {r[0], r[1], z + 0.12}};
		binnen[VOORSTE][k] = zo(los, h[0] - 0.05, lijf.heup_in(los)[1], z, kant * 0.15, voet);
	}
}

Zitplaats Zitplan::plaats(int i, Bank op, const AanBoord::Boot& b, bool schouw, Lijf& lijf) {
	Zitplaats z;
	const bool eigen = op == ACHTERDEK || op == VOORDEK || (op == VOORSTE && !schouw && naast_nu[i] != 0.0);
	if (eigen && buiten[ACHTERDEK][0].empty()) maak(b, schouw, lijf);
	const size_t w = static_cast<size_t>(i);
	const double n = op == MIDDELSTE || (op == VOORSTE && !schouw) ? naast_nu[i] : 0.0, f = zeil::smoothstep(0.0, 1.0, std::fabs(n));
	for (size_t k = 0; k < 2; k++) {
		const Stand& hier = op == ACHTERDEK || op == VOORDEK ? buiten[op][k] : b.maat[(op == VOORSTE) != schouw ? 0 : 1][k];
		// met zijn tweeen op een bank zit wie het laatst aan de lage kant zat midden op de bank: zo schuiven ze achter elkaar aan in plaats van door elkaar heen
		const bool midden = n != 0.0 && (n > 0.0) == (k == 0);
		const Stand& daar = op == VOORSTE ? binnen[VOORSTE][k] : b.maat[2][k];
		z.aan[k] = &hier;
		if (midden && f >= 1.0) z.aan[k] = &daar;
		else if (midden) {
			schuift[w][k] = lijf.tussen(hier, daar, f);
			z.aan[k] = &schuift[w][k];
		}
		z.buiten[k] = !midden;
		z.hand[k] = 1 - static_cast<int>(k);
		z.greep[k] = &b.maat[0][k];
	}
	z.fok = i == 1 && (op == VOORSTE || op == MIDDELSTE);
	z.thuis = op == thuis(i, schouw);
	if (schouw) z.achter_mast = 0.33;      // daar staat de mast in een bank
	if (op == VOORSTE) z.voorbij = schouw ? -0.68 : -0.23;      // achter de mast langs, ook met zijn hoofd
	if (op == ACHTERDEK) z.voorbij = 0.50;                       // voor de stuurman langs
	if (schouw && op == VOORSTE) z.dieper = 0.45;                // hij moet vlak achter de mast onder de giek door, waar die laag is
	if (op == ACHTERDEK) z.dieper = 0.30;
	if (schouw && op == MIDDELSTE) z.dieper = 0.15;
	if (op == VOORSTE || op == MIDDELSTE) std::copy(BOORD[schouw ? 1 : 0][op == VOORSTE ? 0 : 1], BOORD[schouw ? 1 : 0][op == VOORSTE ? 0 : 1] + 3, z.boord);
	return z;
}

double Zitplan::opzij(int i, const Zitplaats& z, Bank op, double wens, const Lijf& lijf, const Omgeving& om, bool schouw) {
	const std::array<double, 3> a = lijf.heup_in(*z.aan[0]), b = lijf.heup_in(*z.aan[1]);
	const double achter = om.giek[0] - 0.5 * (a[0] + b[0]) - 0.09, giek = achter * std::tan(std::clamp(om.giek[2], -1.4, 1.4));
	const bool eronder = om.giek[3] > 0.1 && achter > 0.15 && achter < om.giek[3];
	const double n = (op == VOORSTE && schouw) || std::fabs(naast_wil[i]) < 0.5 ? 0.0 : std::copysign(op == VOORSTE ? TUSSEN_VOOR : TUSSEN, naast_wil[i]);      // met zijn tweeen kiezen ze samen
	const auto gebukt = [&](double daar) { return 1.0 - zeil::smoothstep(0.20, 0.48, std::fabs(daar - giek)); };
	const auto kost = [&](double p) {
		const double daar = a[2] + (b[2] - a[2]) * p;
		double k = std::fabs(p - wens) + (eronder ? ONDER_GIEK * 0.5 * (gebukt(daar) + gebukt(daar - n)) : 0.0);
		return k;
	};
	double best = wens, laagst = kost(wens);
	for (int q = 0; q <= 50; q++) if (const double p = q / 50.0, k = kost(p); k < laagst - 1e-9) best = p, laagst = k;
	if (schouw && op == VOORSTE) best = wens < 0.5 ? 0.0 : 1.0, laagst = kost(best);      // daar staat de mast in de bank: hij zit ernaast, aan de ene of de andere kant
	double& nu = zit[op];
	const bool eind = best <= 0.0 || best >= 1.0;
	if (nu < 0.0 || laagst < kost(nu) - BLIJFT || (eind && std::fabs(best - nu) < 2.0 * BLIJFT)) nu = best;
	return nu;
}

}  // namespace vletspel
