// Iemand die zit komt van zijn plek: heupen, voeten en handen gaan ergens anders heen, en zijn benen en armen buigen mee. Wanneer en waarheen staat in spel/overstap.cpp.
#include "lijf.h"

#include <algorithm>
#include <cmath>
#include <utility>

#include "lijf_reken.h"

namespace vletspel {

using namespace lijf_reken;

namespace {
constexpr double HOOFD_V = 7.0;       // rad/s: sneller draait niemand zijn hoofd
constexpr double NEK = 1.25;            // rad: verder kijkt niemand opzij
constexpr double OP_SCHOOT = 0.17;      // m van zijn palm tot het midden van zijn dij
const float* bot_van(const std::vector<float>& h, int nr) { return &h[static_cast<size_t>(nr) * PER_BOT]; }
/// Een richting in de assen van een bot: x naar links, y omhoog, z naar voren.
P3 in_assen(const float* m, const P3& r) {
	P3 p{};
	for (size_t k = 0; k < 3; k++) p[k] = m[k] * r[0] + m[3 + k] * r[1] + m[6 + k] * r[2];
	return p;
}

/// Zijn elleboog draait om de lijn van schouder naar pols naar waar hij heen wil, en nooit in een keer naar de andere kant.
void draai_mee(double (&was)[3], P3& wil, const P3& pols, const P3& schouder, double mee) {
	P3 as{};
	double lang = 1e-9;
	for (size_t k = 0; k < 3; k++) as[k] = pols[k] - schouder[k];
	for (const double x : as) lang += x * x;
	for (double& x : as) x /= std::sqrt(lang);
	const auto dwars = [&](const P3& r) {
		const double in = r[0] * as[0] + r[1] * as[1] + r[2] * as[2];
		P3 d{r[0] - as[0] * in, r[1] - as[1] * in, r[2] - as[2] * in};
		const double l = std::sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]) + 1e-9;
		for (double& x : d) x /= l;
		return d;
	};
	wil = dwars(wil);
	if (was[0] != 0.0 || was[1] != 0.0 || was[2] != 0.0) {
		const P3 w = dwars({was[0], was[1], was[2]});
		const P3 naast{as[1] * w[2] - as[2] * w[1], as[2] * w[0] - as[0] * w[2], as[0] * w[1] - as[1] * w[0]};
		const double hoek = std::atan2(wil[0] * naast[0] + wil[1] * naast[1] + wil[2] * naast[2], wil[0] * w[0] + wil[1] * w[1] + wil[2] * w[2]);
		const double stuk = std::clamp(hoek * mee, -0.14, 0.14);
		for (size_t k = 0; k < 3; k++) wil[k] = w[k] * std::cos(stuk) + naast[k] * std::sin(stuk);
	}
	std::copy(wil.begin(), wil.end(), was);
}
}

std::array<double, 3> Lijf::palm_in(const std::vector<float>& houding, int kant) const { return punt(bot_van(houding, arm[kant].hand), arm[kant].palm); }
std::array<double, 3> Lijf::enkel_in(const std::vector<float>& houding, int kant) const { return punt(bot_van(houding, kant == 0 ? 3 : 6), scharnier[kant == 0 ? 3 : 6]); }
std::array<double, 3> Lijf::heup_in(const std::vector<float>& houding) const {
	const P3 l = punt(&houding[0], scharnier[1]), r = punt(&houding[0], scharnier[4]);
	return {(l[0] + r[0]) * 0.5, (l[1] + r[1]) * 0.5, (l[2] + r[2]) * 0.5};
}

std::array<double, 3> Lijf::hoofd_in(const std::vector<float>& houding) const {
	const P3& s = scharnier[18];
	return punt(bot_van(houding, 18), {s[0], s[1] + 0.08, s[2] + 0.03});
}
double Lijf::achterover(const std::vector<float>& houding) const {
	const P3 heup = heup_in(houding), kop = hoofd_in(houding);
	const double lang = std::fmax(1e-6, std::hypot(houding[6], houding[8]));
	return std::atan2(-((kop[0] - heup[0]) * houding[6] + (kop[2] - heup[2]) * houding[8]) / lang, kop[1] - heup[1]);
}

std::vector<float> Lijf::verzet(const std::vector<float>& houding, const Verzet& v) {
	if (houding.size() != nu.size() || scharnier.empty()) return houding;
	const Botten hiervoor = nu;
	nu = houding;
	recht();
	const auto bot = [&](int nr) { return &nu[static_cast<size_t>(nr) * PER_BOT]; };

	// een hand die op zijn been ligt gaat met dat been mee: hoe ver langs de dij, en hoe ver ernaast
	const auto dij = [&](int kant) {
		const int b = kant == 0 ? 1 : 4;
		return std::pair<P3, P3>{punt(bot(0), scharnier[static_cast<size_t>(b)]), punt(bot(b), scharnier[static_cast<size_t>(b + 1)])};
	};
	double langs[2] = {}, op_been_nu[2] = {};
	P3 naast[2]{};
	for (int kant = 0; kant < 2; kant++) {
		const auto [heup, knie] = dij(kant);
		const P3 p = palm_in(nu, kant);
		double lang = 0.0;
		for (size_t k = 0; k < 3; k++) {
			lang += (knie[k] - heup[k]) * (knie[k] - heup[k]);
			langs[kant] += (p[k] - heup[k]) * (knie[k] - heup[k]);
		}
		langs[kant] = std::clamp(langs[kant] / lang, 0.0, 1.0);
		for (size_t k = 0; k < 3; k++) naast[kant][k] = p[k] - heup[k] - (knie[k] - heup[k]) * langs[kant];
		const double ver = std::hypot(naast[kant][0], naast[kant][1], naast[kant][2]);
		op_been_nu[kant] = 1.0 - std::clamp((ver - OP_SCHOOT) / 0.05, 0.0, 1.0);
	}

	const P3 omhoog{0.0, 1.0, 0.0}, midden = heup_in(nu);
	const Draai om(omhoog, v.draai, midden);
	for (int nr = 0; nr < botten; nr++) {
		om.zet(bot(nr));
		for (size_t k = 0; k < 3; k++) bot(nr)[9 + k] += static_cast<float>(v.schuif[k]);
	}
	const float* b0 = bot(0);
	const P3 voorover{b0[8], 0.0, -b0[6]};      // de as waar hij om buigt: links van waar hij heen zit
	if (v.buk != 0.0) for (const auto& [nr, deel] : {std::pair<int, double>{7, 0.5}, {8, 0.35}, {17, 0.15}}) {
		const Draai d(voorover, v.buk * deel, punt(bot(OUDER[nr]), scharnier[static_cast<size_t>(nr)]));
		for (int q = nr; q < botten; q++) if (nr != 17 || q <= 18) d.zet(bot(q));
	}

	if (v.kop != 0.0) for (const int nr : {17, 18}) {
		const Draai d(omhoog, v.kop * 0.5, punt(bot(OUDER[nr]), scharnier[static_cast<size_t>(nr)]));
		for (int q = nr; q <= 18; q++) d.zet(bot(q));
	}

	for (int kant = 0; kant < 2; kant++) {
		const int b = kant == 0 ? 1 : 4;
		const P3 knie = in_assen(bot(0), {kant == 0 ? 0.12 : -0.12, 0.6, 1.0});
		const P3 was = punt(bot(b + 2), scharnier[static_cast<size_t>(b + 2)]);
		const P3 kwam = buig(b, scharnier[static_cast<size_t>(b)], scharnier[static_cast<size_t>(b + 1)], scharnier[static_cast<size_t>(b + 2)], {v.enkel[kant][0], v.enkel[kant][1], v.enkel[kant][2]}, 0.0, &knie);
		for (size_t k = 0; k < 3; k++) bot(b + 2)[9 + k] += static_cast<float>(kwam[k] - was[k]);
	}

	// kan een hand er niet bij, dan leunt hij erheen
	for (int keer = 0; keer < 3; keer++) for (int kant = 0; kant < 2; kant++) {
		const Arm& q = arm[kant];
		const Verzet::Hand& h = v.hand[kant];
		if (!q.er || h.f <= 0.0) continue;
		const P3 s = punt(bot(q.hand - 2), q.schouder), e = punt(bot(q.hand - 2), q.elleboog), w = punt(bot(q.hand - 1), q.pols), onder = punt(bot(OUDER[7]), scharnier[7]);
		const auto lang = [](const P3& a, const P3& b) { return std::hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]); };
		P3 pols_daar = h.plek;      // waar zijn pols moet komen, met de hand zoals die dat vastheeft
		const bool hele = h.zoals && !h.vingers;
		if (hele) {
			const P3 zp = punt(bot_van(*h.zoals, q.hand), q.palm), zw = punt(bot_van(*h.zoals, q.hand), q.pols);
			for (size_t k = 0; k < 3; k++) pols_daar[k] += zw[k] - zp[k];
		}
		const double tekort = hele ? lang(pols_daar, s) - 0.975 * (lang(s, e) + lang(e, w)) : lang(h.plek, s) - (lang(s, e) + lang(e, w) + 0.06), hoog = std::fmax(0.2, lang(s, onder));
		if (tekort <= 0.0) continue;
		const P3 romp{s[0] - onder[0], s[1] - onder[1], s[2] - onder[2]}, heen{pols_daar[0] - s[0], pols_daar[1] - s[1], pols_daar[2] - s[2]};
		const P3 as{romp[1] * heen[2] - romp[2] * heen[1], romp[2] * heen[0] - romp[0] * heen[2], romp[0] * heen[1] - romp[1] * heen[0]};
		const Draai d(as, std::fmin(tekort / hoog, 0.35) * h.f * (1.0 - 0.8 * std::clamp(v.buk, 0.0, 1.0)), onder);
		for (int nr = 7; nr < botten; nr++) d.zet(bot(nr));
	}

	for (int kant = 0; kant < 2; kant++) {
		const Arm& q = arm[kant];
		if (!q.er) continue;
		const Verzet::Hand& h = v.hand[kant];
		const auto [heup, knie] = dij(kant);
		P3 doel = palm_in(nu, kant), mee = naast[kant];
		const double c = std::cos(v.draai), s = std::sin(v.draai);
		mee = {c * mee[0] + s * mee[2], mee[1], -s * mee[0] + c * mee[2]};
		for (size_t k = 0; k < 3; k++) {
			const double been = heup[k] + (knie[k] - heup[k]) * langs[kant] + mee[k];
			doel[k] += (been - doel[k]) * op_been_nu[kant];
			doel[k] += (h.plek[k] - doel[k]) * h.f;
		}
		// eerst de stand van de hand, dan de arm eronder, en de vingers zoals ze dat vasthouden
		float vinger[4][PER_BOT];
		for (int i = 0; i < 4; i++) {
			const int nr = q.hand + 1 + i, ouder = OUDER[nr];
			los_van(bot(ouder), bot(nr), vinger[i]);
			if (h.f <= 0.0 || !h.zoals) continue;
			float zo[PER_BOT], meng_[PER_BOT];
			los_van(bot_van(*h.zoals, ouder), bot_van(*h.zoals, nr), zo);
			draai_naar(vinger[i], zo, h.f, meng_);
			std::memcpy(vinger[i], meng_, 9 * sizeof(float));
		}
		if (h.f > 0.0 && h.zoals && !h.vingers) {
			float stand[PER_BOT];
			draai_naar(bot(q.hand), bot_van(*h.zoals, q.hand), h.f, stand);
			std::memcpy(bot(q.hand), stand, 9 * sizeof(float));
		}
		const auto hang_aan = [&](int nr, const P3& r, const P3& waar) {
			for (size_t k = 9; k < 12; k++) bot(nr)[k] = 0.0f;
			const P3 nog = punt(bot(nr), r);
			for (size_t k = 0; k < 3; k++) bot(nr)[9 + k] = static_cast<float>(waar[k] - nog[k]);
		};
		hang_aan(q.hand, q.palm, doel);
		const double grip = h.zoals ? h.f : h.f > 0.0 ? 1.0 : 0.0, zij = kant == 0 ? 1.0 : -1.0;
		P3 elleboog = in_assen(bot(0), {zij * (0.7 - 0.35 * grip), -0.8 - 0.2 * grip, -0.5 + 0.6 * grip});
		const P3 schouder = punt(bot(q.hand - 2), q.schouder), daar = punt(bot(q.hand - 2), q.elleboog);
		const double maten = std::hypot(elleboog[0], elleboog[1], elleboog[2]), bov = std::hypot(daar[0] - schouder[0], daar[1] - schouder[1], daar[2] - schouder[2]);
		for (size_t k = 0; k < 3; k++) elleboog[k] = (daar[k] - schouder[k]) / bov * (1.0 - h.knik) + elleboog[k] / maten * h.knik;
		if (h.was) draai_mee(*h.was, elleboog, punt(bot(q.hand), q.pols), schouder, h.mee);
		const P3 pols = buig(q.hand - 2, q.schouder, q.elleboog, q.pols, punt(bot(q.hand), q.pols), 0.0, &elleboog);
		hang_aan(q.hand, q.pols, pols);
		for (int i = 0; i < 4; i++) {
			const int nr = q.hand + 1 + i, ouder = OUDER[nr];
			vast_aan(bot(ouder), vinger[i], bot(nr));
			hang_aan(nr, scharnier[static_cast<size_t>(nr)], punt(bot(ouder), scharnier[static_cast<size_t>(nr)]));
		}
	}
	Botten uit = std::move(nu);
	nu = hiervoor;
	return uit;
}

void Lijf::kijk(double links, double op) {
	if (scharnier.empty() || (links == 0.0 && op == 0.0)) return;
	onthoud();
	const P3 g = gezicht();
	if (const double vooruit = std::clamp((std::hypot(g[0], g[2]) - 0.5) * 4.0, 0.0, 1.0); vooruit > 0.0) {      // in zijn eigen beweging keek hij misschien al opzij: dat telt minder als hij ergens naar kijkt, en verder dan zijn nek gaat het niet
		const double zelf = std::atan2(-g[2], g[0]);
		const double wordt = std::clamp(zelf * (1.0 - 0.7 * std::fmin(1.0, std::fabs(links) / 0.4)) + links, -NEK, NEK) - zelf;
		links += (wordt - links) * vooruit;      // naar de grond kijken gaat vloeiend over in opzij kijken
		const double kan = HOOFD_V * (tijd - keek_om), rustig = kan > 0.0 && kan < 0.5 ? keek + std::clamp(zelf + links - keek, -kan, kan) : zelf + links;      // ook als hij van beweging wisselt, gaat zijn hoofd niet met een ruk
		links = rustig - zelf;
		keek = rustig;
		keek_om = tijd;
	}
	const auto bot = [&](int nr) { return &nu[static_cast<size_t>(nr) * PER_BOT]; };
	for (const int nr : {17, 18}) {
		const P3 om = punt(bot(OUDER[nr]), scharnier[static_cast<size_t>(nr)]);
		const Draai omhoog({0.0, 0.0, 1.0}, op * 0.5, om), opzij({0.0, 1.0, 0.0}, links * 0.5, om);
		for (int q = nr; q <= 18; q++) {
			omhoog.zet(bot(q));
			opzij.zet(bot(q));
		}
	}
	oud = true;
}

void Lijf::hurk(double f, const std::array<double, 3>& links, const std::array<double, 3>& rechts) {
	if (scharnier.empty() || f <= 0.0) return;
	onthoud();
	Verzet v;
	for (int kant = 0; kant < 2; kant++) {
		const P3 e = enkel_in(nu, kant);
		std::copy(e.begin(), e.end(), v.enkel[kant]);
		v.hand[kant] = {f, kant == 0 ? links : rechts};
	}
	v.schuif[0] = -0.16 * f;      // zijn zitvlak naar achteren, zodat hij niet voorover valt
	v.schuif[1] = -0.54 * f;
	v.buk = 0.95 * f;
	nu = verzet(nu, v);
	oud = true;
}

void Lijf::houd(double f, const std::array<double, 3> (&handen)[2], const std::vector<float>* const (&greep)[2]) {
	if (scharnier.empty() || f <= 0.0) return;
	Verzet v;
	for (int kant = 0; kant < 2; kant++) {
		const P3 e = enkel_in(nu, kant);
		std::copy(e.begin(), e.end(), v.enkel[kant]);
		v.hand[kant].f = f;
		v.hand[kant].plek = handen[kant];
		v.hand[kant].knik = f;
		v.hand[kant].zoals = greep[kant];
		v.hand[kant].vingers = true;
	}
	nu = verzet(nu, v);
	oud = true;
}

double Lijf::werk_op(const std::array<double, 3>& rechts, const std::array<double, 3>* links, double f) {
	if (scharnier.empty() || !arm[1].er) return 0.0;
	Verzet v;
	for (int kant = 0; kant < 2; kant++) {
		const P3 e = enkel_in(nu, kant);
		std::copy(e.begin(), e.end(), v.enkel[kant]);
	}
	const double hoe = f >= 0.0 ? std::fmin(1.0, f) : over;
	v.hand[1].f = hoe * hoe * (3.0 - 2.0 * hoe);
	v.hand[1].plek = rechts;
	if (links && arm[0].er) v.hand[0] = {v.hand[1].f, *links};
	nu = verzet(nu, v);
	oud = true;
	return v.hand[1].f;
}

}  // namespace vletspel
