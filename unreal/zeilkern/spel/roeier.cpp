// Roeien in beeld (roeier.h).
#include "roeier.h"

#include <algorithm>
#include <cmath>

#include "overboord.h"
#include "vuist.h"

namespace vletspel {

namespace {
const Vector3 DOL(-0.02, 0.525, 0.87);                  // m, aan stuurboord: ROEI_DOL uit boat_physics, 6 cm boven het boord
const Vector3 RUST(1.374, 0.414, 0.576);                // het handvat van een riem die op de banken ligt
const Vector3 HEUP(0.41, 0.51, 0.36);                   // zo zit hij op de doft
constexpr double BINNEN = 0.83, BLAD = 1.95;            // m langs de riem van de dol tot het eind van het handvat, en tot het midden van het natte blad
constexpr double HOEK = 0.44;                           // rad, ROEI_UITSLAG
constexpr double HAND[2] = {0.06, 0.24};                // m van het eind van het handvat: zijn binnenste en zijn buitenste hand
constexpr double DIEP = 0.07, HOOG = 0.17;              // m: zo ver is het midden van het blad onder water in de haal, en erboven op de terugweg
constexpr double VOET_X = -0.18, VOET_Y = -0.015, VOET_Z = 0.10;      // m: zijn enkels
// s: wanneer de roeiers aan stuurboord en bakboord naar hun plek gaan, hun riem pakken en hem uitleggen
constexpr double GA[2][2] = {{1.6, 3.8}, {0.0, 2.0}}, PAKT[2] = {3.4, 4.0}, LEGT[2] = {3.7, 5.5};
constexpr double DUUR = LEGT[1];
constexpr double GIEK = 0.105;      // rad
constexpr double RUST_SCHUIN = 0.22;
constexpr double ACHTERIN[3] = {-1.38, 0.42, -0.42};      // m: de heupen van de vierde

double glad(double w) { return zeil::smoothstep(0.0, 1.0, w); }
double deel(double t, const double (&van)[2]) { return zeil::clampf((t - van[0]) / (van[1] - van[0]), 0.0, 1.0); }
double zij(int k) { return k == 1 ? 1.0 : -1.0; }
Vector3 spiegel(const Vector3& p, int k) { return Vector3(p.x, p.y, p.z * zij(k)); }
}

Stand3 Roeier::rust(int k) { return {Basis(), spiegel(RUST, k)}; }
bool Roeier::klaar() const { return t >= DUUR; }

double Roeier::giek_opzij(double wrikker) const { return lerpf(wrikker, GIEK, smoothstep(0.0, 1.0, t)); }

void Roeier::slag_van(double tijd, double heen, Slag& uit) {
	constexpr double HAAL = 0.75, TERUG = 1.15;      // s, zoals het bij een gewone vaart uit boat_physics komt
	uit.haalt = heen != 0.0;
	if (!uit.haalt) {
		uit.x = 0.5;
		uit.diep = false;
		return;
	}
	const double f = std::fmod(tijd, HAAL + TERUG);
	uit.diep = f < HAAL;
	uit.x = uit.diep ? f / HAAL : 1.0 - glad((f - HAAL) / TERUG);
	if (heen < 0.0) uit.x = 1.0 - uit.x;
}

Vector3 Roeier::blad(int k) const {
	return riemen[k] * Vector3(-BINNEN - BLAD, 0.0, 0.0);
}

void Roeier::volg(double dt, bool aan, const Slag& slag) {
	// eerst de riemen stil en uit het water, dan pas weer binnenhalen
	const bool stil = op > 0.99 && std::fabs(x - 0.5) < 0.05;
	if (aan) t = std::min(DUUR, t + dt);
	else if (t < DUUR || stil) t = std::max(0.0, t - dt);
	const bool haalt = aan && slag.haalt && klaar();
	x += ((haalt ? slag.x : 0.5) - x) * std::min(1.0, dt * (haalt ? 22.0 : 4.0));
	op = zeil::move_toward(op, haalt && slag.diep ? 0.0 : 1.0, dt / 0.20);
	plat = zeil::move_toward(plat, haalt && (slag.diep || slag.x < 0.25) ? 0.0 : 1.0, dt / 0.25);      // op de terugweg plat, dan vangt het geen wind
	const double hoek = zeil::lerpf(-HOEK, HOEK, x), uitgelegd = deel(t, LEGT);
	for (int k = 0; k < 2; k++) {
		const double hart = slag.water[k] - DIEP + (DIEP + HOOG) * glad(op);
		const double wil = std::asin(zeil::clampf((DOL.y - hart) / BLAD, 0.09, 0.46));
		schuin[k] += (zeil::lerpf(RUST_SCHUIN, wil, uitgelegd) - schuin[k]) * std::min(1.0, dt * 14.0);
		// van de banken naar de dol: het blad zwaait met een boog over het boord naar buiten
		const double f = glad(uitgelegd), draai = zeil::lerpf(0.0, GD_PI * 0.5 - hoek, f), neer = schuin[k] * f - 0.30 * std::sin(GD_PI * f);
		const Vector3 as(-std::cos(draai) * std::cos(neer), -std::sin(neer), zij(k) * std::sin(draai) * std::cos(neer));
		const Vector3 lang = as * -1.0, opzij = lang.cross(Vector3(0.0, 1.0, 0.0)).normalized(), omhoog = opzij.cross(lang);
		const double kantel = GD_PI * 0.5 * (1.0 - glad(plat)) * f;
		const Vector3 breed = opzij * std::cos(kantel) + omhoog * std::sin(kantel);
		const Vector3 van = spiegel(RUST, k) - Vector3(BINNEN, 0.0, 0.0), midden = van.lerp(spiegel(DOL, k), f) + Vector3(0.0, 0.22 * std::sin(GD_PI * f), 0.0);
		riemen[k] = {Basis(lang, breed.cross(lang), breed), midden - as * BINNEN};
		if (t <= 0.0) riemen[k] = rust(k);
		dollen[k] = {Basis(Vector3(0.0, 1.0, 0.0), zij(k) * hoek * glad(uitgelegd)), spiegel(DOL, k)};
	}
}

Vector3 Roeier::greep(int k, int hand) const {
	const bool buiten = (hand == 0) == (k == 1);      // hij kijkt naar achteren: aan stuurboord is zijn linkerhand de buitenste
	const double f = glad(deel(t, LEGT));
	return riemen[k] * Vector3(-zeil::lerpf(buiten ? 1.12 : 0.94, HAND[buiten ? 1 : 0], f), 0.0, 0.0);      // eerst om het midden van de riem, naast hem op de bank
}

std::vector<float> Roeier::roei(int k, Lijf& lijf, const std::vector<float>& zat, const std::vector<float>& zit, const std::vector<float>* const (&dicht)[2]) {
	const double u = deel(t, GA[k]);
	if (u <= 0.0) return zat;
	const Vector3 heup = spiegel(HEUP, k);
	const auto punt = [](const std::array<double, 3>& a) { return Vector3(a[0], a[1], a[2]); };
	// zijn plek op de doft, met zijn gezicht naar achteren
	const Vector3 h = punt(lijf.heup_in(zit));
	const Basis om(Vector3(0.0, 1.0, 0.0), GD_PI);
	const std::vector<float> doft = in_assen_van(zit, {om, heup - om * h});
	Verzet v;
	v.buk = zeil::lerpf(0.22, -0.46, glad(x)) * glad(deel(t, LEGT)) + 0.06;
	const double vast = glad(deel(t, PAKT));
	const Vector3 as = riemen[k].basis * Vector3(-1.0, 0.0, 0.0);
	for (int hand = 0; hand < 2; hand++) {
		const double kant = hand == 0 ? 1.0 : -1.0;      // hij kijkt naar achteren: links is stuurboord
		v.enkel[hand][0] = VOET_X + 0.03 * kant;
		v.enkel[hand][1] = VOET_Y;
		v.enkel[hand][2] = heup.z + kant * VOET_Z;
		Verzet::Hand& g = v.hand[hand];
		const Vector3 p = greep(k, hand);
		g.f = vast;
		g.knik = 1.0;
		g.plek = {p.x, p.y, p.z};
		if (!dicht[hand] || dicht[hand]->empty()) continue;
		const Vector3 duim = as * (as.z * kant < 0.0 ? 1.0 : -1.0), naar(-1.0, -0.25, 0.0), dwars = (naar - duim * naar.dot(duim)).normalized();      // van boven over de steel, duimen naar elkaar
		vuist[hand] = *dicht[hand];
		draai_vuist(lijf, vuist[hand], hand, {dwars.x, dwars.y, dwars.z}, {duim.x, duim.y, duim.z});
		g.zoals = &vuist[hand];
	}
	const std::vector<float> roeit = lijf.verzet(doft, v);
	if (u >= 1.0) return roeit;

	// erheen: wie op de voorste doft zat draait op zijn plek om en tilt zijn benen eroverheen; wie van de middelste komt staat op, draait zich om en gaat zitten
	const Vector3 hier = punt(lijf.heup_in(zat));
	const bool voorste = hier.x > 0.1;
	const double f = glad(u), draai = GD_PI * glad(zeil::clampf((u - 0.1) / 0.8, 0.0, 1.0));
	const double om_kant = k == 1 ? 1.0 : -1.0;      // met zijn benen langs het midden van de boot
	Verzet w;
	Vector3 op_weg = hier.lerp(heup, f) + Vector3(0.0, (voorste ? 0.03 : 0.26) * std::sin(GD_PI * f), 0.0);
	if (!voorste) op_weg.z = zeil::lerpf(hier.z, heup.z, glad(u * 1.6));      // eerst opzij, dan loopt hij niet tegen de ander aan
	w.schuif[0] = op_weg.x - hier.x;
	w.schuif[1] = op_weg.y - hier.y;
	w.schuif[2] = op_weg.z - hier.z;
	w.draai = om_kant * draai;
	w.buk = 0.35 * std::sin(GD_PI * f);
	const Basis mee(Vector3(0.0, 1.0, 0.0), om_kant * draai);
	for (int voet = 0; voet < 2; voet++) {
		const Vector3 van = punt(lijf.enkel_in(zat, voet)), naar(v.enkel[voet][0], v.enkel[voet][1], v.enkel[voet][2]);
		const double stap = glad(zeil::clampf((u - (voet == 0 ? 0.08 : 0.22)) / 0.70, 0.0, 1.0));
		Vector3 p = van.lerp(naar, stap);
		if (voorste) {      // in een boog om hem heen
			const Vector3 los = van - hier, straks = om * (naar - heup);
			p = op_weg + mee * los.lerp(straks, stap);
			p.y = zeil::lerpf(van.y, naar.y, stap) + 0.56 * std::sin(GD_PI * stap);
		} else p.y += 0.10 * std::sin(GD_PI * stap);
		w.enkel[voet][0] = p.x;
		w.enkel[voet][1] = p.y;
		w.enkel[voet][2] = p.z;
	}
	return lijf.tussen(lijf.verzet(zat, w), roeit, glad(zeil::clampf((u - 0.65) / 0.35, 0.0, 1.0)));
}

std::vector<float> Roeier::achterin(Lijf& lijf, const std::vector<float>& zat) const {
	const double f = glad(deel(t, GA[1]));
	if (f <= 0.0) return zat;
	const std::array<double, 3> hier = lijf.heup_in(zat);
	Verzet v;
	for (int i = 0; i < 3; i++) v.schuif[i] = (ACHTERIN[i] - hier[static_cast<size_t>(i)]) * f;
	v.schuif[1] += 0.22 * std::sin(GD_PI * f);
	v.buk = 0.35 * std::sin(GD_PI * f);
	for (int voet = 0; voet < 2; voet++) {
		const std::array<double, 3> van = lijf.enkel_in(zat, voet);
		const double stap = glad(zeil::clampf((f - 0.15 * voet) / 0.85, 0.0, 1.0));
		const Vector3 p = Vector3(van[0], van[1], van[2]).lerp(Vector3(ACHTERIN[0] + 0.38, 0.015, ACHTERIN[2] + (voet == 0 ? -0.08 : 0.12)), stap);
		v.enkel[voet][0] = p.x;
		v.enkel[voet][1] = p.y + 0.10 * std::sin(GD_PI * stap);
		v.enkel[voet][2] = p.z;
	}
	return lijf.verzet(zat, v);
}

}  // namespace vletspel
