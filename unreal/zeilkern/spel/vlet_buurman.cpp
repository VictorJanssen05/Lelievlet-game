// Jos (buurman.h) in het spel: waar jij bent, je botsingen, en hem erbij zetten om te tekenen. Hij loopt rond op ieders eigen computer, ook bij samen zeilen.
#include "helling.h"
#include "loods.h"

namespace vletspel {

namespace {
constexpr double ZICHT = 160.0, HOORT = 60.0;      // m: verder weg zie je hem niet, en lees je niet wat hij roept
constexpr int GRIJS = 5;                           // eigen::HAAR
}

void VletSpel::Binnen::zet_buurman(double dt, std::vector<AndereLoper>& uit) {
	if (!helling->er || film) return;
	const Vector2 ik = mijn_plek();
	const helling::Terrein& t = helling->t;
	double x = 0.0, z = 0.0;
	t.naar_kaart({45.0, 20.0}, x, z);
	if (ik.distance_to(Vector2(x, z)) > ZICHT) return;
	if (!buurman.lijf) {
		buurman.lijf = std::make_unique<Lijf>(lijf);
		buurman.lijf->word(400u);
	}
	Buurman::Ziet ziet;
	ziet.jij = t.naar_terrein(ik.x, ik.y);
	Vorm romp{ik, ik, 0.0, true};
	if (!te_voet && aan_stuur >= 0) romp = motorboten[static_cast<size_t>(aan_stuur)].vorm();
	else if (!te_voet) {
		const Vector3 f = vlet.get_boat_basis() * Vector3(half_lang - half_breed, 0.0, 0.0);
		romp = {ik + Vector2(f.x, f.z), ik - Vector2(f.x, f.z), half_breed, true};
	}
	ziet.voor = t.naar_terrein(romp.a.x, romp.a.y);
	ziet.achter = t.naar_terrein(romp.b.x, romp.b.y);
	ziet.half = romp.r;
	ziet.te_voet = te_voet;
	ziet.zwemt = te_voet && loper.zwemt;
	ziet.telt = !bezig();
	ziet.klappen = static_cast<int>(aan_stuur >= 0 ? motorboten[static_cast<size_t>(aan_stuur)].boot->botsingen() : vlet.impact_count);
	ziet.boot = aan_stuur;
	buurman.stap(dt, t, ziet);
	const Stand3 stootwil = buurman.beweeg(dt, t, ziet, houdingen.boot[0].maat[0][0]);
	AndereLoper l;
	t.naar_kaart(buurman.p, x, z);
	l.plek = {x, buurman.hoog, z};
	l.koers = t.koers(buurman.kijk_a, buurman.kijk_d);
	l.lijf = buurman.lijf.get();
	if (ik.distance_to(Vector2(x, z)) < HOORT && !buurman.zegt.empty()) l.naam = "Jos: " + buurman.zegt;
	l.zegt = true;
	l.vloot = boot_nr;
	l.kleren = {};
	l.kleren.gekozen = true;
	l.kleren.huid = 1;
	l.kleren.haar = GRIJS;
	l.kleren.jas = 6;      // donkerblauw
	l.kleren.broek = 6;
	l.vast = "stootwil";
	l.hand = houding(stootwil);
	uit.push_back(l);
}

}  // namespace vletspel
