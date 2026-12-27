// VletSpel en de zeillessen aan elkaar: open water zoeken, wind terugzetten, scherm en voorwerpen doorgeven.
#include "vlet_binnen.h"

namespace vletspel {

void VletSpel::Binnen::koppel_les() {
	const Vector3 p = vec(start["plek"]);
	les.thuis = Vector2(p.x, p.z);
	les.zet_wind = [this](double ms) { zet_wind(ms); };
	les.verplaatst = [this] {
		hek.vergeet();
		vast = 0;
		landvasten.clear();
		vlet.trek = Variant::lijst({});
		schoot = SchootLoop();
		koers_som = rest = 0.0;
		vormen_bij = Vector2(1e9, 1e9);
		maak(vorig);
		nieuw = vorig;
		meng_beeld(1.0, 0.0);
	};
	les.gestopt = [this] {
		zet_wind();
		begin();
		meng_beeld(1.0, 0.0);
		lees_meters();
	};
}

void VletSpel::open_lessen() { b->scherm.open_lijst(); }
bool VletSpel::lessen_open() const { return b->les.bezig() || scherm_open(); }
bool VletSpel::scherm_open() const { return b->scherm.wat != LesScherm::VAART; }
bool VletSpel::in_les() const { return b->les.bezig(); }
bool VletSpel::begin_les(const std::string& id, bool voordoen) { return b->scherm.begin(id, voordoen); }
void VletSpel::pauzeer_les() {
	if (b->les.bezig() && !scherm_open()) b->scherm.pauze();
}
const std::vector<MeterDing>& VletSpel::scherm(double breed, double dt, const SchermInvoer& in, bool controller, double kijk_x, double kijk_z) {
	return b->scherm.beeld(breed, dt, in, controller, kijk_x, kijk_z);
}
const std::vector<Voorwerp>& VletSpel::voorwerpen(int& versie) const {
	versie = b->les.spullen_versie;
	return b->les.spullen;
}
std::string VletSpel::voortgang() const { return b->les.lijn.voortgang(); }
void VletSpel::zet_voortgang(const std::string& regel) { b->les.lijn.lees_voortgang(regel); }

}  // namespace vletspel
