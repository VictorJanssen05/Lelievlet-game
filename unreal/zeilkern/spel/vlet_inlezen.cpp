// Het spel opbouwen, en alle bestanden van een vaargebied inlezen.
#include "eigen.h"
#include "gebied.h"
#include "golfburen.h"
#include "frituur.h"
#include "helling.h"
#include "klus.h"
#include "botser.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "voordek.h"
#include "langszij.h"
#include "ole.h"
#include "meevaren.h"
#include "palen.h"
#include "slepen.h"
#include "sloepen.h"
#include "sluisgast.h"
#include "vrij.h"
#include "zeilbeeld.h"

namespace vletspel {

VletSpel::Binnen::Binnen() : samen(new Samen(*this)), eigen(new Eigen(*this)), helling(new Helling(*this)), klus(new Klus(*this)), ligplaatsen(new Ligplaatsen(*this)), loods(new Loods(*this)), vrij(new Vrij(*this)), sloepen(new Sloepen(*this)), gast(new SluisGast(*this)), golfburen(new Golfburen(*this)), botser(new Botser(*this)), mee(new Meevaren(*this)), slepen(new Slepen(*this)), langszij(new Langszij(*this)), voordek(new Voordek(*this)), ole(new Ole(*this)), frituur(new Frituur(*this)) {}
VletSpel::Binnen::~Binnen() { samen.reset(); }

VletSpel::VletSpel(bool zoals_godot) : b(new Binnen) { b->zoals_godot = zoals_godot; }
VletSpel::~VletSpel() = default;

std::string VletSpel::laad(const std::function<std::string(const char*)>& lees_pad, int gebied) {
	const Gebied& hier = GEBIEDEN[gebied];
	const std::function<std::string(const char*)> lees = [&](const char* naam) { return lees_pad(gebied_pad(hier, naam).c_str()); };
	b->vloot = hier.vloot;
	b->samen->gebied = gebied;
	b->boot_nr = b->gekozen = hier.vloot->eerste;
	bool goed = false;
	const auto json = [&](const char* naam) {
		const Variant v = Variant::lees_json(lees(naam), &goed);
		goed = goed && v.soort == Variant::BOEK;
		return v;
	};
	static const char* const BESTAND[2][3] = {{"lelievlet.json", "vlet_physics.json", "vlet.json"}, {"lelieschouw.json", "schouw_physics.json", "schouw.json"}};
	for (int i = 0; i < 2; i++) {
		Tuig& t = b->tuigen[i];
		if (!t.model.lees(lees(BESTAND[i][0]))) return BESTAND[i][0];
		t.maten = json(BESTAND[i][1]);
		if (!goed) return BESTAND[i][1];
		const Variant delen = json(BESTAND[i][2]);
		if (!goed) return BESTAND[i][2];
		t.lees(delen);
		if (!b->zoals_godot) t.verfijn(DOEK_NU, DOEK_NV);
	}
	Tuig& sch = b->tuigen[1];
	sch.half_lang = 2.98;
	sch.half_breed = 1.10;
	sch.boeg = Vector3(2.80, 0.66, 0.0);
	sch.hek_oog = Vector3(-2.90, 0.62, 0.0);
	static_cast<Tuig&>(*b) = b->tuigen[0];
	const Variant scene = json("scene.json");
	if (!goed || !scene.has("start")) return "scene.json";
	if (!b->plas.lees(lees("plas.json"))) return "plas.json";
	if (!*hier.map && !b->plas.lees_route(json("route.json"), lees("route.bin"))) return "route.json";
	const Variant kop = json("kielzog.json");
	if (!goed) return "kielzog.json";
	const std::string golf = lees("kielzog.bin");
	const auto lees_hek = [&](Hekgolf& h, const char* boot) {
		const Variant& hv = kop["boten"][kop["boten"].has(boot) ? boot : "thor"];      // van de Aphrodite is geen golf berekend; de Thor is bijna even lang en zwaar
		return h.lees(golf, static_cast<int>(geheel(kop["nx"])), static_cast<int>(geheel(kop["ny"])), getal(kop["x0"]), getal(kop["dx"]), getal(kop["stap"]),
				static_cast<int>(geheel(hv["laag"])), static_cast<int>(geheel(hv["lagen"])), getal(hv["v0"]));
	};
	if (!lees_hek(b->hek, "vlet")) return "kielzog.bin";
	b->start = scene["start"];
	b->tel_bomen(scene);
	if (scene.has("obstakels")) {
		for (const Variant& v : scene["obstakels"]) b->vormen.push_back({Vector2(getal(v[0]), getal(v[1])), Vector2(getal(v[2]), getal(v[3])), getal(v[4]), v.size() > 5 && getal(v[5]) > 0.5});
	}
	for (const Variant& v : scene["haven_vletten"]) b->deining.erbij(getal(v[1]), getal(v[3]), deg_to_rad(getal(v[4])));
	if (scene.has("haven_schepen")) for (const Variant& v : scene["haven_schepen"]) b->schepen.push_back({v[0].tekst(), houding({draai_y(deg_to_rad(getal(v[4]))), Vector3(getal(v[1]), getal(v[2]), getal(v[3]))})});
	b->vlaggen.begin(gebied);
	b->liggers.resize(b->deining.liggers().size());
	const Variant motor = json("motorboot_beeld.json"), motormaten = json("motorboten.json");
	if (!b->lees_motorboten(motor, motormaten)) return "motorboot_beeld.json";
	if (motormaten.has("aphrodite")) {
		const Variant& a = motormaten["aphrodite"];
		for (MotorBeeld& m : b->motor_beeld) if (m.sleutel == "aphrodite") {
			m.zeilen = std::make_shared<Zeilbeeld>();
			if (!m.zeilen->lees(json("aphrodite_zeilen.json"))) return "aphrodite_zeilen.json";
		}
		if (gebied == 0) b->vlaggen.erbij({Vlaggen::APHRODITE, 0, "nederland", punt(vec(a["vlag"][0])), punt(vec(a["vlag"][1])), a["vlag_lang"]});
	}
	if (gebied == 0) for (const Paalplek& p : PALEN) b->palen.erbij(p.x, p.z, p.r, p.top);
	for (const Binnen::Vorm& v : b->vormen) if (!v.boot) b->palen.erbij(v.a, v.b, v.r);
	for (Binnen::Motorplek& m : b->motorboten) {
		m.sleep.palen = &b->palen;
		if (boten::Wachtschip* w = m.wacht()) w->trossen.palen = &b->palen;
	}
	for (Binnen::Motorplek& m : b->motorboten) if (!lees_hek(m.hek, m.sleutel.c_str())) return "kielzog.bin";
	if (!b->kaart.lees(lees("loopkaart.bin"))) return "loopkaart.bin";
	if (!b->groei.lees(lees("groeikaart.bin"), b->kaart)) return "groeikaart.bin";
	if (!b->groei.lees_gras(lees("graskaart.bin"))) return "graskaart.bin";
	if (gebied == 0 && !b->groei.lees_strook(lees("grasstrook.bin"))) return "grasstrook.bin";
	if (hier.pontons && !b->laad_pontons(lees("ponton.json"))) return "ponton.json";
	const std::string te_voet = b->lijf.lees(lees("te_voet.json"), lees("te_voet.bin"));
	if (!te_voet.empty()) return te_voet;
	const std::string gebaren = b->lijf.lees_gebaren(lees("gebaren.json"), lees("gebaren.bin"));
	if (!gebaren.empty()) return gebaren;
	b->lijf.word(1);      // jij
	const std::string zittend = b->houdingen.lees(lees("aan_boord.json"), lees("aan_boord.bin"));
	if (!zittend.empty()) return zittend;
	zet_jeugd_houding(b->houdingen, b->lijf);
	b->houdingen.motor["aphrodite"] = aan_helmstok(b->lijf, b->houdingen.motor["thor"]);
	b->env.wind_from = b->env.wind_base_from = deg_to_rad(getal(b->start["wind"]));
	b->zet_wind();
	b->vlet.load_config(b->maten);
	b->vlet.init_geometry(b->model);
	b->helling->begin(motor);
	if (!b->frituur->begin(b->helling->er ? lees("bami_hoogte.bin") : "")) return "bami_hoogte.bin";
	b->eigen->begin(lees("vlet_huid.json"));
	b->klus->begin(lees("vlet_huid.json"));
	b->loods->begin();
	b->minikaart.begin(b->plas, gebied == 0 ? "minikaart_plas" : "minikaart_harderhaven", gebied == 0 ? 760.0 : 1180.0);
	b->begin();
	b->loods->zet_boot();
	b->meng_beeld(1.0, 0.0);
	b->meng_motorboten(1.0, 0.0);
	b->lees_meters();
	b->koppel_les();
	const auto filter = std::make_shared<net::NaamFilter>();
	const std::string lijst = filter->laad(lees);
	if (!lijst.empty()) return lijst;
	b->samen->filter = filter;
	const std::string mis = b->les.lijn.laad(lees);
	return mis.empty() ? b->baan.laad(lees) : mis;
}

}  // namespace vletspel
