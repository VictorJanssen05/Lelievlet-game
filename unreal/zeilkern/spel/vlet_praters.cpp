// De praters (praters.h) in het spel: waar jij bent, hoe je vaart, wat er nog meer vaart, en ze neerzetten om te tekenen. Ieder ziet bij samen zeilen zijn eigen praters.
#include "frituur.h"
#include "helling.h"
#include "klus.h"
#include "loods.h"

namespace vletspel {

namespace {
constexpr double ZICHT[] = {120.0, 65.0, 55.0};      // m per Prater::Groep: van verder weg zie je ze niet, of er staat een gebouw voor
constexpr double HOORT[] = {85.0, 24.0, 14.0};       // en hun spraakwolk
constexpr int VLET = 1, MOTOR = 100;                 // helling::Ziet::id (scouts_aan_wal.cpp)
}

void VletSpel::Binnen::zet_praters(double dt, std::vector<AndereLoper>& uit) {
	if (!helling->er || film) return;
	const Vector2 ik = mijn_plek();
	const helling::Terrein& t = helling->t;
	double x = 0.0, z = 0.0;
	t.naar_kaart({12.0, -20.0}, x, z);
	if (ik.distance_to(Vector2(x, z)) > 160.0) return;
	Praters::Ziet q;
	q.jij = t.naar_terrein(ik.x, ik.y);
	q.te_voet = te_voet;
	q.zwemt = te_voet && loper.zwemt;
	if (te_voet) q.hoog = loper.y;
	q.worpen = frituur->geworpen;
	q.telt = !bezig() && !helling->bezig() && !klus->bezig();
	const int mijn = te_voet ? -1 : aan_stuur >= 0 ? MOTOR + aan_stuur : VLET;
	if (!te_voet && aan_stuur >= 0) {
		const Motorplek& m = motorboten[static_cast<size_t>(aan_stuur)];
		const Vorm romp = m.vorm();
		q.mijn = {mijn, q.jij, t.naar_terrein(romp.a.x, romp.a.y), t.naar_terrein(romp.b.x, romp.b.y), m.boot->vaart(), m.wacht() != nullptr};
		q.motor = true;
		q.vast = m.boot->vast;
		q.gas = m.boot->gas();
		q.klappen = static_cast<int>(m.boot->botsingen());
	} else if (!te_voet) {
		const Vector3 f = vlet.get_boat_basis() * Vector3(half_lang, 0.0, 0.0);
		q.mijn = {mijn, q.jij, t.naar_terrein(ik.x + f.x, ik.y + f.z), t.naar_terrein(ik.x - f.x, ik.y - f.z), std::hypot(vlet.u, vlet.v), false};
		q.vast = vast != 0 || helling->droog() || sleper >= 0;
		q.roeit = meters.roeit || meters.wrikt;
		q.bak = meters.fok_bak && meters.fok_op;
		q.grond = meters.aan_de_grond;
		q.vol = vlet.flooded;
		q.helling = meters.helling;
		q.klappen = static_cast<int>(vlet.impact_count);
	}
	for (const helling::Ziet& a : helling->hulp.ziet) {
		if (!a.boot || a.id == mijn) continue;
		const bool motor = a.id >= MOTOR && a.id - MOTOR < static_cast<int>(motorboten.size());
		q.anderen.push_back({a.id, a.p, a.p, a.p, a.vaart, motor && motorboten[static_cast<size_t>(a.id - MOTOR)].wacht() != nullptr});
	}
	praters.stap(dt, q);
	for (size_t i = 0; i < praters.wie.size(); i++) {
		Prater& p = praters.wie[i];
		t.naar_kaart(p.p, x, z);
		if (ik.distance_to(Vector2(x, z)) > ZICHT[p.groep]) continue;
		if (!p.lijf) {
			p.lijf = std::make_unique<Lijf>(lijf);
			p.lijf->word(500u + static_cast<uint32_t>(i));      // ieder beweegt anders
		}
		praters.beweeg(i, dt);
		AndereLoper l;
		l.plek = {x, p.groep == Prater::BALKON ? Praters::BALKON_HOOG : kaart.op(x, z).hoogte, z};
		l.koers = t.koers(std::cos(p.kijk), std::sin(p.kijk));
		l.lijf = p.lijf.get();
		l.naam = p.zegt;
		l.zegt = true;
		l.hoorbaar = HOORT[p.groep];
		l.vloot = boot_nr;
		l.kleren.gekozen = true;
		l.kleren.huid = p.huid;
		l.kleren.haar = p.haar;
		l.kleren.jas = p.jas;
		l.kleren.broek = p.broek;
		uit.push_back(l);
	}
}

}  // namespace vletspel
