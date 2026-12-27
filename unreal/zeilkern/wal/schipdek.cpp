// Uitleg staat in schipdek.h.
#include "schipdek.h"

#include <cmath>
#include <limits>

namespace vletspel {

using namespace zeil;

void Schipdek::zet(const Basis& stand, const Vector3& plek) {
	as = stand;
	terug = stand.inverse();
	nul = plek;
}

double Schipdek::vloer(double x, double z, double y, bool zwemt) const {
	if (std::hypot(x - nul.x, z - nul.z) > dichtbij()) return std::numeric_limits<double>::quiet_NaN();
	const Vector3 l = naar_schip(Vector3(x, y, z));
	const double h = sta(l.x, l.z, l.y, zwemt ? TREDE_ZWEM : TREDE);
	return std::isnan(h) ? h : naar_kaart(Vector3(l.x, h, l.z)).y;
}

bool Schipdek::loop(double px, double y, double pz, double& x, double& z, bool zwemt) const {
	if (std::hypot(x - nul.x, z - nul.z) > dichtbij()) return true;
	const Vector3 van = naar_schip(Vector3(px, y, pz));
	const auto kan = [&](double qx, double qz) { return mag(van, naar_schip(Vector3(qx, y, qz)), zwemt); };
	if (kan(x, z)) return true;
	const double dx = x - px, dz = z - pz;
	for (const Vector3& r : {as.kolom(0), as.kolom(2)}) {      // langs de wand, in de richtingen van het schip
		const double l = maxf(1e-6, std::hypot(r.x, r.z)), ax = r.x / l, az = r.z / l, mee = dx * ax + dz * az;
		if (absf(mee) < 1e-5 || !kan(px + ax * mee, pz + az * mee)) continue;
		x = px + ax * mee;
		z = pz + az * mee;
		return false;
	}
	x = px;
	z = pz;
	return false;
}

bool Schipdek::onthoud(double x, double y, double z, bool zwemt) {
	aan_boord = false;
	if (zwemt || std::hypot(x - nul.x, z - nul.z) > dichtbij()) return false;
	const Vector3 l = naar_schip(Vector3(x, y, z));
	const double h = sta(l.x, l.z, l.y, TREDE);
	if (std::isnan(h) || l.y - h >= 1.0 || !hoort_erbij(l)) return false;
	lok = l;
	return aan_boord = true;
}

}  // namespace vletspel
