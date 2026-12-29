// Beginnen op de startplek, en wat er in de buurt ligt om tegenaan te varen.
#include <algorithm>

#include "ligplaatsen.h"
#include "meevaren.h"
#include "slepen.h"
#include "vlet_binnen.h"

namespace vletspel {

void VletSpel::Binnen::begin() {
	ponton.stop();
	draai_pontons();
	slepen->vergeet();
	hek.vergeet();
	klemmen.nu.clear();
	vormen_bij = Vector2(1e9, 1e9);      // de vormen opnieuw zoeken
	const bool steiger = ligplaatsen->kan() && start.has("steiger") && ja(start["steiger"]) && ligplaatsen->plek_voor_mij();
	Ligplaatsen::Ligt box;
	if (steiger) box = ligplaatsen->leg_klaar();
	vast = 0;
	te_voet = false;
	mee->los();
	aan_stuur = -1;
	landvasten.clear();
	vlet.trek = Variant::lijst({});
	invoer = Variant::boek({{"rudder", 0.0}, {"player", 0.0}, {"sheet", 0.25}, {"jib_sheet", 0.28}, {"jib_mode", "normal"}, {"board", 1.0}, {"piekeval", 0.45},
			{"main_hoist", 1.0}, {"jib_hoist", 1.0}, {"rif", 0.0}, {"stormfok", false}, {"outhaul", 0.3}, {"jib_lead", 0.35}, {"crew_trim_x", 0.0}, {"crew_hike_z", 0.0},
			{"crew_count", scouts}, {"auto_hike", true}, {"bailing", false}, {"wrik", 0.0}, {"wrikstand", false}, {"roei", 0.0}, {"roeistand", false}, {"free_helm", false}});
	schoot = SchootLoop();
	koers_som = rest = 0.0;
	vast_roer = NAN;
	const Vector3 p = vec(start["plek"]);
	loods->maak_ruimte(p.x, p.z);
	vlet.crew_count = scouts;
	vlet.reset_state(p.x, p.z, deg_to_rad(getal(start["koers"])));
	vlet.pos.y += plas.peil(p.x, p.z, env.sim_time);      // achter de sluis staat het water hoger
	vlet.zet_rif(0.0);
	vlet.u = steiger ? 0.0 : 1.5;
	if (steiger) {
		invoer["main_hoist"] = invoer["jib_hoist"] = vlet.main_hoist = vlet.jib_hoist = 0.0;
		vlet.obstacles = Variant::lijst({});      // die van waar je net was
		vast = 1;
		landvasten = box.lijnen;
	}
	for (int i = 0; i < 180; i++) {      // zeilen laten vollopen voordat het beeld opengaat
		zoek_vormen();
		if (steiger) trek_lijnen();
		vlet.step(invoer, env, &plas, STAP);
		env.sim_time += STAP;
	}
	Tuig& t = tuigen[schouw ? 1 : 0];
	if (t.maat.fok[0].voet == 0.0) meet_doek(t, vlet);
	if (steiger) ligplaatsen->naar_steiger();
	maak(vorig);
	nieuw = vorig;
}

/// Geeft de boot alleen wat dichtbij ligt. Opnieuw na een paar meter varen.
void VletSpel::Binnen::zoek_vormen() {
	const double RUIM = 16.0, STUK = 4.0;      // m; de boot is 2,9 m naar voren en naar achteren
	const Vector2 p(vlet.pos.x, vlet.pos.z);
	if (p.distance_squared_to(vormen_bij) >= STUK * STUK) {
		vormen_bij = p;
		klemmen.hier = vlet.static_obstacles = vormen_rond(p, RUIM);
	}
	klemmen.duw_uit_steiger(vlet);
}

/// Een boot die voorbij het midden van een steiger steekt, wordt door de rekenkern naar de verkeerde kant geduwd en blijft dan hangen.
/// Zolang dat zo is, krijgt de kern een andere vorm: een dikke, waarvan de rand vlak achter het diepste punt van de romp ligt.
/// Zo gaat hij rustig terug naar de kant waar zijn midden is. Raakt hij gewoon een steiger, dan verandert er niets.
void Klemmen::duw_uit_steiger(BoatPhysics& vlet) {
	const double DRUK = 0.08, DIK = 3.0;      // m: zo diep drukt hij in de rand (samen met DOCK_K de kracht), en de straal van die vorm
	const Vector2 midden(vlet.pos.x, vlet.pos.z), f(std::cos(vlet.yaw), -std::sin(vlet.yaw)), sb(-f.y, f.x);
	const double lang = vlet.hull_half_len, breed = vlet.hull_half_beam;
	std::vector<Vector2> romp;
	const auto punt = [&](double x, double y) { romp.push_back(midden + f * x + sb * y); };
	Variant uit;
	bool anders = false;
	std::vector<Klem> nog;
	for (int i = 0; i < static_cast<int>(hier.size()); i++) {
		const Vector2 a(hier[i]["a"]), b(hier[i]["b"]), ab = b - a;
		const double r = getal(hier[i]["r"]), l = ab.length();
		if (l < 1e-3) continue;      // een paal
		const Vector2 langs = ab / l, dwars(-langs.y, langs.x), naar = midden - a;
		if (std::fabs(naar.dot(dwars)) > lang + breed || naar.dot(langs) < -lang - breed || naar.dot(langs) > l + lang + breed) continue;
		if (romp.empty()) {
			for (const Vector2& p : vlet.hull_outline) punt(p.x, p.y);
			if (romp.empty()) for (const double k : {-1.0, 1.0}) { punt(k * (lang + breed), 0.0); punt(k * lang, breed); punt(k * lang, -breed); }      // de schouw
		}
		const auto oud = std::find_if(nu.begin(), nu.end(), [&](const Klem& k) { return k.a == a && k.b == b; });
		const double kant = oud != nu.end() ? oud->kant : naar.dot(dwars) < 0.0 ? -1.0 : 1.0;
		double diep = 1e9;      // van de hartlijn tot het diepste punt van de romp; onder 0 is er voorbij
		for (const Vector2& p : romp) if ((p - a).dot(langs) > 0.0 && (p - a).dot(langs) < l) diep = minf(diep, (p - a).dot(dwars) * kant);
		if (diep > (oud != nu.end() ? r - DRUK : 0.0)) continue;
		nog.push_back({a, b, kant});
		if (!anders) uit = hier.duplicate();
		anders = true;
		const Vector2 weg = dwars * (kant * (diep + DRUK - DIK));
		Variant dik = hier[i].duplicate();
		dik["a"] = a + weg;
		dik["b"] = b + weg;
		dik["r"] = DIK;
		uit[i] = dik;
	}
	if (anders) vlet.static_obstacles = uit;
	else if (!nu.empty()) vlet.static_obstacles = hier;
	nu.swap(nog);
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
