// Wie in een boot zit staat nooit helemaal stil: hij ademt, hangt tegen de helling in en kijkt rond, terwijl zijn handen de helmstok en de schoot vasthouden.
#include "lijf.h"

#include <algorithm>
#include <cmath>
#include <cstring>

#include "../bron/gd.h"

namespace vletspel {

namespace {
constexpr size_t PER_BOT = 12;
constexpr double OP_SCHOOT = 0.17;      // m van zijn palm tot het midden van zijn dij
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
/// Op c de draai die van a naar b gaat.
void verder(const float* a, const float* b, const float* c, float* uit) {
	const double maat2 = a[0] * a[0] + a[1] * a[1] + a[2] * a[2];
	for (size_t as = 0; as < 3; as++) {
		double p[3] = {};
		for (size_t k = 0; k < 3; k++) for (size_t j = 0; j < 3; j++) p[k] += a[k * 3 + j] * c[as * 3 + j] / maat2;
		for (size_t j = 0; j < 3; j++) uit[as * 3 + j] = static_cast<float>(b[j] * p[0] + b[3 + j] * p[1] + b[6 + j] * p[2]);
	}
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

/// Van de ene beweging naar de andere: wat hij bij het begin nog anders stond (van tegenover begin) verdwijnt langzaam, terwijl de nieuwe beweging al loopt.
/// Mengen met tussen kan hier niet: een arm die rondgaat springt dan halverwege naar de andere kant.
void Lijf::vloei(double f) {
	const Botten doel = nu;
	for (size_t b = 0; b < scharnier.size(); b++) {
		const size_t m = b * PER_BOT, ouder = static_cast<size_t>(OUDER[b]) * PER_BOT;
		float *uit = &nu[m], van_[9], begin_[9], doel_[9], nog[9];
		if (b == 0) {
			verder(&begin[0], &van[0], &doel[0], nog);
			draai_naar(&doel[0], nog, 1.0 - f, uit);
		} else {
			float mee[9];
			los_van(&van[ouder], &van[m], van_);
			los_van(&begin[ouder], &begin[m], begin_);
			los_van(&doel[ouder], &doel[m], doel_);
			verder(begin_, van_, doel_, nog);
			draai_naar(doel_, nog, 1.0 - f, mee);
			vast_aan(&nu[ouder], mee, uit);
		}
		const P3& s = scharnier[b];
		P3 plek = punt(b == 0 ? &doel[0] : &nu[ouder], s);
		if (b == 0) {
			const P3 a = punt(&van[0], s), c = punt(&begin[0], s);
			for (size_t k = 0; k < 3; k++) plek[k] += (a[k] - c[k]) * (1.0 - f);
		}
		for (size_t k = 9; k < 12; k++) uit[k] = 0.0f;
		const P3 daar = punt(uit, s);
		for (size_t k = 0; k < 3; k++) uit[9 + k] = static_cast<float>(plek[k] - daar[k]);
	}
}

/// Wat hij uit zichzelf doet, bovenop de houding in nu. buiten: hoeveel van het bewegen van zijn romp en hoofd hij meeneemt.
/// los: hoe ver elke hand met een gebaar bezig is, 0 (die rust of houdt vast) tot 1.
void Lijf::uit_zichzelf(double dt, double buiten, const bool (&vrij)[2], double (&los)[2]) {
	Botten doet, rust;
	const Botten houding = nu;
	const std::vector<float> v = vingers();
	gebaren->botten(gewoonte.volg(dt, *gebaren, Gewoonte::VAREN), v, doet);
	gebaren->botten(gewoonte.gewoon(*gebaren), v, rust);
	const auto van = [](const Botten& b, int nr) {
		std::array<float, 9> uit{};
		los_van(&b[static_cast<size_t>(OUDER[nr]) * PER_BOT], &b[static_cast<size_t>(nr) * PER_BOT], uit.data());
		return uit;
	};
	const auto hoek = [](const std::array<float, 9>& a, const std::array<float, 9>& b) {
		double in = 0.0, aa = 0.0;
		for (size_t k = 0; k < 9; k++) {
			in += a[k] * b[k];
			aa += a[k] * a[k];
		}
		return std::acos(std::clamp((in * 3.0 / aa - 1.0) * 0.5, -1.0, 1.0));
	};
	for (int kant = 0; kant < 2; kant++) if (vrij[kant]) {
		const int h = arm[kant].hand;
		const double weg = std::fmax(hoek(van(rust, h - 2), van(doet, h - 2)), hoek(van(rust, h - 1), van(doet, h - 1)));
		bezig[kant] += (zeil::smoothstep(0.25, 0.9, weg) - bezig[kant]) * (1.0 - std::exp(-dt * 5.0));
		los[kant] = bezig[kant];
	}
	for (int nr = 7; nr < botten; nr++) {
		const std::array<float, 9> in_houding = van(houding, nr), nu_doet = van(doet, nr), in_rust = van(rust, nr);
		const int kant = nr >= 19 ? 1 : 0;
		const bool bij_arm = nr != 7 && nr != 8 && nr != 17 && nr != 18;
		std::array<float, 9> mee = in_houding;
		if (bij_arm) draai_naar(in_houding.data(), nu_doet.data(), los[kant], mee.data());
		else {      // wat hij meer doet dan in rust, op zijn houding in de boot
			std::array<float, 9> meer{};
			verder(in_rust.data(), nu_doet.data(), in_houding.data(), meer.data());
			draai_naar(in_houding.data(), meer.data(), buiten, mee.data());
		}
		float* m = &nu[static_cast<size_t>(nr) * PER_BOT];
		const float* ouder = &nu[static_cast<size_t>(OUDER[nr]) * PER_BOT];
		vast_aan(ouder, mee.data(), m);
		const P3 s = scharnier[static_cast<size_t>(nr)], plek = punt(ouder, s);
		for (size_t k = 9; k < 12; k++) m[k] = 0.0f;
		const P3 nog = punt(m, s);
		for (size_t k = 0; k < 3; k++) m[9 + k] = static_cast<float>(plek[k] - nog[k]);
	}
}

/// Kan hij niet meer bij wat hij vasthoudt, dan beweegt zijn romp net zo veel minder als nodig is: van nu terug naar de houding, waarin hij er wel bij kan.
void Lijf::blijf_erbij(const std::vector<float>& houding, const bool (&houdt)[2]) {
	const Botten vol = nu;
	const auto past = [&] {
		for (int kant = 0; kant < 2; kant++) {
			const Arm& q = arm[kant];
			if (!q.er || !houdt[kant]) continue;
			const auto m = [&](int nr) { return &nu[static_cast<size_t>(nr) * PER_BOT]; };
			const auto lang = [](const P3& a, const P3& b) { return std::hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]); };
			const double arm_lang = lang(punt(m(q.hand - 2), q.schouder), punt(m(q.hand - 2), q.elleboog)) + lang(punt(m(q.hand - 1), q.elleboog), punt(m(q.hand - 1), q.pols));
			if (lang(punt(m(q.hand - 2), q.schouder), punt(&houding[static_cast<size_t>(q.hand) * PER_BOT], q.pols)) > arm_lang * 0.985) return false;
		}
		return true;
	};
	if (past()) return;
	double wel = 0.0, niet = 1.0;
	for (int keer = 0; keer < 8; keer++) {
		const double f = 0.5 * (wel + niet);
		nu = tussen(houding, vol, f);
		(past() ? wel : niet) = f;
	}
	nu = tussen(houding, vol, wel);
}

std::array<double, 3> Lijf::gezicht() const {
	const float* h = &nu[18 * PER_BOT];
	return {h[6] / maat, h[7] / maat, h[8] / maat};      // in rust kijkt hij langs z
}

void Lijf::zit(const std::vector<float>& houding, const Leven& doet) {
	if (houding.size() != nu.size() || scharnier.empty()) return;
	nu = houding;
	recht();
	std::vector<float> was = nu;      // waar de handen zijn: die laten niet los
	bool vrij[2];
	for (int kant = 0; kant < 2; kant++) {      // een hand op zijn been is vrij, en ligt daar bij ieder net ergens anders
		const Arm& q = arm[kant];
		const P3 heup = punt(&nu[0], scharnier[kant == 0 ? 1u : 4u]), knie = punt(&nu[(kant == 0 ? 1u : 4u) * PER_BOT], scharnier[kant == 0 ? 2u : 5u]), palm_nu = punt(&nu[static_cast<size_t>(q.hand) * PER_BOT], q.palm);
		double lang = 0.0, langs = 0.0, naast = 0.0;
		for (size_t k = 0; k < 3; k++) lang += (knie[k] - heup[k]) * (knie[k] - heup[k]);
		for (size_t k = 0; k < 3; k++) langs += (palm_nu[k] - heup[k]) * (knie[k] - heup[k]) / lang;
		for (size_t k = 0; k < 3; k++) naast += std::pow(palm_nu[k] - heup[k] - (knie[k] - heup[k]) * std::clamp(langs, 0.0, 1.0), 2.0);
		vrij[kant] = q.er && !doet.houdt[kant] && naast < OP_SCHOOT * OP_SCHOOT;
		if (vrij[kant]) for (int nr = q.hand; nr < q.hand + 5; nr++) for (size_t k = 0; k < 3; k++) was[static_cast<size_t>(nr) * PER_BOT + 9 + k] += static_cast<float>((knie[k] - heup[k]) / std::sqrt(lang) * doet.hand[kant]);
		zet_voet(kant, doet.voet[kant]);
	}
	double los[2] = {0.0, 0.0};
	if (leeft()) uit_zichzelf(doet.dt, doet.los, vrij, los);
	const auto bot = [&](int nr) { return &nu[static_cast<size_t>(nr) * PER_BOT]; };
	const auto vanaf = [&](const Draai& d, int eerste) { for (int nr = eerste; nr < 27; nr++) d.zet(bot(nr)); };      // de botten boven de heupen staan achter elkaar

	const P3 dwars{0.0, 0.0, 1.0}, langs{1.0, 0.0, 0.0};
	for (const int nr : {7, 8}) {      // de helft vanuit zijn heupen, de rest vanuit zijn rug
		vanaf(Draai(langs, doet.leun * 0.5, punt(bot(OUDER[nr]), scharnier[static_cast<size_t>(nr)])), nr);
		vanaf(Draai(dwars, -doet.buig * 0.5, punt(bot(OUDER[nr]), scharnier[static_cast<size_t>(nr)])), nr);
	}
	const float* b8 = bot(8);
	const P3 opzij{b8[0], b8[1], b8[2]};
	vanaf(Draai(opzij, -doet.adem, punt(bot(7), scharnier[8])), 8);
	if (doet.houdt[0] || doet.houdt[1]) blijf_erbij(was, doet.houdt);
	for (int kant = 0; kant < 2; kant++) {
		const Arm& q = arm[kant];
		if (!q.er) continue;
		// een hand die iets vasthoudt of ergens op rust blijft waar hij was; is hij met een gebaar bezig, dan gaat hij zijn eigen gang
		const float* oud_hand = &was[static_cast<size_t>(q.hand) * PER_BOT];
		const P3 daar = punt(oud_hand, q.pols), hier = punt(bot(q.hand), q.pols);
		P3 pols{};
		for (size_t k = 0; k < 3; k++) pols[k] = daar[k] + (hier[k] - daar[k]) * los[kant];
		float gebaar[PER_BOT], houvast[PER_BOT];
		los_van(bot(q.hand - 1), bot(q.hand), gebaar);
		buig_arm(kant, pols);
		// de hand draait om zijn pols van de ene stand naar de andere: ten opzichte van zijn onderarm is dat nooit een halve slag
		los_van(bot(q.hand - 1), oud_hand, houvast);
		for (int nr = q.hand; nr < q.hand + 5; nr++) {
			float mee[PER_BOT];
			if (nr == q.hand) draai_naar(houvast, gebaar, zeil::smoothstep(0.0, 0.5, los[kant]), mee);
			else los_van(oud_hand, &was[static_cast<size_t>(nr) * PER_BOT], mee);
			vast_aan(bot(nr == q.hand ? q.hand - 1 : q.hand), mee, bot(nr));
			for (size_t k = 9; k < 12; k++) bot(nr)[k] = 0.0f;
			const P3 naar = punt(bot(OUDER[nr]), scharnier[static_cast<size_t>(nr)]), nog = punt(bot(nr), scharnier[static_cast<size_t>(nr)]);
			for (size_t k = 0; k < 3; k++) bot(nr)[9 + k] = static_cast<float>(naar[k] - nog[k]);
		}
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
