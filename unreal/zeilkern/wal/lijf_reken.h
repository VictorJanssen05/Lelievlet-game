// Rekenen met botten: een bot is twaalf getallen, drie assen en het nulpunt (wal/lijf.h). Voor lijf_zit.cpp, lijf_verzet.cpp en spel/overstap.cpp.
#pragma once
#include <array>
#include <cmath>
#include <cstring>

namespace vletspel::lijf_reken {

constexpr size_t PER_BOT = 12;
using P3 = std::array<double, 3>;
inline P3 punt(const float* m, const P3& r) {
	P3 p{};
	for (size_t k = 0; k < 3; k++) p[k] = m[k] * r[0] + m[3 + k] * r[1] + m[6 + k] * r[2] + m[9 + k];
	return p;
}
/// Een draai van hoek rad om de as door punt om.
struct Draai {
	double r[3][3];
	P3 om;
	Draai(P3 as, double hoek, const P3& om) : om(om) {
		const double l = std::fmax(1e-9, std::sqrt(as[0] * as[0] + as[1] * as[1] + as[2] * as[2])), c = std::cos(hoek), s = std::sin(hoek);
		for (double& a : as) a /= l;
		const double kruis[3][3] = {{0.0, -as[2], as[1]}, {as[2], 0.0, -as[0]}, {-as[1], as[0], 0.0}};
		for (size_t i = 0; i < 3; i++) for (size_t j = 0; j < 3; j++) r[i][j] = (i == j ? c : 0.0) + s * kruis[i][j] + (1.0 - c) * as[i] * as[j];
	}
	void zet(float* bot) const {
		for (size_t as = 0; as < 4; as++) {
			float* v = bot + as * 3;
			const double x = v[0] - (as == 3 ? om[0] : 0.0), y = v[1] - (as == 3 ? om[1] : 0.0), z = v[2] - (as == 3 ? om[2] : 0.0);
			for (size_t i = 0; i < 3; i++) v[i] = static_cast<float>(r[i][0] * x + r[i][1] * y + r[i][2] * z + (as == 3 ? om[i] : 0.0));
		}
	}
};
/// De draai van een bot gezien vanaf zijn ouder, en weer terug; de maat blijft die van het bot.
inline void los_van(const float* ouder, const float* bot, float* uit) {
	const double maat2 = ouder[0] * ouder[0] + ouder[1] * ouder[1] + ouder[2] * ouder[2];
	for (size_t as = 0; as < 3; as++) for (size_t k = 0; k < 3; k++)
		uit[as * 3 + k] = static_cast<float>((ouder[k * 3] * bot[as * 3] + ouder[k * 3 + 1] * bot[as * 3 + 1] + ouder[k * 3 + 2] * bot[as * 3 + 2]) / std::sqrt(maat2));
}
inline void vast_aan(const float* ouder, const float* los, float* uit) {
	const double maat2 = ouder[0] * ouder[0] + ouder[1] * ouder[1] + ouder[2] * ouder[2];
	for (size_t as = 0; as < 3; as++) for (size_t k = 0; k < 3; k++)
		uit[as * 3 + k] = static_cast<float>((ouder[k] * los[as * 3] + ouder[3 + k] * los[as * 3 + 1] + ouder[6 + k] * los[as * 3 + 2]) / std::sqrt(maat2));
}
/// Op c de draai die van a naar b gaat.
inline void verder(const float* a, const float* b, const float* c, float* uit) {
	const double maat2 = a[0] * a[0] + a[1] * a[1] + a[2] * a[2];
	for (size_t as = 0; as < 3; as++) {
		double p[3] = {};
		for (size_t k = 0; k < 3; k++) for (size_t j = 0; j < 3; j++) p[k] += a[k * 3 + j] * c[as * 3 + j] / maat2;
		for (size_t j = 0; j < 3; j++) uit[as * 3 + j] = static_cast<float>(b[j] * p[0] + b[3 + j] * p[1] + b[6 + j] * p[2]);
	}
}
/// De kortste draai van a naar b, een stuk f ervan, op a.
inline void draai_naar(const float* a, const float* b, double f, float* uit) {
	double r[3][3], maat = std::hypot(a[0], a[1], a[2]);
	for (size_t i = 0; i < 3; i++) for (size_t j = 0; j < 3; j++) {      // b keer de omgekeerde van a
		r[i][j] = 0.0;
		for (size_t k = 0; k < 3; k++) r[i][j] += b[k * 3 + i] * a[k * 3 + j] / (maat * maat);
	}
	double q[4] = {std::sqrt(std::fmax(0.0, 1.0 + r[0][0] + r[1][1] + r[2][2])), std::sqrt(std::fmax(0.0, 1.0 + r[0][0] - r[1][1] - r[2][2])), std::sqrt(std::fmax(0.0, 1.0 - r[0][0] + r[1][1] - r[2][2])), std::sqrt(std::fmax(0.0, 1.0 - r[0][0] - r[1][1] + r[2][2]))};
	if (q[0] > 0.2) for (size_t i = 0; i < 3; i++) q[i + 1] = std::copysign(q[i + 1], r[(i + 2) % 3][(i + 1) % 3] - r[(i + 1) % 3][(i + 2) % 3]);
	else {      // bijna een halve slag: de tekens volgen uit de grootste as
		const size_t g = q[1] > q[2] ? (q[1] > q[3] ? 0 : 2) : q[2] > q[3] ? 1 : 2;
		for (size_t i = 0; i < 3; i++) if (i != g) q[i + 1] = std::copysign(q[i + 1], r[i][g] + r[g][i]);
		if (r[(g + 2) % 3][(g + 1) % 3] < r[(g + 1) % 3][(g + 2) % 3]) for (size_t i = 1; i < 4; i++) q[i] = -q[i];
	}
	const double lang = std::hypot(q[1], q[2], q[3]);
	std::memcpy(uit, a, 9 * sizeof(float));
	if (lang < 1e-6) return;
	const Draai d({q[1], q[2], q[3]}, 2.0 * std::atan2(lang, q[0]) * f, {});
	float bot[PER_BOT] = {};
	std::memcpy(bot, a, 9 * sizeof(float));
	d.zet(bot);
	std::memcpy(uit, bot, 9 * sizeof(float));
}

}  // namespace vletspel::lijf_reken
