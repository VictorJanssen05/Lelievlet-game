// Het spoor van een zeilboot: woelig water met belletjes achter de spiegel, en schuim dat bij de boeg naar allebei de kanten wegrolt.
// Van een motorboot alleen de boeg, want achter hem ligt het schroefwater al.
// Het ligt op dezelfde kaart als het schroefwater, dus het watermateriaal hoeft er niets van te weten.
#include "vlet_binnen.h"

namespace vletspel {
namespace {

// maat van de straal, halve breedte (m), -, -, -, s tot het schuim grotendeels weg is, en s tot de bellen bovenkomen
const SchroefSoort SPIEGEL = {"", 0.30, 0.42, 0.0, 1.0, 1.0, 2.6, 0.0}, BOEG = {"", 0.17, 0.17, 0.0, 1.0, 1.0, 1.2, 0.0};
const SchroefSoort BOEG_ZWAAR = {"", 0.24, 0.26, 0.0, 1.0, 1.0, 1.8, 0.0};
constexpr double BEGINT = 1.0, VOL = 2.8;                  // m/s: vanaf hier is er iets te zien, en zo hard loopt een vlet ongeveer op zijn snelst
constexpr double WIT_SPIEGEL = 0.50, WIT_BOEG = 0.95, WOELT = 0.45, OPZIJ = 0.40;      // OPZIJ: deel van de vaart waarmee de boeg het water wegduwt

}  // namespace

/// nr 0 is je eigen boot, vanaf ZEILERS zijn het de sloepen. De vaart volgt uit waar hij was, want van een boot van iemand anders weten we niets anders.
void VletSpel::Binnen::volg_kielzog(int nr, const Houding& boot, double half_lang, double half_breed, double dt) {
	Zog& q = zog[nr];
	const int eerste = nr < Schroefwater::ZEILERS ? Schroefwater::MOTOREN + 3 * nr : Schroefwater::SLOEP + 3 * (nr - Schroefwater::ZEILERS);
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
		schroef.volg(eerste + k, s, w, dt);
	};
	lint(0, SPIEGEL, 0.35 - half_lang, 0.0, 0.0, WIT_SPIEGEL * hard, WOELT * hard);
	// aan lij ligt hij dieper en duwt hij meer water weg
	const double helt = clampf(boot.z.y * 2.0, -0.6, 0.6);
	for (const int kant : {-1, 1}) lint(kant < 0 ? 1 : 2, BOEG, half_lang - 0.45, kant * 0.26 * half_breed, kant * OPZIJ * q.vaart, WIT_BOEG * hard * (1.0 - kant * helt), 0.0);
}

/// De boeg van een motorboot. Een zware romp duwt zijn golf vooraan opzij; een lichte komt bij vaart omhoog, en dan
/// spat het water verder naar achteren onder de zijkanten vandaan.
void VletSpel::Binnen::volg_boeg(int nr, double dt) {
	const Motorplek& m = motorboten[nr];
	if (nr >= Schroefwater::MOTOREN) return;
	const boten::Motorboot::Stand w = m.boot->stand(1.0);
	const Vector3 x = w.basis.kolom(0), voor = Vector3(x.x, 0.0, x.z).normalized(), zij(-voor.z, 0.0, voor.x);
	const double vaart = m.boot->snelheid().dot(voor);
	const bool licht = m.boot->romp() != nullptr, los = m.boot->vast || m.weg || (licht && m.boot->vliegt_s() > 0.0);
	const double hard = los ? 0.0 : smoothstep(BEGINT, VOL, vaart), plat = licht ? smoothstep(3.5, 8.0, vaart) : 0.0;
	const SchroefSoort& s = licht ? BOEG : BOEG_ZWAAR;
	// m.voor is het midden van de ronde kop; de punt zit nog een halve breedte verder
	const double langs = lerpf(m.voor + 0.5 * m.breed, 0.2 * m.voor, plat), dwars = m.breed * lerpf(0.35, 0.85, plat);
	const double opzij = std::fmin(OPZIJ * vaart, 3.5), helt = clampf(w.basis.kolom(2).y * 2.0, -0.6, 0.6);
	for (const int kant : {-1, 1}) {
		const Vector3 p = w.plek + voor * langs + zij * (kant * dwars);
		Straal q;
		q.x = p.x;
		q.z = p.z;
		q.vx = zij.x * kant * opzij;
		q.vz = zij.z * kant * opzij;
		q.wit = WIT_BOEG * hard * (1.0 - kant * helt);
		schroef.volg(Schroefwater::BOEGEN + 2 * nr + (kant > 0), s, q, dt);
	}
}

}  // namespace vletspel
