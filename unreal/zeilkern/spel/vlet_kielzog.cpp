// Het spoor van een zeilboot: woelig water met belletjes achter de spiegel, en schuim dat bij de boeg naar allebei de kanten wegrolt.
// Het ligt op dezelfde kaart als het schroefwater, dus het watermateriaal hoeft er niets van te weten.
#include "vlet_binnen.h"

namespace vletspel {
namespace {

// maat van de straal, halve breedte (m), -, -, -, s tot het schuim grotendeels weg is, en s tot de bellen bovenkomen
const SchroefSoort SPIEGEL = {"", 0.30, 0.42, 0.0, 1.0, 1.0, 2.6, 0.0}, BOEG = {"", 0.17, 0.17, 0.0, 1.0, 1.0, 1.2, 0.0};
constexpr double BEGINT = 1.0, VOL = 2.8;                  // m/s: vanaf hier is er iets te zien, en zo hard loopt een vlet ongeveer op zijn snelst
constexpr double WIT_SPIEGEL = 0.50, WIT_BOEG = 0.95, WOELT = 0.45, OPZIJ = 0.40;      // OPZIJ: deel van de vaart waarmee de boeg het water wegduwt

}  // namespace

/// nr 0 is je eigen boot. De vaart volgt uit waar hij was, want van een boot van iemand anders weten we niets anders.
void VletSpel::Binnen::volg_kielzog(int nr, const Houding& boot, double half_lang, double half_breed, double dt) {
	Zog& q = zog[nr];
	const Vector3 plek = vec(boot.plek), x = vec(boot.x), voor = Vector3(x.x, 0.0, x.z).normalized(), zij(-voor.z, 0.0, voor.x);
	const Vector3 weg = plek - q.was;
	if (!q.er || weg.length() > 3.0) q.vaart = 0.0;      // net verschenen of verplaatst
	else if (dt > 0.0) q.vaart = lerpf(q.vaart, weg.dot(voor) / dt, 1.0 - std::exp(-dt / 0.4));
	q.was = plek;
	q.er = true;
	const double hard = smoothstep(BEGINT, VOL, q.vaart);
	const auto lint = [&](int k, const SchroefSoort& s, double langs, double dwars, double opzij, double wit, double glad) {
		const Vector3 p = plek + voor * langs + zij * dwars, v = zij * opzij;
		Straal w;
		w.x = p.x;
		w.z = p.z;
		w.vx = v.x;
		w.vz = v.z;
		w.wit = wit;
		w.glad = glad;
		schroef.volg(Schroefwater::MOTOREN + 3 * nr + k, s, w, dt);
	};
	lint(0, SPIEGEL, 0.35 - half_lang, 0.0, 0.0, WIT_SPIEGEL * hard, WOELT * hard);
	// aan lij ligt hij dieper en duwt hij meer water weg
	const double helt = clampf(boot.z.y * 2.0, -0.6, 0.6);
	for (const int kant : {-1, 1}) lint(kant < 0 ? 1 : 2, BOEG, half_lang - 0.45, kant * 0.26 * half_breed, kant * OPZIJ * q.vaart, WIT_BOEG * hard * (1.0 - kant * helt), 0.0);
}

}  // namespace vletspel
