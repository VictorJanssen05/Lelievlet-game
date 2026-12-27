// Waar je op de Thor kunt staan en wat je tegenhoudt. In Godot open je de deur met E; hier gaat hij vanzelf open.
#include "scheepsdek.h"

#include <cmath>
#include <limits>

namespace vletspel {

using namespace zeil;

namespace {
constexpr double NIETS = std::numeric_limits<double>::quiet_NaN();
constexpr double RAND = 0.03;                                // m, zo ver mag je in het vakje van een wand staan
constexpr double LIJF = 0.17;                                // m, halve breedte van je lijf
constexpr double WIEL_R = 0.9, DEUR_R = 1.3, DEUR_S = 1.8;   // m bij het stuurwiel en de deur, en hoe snel die opengaat (per s)
}

bool Scheepsdek::lees(const Variant& d) {
	if (!d.has("h") || !d.has("stuurplek")) return false;
	x0 = getal(d["x0"]);
	z0 = getal(d["z0"]);
	cel = getal(d["cel"]);
	nx = static_cast<int>(geheel(d["nx"]));
	nz = static_cast<int>(geheel(d["nz"]));
	wand = getal(d["wand_x"]);
	kajuit_voor = getal(d["kajuit_voor"]);
	deur_van = getal(d["deur_z"][0]);
	deur_tot = getal(d["deur_z"][1]);
	stuurplek = Vector3(getal(d["stuurplek"][0]), getal(d["stuurplek"][1]), getal(d["stuurplek"][2]));
	cellen.clear();
	for (const Variant& v : d["h"]) {
		std::vector<double> c;
		for (const Variant& h : v) c.push_back(getal(h) * 0.01);
		cellen.push_back(c);
	}
	return cellen.size() == static_cast<size_t>(nx) * static_cast<size_t>(nz);
}

void Scheepsdek::verder(double dt) { deur[0] = move_toward(deur[0], bij_deur() ? 1.0 : 0.0, dt * DEUR_S); }

const std::vector<double>& Scheepsdek::vakje(double x, double z) const {
	static const std::vector<double> leeg;
	const int ix = static_cast<int>(std::round((x - x0) / cel)), iz = static_cast<int>(std::round((z - z0) / cel));
	return ix < 0 || iz < 0 || ix >= nx || iz >= nz ? leeg : cellen[static_cast<size_t>(ix * nz + iz)];
}

/// Hoogte in het schip waar je staat als je voeten op voet zijn; NAN is een muur of overboord.
double Scheepsdek::dek(double x, double z, double voet, double stap) const {
	for (const double h : vakje(x, z)) if (h <= voet + stap) return h;
	return NIETS;
}

/// Voor iemand die er al staat: door het deinen kan zijn plek net in het vakje van een wand vallen.
double Scheepsdek::sta(double x, double z, double voet, double stap) const {
	double h = dek(x, z, voet, stap);
	if (!std::isnan(h) || vakje(x, z).empty()) return h;
	const double om[4][2] = {{0.0, RAND}, {0.0, -RAND}, {RAND, 0.0}, {-RAND, 0.0}};
	for (const auto& d : om) {
		h = dek(x + d[0], z + d[1], voet, stap);
		if (!std::isnan(h)) return h;
	}
	return NIETS;
}

bool Scheepsdek::in_kajuit(double x, double z, double h) const { return x > wand && x < kajuit_voor && absf(z) < 1.3 && h < 0.62; }
bool Scheepsdek::bij_wiel() const { return binnen() && std::hypot(lok.x - stuurplek.x, lok.z - stuurplek.z) < WIEL_R; }
bool Scheepsdek::bij_deur() const { return aan_boord && lok.y < 0.7 && std::hypot(lok.x - wand, lok.z - (deur_van + deur_tot) * 0.5) < DEUR_R; }

/// Houdt je binnen de wanden; naar binnen en naar buiten kan alleen door de deur.
bool Scheepsdek::mag(const Vector3& van, const Vector3& naar, bool zwemt) const {
	const double h = dek(naar.x, naar.z, van.y, zwemt ? TREDE_ZWEM : TREDE);
	if (std::isnan(h) && !vakje(naar.x, naar.z).empty()) return false;      // te hoog om op te stappen
	const bool in0 = in_kajuit(van.x, van.z, van.y), in1 = in_kajuit(naar.x, naar.z, std::isnan(h) ? van.y : h);
	const bool door = deur[0] > 0.6 && naar.z > deur_van + LIJF && naar.z < deur_tot - LIJF;
	if (in0 != in1) return door && absf(naar.x - van.x) < 0.5 && absf(van.x - wand) < 0.5;
	const double tot = absf(naar.x - wand);
	if (tot < LIJF && van.y < 0.9 && tot < absf(van.x - wand) && absf(naar.z) < 1.25) return door;      // niet met je lijf door de achterwand
	return true;
}

}  // namespace vletspel
