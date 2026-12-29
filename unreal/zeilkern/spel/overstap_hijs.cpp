// Zeilen hijsen, strijken en reven: de fokkenmaat gaat op de vloer naast de mast staan, haalt de val hand over hand door of rolt het zeil slag voor
// slag om de giek, en gaat daarna weer zitten.
#include "overstap.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"
#include "vuist.h"

namespace vletspel {

namespace {
constexpr double PI = 3.14159265358979;
constexpr double OP = 0.90;                           // s om op te staan, en weer te gaan zitten
constexpr double BELEGT = 0.7;                        // s dat hij nog bij de mast blijft als het zeil staat
constexpr double NAAST_MAST = 0.40, VOETEN = 0.12;      // m: waar hij staat, en hoe ver zijn voeten uit elkaar
constexpr double BEEN = 0.80;                         // m van zijn enkel tot zijn heup, met zijn knieën niet helemaal gestrekt
constexpr double HOOG = 1.60, LAAG = 1.08;      // m boven zijn enkels: tussen welke hoogtes hij trekt
constexpr double BORST = 0.30;                        // m boven zijn heup: daarvandaan wijzen zijn onderarmen naar de val
constexpr double SLAGEN = 1.15, HAALT = 0.56;         // halen per s per hand, en welk deel daarvan hij trekt
constexpr double ROLT = 0.62;                         // slagen per s per hand als hij de giek draait: zo gaat zijn hand even snel als het doek
constexpr double ROND_VAN = -0.15, ROND_TOT = 1.45;   // rad vanaf bovenop de giek naar hem toe: tussen waar en waar hij duwt of trekt
constexpr double LANGS[2] = {0.15, 0.33};             // m achter de mast: waar zijn handen de giek vasthebben
double glad(double a, double b, double x) { return zeil::smoothstep(a, b, x); }
}

/// Gaat er een zeil op of neer, of wordt er gereefd? Dan is er iets te doen, tot even nadat het stilstaat.
void Overstap::kijk_zeil(double dt, bool meteen, const Omgeving& om) {
	hijst_nog = std::max(0.0, hijst_nog - dt);
	for (int i = 0; i < 2; i++) {
		const double weg = om.op[i] - op_was[i];
		if (!meteen && op_was[i] >= 0.0 && std::fabs(weg) > 1e-5 && std::fabs(weg) < 0.2) {
			hijst_nog = BELEGT;
			omhoog = weg > 0.0;
			reven = false;
		}
		op_was[i] = om.op[i];
	}
	const double doek = om.rif[0] - rif_was;
	if (!meteen && rif_was >= 0.0 && std::fabs(doek) > 1e-5 && std::fabs(doek) < 0.1 && om.op[0] > 0.5) {
		hijst_nog = BELEGT;
		omhoog = doek > 0.0;
		reven = true;
	}
	rif_was = om.rif[0];
	if (meteen) hijst_nog = 0.0;
	const double wil = hijst_nog > 0.0 && !steekt_over ? 1.0 : 0.0;
	staat = meteen ? 0.0 : staat + std::clamp(wil - staat, -dt / OP, dt / OP);
	rolt = staat <= 0.0 ? (reven ? 1.0 : 0.0) : zeil::move_toward(rolt, reven ? 1.0 : 0.0, dt / 0.5);
	if (hijst_nog >= (reven ? 0.3 : BELEGT) && staat >= 1.0) haal += dt * (reven ? ROLT : SLAGEN) * (omhoog ? 1.0 : -1.0);
	haal -= std::floor(haal);
}

/// Zijn heupen en voeten naar de mast toe. heup: waar hij anders zou zitten.
void Overstap::ga_staan(const Zitplaats& plaats, const std::vector<float>& basis, std::array<double, 3>& heup, double (&wil)[2][3], double kant, const Omgeving& om, Verzet& v) const {
	const double s = glad(0.0, 1.0, staat), mast = om.giek[0];
	if (s <= 0.0) return;
	const double x = mast - plaats.achter_mast, z = kant * NAAST_MAST, heen = std::atan2(z, (mast - x) * (1.0 - rolt)), vloer = 0.5 * (wil[0][1] + wil[1][1]);
	const double nu_ = std::atan2(-basis[8], basis[6]);
	const double waar_[3] = {x, vloer + BEEN - 0.03 * (1.0 + std::cos(4.0 * PI * haal)), z};
	for (size_t k = 0; k < 3; k++) {
		const double stuk = (waar_[k] - heup[k]) * s;
		v.schuif[k] += stuk;
		heup[k] += stuk;
	}
	v.draai += std::remainder(heen - nu_ - v.draai, 2.0 * PI) * s;
	v.buk = v.buk * (1.0 - s) + 0.45 * std::sin(PI * s) + 0.10 * s;
	for (int k = 0; k < 2; k++) {      // zijn linkervoet links van waar hij heen kijkt
		const double zij = k == 0 ? VOETEN : -VOETEN, c = std::cos(heen), q = std::sin(heen);
		const double daar[3] = {x + 0.02 - q * zij, vloer, z - c * zij};
		if (staat > 0.05) for (int as = 0; as < 3; as++) wil[k][as] = daar[as];
	}
}

/// Hand k aan de giek. deel 0..1: van bovenop de giek naar hem toe; los: hoe ver hij hem nu loslaat om opnieuw te pakken.
Overstap::Greep Overstap::aan_giek(int k, double deel, double los, double kant, const Omgeving& om) const {
	const double c = std::cos(om.giek[2]), s = std::sin(om.giek[2]), langs = LANGS[(k == 1) == (kant > 0.0) ? 0 : 1];
	const double hoek = ROND_VAN + (ROND_TOT - ROND_VAN) * (kant > 0.0 ? deel : 1.0 - deel), r = om.rif[1] + 0.012 + 0.07 * los;      // het doek rolt bovenlangs naar stuurboord
	const double zij = kant * r * std::sin(hoek), duim = k == 1 ? -kant : kant;
	return {{om.giek[0] - langs * c + zij * s, om.giek[1] + r * std::cos(hoek), langs * s + zij * c}, {duim * c, 0.0, -duim * s}};
}

/// Hand over hand: de ene trekt omlaag terwijl de andere weer naar boven gaat.
void Overstap::trek_val(const Lijf& lijf, const Zitplaats& z, const std::array<double, 3>& heup, double kant, const Omgeving& om, Verzet& v) {
	const double f = glad(0.25, 1.0, staat);
	if (f <= 0.0) return;
	const double vloer = 0.5 * (voet[0][1] + voet[1][1]);
	for (int k = 0; k < 2; k++) {
		double p = haal + 0.5 * k;
		p -= std::floor(p);
		const bool trekt_nu = p < HAALT;
		const double deel = trekt_nu ? p / HAALT : 1.0 - glad(0.0, 1.0, (p - HAALT) / (1.0 - HAALT)), los = trekt_nu ? 0.0 : std::sin(PI * (p - HAALT) / (1.0 - HAALT));
		const Greep g = aan_giek(k, deel, los, kant, om);
		std::array<double, 3> val{om.giek[0] - VAL - 0.10 * los, vloer + HOOG + (LAAG - HOOG) * deel, kant * VAL + (k == 0 ? -0.03 : 0.03) * los};
		for (size_t as = 0; as < 3; as++) val[as] += (g.plek[as] - val[as]) * rolt;
		Verzet::Hand& h = v.hand[k];
		const double oud = h.f * (1.0 - f), samen = oud + f;      // wat hij nog van de schoot vasthoudt telt steeds minder mee
		for (size_t as = 0; as < 3; as++) h.plek[as] = (h.f > 0.0 ? h.plek[as] * oud : 0.0) / samen + val[as] * f / samen;
		h.f = samen;
		h.knik = std::max(h.knik, f);
		vuist[k] = *z.greep[1 - k];      // aan bakboord houdt hij de schoot rechts vast, aan stuurboord links
		draai_vuist(lijf, vuist[k], k, {val[0] - heup[0], val[1] - heup[1] - BORST, val[2] - heup[2]}, {g.duim[0] * rolt, 1.0 - rolt, g.duim[2] * rolt}, f / samen);
		h.zoals = &vuist[k];
		vast[k] = true;
	}
}

}  // namespace vletspel
