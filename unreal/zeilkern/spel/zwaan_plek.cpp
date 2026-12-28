// Waar de vogels op het water beginnen: in groepjes langs de oever van de plas, en onder de kant langs de vaarroute.
#include "zwanen.h"

#include <cmath>

namespace vletspel {

using namespace zeil;

static Vector2 richting(double k) { return Vector2(std::cos(k), std::sin(k)); }

/// Waar het land is, met stap m ernaast gemeten.
Vector2 Zwanen::Water::helling(const Vector2& p, double stap) const {
	return Vector2(oever(p.x + stap, p.y) - oever(p.x - stap, p.y), oever(p.x, p.y + stap) - oever(p.x, p.y - stap));
}

/// Water langs een oever, met open water ernaast en zonder steigers. Een reiger staat vlak bij de kant.
bool Zwanen::plek_vrij(const Water& water, int soort, const Vector2& p) {
	const bool staat = soort == WaterVogel::REIGER;
	const double d = water.oever(p.x, p.y);
	if (staat ? d > -0.8 || d < -1.4 : d > -8.0 || d < -30.0) return false;
	// de oever wijkt: volg het water tot het echt open is, dan is het geen sloot
	Vector2 q = p;
	for (int s = 0; s < 16 && water.oever(q.x, q.y) > -45.0; s++) {
		const Vector2 af = water.helling(q, 3.0);
		if (af.length() < 1e-6) break;
		q = q - af.normalized() * 6.0;
	}
	if (water.oever(q.x, q.y) > -45.0) return false;
	std::vector<Vector2> palen;
	water.palen(p, staat ? 8.0 : 25.0, palen);
	if (!palen.empty()) return false;
	for (const Zwaan& z : zwanen) if (z.thuis.distance_to(p) < (z.soort == soort ? 70.0 : 25.0)) return false;
	return true;
}

/// Een hele groep bij elkaar op p.
void Zwanen::groep(int soort, const Water& water, const Vector2& p, double hoek) {
	const WaterVogel& s = WaterVogel::van(soort);
	const bool staat = soort == WaterVogel::REIGER;
	const int eerste = static_cast<int>(zwanen.size());
	for (int i = 0; i < s.groep; i++) {
		Zwaan z;
		z.soort = soort == WaterVogel::EEND && zwanen.size() % 2 == 1 ? static_cast<int>(WaterVogel::EEND_VROUW) : soort;      // mannetjes en vrouwtjes om en om
		z.plek = p + richting(hoek + (i % 2 == 0 ? 0.0 : 1.0)) * (s.samen * i * 0.8);
		z.thuis = p;
		z.partner = i == 0 ? -1 : i < 3 ? eerste : eerste + i - 2;      // in een V: om en om links en rechts
		z.achter = i % 2 == 1 ? 2.6 : -2.6;
		z.koers = z.wil_koers = hoek + 1.0;
		if (staat) {      // met zijn snavel naar het water
			const Vector2 af = water.helling(p, 2.0);
			z.koers = std::atan2(-af.y, -af.x) + tussen(-0.9, 0.9);
		}
		z.slag = tussen(0.0, GD_TAU);
		z.kant = kans() < 0.5 ? -1 : 1;
		kies(z);
		z.houding = z.onderweg = z.stand(z.doet);
		zwanen.push_back(z);
	}
}

/// Zoekt een plek voor een groep en zet hem neer.
bool Zwanen::zet(const Water& water, int soort, const Vector2& bij, double van, double tot) {
	const bool staat = soort == WaterVogel::REIGER;
	for (int k = 0; k < (staat ? 6000 : 400); k++) {      // zo'n smalle strook raak je niet vaak
		const double hoek = tussen(0.0, GD_TAU), ver = std::sqrt(tussen(van * van, tot * tot));
		const Vector2 p = bij + richting(hoek) * ver;
		if (!plek_vrij(water, soort, p)) continue;
		groep(soort, water, p, hoek);
		return true;
	}
	return false;
}

/// Op de vaarroute is het water smal: daar zoeken ze van het midden naar opzij een plek onder de kant, om en om links en rechts.
void Zwanen::langs_vaarweg(const Water& water) {
	int nr = 0;
	for (const Vector2& midden : water.vaarweg) {
		const Vector2 af = water.helling(midden, 6.0);
		const double hoek = (af.length() > 1e-6 ? std::atan2(af.y, af.x) : 0.0) + (nr % 2 == 0 ? 0.0 : GD_PI);
		for (double ver = 0.0; ver < 60.0; ver += 1.0) {
			const Vector2 p = midden + richting(hoek) * ver;
			const double d = -water.oever(p.x, p.y);
			if (d < DIEP_GENOEG) break;
			if (d > DIEP_GENOEG + 2.0) continue;
			std::vector<Vector2> palen;
			water.palen(p, 4.0, palen);
			if (!palen.empty()) continue;
			groep(nr % 4 == 2 ? WaterVogel::ZWAAN : WaterVogel::EEND, water, p, hoek);
			break;
		}
		nr++;
	}
}

void Zwanen::begin(const Water& water, const Vector2& start, double half, uint32_t zaad) {
	leeg();
	dobbel = zaad;
	tijd = 1e-6;
	for (int soort = 0; soort < WaterVogel::SOORTEN; soort++) {
		if (WaterVogel::van(soort).groepen == 0) continue;
		zet(water, soort, start, 40.0, 130.0 + 25.0 * soort);
		for (int i = 1; i < WaterVogel::van(soort).groepen; i++) zet(water, soort, Vector2(), 0.0, half);
	}
	langs_vaarweg(water);
	uit.resize(zwanen.size());
	for (size_t i = 0; i < uit.size(); i++) uit[i].soort = zwanen[i].soort;
}

}  // namespace vletspel
