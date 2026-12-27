// In welke zeilboot je vaart: een vlet of een schouw. Inlezen wat er per soort anders is, wisselen, en de zwaarden
// (scripts/gameplay/boot_wissel.gd en scripts/render/schouw_builder.gd). De berekening is voor allebei dezelfde.
#include "samen.h"

namespace vletspel {

const char* const DEEL_NAAM[DELEN] = {"romp", "giek", "gaffel", "rijglijn", "roer", "zwaard", "loper", "hendel", "vaan", "mensen_bb", "mensen_sb", "mens3_bb", "mens3_sb", "mens4_bb", "mens4_sb", "stoot_buiten", "stoot_binnen", "mast", "stagen"};

/// Leest vlet.json of schouw.json (gereedschap/export/vlet.gd).
void Tuig::lees(const Variant& d) {
	nu = static_cast<int>(geheel(d["nu"]));
	nv = static_cast<int>(geheel(d["nv"]));
	giek = vec(d["giek"]);
	roer = vec(d["roer"]);
	roer_as = vec(d["roer_as"]);
	zwaard = vec(d["zwaard"]);
	if (d["zwaard_bb"].size() == 3) zwaard_bb = vec(d["zwaard_bb"]);
	vaan = vec(d["vaan"]);
	const Variant& r = d["romp"];
	const double dx = getal(r["dx"]), dy = getal(r["dy"]);
	vak = {getal(r["x0"]) - 0.5 * dx, getal(r["y0"]) - 0.5 * dy, getal(r["nx"]) * dx, getal(r["ny"]) * dy, getal(r["breedte"])};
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

/// Stapt over in een andere boot van de club. Een andere soort begint weer op de startplek.
void VletSpel::Binnen::neem_boot(int nr) {
	if (nr == boot_nr) return;
	boot_nr = baan.mijn_boot = nr;
	if ((*vloot)[nr].schouw == schouw) return;
	schouw = !schouw;
	static_cast<Tuig&>(*this) = tuigen[schouw ? 1 : 0];
	vlet.load_config(maten);
	vlet.init_geometry(model);
	begin();
	meng_beeld(1.0, 0.0);
	lees_meters();
}

/// Het midzwaard van de vlet met zijn lopers en hendel (BoatBuilder._zet_zwaard), of de twee zijzwaarden van de schouw.
void VletSpel::Binnen::maak_zwaard(Beeld& uit) const {
	if (schouw) {
		const auto stand = [&](int64_t k) { return draai_z(deg_to_rad(lerpf(4.0, 68.0, vlet.zwaard_standen[k]))); };      // graden onder de horizon: op en neer
		uit.deel[ZWAARD] = houding({stand(0), zwaard});
		uit.deel[ZWAARD_BB] = houding({stand(1), zwaard_bb});
		uit.deel[HENDEL].zichtbaar = false;
		return;
	}
	const double op = vlet.zwaard_standen[0], hoek = deg_to_rad(lerpf(-2.3, 41.0, op) - 27.5);
	const Vector3 gat(-0.874, 0.047, 0.0), pen(-0.048, 0.066, 0.0);
	uit.deel[ZWAARD] = houding({draai_z(hoek), zwaard});
	const Vector3 stang = zwaard + draai_z(hoek) * gat;
	const double over_rand = GD_PI * 0.5 - std::atan2(0.230 - stang.y, stang.x + 0.073);
	const double onder = over_rand * (1.0 - smoothstep(0.0, 0.12, op));
	const Stand3 st_loper{draai_z(onder), stang};
	uit.deel[LOPER] = houding(st_loper);
	uit.deel[HENDEL] = houding(st_loper * Stand3{draai_z(2.40 * (1.0 - smoothstep(0.10, 0.25, op)) - onder), pen - (zwaard + gat)});
}

const boten::Vloot& VletSpel::vloot() const { return *b->vloot; }
int VletSpel::boot_nr() const { return b->boot_nr; }
bool VletSpel::schouw() const { return b->schouw; }

void VletSpel::zet_boot(int nr) {
	if (samen()) return b->samen->klant.wens({net::Wens::BOOT, nr, 0.0, 0.0, 0});
	b->gekozen = nr;
	if (!lessen_open()) b->neem_boot(nr);
}

std::string VletSpel::model(Deel d) const {
	if (!b->schouw) return DEEL_NAAM[d];
	if (d == HENDEL || d == STAGEN || d == STOOT_BUITEN || d == STOOT_BINNEN) return "";
	return std::string("schouw_") + (d == ZWAARD_BB ? "zwaard_bb" : DEEL_NAAM[d]);
}

}  // namespace vletspel
