// De kracht en de snelheid van de kar op de rails. Zelfde getallen als helling_mode.gd.
#include "kar.h"

#include <algorithm>

namespace helling {

namespace {
constexpr double KAR_KG = 180.0, ROL = 0.03, MENS_W = 250.0;      // een mens levert kort 250 W: snelheid = vermogen / kracht
constexpr double TREK_MAX = 0.7, VIER_V = 0.5;                    // m/s
constexpr double TUSSEN = 1.1;                                    // m tussen de trekkers
constexpr double BOX_A = 0.8, BOX_D0 = -6.5, BOX_D1 = -0.2, BOX_HOEK = 0.52, BOX_V = 1.4;
double naar_toe(double van, double doel, double stap) { return van < doel ? std::fmin(doel, van + stap) : std::fmax(doel, van - stap); }
}

const Boot VLET = {-0.336, 750.0, 0.02, 2.75}, SCHOUW = {-0.298, 800.0, 0.10, 2.98};

Assen assen(double d) { return {slip_h(d - AS), slip_h(d + AS)}; }

double gelicht(double d, const Boot& boot) {
	const Assen h = assen(d);
	const double erbij = HOOG - boot.kiel - boot.drijf;
	return 0.5 * (std::clamp((h.voor + erbij) / 0.3, 0.0, 1.0) + std::clamp((h.achter + erbij) / 0.3, 0.0, 1.0));
}

bool boven_de_kar(const Plek& p, double recht, double vaart) {
	return std::fabs(p.a - SLIP_A) < BOX_A && p.d > BOX_D0 && p.d < BOX_D1 && std::fabs(recht) > std::cos(BOX_HOEK) && vaart < BOX_V;
}

Plek trekplek(int i, double kar_d) { return {SLIP_A + NAAST + (i % 2 == 0 ? 0.24 : -0.24), kar_d - TOUW_LANG - TUSSEN * i}; }

double Kar::nodig(double op, const Boot& boot) const {
	const Assen h = assen(op);
	const double steil = (h.voor - h.achter) / (2.0 * AS);
	return (KAR_KG + (vast ? boot.kg * gelicht(op, boot) : 0.0)) * 9.81 * (steil + ROL);
}

Kar::Klaar Kar::rij(double dt, double wil, int trekkers, const Boot& boot) {
	double doel = 0.0;
	kracht = naar_toe(kracht, 0.0, dt * 3.0);
	if (!trekt) {
		v = 0.0;
		return NIETS;
	}
	if (wil > 0.2 && d > D_BOVEN) {
		// "hup ... hup": samen in de maat, en tussen twee halen houdt de slag om de vlaggenmast hem vast
		fase += dt * 4.2;
		doel = std::fmin(TREK_MAX, trekkers * MENS_W / nodig(d, boot)) * (1.0 + 0.8 * std::sin(fase));
		kracht = std::fmin(1.0, kracht + dt * 6.0) * (0.75 + 0.25 * std::sin(fase));
	} else if (wil < -0.2 && d < D_ONDER) {
		doel = -VIER_V;
		kracht = 0.45;
	}
	v += (doel - v) * std::fmin(1.0, dt * 6.0);
	const double was = d;
	d = std::clamp(d - v * dt, D_BOVEN, D_ONDER);
	return d == was ? NIETS : d == D_BOVEN ? BOVEN : d == D_ONDER ? ONDER : NIETS;
}

double Kar::boot_y(const Boot& boot, double& schuin) const {
	const Assen h = assen(d);
	const double drijf = boot.drijf + boot.kiel, voor = std::fmax(h.voor + HOOG, drijf), achter = std::fmax(h.achter + HOOG, drijf);
	schuin = std::atan2(voor - achter, 2.0 * AS);
	return (voor + achter) * 0.5 - boot.kiel;
}

bool Kar::rust(const Boot& boot) const { return assen(d).voor + HOOG > boot.drijf + boot.kiel && (trekt || droog); }

}  // namespace helling
