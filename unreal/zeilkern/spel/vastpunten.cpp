// Uitleg staat in vastpunten.h.
#include "palen.h"
#include "samen.h"
#include "voordek.h"

namespace vletspel {

namespace {
constexpr double BUITEN = 0.05;                                // m: de paal staat buiten het boord
constexpr double ONDER_KOP = 0.15, DUN = 0.2, ZELFDE = 0.35;   // m onder de kop ligt de lus; dikker is geen paal; dichter bij elkaar is dezelfde
constexpr double BOVEN_WATER = 1.2;                            // m, bij een paal waarvan we de hoogte niet weten
constexpr double WAL_Y = 0.26, WAL_R = 0.12;                   // m: de bolders op zijn eigen steiger
}  // namespace

void VletSpel::Binnen::Voordek::punten(const Motorplek& m, const Vector3& ik, double reik, std::vector<Vastpunt>& uit) const {
	uit.clear();
	const auto kan = [&](const Vector3& wal, const Vector3& bolder, double straal, bool sluis, bool ijzer) {
		if (std::hypot(wal.x - ik.x, wal.z - ik.z) > reik) return;
		for (const Vastpunt& v : uit) if (std::hypot(v.wal.x - wal.x, v.wal.z - wal.z) < ZELFDE) return;
		const Vector3 l = m.dek->naar_schip(wal);
		if (absf(l.x) < m.voor && absf(l.z) < m.breed + straal + BUITEN && m.hut->top(l.x, l.z) == m.hut->top(l.x, l.z)) return;      // onder het schip
		uit.push_back({wal, bolder, straal, true, sluis, ijzer});
	};
	const auto rij = [&](const auto& lijst, bool ijzer) {
		for (const Paalplek& p : lijst) if (absf(p.x - ik.x) <= reik && absf(p.z - ik.z) <= reik) kan(Vector3(p.x, p.top - ONDER_KOP, p.z), Vector3(), p.r, false, ijzer);
	};
	if (b.samen->gebied == 0) {
		rij(PALEN, false);
		rij(BOLDERS, true);
	}
	for (const Vorm& v : b.vormen) {      // en wat er los van de steigers staat
		if (v.boot || v.r > DUN || v.a.distance_to(v.b) > 0.01) continue;
		kan(Vector3(v.a.x, b.plas.peil(v.a.x, v.a.y, b.env.sim_time) + BOVEN_WATER, v.a.y), Vector3(), v.r, false, false);
	}
	if (m.wacht()) for (const boten::Trossen::Lijn& l : m.wacht()->trossen.lijnen) kan(l.thuis_wal + Vector3(0.0, WAL_Y, 0.0), Vector3(), WAL_R, false, true);
	if (b.plas.op_route(ik.x)) {
		std::vector<Vector3> kolk;
		b.plas.route->sluizen.bolders_bij(Vector2(ik.x, ik.z), reik, kolk);
		for (const Vector3& q : kolk) kan(b.plas.route->sluizen.over_rand(q), q, 0.0, true, true);
	}
}

}  // namespace vletspel
