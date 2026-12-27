// Beginnen op de startplek, en wat er in de buurt ligt om tegenaan te varen.
#include "loods.h"
#include "vlet_binnen.h"

namespace vletspel {

void VletSpel::Binnen::begin() {
	ponton.stop();
	draai_pontons();
	sleep_los();
	hek.vergeet();
	vast = 0;
	te_voet = false;
	aan_stuur = -1;
	landvasten.clear();
	vlet.trek = Variant::lijst({});
	invoer = Variant::boek({{"rudder", 0.0}, {"player", 0.0}, {"sheet", 0.25}, {"jib_sheet", 0.28}, {"jib_mode", "normal"}, {"board", 1.0}, {"piekeval", 0.45},
			{"main_hoist", 1.0}, {"jib_hoist", 1.0}, {"rif", 0.0}, {"stormfok", false}, {"outhaul", 0.3}, {"jib_lead", 0.35}, {"crew_trim_x", 0.0}, {"crew_hike_z", 0.0},
			{"crew_count", scouts}, {"auto_hike", true}, {"bailing", false}, {"wrik", 0.0}, {"wrikstand", false}, {"free_helm", false}});
	schoot = SchootLoop();
	koers_som = rest = 0.0;
	vast_roer = NAN;
	const Vector3 p = vec(start["plek"]);
	loods->maak_ruimte(p.x, p.z);
	vlet.crew_count = scouts;
	vlet.reset_state(p.x, p.z, deg_to_rad(getal(start["koers"])));
	vlet.pos.y += plas.peil(p.x, p.z, env.sim_time);      // achter de sluis staat het water hoger
	vlet.zet_rif(0.0);
	vlet.u = 1.5;
	for (int i = 0; i < 180; i++) {      // zeilen laten vollopen voordat het beeld opengaat
		zoek_vormen();
		vlet.step(invoer, env, &plas, STAP);
		env.sim_time += STAP;
	}
	Tuig& t = tuigen[schouw ? 1 : 0];
	if (t.maat.fok[0].voet == 0.0) meet_doek(t, vlet);
	maak(vorig);
	nieuw = vorig;
}

/// Geeft de boot alleen wat dichtbij ligt. Opnieuw na een paar meter varen.
void VletSpel::Binnen::zoek_vormen() {
	const double RUIM = 16.0, STUK = 4.0;      // m; de boot is 2,9 m naar voren en naar achteren
	const Vector2 p(vlet.pos.x, vlet.pos.z);
	if (p.distance_squared_to(vormen_bij) < STUK * STUK) return;
	vormen_bij = p;
	vlet.static_obstacles = vormen_rond(p, RUIM);
}

/// Alles waar je tegenaan kunt varen, tot zoveel meter van p.
Variant VletSpel::Binnen::vormen_rond(const Vector2& p, double ruim) const {
	Variant bij = Variant::lijst({});
	for (const Vorm& v : vormen) {
		const Vector2 d = v.b - v.a;
		const double l2 = d.dot(d), t = l2 > 0.0 ? clampf((p - v.a).dot(d) / l2, 0.0, 1.0) : 0.0;
		const double ver = v.r + ruim;
		if (p.distance_squared_to(v.a + d * t) < ver * ver) {
			bij.append(Variant::boek({{"a", v.a}, {"b", v.b}, {"r", v.r}}));
			if (v.boot) bij[bij.size() - 1].bk->emplace("boot", true);
		}
	}
	return bij;
}

}  // namespace vletspel
