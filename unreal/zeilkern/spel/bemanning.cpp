// Hoe de mensen in een boot bewegen: rondkijken, ademen, tegen de helling in hangen en met een golf meeveren.
#include "bemanning.h"

#include <algorithm>
#include <cmath>

#include "../eigen/zeiler.h"

namespace vletspel {

namespace {
constexpr double ZIJWAARTS = 0.95, OMHOOG = 0.40, OMLAAG = -0.35;      // rad: verder draait hij zijn hoofd niet
constexpr double KIJKT_BOOT = 35.0, UIT_ZICHT = 45.0, GROET = 24.0;      // m: zo dichtbij kijken ze naar een andere boot, dan niet meer, en dan zwaait er iemand
constexpr double PI = 3.14159265358979;
constexpr double SCHUIFT = 1.4;     // s om op te schuiven op de bank
constexpr double VERZET = 0.7;      // s om een voet te verzetten
/// Gemeten aan vlet_roer.glb en schouw_roer.glb: het hout houdt op bij 0,62 en 0,84 m. In aan_boord.bin zit zijn hand op 0,56 en 0,78 m.
constexpr Helmstok STOK[2] = {{0.30, 0.58, 0.589, 0.21}, {0.50, 0.80, 0.420, 0.0}};
/// Van de bank naar het boord, gemeten aan vlet_romp.glb en schouw_romp.glb: naar voren, omhoog, naar buiten; per boot voor de twee banken.
constexpr double BOORD[2][2][3] = {{{0.28, 0.14, 0.17}, {0.30, 0.09, 0.17}}, {{0.30, 0.22, 0.17}, {0.24, 0.25, 0.13}}};
}

double Blik::kans() {
	zaad = zaad * 1664525u + 1013904223u;
	return (zaad >> 8) / 16777216.0;
}

Leven Blik::volg(double dt, const Gevoel& g, const std::array<double, 3>& voor, double loef, bool stuurt, uint32_t eigen) {
	if (zaad == 0) {
		zaad = eigen * 2654435761u + 12345u;
		for (int i = 0; i < 4; i++) kans();
		tijd = kans() * 10.0;
		krom = -0.05 + 0.17 * kans();
		scheef = (kans() - 0.5) * 0.12;
		for (int kant = 0; kant < 2; kant++) kies_plek(kant);
		stap[0] = stap[1] = 1.0;
		if (stuurt) krom *= 0.3;      // zijn handen moeten bij de helmstok en de schoot kunnen
		verzit = 2.0 + 14.0 * kans();
	}
	tijd += dt;
	wacht -= dt;
	if (wacht <= 0.0) {
		wacht = 1.5 + 4.5 * kans();
		const double k = kans(), lij = loef == 0.0 ? (kans() < 0.5 ? -1.0 : 1.0) : -loef, ruis = (kans() - 0.5) * 0.3;
		if (k < (stuurt ? 0.55 : 0.30)) doel_x = 1.0, doel_y = 0.0, doel_z = ruis;                               // vooruit
		else if (k < (stuurt ? 0.78 : 0.45)) doel_x = 1.0, doel_y = 0.55, doel_z = lij * 0.35 + ruis;            // naar het zeil
		else if (k < 0.72) doel_x = 0.45, doel_y = -0.05, doel_z = lij + ruis;                                    // over het water aan lij
		else if (k < 0.86) doel_x = 0.5, doel_y = 0.0, doel_z = -lij;                                             // over zijn schouder naar loef
		else doel_x = stuurt ? 1.0 : -1.0, doel_y = -0.12, doel_z = lij * 0.5 + ruis;                             // naar een van de anderen
		buur = g.ver < KIJKT_BOOT && kans() < (stuurt ? 0.45 : 0.75);
	}
	buur = buur && g.ver < UIT_ZICHT;
	if (buur) doel_x = g.buur[0], doel_y = g.buur[1], doel_z = g.buur[2];
	// zo ver moet zijn hoofd draaien, vanaf waar het in zijn houding heen wijst
	const double hier = std::atan2(voor[2], voor[0]), daar = std::atan2(doel_z, doel_x);
	const double wil = std::clamp(-std::remainder(daar - hier, 2.0 * PI), -ZIJWAARTS, ZIJWAARTS);
	const double vlak = std::hypot(voor[0], voor[2]);
	const double wil_op = std::clamp(std::atan2(doel_y, std::hypot(doel_x, doel_z)) - std::atan2(voor[1], vlak), OMLAAG, OMHOOG);
	// een hoofd komt soepel op gang en stopt zonder doorschieten
	const auto veer = [&](double& x, double& v, double doel, double stijf) {
		for (double t = std::min(dt, 0.25); t > 1e-9; t -= 1.0 / 60.0) {
			const double h = std::min(t, 1.0 / 60.0);
			v += (stijf * stijf * (doel - x) - 2.0 * stijf * v) * h;
			x += v * h;
		}
	};
	veer(nu.kijk, snel_kijk, wil, 5.0);
	veer(nu.op, snel_op, wil_op, 4.0);
	const double mee = 1.0 - std::exp(-std::min(dt, 0.25) * 3.0);
	const double wiebel = 0.015 * std::sin(tijd * 0.43 + 2.0 * std::sin(tijd * 0.17));
	nu.leun += (std::clamp(-g.helling * 0.45 - g.draait * 0.10, -0.22, 0.22) + wiebel + scheef - nu.leun) * mee;
	nu.buig += (std::clamp(g.stamp * 0.5, -0.12, 0.12) + 0.012 * std::sin(tijd * 0.31) + krom - nu.buig) * mee;
	nu.adem = 0.013 * std::sin(tijd * 1.7);
	ga_verzitten(dt);
	nu.dt = dt;
	return nu;
}

/// Waar een voet en een hand hierna komen te staan.
void Blik::kies_plek(int kant) {
	voet_van[kant][0] = nu.voet[kant][0];
	voet_van[kant][1] = nu.voet[kant][1];
	hand_van[kant] = nu.hand[kant];
	voet_naar[kant][0] = -0.09 + 0.15 * kans();
	voet_naar[kant][1] = -0.03 + 0.08 * kans();
	hand_naar[kant] = -0.07 + 0.14 * kans();
	stap[kant] = 0.0;
}

/// Af en toe een voet verzetten of een hand verleggen, ieder op zijn eigen moment.
void Blik::ga_verzitten(double dt) {
	verzit -= dt;
	if (verzit <= 0.0) {
		verzit = 6.0 + 20.0 * kans();
		const double k = kans();
		if (k < 0.65) kies_plek(0);
		if (k > 0.35) kies_plek(1);
		if (kans() < 0.4) scheef = (kans() - 0.5) * 0.12;
	}
	for (int kant = 0; kant < 2; kant++) {
		stap[kant] = std::min(1.0, stap[kant] + dt / VERZET);
		const double f = stap[kant] * stap[kant] * (3.0 - 2.0 * stap[kant]);
		for (int k = 0; k < 2; k++) nu.voet[kant][k] = voet_van[kant][k] + (voet_naar[kant][k] - voet_van[kant][k]) * f;
		nu.voet[kant][2] = 0.035 * std::sin(PI * f);
		nu.hand[kant] = hand_van[kant] + (hand_naar[kant] - hand_van[kant]) * f;
	}
}

void Bemanning::zorg(const Lijf& mal, int nummer) {
	for (Opvarende& o : wie) if (!o.lijf) o.lijf = std::make_shared<Lijf>(mal);
	if (gekleed == nummer) return;
	gekleed = nummer;
	for (int i = 0; i < PLEKKEN; i++) {
		Opvarende& o = wie[static_cast<size_t>(i)];
		o.kleren = eigen::iemand(nummer * PLEKKEN + i);
		o.lijf->word(static_cast<uint32_t>(nummer * PLEKKEN + i + 1));
	}
}

Gevoel Bemanning::voel(double dt, double x_x, double x_y, double x_z, double z_y) {
	const double nu = std::atan2(-x_z, x_x);
	if (voer && dt > 1e-6) draait += (std::clamp(std::remainder(nu - koers, 2.0 * PI) / dt, -1.5, 1.5) - draait) * (1.0 - std::exp(-dt * 4.0));
	koers = nu;
	voer = true;
	return {std::asin(std::clamp(-z_y, -1.0, 1.0)), std::asin(std::clamp(x_y, -1.0, 1.0)), draait};
}

/// Komt er een andere boot dichtbij, dan steekt een van de maten zijn hand op, en daarna een poos niet.
void Bemanning::groet(double dt, const Gevoel& g, int aantal, int nummer) {
	if (lot == 0) lot = static_cast<uint32_t>(nummer + 1) * 2654435761u;
	const auto kans = [&] {
		lot = lot * 1664525u + 1013904223u;
		return (lot >> 8) / 16777216.0;
	};
	groet_rust -= dt;
	if (groeter > 0) {
		Opvarende& o = wie[static_cast<size_t>(groeter)];
		groet_t += dt;
		if (overstap[groeter].bezig(met) || overstap[groeter].onderweg()) groet_f = std::max(0.0, groet_f - dt * 5.0);      // hij heeft die hand nodig
		if (!o.zichtbaar || groet_f <= 0.0 || groet_t >= o.lijf->groet(met, groet_t, static_cast<uint32_t>(nummer + groeter), zeil::smoothstep(0.0, 1.0, groet_f))) groeter = 0;
		return;
	}
	if (g.ver > GROET || groet_rust > 0.0 || aantal < 2) return;
	groet_rust = 1.0 + 2.0 * kans();
	const int i = 1 + static_cast<int>(kans() * (aantal - 1)) % (aantal - 1);
	if (overstap[i].rustig() > 0.0) return;
	const double kant = g.buur[2];      // liefst de hand aan de kant van die boot
	met = kant > 0.0 ? 1 : 0;
	if (overstap[i].bezig(met)) met = 1 - met;
	if (overstap[i].bezig(met)) return;
	groeter = i;
	blik[i].naar_boot(4.0);
	groet_t = 0.0;
	groet_f = 1.0;
	groet_rust = 50.0 + 60.0 * kans();
}

void Bemanning::volg(double dt, const AanBoord& houding, const Lijf& mal, bool schouw, double roer, int kant, int aantal, const Gevoel& g, int nummer) {
	zorg(mal, nummer);
	const AanBoord::Boot& b = houding.boot[schouw ? 1 : 0];
	nu_kant = kant;
	for (int k = 0; k < 2; k++) {      // onderweg telt hoe hij aan allebei de kanten zou zitten
		if (k == kant || overstap[0].onderweg() || overstap[0].waar() == k) stuurman[k].volg(dt, mal, b, roer, k);
		else stuurman[k].weg();
	}
	Omgeving om = g.om;
	om.helling = g.helling;
	om.kast = !schouw;
	const int buur = schouw ? 1 : 2;      // op zijn bank zit ook de vierde
	leeft_mee.stap(dt, g.beleefd, aantal, nummer);
	const double wil_vol = aantal == PLEKKEN ? 1.0 : 0.0;
	vol = vol < 0.0 ? wil_vol : vol + std::clamp(wil_vol - vol, -dt / SCHUIFT, dt / SCHUIFT);
	for (int i = 0; i < PLEKKEN; i++) {
		Opvarende& o = wie[static_cast<size_t>(i)];
		o.zichtbaar = i < aantal;
		if (!o.zichtbaar) {
			overstap[i] = {};      // komt hij straks aan boord, dan zit hij meteen aan de goede kant
			continue;
		}
		Zitplaats z;
		double wacht = 0.05 + 0.06 * ((nummer + i * 3) % 4);
		if (i == 0) {
			z.stuurt = true;
			z.voorbij = 0.10;
			z.helm = STOK[schouw ? 1 : 0];
			wacht += 0.15;
			for (int k = 0; k < 2; k++) {
				// was hij aan de andere kant nog niet nodig, dan telt deze
				const Stuurman& q = stuurman[stuurman[k].stand().empty() ? kant : k];
				z.aan[k] = &q.stand();
				z.stok[k] = q.stok();
				z.hand[k] = q.hand();
				z.vrij[k] = q.vrije_hand();
			}
		} else {
			for (int k = 0; k < 2; k++) {
				// met zijn tweeen op een bank zit wie het laatst aan de lage kant zat midden op de bank: zo schuiven ze achter elkaar aan in plaats van door elkaar heen
				const bool midden = (i == 3 || vol > 0.0) && ((i == 3 && k == 0) || (i == buur && k == 1));
				z.aan[k] = &b.maat[midden ? 2 : i == 3 ? buur - 1 : i - 1][k];
				if (midden && i < 3 && vol < 1.0) {      // er komt iemand bij: hij schuift op
					schuift[k] = o.lijf->tussen(b.maat[i - 1][k], b.maat[2][k], zeil::smoothstep(0.0, 1.0, vol));
					z.aan[k] = &schuift[k];
				}
				z.buiten[k] = !midden;
				z.hand[k] = 1 - k;
				z.greep[k] = &b.maat[0][k];
			}
			z.fok = i == 1;
			if (schouw) z.achter_mast = 0.33;      // daar staat de mast in een bank
			if (i == (schouw ? 2 : 1)) z.voorbij = schouw ? -0.68 : -0.23;      // achter de mast langs, ook met zijn hoofd
			if (schouw && i == 2) z.dieper = 0.45;      // hij moet vlak achter de mast onder de giek door, waar die laag is
			std::copy(BOORD[schouw ? 1 : 0][(i == 3 ? buur : i) - 1], BOORD[schouw ? 1 : 0][(i == 3 ? buur : i) - 1] + 3, z.boord);
			if (aantal == PLEKKEN && (i == 3 || i == buur)) wacht = (i == 3) == (kant == 1) ? 0.05 : 0.30;      // wie voorop zit gaat eerst
		}
		std::vector<float> stand = overstap[i].volg(dt, *o.lijf, z, kant, wacht, om);
		if (i == 0) {
			const Stuurman& q = stuurman[overstap[0].waar() > 0.5 ? 1 : 0];
			stand = stuurhand.volg(dt, *o.lijf, stand, q.hand(), z, om, overstap[0].onderweg() ? 0.0 : zeil::smoothstep(0.75, 1.0, q.pakt()) * (1.0 - overstap[0].duikt()));
		}
		const float* h = &stand[18 * 12];
		Leven doet = blik[i].volg(dt, g, {h[6], h[7], h[8]}, i == 3 ? 0.0 : kant == 1 ? 1.0 : -1.0, i == 0, static_cast<uint32_t>(nummer * PLEKKEN + i + 1));
		for (int k = 0; k < 2; k++) doet.houdt[k] = overstap[i].bezig(k);      // helmstok en schoot
		if (i == 0) doet.los = 0.3;
		const double zelf = 1.0 - 0.8 * overstap[i].midden();      // onderweg let hij op waar hij loopt
		const bool vrij[2] = {!doet.houdt[0], !doet.houdt[1]};
		const double juicht = overstap[i].onderweg() || i == groeter ? 0.0 : leeft_mee.juicht(i);
		doet.rustig = (i == groeter && i > 0) || juicht > 0.0 ? 1.0 : overstap[i].rustig();
		doet.leun *= zelf;
		doet.buig *= zelf;
		doet.los *= zelf;
		doet.buig += leeft_mee.schiet(i);
		o.lijf->zit(stand, doet);
		if (leeft_mee.juicht(i) > 0.0 && (juicht <= 0.0 || juicht >= o.lijf->juich(vrij, juicht, leeft_mee.manier(i)))) leeft_mee.klaar(i);
	}
	groet(dt, g, aantal, nummer);
}

void Bemanning::stuur_motor(double dt, const AanBoord::Stand& stand, const Lijf& mal, const Gevoel& g, int nummer, const Stuurwerk& w) {
	zorg(mal, nummer);
	const float* h = &stand[18 * 12];
	for (Opvarende& o : wie) o.zichtbaar = &o == &wie[0];
	Leven doet = blik[0].volg(dt, g, {h[6], h[7], h[8]}, 0.0, true, static_cast<uint32_t>(nummer + 777));
	for (int k = 0; k < 2; k++) doet.houdt[k] = w.soort == Stuurwerk::GEEN || w.soort == Stuurwerk::WIEL || k == 1;
	doet.los = 0.3;
	const std::vector<float>& zo = rijder.volg(dt, *wie[0].lijf, stand, w);
	wie[0].lijf->zit(zo, doet);
}

}  // namespace vletspel
