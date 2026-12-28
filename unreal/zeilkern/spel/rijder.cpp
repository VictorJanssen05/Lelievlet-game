// De handen van wie een motorboot vaart. Hoe ze staan met alles recht komt uit aan_boord.bin; hier gaan ze mee met wat ze vasthouden.
#include "rijder.h"

#include "../wal/lijf_reken.h"

namespace vletspel {

namespace {
constexpr double RUIM = 0.55, TERUG = 0.40;            // rad: zo ver gaat een hand met het wiel mee, en zo ver aan de andere kant pakt hij weer aan
constexpr double UITERST = 0.90;                       // rad: draait het wiel te snel, dan glijdt het door zijn handen
constexpr double OVERPAK = 0.30, NAAR_HENDEL = 0.55, STAP_OPZIJ = 1.4;   // s
constexpr double GAS_NA = 0.9;                         // s dat zijn hand nog aan de hendel blijft
constexpr double LOS_WIEL = 0.06;                      // m van het wiel af bij het overpakken
constexpr double STAAT = 0.62;                         // m tussen heup en enkel: hoger, dan staat hij
constexpr double KNIE = 0.035, VEER = 0.075;           // m: zover zakt hij altijd door zijn knieen, en zover veert hij mee met de golven
const Hendel HENDELS[] = {{"baldur", "hendel", {-0.040, 0.130, 0.004}, {}, 0.0, true}, {"thor", "hendel", {-0.010, 0.165, 0.0}, {}, 0.0, false}, {"avontuur", "handel", {-0.050, 0.385, -0.030}, {0.20, 0.0, 0.46}, 1.0, false}};
Vector3 naar_v(const std::array<double, 3>& p) { return Vector3(p[0], p[1], p[2]); }
Vector3 terug(const Stand3& s, const Vector3& p) { return s.basis.transposed() * (p - s.plek); }
}

const Hendel* hendel_van(const std::string& boot) {
	for (const Hendel& h : HENDELS) if (boot == h.boot) return &h;
	return nullptr;
}

/// Wie met welke hand overpakt: nooit allebei tegelijk los.
void Rijder::pak_over(double dt, const Stuurwerk& w) {
	const double snel = dt > 1e-6 ? (w.hoek - hoek_was) / dt : 0.0;
	stil = std::fabs(snel) > 0.15 ? 0.0 : stil + dt;
	hoek_was = w.hoek;
	const double grens = lerpf(UITERST, 0.25, aan_hendel);      // met een hand laat hij het wiel eerder glijden
	for (int k = 0; k < 2; k++) {
		Hand& h = pak[k];
		if (h.t < 1.0) {
			h.t += dt / OVERPAK;
			if (h.t < 1.0) continue;
			h.t = 1.0;
			h.greep = w.hoek - h.naar;
		}
		const double mee = w.hoek - h.greep;
		const bool ander_vast = pak[1 - k].t >= 1.0 && (k == 1 || aan_hendel <= 0.0);
		const bool ver = std::fabs(mee) > RUIM && mee * snel > 0.0, recht = stil > 0.8 + 0.5 * k && std::fabs(mee) > 0.12;
		if (ander_vast && (ver || recht)) {
			h.t = 0.0;
			h.van = mee;
			h.naar = ver ? -std::copysign(TERUG, mee) : 0.0;
		} else h.greep = w.hoek - clampf(mee, -grens, grens);
	}
}

/// De stand van zijn hand en vingers, met het stuur mee gedraaid.
void Rijder::draai_hand(const Lijf& lijf, const std::vector<float>& basis, int kant, const Basis& om) {
	greep[kant] = basis;
	const size_t hand = static_cast<size_t>(lijf.handbot(kant));
	for (size_t b = hand; b < hand + 5; b++) for (size_t as = 0; as < 3; as++) {
		float* p = &greep[kant][b * lijf_reken::PER_BOT + as * 3];
		const Vector3 v = om * Vector3(p[0], p[1], p[2]);
		p[0] = static_cast<float>(v.x);
		p[1] = static_cast<float>(v.y);
		p[2] = static_cast<float>(v.z);
	}
}

const std::vector<float>& Rijder::volg(double dt, Lijf& lijf, const std::vector<float>& basis, const Stuurwerk& w) {
	const bool meteen = !begonnen || dt > 0.6;
	dt = clampf(dt, 0.0, 0.1);
	const Vector3 palm[2] = {naar_v(lijf.palm_in(basis, 0)), naar_v(lijf.palm_in(basis, 1))};
	if (meteen) {
		begonnen = true;
		ruil[0] = ruil[1] = 0.0;
		if (w.soort == Stuurwerk::WIEL && palm[0].z > palm[1].z) {
			const Vector3 as = w.as.normalized(), l = terug(w.rust, palm[0]), r = terug(w.rust, palm[1]), dl = l - as * l.dot(as), dr = r - as * r.dot(as);
			ruil[0] = std::atan2(as.dot(dl.cross(dr)), dl.dot(dr));
			ruil[1] = -ruil[0];
		}
		for (Hand& h : pak) h = {w.hoek, 1.0, 0.0, 0.0};
		hoek_was = w.hoek;
		gas_was = w.gas;
		gas_t = aan_hendel = stil = 0.0;
		traag = w.hoog;
	}
	Verzet v;
	for (int k = 0; k < 2; k++) {
		const std::array<double, 3> e = lijf.enkel_in(basis, k);
		std::copy(e.begin(), e.end(), v.enkel[k]);
	}
	if (lijf.heup_in(basis)[1] - v.enkel[0][1] > STAAT) {      // zijn knieen vangen de golven op, en hij blijft rechtop als de boot helt
		traag += (w.hoog - traag) * (1.0 - std::exp(-dt * 2.5));
		if (std::fabs(w.hoog - traag) > 0.6) traag = w.hoog;
		const double wil = -clampf(KNIE + 0.5 * (w.hoog - traag), 0.004, KNIE + VEER);
		zak = meteen ? wil : zak + (wil - zak) * (1.0 - std::exp(-dt * 12.0));
		v.schuif[1] = zak;
		v.schuif[2] = clampf(-w.helling * 0.30, -0.07, 0.07);
	}

	// de hendel van de Avontuur zit voor het grote wiel: daar stapt hij voor opzij, om en om met twee kleine stapjes per voet, en draait zijn schouder erheen
	const bool stapt = w.opzij.length() > 0.0;
	const auto stapje = [&](int nr) { return clampf(aan_hendel * 4.0 - nr, 0.0, 1.0); };      // rechts 0 en 2, links 1 en 3
	const double lijf_mee = smoothstep(0.05, 0.95, aan_hendel);
	for (int as = 0; as < 3; as++) {
		const double ver = as == 0 ? w.opzij.x : as == 1 ? 0.0 : w.opzij.z;
		v.schuif[as] += ver * lijf_mee;
		for (int k = 0; k < 2; k++) v.enkel[k][as] += ver * 0.5 * (smoothstep(0.0, 1.0, stapje(1 - k)) + smoothstep(0.0, 1.0, stapje(3 - k)));
	}
	if (stapt) for (int k = 0; k < 2; k++) v.enkel[k][1] += 0.05 * (std::sin(GD_PI * stapje(1 - k)) + std::sin(GD_PI * stapje(3 - k)));
	v.draai = w.draai * lijf_mee;
	v.kop = -0.75 * v.draai;      // hij blijft vooruit kijken

	if (std::fabs(w.gas - gas_was) > 0.02 * dt) gas_t = GAS_NA * (stapt ? 2.0 : 1.0);
	gas_was = w.gas;
	gas_t = maxf(0.0, gas_t - dt);
	const bool wil_hendel = w.hendel && (w.hendel_vast || (gas_t > 0.0 && pak[0].t >= 1.0));
	aan_hendel = meteen ? (w.hendel && w.hendel_vast ? 1.0 : 0.0) : clampf(aan_hendel + (wil_hendel ? dt : -dt) / (stapt ? STAP_OPZIJ : NAAR_HENDEL), 0.0, 1.0);
	if (w.soort == Stuurwerk::WIEL) {
		pak_over(dt, w);
		if (aan_hendel > 0.0 && pak[1].t >= 1.0) pak[1].greep += (w.hoek - pak[1].greep) * (1.0 - std::exp(-dt * 6.0));      // straks pakt hij het wiel weer gewoon vast
	}

	for (int k = 0; k < 2; k++) {
		Verzet::Hand& h = v.hand[k];
		vast[k] = w.soort == Stuurwerk::WIEL || (w.soort == Stuurwerk::STOK && k == 1);
		h.was = &elleboog[k];
		h.mee = meteen ? 1.0 : 1.0 - std::exp(-dt * 10.0);
		if (!vast[k]) continue;
		const Vector3 op = terug(w.rust, palm[k]);      // waar zijn hand is, gezien vanaf het wiel of de motor
		Vector3 doel;
		Basis om = w.nu.basis * w.rust.basis.transposed();
		if (w.soort == Stuurwerk::WIEL) {
			const Hand& q = pak[k];
			const double f = smoothstep(0.0, 1.0, q.t), hoek = q.t < 1.0 ? lerpf(q.van, q.naar, f) : w.hoek - q.greep;
			const Basis rond(w.as.normalized(), hoek + ruil[k] * (k == 0 ? 1.0 - smoothstep(0.0, 1.0, aan_hendel) : 1.0));      // stapt hij opzij, dan schuift zijn linkerhand over het wiel mee
			const Vector3 naar_mij = terug(w.rust, Vector3(op.x < 0.0 ? w.rust.plek.x - 1.0 : w.rust.plek.x, w.rust.plek.y, w.rust.plek.z));
			doel = w.nu * (rond * op + naar_mij.normalized() * (LOS_WIEL * std::sin(GD_PI * q.t) * (q.t < 1.0 ? 1.0 : 0.0)));
			om = w.nu.basis * rond * w.rust.basis.transposed();
			h.knik = 0.6;
		} else doel = w.nu * op;
		if (k == 1 && w.hendel) {
			const double f = smoothstep(0.0, stapt ? 0.8 : 1.0, aan_hendel);      // terug laat hij de hendel pas los als hij al half voor het wiel staat
			doel = doel.lerp(w.knop, f) + Vector3(-0.05 * std::sin(GD_PI * f), 0.05 * std::sin(GD_PI * f), 0.0);
		}
		draai_hand(lijf, basis, k, om);
		h.f = 1.0;
		h.plek = {doel.x, doel.y, doel.z};
		h.zoals = &greep[k];
	}
	stand = lijf.verzet(basis, v);
	return stand;
}

}  // namespace vletspel
