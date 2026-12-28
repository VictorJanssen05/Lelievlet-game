// Zeilen hijsen en strijken: de fokkenmaat gaat op de vloer naast de mast staan, haalt de val hand over hand door, belegt hem en gaat weer zitten.
#include "overstap.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"
#include "../wal/lijf_reken.h"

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
double glad(double a, double b, double x) { return zeil::smoothstep(a, b, x); }
}

/// Gaat er een zeil op of neer? Dan is er iets te doen, tot even nadat het stilstaat.
void Overstap::kijk_zeil(double dt, bool meteen, const Omgeving& om) {
	hijst_nog = std::max(0.0, hijst_nog - dt);
	for (int i = 0; i < 2; i++) {
		const double weg = om.op[i] - op_was[i];
		if (!meteen && op_was[i] >= 0.0 && std::fabs(weg) > 1e-5 && std::fabs(weg) < 0.2) {
			hijst_nog = BELEGT;
			omhoog = weg > 0.0;
		}
		op_was[i] = om.op[i];
	}
	if (meteen) hijst_nog = 0.0;
	const double wil = hijst_nog > 0.0 && !onderweg() ? 1.0 : 0.0;
	staat = meteen ? 0.0 : staat + std::clamp(wil - staat, -dt / OP, dt / OP);
	if (hijst_nog >= BELEGT && staat >= 1.0) haal += dt * SLAGEN * (omhoog ? 1.0 : -1.0);
	haal -= std::floor(haal);
}

/// Zijn heupen en voeten naar de mast toe. heup: waar hij anders zou zitten.
void Overstap::ga_staan(const Zitplaats& plaats, const std::vector<float>& basis, std::array<double, 3>& heup, double (&wil)[2][3], double kant, const Omgeving& om, Verzet& v) const {
	const double s = glad(0.0, 1.0, staat), mast = om.giek[0];
	if (s <= 0.0) return;
	const double x = mast - plaats.achter_mast, z = kant * NAAST_MAST, heen = std::atan2(z, mast - x), vloer = 0.5 * (wil[0][1] + wil[1][1]);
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

/// Zijn hand om een touw dat rechtop staat: vingers naar heen, duim omhoog. deel: hoe ver al, vanaf hoe hij de schoot vasthield.
void Overstap::draai_vuist(const Lijf& lijf, int k, std::array<double, 3> heen, double deel) {
	using P3 = std::array<double, 3>;
	const auto een = [](P3 a) { const double l = std::fmax(1e-9, std::hypot(a[0], a[1], a[2])); return P3{a[0] / l, a[1] / l, a[2] / l}; };
	const auto haaks = [&](const P3& a, const P3& op) { const double d = a[0] * op[0] + a[1] * op[1] + a[2] * op[2]; return een({a[0] - op[0] * d, a[1] - op[1] * d, a[2] - op[2] * d}); };
	const auto kruis = [](const P3& a, const P3& b) { return P3{a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]}; };
	const P3 &palm = lijf.handpalm(k), &pols = lijf.pols(k);
	const P3 a = een({palm[0] - pols[0], palm[1] - pols[1], palm[2] - pols[2]}), b = haaks({0.0, 0.0, 1.0}, a), c = kruis(a, b);      // in rust wijst zijn duim naar voren
	const P3 na = een(heen), nb = haaks({0.0, 1.0, 0.0}, na), nc = kruis(na, nb);
	const size_t hand = static_cast<size_t>(lijf.handbot(k)) * lijf_reken::PER_BOT;
	float* m = &vuist[k][hand];
	const double maat = std::hypot(m[0], m[1], m[2]);
	float wil[9], nu_[lijf_reken::PER_BOT] = {}, los[4][lijf_reken::PER_BOT] = {};
	for (size_t as = 0; as < 3; as++) for (size_t i = 0; i < 3; i++) wil[as * 3 + i] = static_cast<float>(maat * (na[i] * a[as] + nb[i] * b[as] + nc[i] * c[as]));
	for (size_t i = 0; i < 4; i++) lijf_reken::los_van(m, m + (i + 1) * lijf_reken::PER_BOT, los[i]);
	lijf_reken::draai_naar(m, wil, deel, nu_);
	std::copy(nu_, nu_ + 9, m);
	for (size_t i = 0; i < 4; i++) lijf_reken::vast_aan(m, los[i], m + (i + 1) * lijf_reken::PER_BOT);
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
		const std::array<double, 3> val{om.giek[0] - VAL - 0.10 * los, vloer + HOOG + (LAAG - HOOG) * deel, kant * VAL + (k == 0 ? -0.03 : 0.03) * los};
		Verzet::Hand& h = v.hand[k];
		const double oud = h.f * (1.0 - f), samen = oud + f;      // wat hij nog van de schoot vasthoudt telt steeds minder mee
		for (size_t as = 0; as < 3; as++) h.plek[as] = (h.f > 0.0 ? h.plek[as] * oud : 0.0) / samen + val[as] * f / samen;
		h.f = samen;
		h.knik = std::max(h.knik, f);
		vuist[k] = *z.greep[1 - k];      // aan bakboord houdt hij de schoot rechts vast, aan stuurboord links
		draai_vuist(lijf, k, {val[0] - heup[0], val[1] - heup[1] - BORST, val[2] - heup[2]}, f / samen);
		h.zoals = &vuist[k];
		vast[k] = true;
	}
}

}  // namespace vletspel
