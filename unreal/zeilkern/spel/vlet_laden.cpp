// Inlezen van vlet.json, beginnen op de startplek, en wat er in de buurt ligt om tegenaan te varen.
#include "vlet_binnen.h"

namespace vletspel {

void VletSpel::Binnen::lees_vlet(const Variant& d) {
	nu = static_cast<int>(geheel(d["nu"]));
	nv = static_cast<int>(geheel(d["nv"]));
	giek = vec(d["giek"]);
	roer = vec(d["roer"]);
	roer_as = vec(d["roer_as"]);
	zwaard = vec(d["zwaard"]);
	vaan = vec(d["vaan"]);
	gaffel_y = d["gaffel_y"];
	gaffel_hoek = d["gaffel_hoek"];
	const auto stel = [](const std::string& s) { return s == "boom" ? 1 : s == "gaff" ? 2 : 0; };
	for (const Variant& l : d["lijnen"]) lijnen.push_back({stel(l["fa"].tekst()), stel(l["fb"].tekst()), vec(l["a"]), vec(l["b"]), l["r"]});
	for (int k = 0; k < 2; k++) {
		const Variant& h = d["handen"][k == 0 ? "bb" : "sb"];
		for (int i = 0; i < 2 && i < h.size(); i++) {
			heeft_hand[k][i] = h[i].size() == 3;
			if (heeft_hand[k][i]) hand[k][i] = vec(h[i]);
		}
	}
	const Variant& sm = d["stuurman"];
	man.per_meter = getal(sm["per_meter"]);
	for (const Variant& q : sm["delen"]) man.delen.push_back({q["materiaal"].tekst(), static_cast<int>(geheel(q["punten"])), static_cast<int>(geheel(q["hoeken"]))});
	for (const Variant& q : sm["kanten"]) {
		man.kanten.emplace_back();
		for (const Variant& r : q["roer"]) man.kanten.back().roer.push_back(getal(r));
		for (const Variant& r : q["hand"]) man.kanten.back().hand.push_back(static_cast<int>(geheel(r)));
	}
	for (int z = 0; z < 2; z++) {
		const Variant& q = d[z == 0 ? "main" : "jib"];
		for (const Variant& w : q["uv_front"]) vorm[z].uv_bb.push_back(static_cast<float>(getal(w)));
		for (const Variant& w : q["uv_back"]) vorm[z].uv_sb.push_back(static_cast<float>(getal(w)));
		for (int j = 0; j < nv; j++) {
			for (int i = 0; i < nu; i++) {
				const int a = j * (nu + 1) + i, o = a + nu + 1;
				for (const int k : {a, o, a + 1, a + 1, o, o + 1}) vorm[z].driehoeken_bb.push_back(k);
				for (const int k : {a, a + 1, o, a + 1, o + 1, o}) vorm[z].driehoeken_sb.push_back(k);
			}
		}
	}
}

void VletSpel::Binnen::begin() {
	hek.vergeet();
	vast = 0;
	te_voet = false;
	aan_stuur = -1;
	landvasten.clear();
	vlet.trek = Variant::lijst({});
	invoer = Variant::boek({{"rudder", 0.0}, {"player", 0.0}, {"sheet", 0.25}, {"jib_sheet", 0.28}, {"jib_mode", "normal"}, {"board", 1.0}, {"piekeval", 0.45},
			{"main_hoist", 1.0}, {"jib_hoist", 1.0}, {"rif", 0.0}, {"stormfok", false}, {"outhaul", 0.3}, {"jib_lead", 0.35}, {"crew_trim_x", 0.0}, {"crew_hike_z", 0.0},
			{"crew_count", 3}, {"auto_hike", true}, {"bailing", false}, {"wrik", 0.0}, {"wrikstand", false}, {"free_helm", false}});
	schoot = SchootLoop();
	koers_som = rest = 0.0;
	const Vector3 p = vec(start["plek"]);
	vlet.crew_count = 3;
	vlet.reset_state(p.x, p.z, deg_to_rad(getal(start["koers"])));
	vlet.zet_rif(0.0);
	vlet.u = 1.5;
	for (int i = 0; i < 180; i++) {      // zeilen laten vollopen voordat het beeld opengaat
		zoek_vormen();
		vlet.step(invoer, env, &plas, STAP);
		env.sim_time += STAP;
	}
	if (fok_voet == 0.0) meet_fok();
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
		if (p.distance_squared_to(v.a + d * t) < ver * ver) bij.append(Variant::boek({{"a", v.a}, {"b", v.b}, {"r", v.r}}));
	}
	return bij;
}

}  // namespace vletspel
