// In welke zeilboot je vaart: een vlet of een schouw. Inlezen wat er per soort anders is, wisselen, en de zwaarden
// (scripts/gameplay/boot_wissel.gd en scripts/render/schouw_builder.gd). De berekening is voor allebei dezelfde.
#include "ligplaatsen.h"
#include "samen.h"

namespace vletspel {

const char* const DEEL_NAAM[DELEN] = {"romp", "giek", "gaffel", "rijglijn", "roer", "zwaard", "loper", "hendel", "vaan", "mast", "stagen", "riem", "puts", "stootwil", "stootwil", "stootwil", "stootwil", "riem", "riem", "dol", "dol"};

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
	// de piekval en de klauwval komen ieder aan een kant langs de mast naar beneden; daar trekt de fokkenmaat aan (overstap_hijs.cpp)
	double zij = -Overstap::VAL;
	for (size_t i = 0, n = lijnen.size(); i < n; i++) {
		if (lijnen[i].van != 0 || lijnen[i].naar != 2) continue;
		lijnen.push_back({0, 0, Vector3(giek.x - Overstap::VAL, lijnen[i].a.y, zij), Vector3(giek.x - Overstap::VAL, giek.y - 0.40, zij), lijnen[i].r});
		zij = -zij;
	}
	for (int z = 0; z < 2; z++) {
		const Variant& q = d[z == 0 ? "main" : "jib"];
		for (const Variant& w : q["uv_front"]) vorm[z].uv_bb.push_back(static_cast<float>(getal(w)));
		for (const Variant& w : q["uv_back"]) vorm[z].uv_sb.push_back(static_cast<float>(getal(w)));
	}
	leg_driehoeken();
}

bool VletSpel::Binnen::neem_tuig(int nr) {
	if (nr != boot_nr) als_club = false;
	boot_nr = baan.mijn_boot = nr;
	if ((*vloot)[nr].schouw == schouw) return false;
	schouw = !schouw;
	static_cast<Tuig&>(*this) = tuigen[schouw ? 1 : 0];
	vlet.load_config(maten);
	vlet.init_geometry(model);
	scouts = std::max(scouts, minst());
	vlet.crew_count = scouts;
	return true;
}

/// Kiest een andere boot van de club. Een andere soort begint weer op de startplek.
void VletSpel::Binnen::neem_boot(int nr) {
	if (nr == boot_nr) return;
	if (loods->tweede.nr != boten::RESERVE) loods->herstel();      // je voer in de reservevlet
	const bool vastgelegd = ligplaatsen->in_box();
	if (!neem_tuig(nr) && !(vastgelegd && !samen->doet_mee())) return;      // lag je in je box, dan sta je nu bij die van de andere boot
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
	if (samen()) return b->samen->kies_boot(nr);
	b->gekozen = nr;
	b->als_club = false;
	if (!lessen_open()) b->neem_boot(nr);
}

std::string VletSpel::model(Deel d) const {
	if (!b->schouw || d == PUTS) return DEEL_NAAM[d];      // in allebei staat dezelfde puts
	if (d == HENDEL || d == STAGEN || d >= STOOTWIL) return "";
	return std::string("schouw_") + (d == ZWAARD_BB ? "zwaard_bb" : DEEL_NAAM[d]);
}

}  // namespace vletspel
