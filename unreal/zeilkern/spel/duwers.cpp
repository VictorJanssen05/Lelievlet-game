// Wie de kar over het erf duwt heeft zijn handen echt tegen de boot: achter hem tegen de spiegel, en ernaast tegen het boord, schuin naar de boot toe.
#include "eigen.h"
#include "helling.h"

namespace vletspel {

using namespace helling;

namespace {
constexpr double VLAK = 0.045;                                         // m van zijn handpalm tot het hout
constexpr double UIT_ELKAAR = 0.17;                                    // m, elke hand opzij van zijn midden
constexpr double HOOG = 1.30, LAAG = 1.0, STAP_H = 0.05;               // m boven zijn voeten: daar zoekt hij het boord, van boven naar beneden
constexpr double BEREIK = 1.25;                                        // m naar voren
constexpr double TEGEN = -0.35, SMALLER = 0.04;                        // hoe recht het hout naar hem toe staat; m, zoveel dichter bij elkaar als een hand anders naast de spiegel komt
constexpr double PAKT = 0.45;                                          // s tot zijn handen er zijn
constexpr double DICHTBIJ = 0.35, ARM = 0.95, NAAST = 0.55;            // m: binnen dit vak voor zijn borst kan hij erbij
constexpr double ONDER_RAND = 0.06;                                    // m onder de bovenkant van de romp
}

/// Zoekt eenmalig waar iemand op deze plaats zijn handen tegen de romp zet, in de assen van de boot. Een kijklijn langs de romp kost bijna 0,2 ms: niet elk beeld doen.
void VletSpel::Binnen::Helling::zoek_hout(int plaats, const Stand3& boot_stand) {
	Hout& uit = hout[static_cast<size_t>(plaats)];
	uit = {true, false, {}};
	const Plek f = erf.duwkijk(plaats), p = erf.duwplek(plaats);
	double x = 0.0, z = 0.0;
	t.naar_kaart(p, x, z);
	const Basis om = boot_stand.basis.inverse(), wie = om * draai_y(GD_PI * 0.5 - t.koers(f.a, f.d));
	const Vector3 voeten = om * (Vector3(x, KADE, z) - boot_stand.plek), h = wie.kolom(0).normalized();
	const auto raak = [&](double y, double opzij, Vector3& hier) {
		const Vector3 v = voeten + wie * Vector3(0.0, y, opzij);
		const eigen::Romp::Raak q = b.eigen->romp.raak({v.x, v.y, v.z}, {h.x, h.y, h.z}, BEREIK);
		const Vector3 n(q.normaal.x, q.normaal.y, q.normaal.z);
		hier = Vector3(q.punt.x, q.punt.y, q.punt.z) + n * VLAK;
		return q.er && n.dot(h) < TEGEN;
	};
	for (int kant = 0; kant < 2; kant++) {
		bool kan = false;
		for (double w = UIT_ELKAAR; w > 0.0 && !kan; w -= SMALLER) for (double y = HOOG; y > LAAG && !kan; y -= STAP_H) {
			Vector3 boven;
			const double opzij = kant == 0 ? -w : w;
			kan = raak(y, opzij, boven) && raak(y - ONDER_RAND, opzij, uit.hand[kant]);
		}
		if (!kan) return;
	}
	uit.er = true;
}

/// Zijn handen tegen de boot; na Lijf::volg. Kan hij er niet bij, bijvoorbeeld omdat hij zich nog omdraait, dan laat hij rustig los.
void VletSpel::Binnen::Helling::duw_vast(double dt, Lijf& l, int plaats, const Vector3& voeten, double koers, const Stand3& boot_stand) {
	if (b.schouw || plaats >= static_cast<int>(hout.size())) return;      // de romp van de schouw kennen we hier niet
	const Hout& h = hout[static_cast<size_t>(plaats)];
	if (!h.gezocht) {
		if (!zocht) zoek_hout(plaats, boot_stand);      // een per beeld
		zocht = true;
	}
	if (!h.er) return;
	const Stand3 mens{draai_y(GD_PI * 0.5 - koers), voeten};
	const Basis terug = mens.basis.inverse();
	Tegen& grip = tegen[&l];
	Vector3 hand[2];
	bool kan = true;
	for (int kant = 0; kant < 2; kant++) {
		hand[kant] = terug * (boot_stand * h.hand[kant] - voeten);
		kan = kan && hand[kant].x > DICHTBIJ && hand[kant].x < ARM && absf(hand[kant].z) < NAAST;
	}
	grip.f = clampf(grip.f + (kan ? dt : -dt) / PAKT, 0.0, 1.0);
	for (int kant = 0; kant < 2 && kan; kant++) grip.hand[kant] = {hand[kant].x, hand[kant].y, hand[kant].z};
	if (grip.f > 0.0) l.werk_op(grip.hand[1], &grip.hand[0], grip.f);
}

}  // namespace vletspel
