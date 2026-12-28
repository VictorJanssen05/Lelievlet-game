// Vaart van punt naar punt, langs en dwars in de assen van de sluis, en ligt midden in de kolk stil tot het groen is.
#include "sluisschipper.h"

#include <algorithm>
#include <cmath>
#include <vector>

#include "../route/sluizen.h"

namespace vletspel {

using zeil::Vector2;

namespace {
constexpr double KRUIP = 0.7, VAART = 1.1;      // m/s in en voor de sluis
constexpr double KIJK = 11.0;                   // m voor zich uit
constexpr double LIGT = 6.0;                    // s: zo lang ligt hij vast voor en na het schutten

double graden(const Vector2& r) { return std::atan2(zeil::getal(r.x), -zeil::getal(r.y)) * 180.0 / 3.14159265; }
double tussen(double v, double laag, double hoog) { return std::fmin(hoog, std::fmax(laag, v)); }
}

struct SluisSchipper::Binnen {
	route::Sluizen kaart;
	std::vector<Vector2> pad;                    // langs en dwars
	bool heen = true, lijnen = false, gelegen = false;
	size_t k = 1;
	double rust = 0.0, weggeduwd = 0.0, vorig_koers = 0.0, vorig_dt = 0.0;
	Vector2 vorig;
	Vector2 plek(const Vector2& p) const { return kaart.lijst[0].a + kaart.lijst[0].r * p.x + kaart.lijst[0].q * p.y; }
};

SluisSchipper::SluisSchipper(const std::string& route, bool heen, bool eruit, bool lijnen) : b(new Binnen) {
	b->kaart.lees(zeil::Variant::lees_json(route)["sluizen"]);
	b->heen = heen;
	b->lijnen = lijnen;
	std::vector<Vector2>& pad = b->pad;
	pad = {{112.0, 17.5}, {95.0, 13.0}, {84.0, 9.2}, {74.0, 5.6}, {66.0, 3.0}, {59.0, 1.3}, {52.0, 0.3}, {45.0, 0.0}, {30.0, 0.0}, {MIDDEN, 0.0}, {0.0, 0.0}, {-16.0, 0.0}, {-28.0, -0.6}, {-40.0, -2.4}, {-54.0, -5.6}, {-70.0, -10.0}};
	if (!heen) {
		for (Vector2& q : pad) if (q.x > 46.0 && q.x < 80.0) q.y += 1.1 * std::sin((q.x - 46.0) / 34.0 * 3.14159265);      // zodra de kont vrij is opzij: recht vooruit ligt een steiger
		std::reverse(pad.begin(), pad.end());
	}
	if (eruit) pad.erase(pad.begin(), std::find_if(pad.begin(), pad.end(), [](const Vector2& q) { return std::fabs(q.x - MIDDEN) < 0.1; }));
}

SluisSchipper::~SluisSchipper() = default;

const route::Sluis& SluisSchipper::sluis() const { return b->kaart.lijst[0]; }

void SluisSchipper::naar(Fase f) {
	fase = f;
	sinds = 0.0;
}

void SluisSchipper::begin(VletSpel& s) {
	b->vorig = b->plek(b->pad[0]);
	b->vorig_koers = graden(b->plek(b->pad[1]) - b->vorig);
	langs = b->pad[0].x;
	s.leg_motorboot(NR, b->vorig.x, b->vorig.y, b->vorig_koers);
}

Invoer SluisSchipper::stap(const VletSpel& s, double dt) {
	const Houding& h = s.motorboten()[NR].boot;
	const Vector2 p(h.plek.x, h.plek.z), voor(h.x.x, h.x.z);
	const double net = b->vorig_dt > 0.0 ? b->vorig_dt : dt;      // zo lang duurde het beeld waarin hij van vorig naar hier voer
	const double v = (p - b->vorig).dot(voor) / net, koers = graden(voor), draai = std::remainder(koers - b->vorig_koers, 360.0) / net;
	langs = (p - sluis().a).dot(sluis().r);
	dwars = (p - sluis().a).dot(sluis().q);
	b->vorig = p;
	b->vorig_koers = koers;
	b->vorig_dt = dt;
	sinds += dt;
	Invoer in;
	if (fase == KLAAR) return in;
	if ((langs - b->pad.back().x) * (b->heen ? -1.0 : 1.0) > -1.0) {
		naar(KLAAR);
		return in;
	}
	if (fase == ERIN || fase == ERUIT) return vaar(s, dt, v, koers, draai);
	if (fase == VASTMAKEN && sinds > LIGT) {
		in.sluis = true;
		geschut++;
		naar(SCHUTTEN);
	} else if (fase == SCHUTTEN && s.sluisdeuren()[b->heen ? 0 : 1].groen) {
		naar(LOSMAKEN);
	} else if (fase == LOSMAKEN && sinds > LIGT) {
		in.vastmaken = true;
		b->gelegen = true;
		naar(ERUIT);
	}
	return in;
}

Invoer SluisSchipper::vaar(const VletSpel& s, double dt, double v, double koers, double draai) {
	const double op = b->heen ? -1.0 : 1.0;
	const std::vector<Vector2>& pad = b->pad;
	size_t& k = b->k;
	while (k + 1 < pad.size() && (langs - pad[k].x) * op > -KIJK) k++;
	const Vector2 van = pad[k - 1], tot_hier = pad[k];
	const double over = tussen((langs + op * KIJK - van.x) / (tot_hier.x - van.x), 0.0, 1.0);
	// naast de lijn geduwd door de wind: daar steeds meer tegenin
	const double naast = dwars - (van.y + (tot_hier.y - van.y) * tussen((langs - van.x) / (tot_hier.x - van.x), 0.0, 1.0));
	b->weggeduwd = tussen(b->weggeduwd + naast * (std::fabs(naast) < 1.0 ? 0.06 : 0.0) * dt, -1.5, 1.5);
	const double fout = std::remainder(graden(b->plek(van + (tot_hier - van) * over - Vector2(0.0, b->weggeduwd)) - b->vorig) - koers, 360.0);
	const double tot = (MIDDEN - langs) * op;      // m tot het midden van de kolk
	const bool door = (b->lijnen ? b->gelegen : s.sluisdeuren()[b->heen ? 0 : 1].groen) || tot < -3.0;
	const double hard = door ? (std::fabs(tot) < 70.0 ? KRUIP : VAART) : std::fmin(tot > 70.0 ? VAART : KRUIP, std::fmax(-0.3, tot * 0.06));
	Invoer in;
	in.roer = tussen((tussen(3.0 * fout - 9.0 * draai, -35.0, 35.0) - s.meters().motor_roer) * 0.15, -1.0, 1.0);
	const double wil = tussen((hard - v) * 1.6 + hard * 0.12, -0.8, 0.8);
	in.gas = tussen((wil - s.meters().gas) * 8.0, -1.0, 1.0);
	if (std::fabs(wil) < 0.06) in.motortrim = -1.0;
	b->rust = std::fabs(v) < 0.1 && std::fabs(tot) < 1.0 ? b->rust + dt : 0.0;
	if (!door && b->rust > 2.0) {
		b->rust = -60.0;
		if (b->lijnen) {
			in = Invoer();
			in.vastmaken = true;
			in.motortrim = -1.0;
			naar(VASTMAKEN);
		} else {
			in.sluis = true;
			geschut++;
		}
	}
	return in;
}

}  // namespace vletspel
