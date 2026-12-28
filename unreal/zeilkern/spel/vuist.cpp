// Een vuist om een touw of een riem (vuist.h).
#include "vuist.h"

#include <algorithm>
#include <cmath>

#include "../wal/lijf_reken.h"

namespace vletspel {

void draai_vuist(const Lijf& lijf, std::vector<float>& houding, int k, const std::array<double, 3>& heen, const std::array<double, 3>& duim, double deel) {
	using P3 = std::array<double, 3>;
	const auto een = [](P3 a) { const double l = std::fmax(1e-9, std::hypot(a[0], a[1], a[2])); return P3{a[0] / l, a[1] / l, a[2] / l}; };
	const auto haaks = [&](const P3& a, const P3& op) { const double d = a[0] * op[0] + a[1] * op[1] + a[2] * op[2]; return een({a[0] - op[0] * d, a[1] - op[1] * d, a[2] - op[2] * d}); };
	const auto kruis = [](const P3& a, const P3& b) { return P3{a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]}; };
	const P3 &palm = lijf.handpalm(k), &pols = lijf.pols(k);
	const P3 a = een({palm[0] - pols[0], palm[1] - pols[1], palm[2] - pols[2]}), b = haaks({0.0, 0.0, 1.0}, a), c = kruis(a, b);      // in rust wijst zijn duim naar voren
	const P3 na = een(heen), nb = haaks(duim, na), nc = kruis(na, nb);
	const size_t hand = static_cast<size_t>(lijf.handbot(k)) * lijf_reken::PER_BOT;
	float* m = &houding[hand];
	const double maat = std::hypot(m[0], m[1], m[2]);
	float wil[9], nu_[lijf_reken::PER_BOT] = {}, los[4][lijf_reken::PER_BOT] = {};
	for (size_t as = 0; as < 3; as++) for (size_t i = 0; i < 3; i++) wil[as * 3 + i] = static_cast<float>(maat * (na[i] * a[as] + nb[i] * b[as] + nc[i] * c[as]));
	for (size_t i = 0; i < 4; i++) lijf_reken::los_van(m, m + (i + 1) * lijf_reken::PER_BOT, los[i]);
	lijf_reken::draai_naar(m, wil, deel, nu_);
	std::copy(nu_, nu_ + 9, m);
	for (size_t i = 0; i < 4; i++) lijf_reken::vast_aan(m, los[i], m + (i + 1) * lijf_reken::PER_BOT);
}

}  // namespace vletspel
