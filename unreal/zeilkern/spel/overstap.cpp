// Naar de andere kant gaan, bukken, uithangen en stappen; de handen staan in overstap_handen.cpp.
#include "overstap.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"

namespace vletspel {

namespace {
constexpr double GIEK_UIT = 0.9;                       // rad
constexpr double PI = 3.14159265358979;
constexpr double OVER = 0.35;                         // van de hele weg: verder is oversteken, minder is opschuiven
constexpr double SCHUIF = 0.95;                       // m/s van boord naar boord
constexpr double VAART = 1.6, OPTREK = 4.0;           // keer de hele weg per s, en per s²
constexpr double STAP = 0.34;                         // s per stap
constexpr double KAST = 0.17, KAST_HOOG = 0.34;       // m: zo ver naast het midden blijven zijn voeten, en zo hoog gaat zijn enkel eroverheen
constexpr double HOOFD = 0.86;                        // m van zijn heup tot boven zijn kruin
constexpr double ACHTERUIT = 0.16, ACHTEROVER = 0.40;      // m en rad; verder naar achteren kunnen zijn knieën niet over de rand van het dek
constexpr double BUK = 1.42, BUK_ROER = 1.74;                          // rad, diep genoeg om onder de giek door te kunnen; achterin zit je hoger
double glad(double a, double b, double x) { return zeil::smoothstep(a, b, x); }
double naar_toe(double x, double doel, double stuk) { return x + std::clamp(doel - x, -stuk, stuk); }
}

double Overstap::midden() const { return glad(0.0, 0.2, plek) * (1.0 - glad(0.8, 1.0, plek)) * std::max(gaat, buk); }

/// Rustig op gang, dan doorschuiven, en zonder schok weer zitten.
void Overstap::ga(double dt, double ver, double naar, double wacht) {
	const bool eind = naar <= 0.0 || naar >= 1.0, stil = plek == doel;
	if (naar != doel) {
		doel = naar;
		if (stil && std::fabs(naar - plek) > OVER) rust = wacht;      // onderweg meteen weer terug: hij schuift al
	}
	gaat = naar_toe(gaat, eind || steekt_over ? 1.0 : 0.0, 3.0 * dt);
	rust = std::max(0.0, rust - dt);
	if (plek == doel || rust > 0.0 || (!steekt_over && hang > 0.15)) return;      // eerst weer binnenboord
	if (std::fabs(doel - plek) > OVER) steekt_over = true;
	const double weg = doel - plek, hard = std::min(VAART, SCHUIF / std::max(0.1, ver));
	// zijn voeten moeten bijblijven
	double achter = 0.0;
	for (int k = 0; k < 2; k++) if (stap[k] < 1.0) achter = std::max(achter, std::hypot(voet[k][0] - voet_van[k][0], voet[k][2] - voet_van[k][2]) * (1.0 - stap[k]));
	const double wil = std::copysign(std::min(hard, std::sqrt(2.0 * OPTREK * 0.7 * std::fabs(weg))), weg) * (1.0 - 0.4 * glad(0.15, 0.40, achter));
	snel = naar_toe(snel, wil, OPTREK * dt);
	plek += snel * dt;
	if (std::fabs(doel - plek) < 0.003 || plek <= 0.0 || plek >= 1.0) {
		steekt_over = false;
		plek = std::fabs(doel - plek) < 0.05 ? doel : std::clamp(plek, 0.0, 1.0);
		snel = 0.0;
	}
}

/// Bukken als de giek boven zijn hoofd langs komt, of daar zo is.
void Overstap::kijk_giek(double dt, bool meteen, const std::array<double, 3>& heup, const std::array<double, 3>& hoofd, double opzij, bool stuurt, const Omgeving& om) {
	const double hoek = om.giek[2];
	if (!meteen && dt > 1e-6) giek_snel += (std::clamp((hoek - giek_was) / dt, -4.0, 4.0) - giek_snel) * (1.0 - std::exp(-dt * 15.0));
	giek_was = hoek;
	double wil = 0.0;
	// waar zijn gebukte hoofd is telt alleen zolang er iets beweegt, anders blijft hij gebukt zitten
	const double telt = steekt_over ? 1.0 : glad(0.02, 0.12, std::fabs(giek_snel));
	const double ver_uit = 1.0 - 0.4 * glad(GIEK_UIT - 0.2, GIEK_UIT + 0.1, std::fabs(hoek));      // dan staat hij er bijna dwars op
	for (int i = 0; i < (stuurt ? 2 : 3); i++) {      // zijn heupen, zijn hoofd, en waar dat is als hij rechtop zit; de stuurman heeft genoeg aan de eerste twee
		std::array<double, 3> p = i == 1 ? hoofd : heup;
		if (i == 2) p[0] += 0.18;
		if (i == 1 && std::fabs(hoek) > GIEK_UIT) continue;      // met de giek ver uit brengt voorover buigen zijn hoofd er juist onder
		const double achter = om.giek[0] - p[0];
		if (om.giek[3] < 0.1 || achter < (steekt_over ? 0.02 : 0.15)) continue;
		const double straks = hoek + giek_snel * 0.5, a = achter * std::tan(std::clamp(hoek, -1.4, 1.4)) - p[2], b = achter * std::tan(std::clamp(straks, -1.4, 1.4)) - p[2], c = b - opzij * 0.3;
		const double naast = a * b < 0.0 || a * c < 0.0 ? 0.0 : std::min({std::fabs(a), std::fabs(b), std::fabs(c)}), top = heup[1] + HOOFD;
		wil = std::max(wil, (i == 1 ? telt : 1.0) * (1.0 - glad(-0.10, 0.05, achter - om.giek[3])) * (1.0 - glad(0.20 * ver_uit, 0.48 * ver_uit, naast)) * std::clamp((top + 0.10 - om.giek[1]) / 0.2, 0.0, 1.0));
	}
	buk = meteen ? wil : naar_toe(buk, wil, dt * 4.2);
}

/// Elke voet blijft staan tot hij te ver van zijn plek is, en doet dan een stap; nooit allebei tegelijk, en nooit op de zwaardkast.
void Overstap::zet_voeten(double dt, bool meteen, const double (&wil)[2][3], const Omgeving& om) {
	for (int k = 0; k < 2; k++) {
		double w[3] = {wil[k][0], wil[k][1], wil[k][2]};
		const bool bij_kast = om.kast && w[0] > 0.02 && w[0] < 0.97;
		if (bij_kast && std::fabs(w[2]) < KAST) w[2] = std::copysign(KAST, w[2] == 0.0 ? k - 0.5 : w[2]);
		if (meteen) {
			for (int as = 0; as < 3; as++) voet[k][as] = voet_van[k][as] = voet_naar[k][as] = w[as];
			stap[k] = 1.0;
			continue;
		}
		if (stap[k] >= 1.0 && stap[1 - k] >= 0.7 && std::hypot(voet[k][0] - w[0], voet[k][2] - w[2]) > (steekt_over ? 0.20 : 0.08)) {
			std::copy(voet[k], voet[k] + 3, voet_van[k]);
			std::copy(w, w + 3, voet_naar[k]);
			stap[k] = 0.0;
		}
		if (stap[k] >= 1.0) continue;
		stap[k] = std::min(1.0, stap[k] + dt / STAP);
		const double f = glad(0.0, 1.0, stap[k]);
		for (int as = 0; as < 3; as++) {
			voet_naar[k][as] = naar_toe(voet_naar[k][as], w[as], 2.0 * dt);      // hij schuift intussen door
			voet[k][as] = voet_van[k][as] + (voet_naar[k][as] - voet_van[k][as]) * f;
		}
		const double op = glad(0.0, 0.35, stap[k]) * (1.0 - glad(0.65, 1.0, stap[k]));
		double hoog = voet[k][1] + 0.05;
		if (bij_kast) hoog += (KAST_HOOG - hoog) * (1.0 - glad(KAST, 0.32, std::fabs(voet[k][2]))) * glad(0.08, 0.28, std::fabs(voet_naar[k][2] - voet_van[k][2]));
		voet[k][1] += (hoog - voet[k][1]) * op;
	}
}

const std::vector<float>& Overstap::volg(double dt, Lijf& lijf, const Zitplaats& z, double naar, double wacht, const Omgeving& om) {
	const bool meteen = plek < 0.0 || dt > 0.6;      // de eerste keer, of er was lang niemand die keek
	dt = std::clamp(dt, 0.0, 0.1);
	klok += dt;
	const std::array<double, 3> h0 = lijf.heup_in(*z.aan[0]), h1 = lijf.heup_in(*z.aan[1]);
	if (meteen) {
		plek = doel = naar;
		snel = rust = 0.0;
		gaat = naar <= 0.0 || naar >= 1.0 ? 1.0 : 0.0;
	} else if (staat <= 0.0) ga(dt, std::hypot(h1[0] - h0[0], h1[2] - h0[2]), naar, wacht);
	const std::vector<float> basis = plek <= 0.0 ? *z.aan[0] : plek >= 1.0 ? *z.aan[1] : lijf.tussen(*z.aan[0], *z.aan[1], plek);

	// aan loef in een vlaag: op het boord, met zijn rug naar het water
	const double kant = plek > 0.5 ? 1.0 : -1.0;
	if (z.fok) kijk_zeil(dt, meteen || !z.thuis, om);
	const bool kan = staat <= 0.0 && !steekt_over && doel == plek && (plek <= 0.0 || plek >= 1.0) && z.buiten[plek > 0.5 ? 1 : 0] && om.helling * kant < 0.0;
	const double wil_hang = kan ? glad(7.0 * PI / 180.0, 15.0 * PI / 180.0, std::fabs(om.helling)) : 0.0;
	hang = meteen ? wil_hang : naar_toe(hang, wil_hang, dt * (kan ? 1.0 : 1.7));
	const double h = glad(0.0, 1.0, hang), uit = z.boord[2] > 0.0 ? h : 0.0;

	Verzet v;
	const double los = midden();
	if (z.stuurt) {      // staat de helmstok dwars, dan schuift hij naar achteren om erbij te kunnen; anders gaat hij halverwege voor het eind langs
		const double wil_achter = ACHTERUIT * glad(0.65, 1.35, std::fabs(om.roer_hoek));
		achteruit = meteen ? wil_achter : achteruit + std::clamp((wil_achter - achteruit) * (1.0 - std::exp(-dt * 7.0)), -0.9 * dt, 0.9 * dt);
	}
	v.schuif[0] = z.voorbij * los * (1.0 - achteruit / ACHTERUIT) - achteruit + z.boord[0] * uit;
	v.schuif[1] = 0.035 * los * (1.0 - buk) + z.boord[1] * uit + 0.05 * std::sin(PI * uit) * (z.stuurt ? 0.0 : 1.0);      // niet door de rand van het boord
	v.schuif[2] = z.boord[2] * uit * kant;
	v.draai = kant * 0.98 * uit;
	std::array<double, 3> heup = lijf.heup_in(basis);
	for (size_t k = 0; k < 3; k++) heup[k] += v.schuif[k];
	kijk_giek(dt, meteen, heup, meteen ? heup : lijf.hoofd_in(nu), snel * (h1[2] - h0[2]), z.stuurt, om);
	v.buk = ((z.stuurt ? BUK_ROER : BUK + z.dieper) + std::max(0.0, lijf.achterover(basis))) * buk - 0.42 * uit - ACHTEROVER * achteruit / ACHTERUIT * (1.0 - buk);

	// zijn voeten gaan hem een stukje voor
	double wil[2][3];
	const double voor = std::clamp(plek + snel * 0.22, 0.0, 1.0);
	for (int k = 0; k < 2; k++) {
		const std::array<double, 3> a = lijf.enkel_in(*z.aan[0], k), b = lijf.enkel_in(*z.aan[1], k);
		for (size_t as = 0; as < 3; as++) wil[k][as] = a[as] + (b[as] - a[as]) * voor;
		wil[k][0] += z.voorbij * los * 0.6;
		if (uit > 0.0) {      // schuin naar binnen op de vloer
			const double x = heup[0] + 0.20 + (k == 0 ? 0.12 : -0.12) * -kant, zij = std::clamp(kant * (std::fabs(heup[2]) - 0.42), -0.52, 0.52);
			wil[k][0] += (x - wil[k][0]) * uit;
			wil[k][2] += (zij - wil[k][2]) * uit;
		}
	}
	if (z.fok) ga_staan(z, basis, heup, wil, kant, om, v);
	zet_voeten(dt, meteen || neer, wil, om);
	neer = false;
	for (int k = 0; k < 2; k++) std::copy(voet[k], voet[k] + 3, v.enkel[k]);

	const double schoot = om.schoot[z.stuurt ? 0 : 1];
	if (!meteen && schoot_was >= 0.0 && dt > 1e-6) trek += (std::clamp(std::fabs(schoot - schoot_was) / dt * 2.5, 0.0, 1.0) - trek) * (1.0 - std::exp(-dt * 5.0));
	schoot_was = schoot;
	vast[0] = vast[1] = z.stuurt || steekt_over;
	heeft_schoot = false;
	if (z.stuurt) {
		pak_stok(z, heup, om);
		stuurhanden(dt, meteen, z, v);
	}
	else if (z.fok) {
		fokhanden(dt, meteen, lijf, z, heup, v);
		trek_val(lijf, z, heup, kant, om, v);
	}
	for (int k = 0; k < 2; k++) {
		v.hand[k].knik = std::max({v.hand[k].knik, los, buk});
		v.hand[k].was = &elleboog[k];
		v.hand[k].mee = meteen ? 1.0 : 1.0 - std::exp(-dt * 8.0);
	}
	nu = lijf.verzet(basis, v);
	if (z.stuurt) {      // de schoot zit in de hand die niet stuurt; pakt hij over, dan gaat hij van de ene hand naar de andere
		const std::array<double, 3> l = lijf.palm_in(nu, 0), r = lijf.palm_in(nu, 1);
		const double wl = 1.001 - pak[0], wr = 1.001 - pak[1];
		rechts = meteen ? wr / (wl + wr) : naar_toe(rechts, wr / (wl + wr), 4.0 * dt);
		for (size_t k = 0; k < 3; k++) eind[k] = l[k] + (r[k] - l[k]) * rechts;
		heeft_schoot = true;
	} else if (z.fok) {
		const int hand = pak[0] > pak[1] ? 0 : 1;
		eind = lijf.palm_in(nu, hand);
		heeft_schoot = pak[hand] > 0.8;
	}
	return nu;
}

}  // namespace vletspel
