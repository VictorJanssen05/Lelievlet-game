// Wie in een boot zit staat nooit helemaal stil: hij ademt, hangt tegen de helling in en kijkt rond, terwijl zijn handen de helmstok en de schoot vasthouden.
#include "lijf.h"

#include <cmath>
#include <cstring>

namespace vletspel {

namespace {
constexpr size_t PER_BOT = 12;
using P3 = std::array<double, 3>;
P3 punt(const float* m, const P3& r) {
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
void los_van(const float* ouder, const float* bot, float* uit) {
	const double maat2 = ouder[0] * ouder[0] + ouder[1] * ouder[1] + ouder[2] * ouder[2];
	for (size_t as = 0; as < 3; as++) for (size_t k = 0; k < 3; k++)
		uit[as * 3 + k] = static_cast<float>((ouder[k * 3] * bot[as * 3] + ouder[k * 3 + 1] * bot[as * 3 + 1] + ouder[k * 3 + 2] * bot[as * 3 + 2]) / std::sqrt(maat2));
}
void vast_aan(const float* ouder, const float* los, float* uit) {
	const double maat2 = ouder[0] * ouder[0] + ouder[1] * ouder[1] + ouder[2] * ouder[2];
	for (size_t as = 0; as < 3; as++) for (size_t k = 0; k < 3; k++)
		uit[as * 3 + k] = static_cast<float>((ouder[k] * los[as * 3] + ouder[3 + k] * los[as * 3 + 1] + ouder[6 + k] * los[as * 3 + 2]) / std::sqrt(maat2));
}
/// De kortste draai van a naar b, een stuk f ervan, op a.
void draai_naar(const float* a, const float* b, double f, float* uit) {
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
}  // namespace

std::vector<float> Lijf::tussen(const std::vector<float>& a, const std::vector<float>& b, double f) const {
	std::vector<float> uit = a;
	if (scharnier.size() * PER_BOT != a.size() || a.size() != b.size()) return b;
	for (size_t bot = 0; bot < scharnier.size(); bot++) {
		float* m = &uit[bot * PER_BOT];
		// ten opzichte van zijn ouder: een pols of elleboog draait nooit een halve slag, dus dan is de kortste draai altijd de goede
		const size_t ouder = static_cast<size_t>(OUDER[bot]) * PER_BOT;
		if (bot == 0) draai_naar(&a[0], &b[0], f, m);
		else {
			float las[PER_BOT], lbs[PER_BOT], mid[PER_BOT];
			los_van(&a[ouder], &a[bot * PER_BOT], las);
			los_van(&b[ouder], &b[bot * PER_BOT], lbs);
			draai_naar(las, lbs, f, mid);
			vast_aan(&uit[ouder], mid, m);
		}
		const P3& s = scharnier[bot];
		P3 plek{};
		if (bot == 0) {
			const P3 van = punt(&a[0], s), naar = punt(&b[0], s);
			for (size_t k = 0; k < 3; k++) plek[k] = van[k] + (naar[k] - van[k]) * f;
		} else plek = punt(&uit[static_cast<size_t>(OUDER[bot]) * PER_BOT], s);
		for (size_t k = 0; k < 3; k++) m[9 + k] = 0.0f;
		const P3 nog = punt(m, s);
		for (size_t k = 0; k < 3; k++) m[9 + k] = static_cast<float>(plek[k] - nog[k]);
	}
	return uit;
}

std::array<double, 3> Lijf::gezicht() const {
	const float* h = &nu[18 * PER_BOT];
	return {h[6] / maat, h[7] / maat, h[8] / maat};      // in rust kijkt hij langs z
}

void Lijf::zit(const std::vector<float>& houding, const Leven& doet) {
	if (houding.size() != nu.size() || scharnier.empty()) return;
	nu = houding;
	recht();
	const auto bot = [&](int nr) { return &nu[static_cast<size_t>(nr) * PER_BOT]; };
	const auto vanaf = [&](const Draai& d, int eerste) { for (int nr = eerste; nr < 27; nr++) d.zet(bot(nr)); };      // de botten boven de heupen staan achter elkaar

	// waar de handen zijn: die laten niet los
	const std::vector<float> was = nu;
	const P3 dwars{0.0, 0.0, 1.0}, langs{1.0, 0.0, 0.0};
	for (const int nr : {7, 8}) {      // de helft vanuit zijn heupen, de rest vanuit zijn rug
		vanaf(Draai(langs, doet.leun * 0.5, punt(bot(OUDER[nr]), scharnier[static_cast<size_t>(nr)])), nr);
		vanaf(Draai(dwars, -doet.buig * 0.5, punt(bot(OUDER[nr]), scharnier[static_cast<size_t>(nr)])), nr);
	}
	const float* b8 = bot(8);
	const P3 opzij{b8[0], b8[1], b8[2]};
	vanaf(Draai(opzij, -doet.adem, punt(bot(7), scharnier[8])), 8);
	for (int kant = 0; kant < 2; kant++) {
		const Arm& q = arm[kant];
		if (!q.er) continue;
		for (size_t k = static_cast<size_t>(q.hand) * PER_BOT; k < static_cast<size_t>(q.hand + 5) * PER_BOT; k++) nu[k] = was[k];
		const P3 pols = punt(bot(q.hand), q.pols), kwam = buig_arm(kant, pols);
		for (int nr = q.hand; nr < q.hand + 5; nr++) for (size_t k = 0; k < 3; k++) bot(nr)[9 + k] += static_cast<float>(kwam[k] - pols[k]);
	}

	// het hoofd: eerst weer rechtop, want ogen blijven op de horizon, en dan kijken; de nek neemt een deel over
	const P3 omhoog{0.0, 1.0, 0.0};
	const P3 nek_nu = punt(bot(8), scharnier[17]);
	const Draai terug(langs, -doet.leun * 0.8, nek_nu), op(dwars, doet.buig * 0.8, nek_nu), half(omhoog, doet.kijk * 0.4, nek_nu);
	for (const int nr : {17, 18}) {
		terug.zet(bot(nr));
		op.zet(bot(nr));
		half.zet(bot(nr));
	}
	const P3 hoofd_nu = punt(bot(17), scharnier[18]);
	Draai(omhoog, doet.kijk * 0.6, hoofd_nu).zet(bot(18));
	const P3 g = gezicht();
	Draai({-g[2], 0.0, g[0]}, doet.op, hoofd_nu).zet(bot(18));
	soort = -1;      // gaat hij daarna lopen, dan zonder overgang
	oud = true;
}

}  // namespace vletspel
