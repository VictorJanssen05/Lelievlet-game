// De oefenpontons van de zeilschool in het spel: ze draaien met de wind mee, je kunt ertegenaan varen en erop lopen, en je kunt er oefenen.
// Waar ze liggen staat in lessen/pontons.cpp, het oefenen zelf in ponton_spel.cpp.
#include "samen.h"

namespace vletspel {

/// Eenmaal, na het inlezen van de haven. Geeft nee als het bestand niet klopt.
bool VletSpel::Binnen::laad_pontons(const std::string& oefeningen) {
	bool goed = false;
	const Variant v = Variant::lees_json(oefeningen, &goed);
	if (!goed || !v.has("oefeningen")) return false;
	ponton.oefeningen = v["oefeningen"];
	vaste_vormen = vormen.size();
	ponton.vrij = [this](const Vector2& p) {
		double ver = -plas.land_sdf(p.x, p.y);
		for (const Vorm& w : vormen) ver = minf(ver, wedstrijd::afstand_lijnstuk(p, w.a, w.b) - w.r);
		return ver;
	};
	ponton.anker_om = [this] { wissel_vast(); };
	ponton.meld = [this] { samen->meld_oefening(); };
	ponton.rij = [this] { return samen->oefen_rij(); };
	ponton.wie = [this](int nr, int oefening) { return samen->wie_oefent(nr, oefening); };
	return true;
}

/// Is de wind gedraaid, leg de pontons dan ook anders.
void VletSpel::Binnen::draai_pontons() {
	if (ponton.oefeningen.soort == Variant::NIETS || !vlotten.zet_wind(env.wind_base_from)) return;
	vormen.resize(vaste_vormen);
	for (const auto& w : vlotten.vormen) vormen.push_back({w.a, w.b, w.r, false});
	kaart.vlotten.clear();
	vlot_beeld.clear();
	const Vector2 l = lessen::Pontons::langs(vlotten.wind);
	for (const lessen::Ponton& p : lessen::Pontons::LIJST) {
		kaart.vlotten.push_back({p.x, p.z, l.x, l.y, p.lang * 0.5, p.breed * 0.5, p.dek});
		vlot_beeld.push_back(houding({draai_y(lessen::Pontons::yaw(vlotten.wind)), Vector3(p.x, plas.peil(p.x, p.z, env.sim_time), p.z)}));
	}
	vormen_bij = Vector2(1e9, 1e9);
	for (Motorplek& m : motorboten) m.vormen_bij = Vector2(1e9, 1e9);
	const int hier = lessen::Pontons::welke(Vector2(vlet.pos.x, vlet.pos.z), 14.0);
	if (vast != 1 || hier < 0) return;
	vast = 0;      // het ponton waar hij aan lag draait weg
	landvasten.clear();
}

/// Kun je nu een oefening kiezen?
bool VletSpel::Binnen::kan_oefenen() const {
	return ponton.oefeningen.soort != Variant::NIETS && !te_voet && aan_stuur < 0 && sleper < 0 && !bezig() && !samen->race() && (ponton.bezig() || ponton.bij >= 0);
}

bool VletSpel::oefent() const { return b->ponton.bezig(); }
void VletSpel::open_oefenen() {
	if (b->kan_oefenen() && !scherm_open()) b->ponton_scherm.doe_open();
}
bool VletSpel::begin_oefening(int ponton, const std::string& id, bool voordoen) {
	b->ponton_scherm.open = false;
	b->ponton.kies(ponton, id, voordoen);
	return oefent();
}
const std::vector<Houding>& VletSpel::pontons() const { return b->vlot_beeld; }
Punt VletSpel::ponton_licht(int nr) {
	const double* l = lessen::Pontons::LIJST[nr].licht;
	return {l[0], l[1], l[2]};
}
const char* VletSpel::ponton_model(int nr) { return lessen::Pontons::LIJST[nr].model; }

}  // namespace vletspel
