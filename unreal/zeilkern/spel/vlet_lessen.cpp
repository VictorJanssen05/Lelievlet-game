// VletSpel aan de zeillessen en de parkoersen: open water zoeken, wind terugzetten, scherm en voorwerpen doorgeven.
#include <utility>

#include "eigen.h"
#include "oefenweg.h"
#include "samen.h"
#include "voordek.h"
#include "slepen.h"

namespace vletspel {

/// De boot ligt ineens ergens anders: vergeet het spoor, de lijnen en de vorige stand.
void VletSpel::Binnen::op_nieuwe_plek() {
	hek.vergeet();
	vast = 0;
	if (bezig()) slepen->alles_los();
	else slepen->eigen_weg();      // de lijnen tussen de andere boten blijven
	landvasten.clear();
	vlet.trek = Variant::lijst({});
	schoot = SchootLoop();
	koers_som = rest = 0.0;
	vormen_bij = Vector2(1e9, 1e9);
	maak(vorig);
	nieuw = vorig;
	meng_beeld(1.0, 0.0);
}

void VletSpel::Binnen::koppel_les() {
	const Vector3 p = vec(start["plek"]);
	les.thuis = Vector2(p.x, p.z);
	les.zet_wind = baan.zet_wind = [this](double ms) { zet_wind(ms); };
	baan.bezet = [this](const Vector2& p) {
		for (const Vorm& v : vormen) if (wedstrijd::afstand_lijnstuk(p, v.a, v.b) < v.r + 8.0) return true;
		return false;
	};
	baan_scherm.les_eerst = [this](const std::string& id, int groep) { return les_voor(id, groep, les.lijn); };
	scherm.baan_hierna = [this](const std::string& id) { return baan_na(id, baan); };
	les.verplaatst = baan.verplaatst = [this] { op_nieuwe_plek(); };
	baan.losgelaten = [this] {
		zet_wind();
		vormen_bij = Vector2(1e9, 1e9);
		lees_meters();
	};
	les.gestopt = baan.gestopt = [this] {
		zet_wind();
		begin();
		meng_beeld(1.0, 0.0);
		lees_meters();
	};
}

// lessen, parkoersen en wedstrijden zijn gemaakt voor de vlet: wie een schouw koos, vaart ze in de Draak
void VletSpel::open_lessen() {
	b->samen->scherm.weg_en_dan([this] {
		b->neem_vlet();
		b->les.lijn.alles_open = wil_aan(LESSEN_OPEN);
		b->scherm.open_lijst();
	});
}
void VletSpel::open_parkoersen() {
	b->samen->scherm.weg_en_dan([this] {
		b->neem_vlet();
		b->baan_scherm.open_lijst();
	});
}
void VletSpel::open_bouwen(const std::string& van) {
	b->samen->scherm.weg_en_dan([this, van] {
		b->neem_vlet();
		b->baan_scherm.open_bouwen(van);
	});
}
const std::map<std::string, std::string>& VletSpel::eigen_parkoersen(int& versie) const {
	const EigenBanen& e = b->baan_scherm.bouw.eigen;
	versie = e.versie;
	return e.teksten;
}
void VletSpel::zet_eigen_parkoersen(const std::map<std::string, std::string>& teksten) { b->baan_scherm.bouw.eigen.lees(teksten); }
void VletSpel::open_instellingen() { b->instel.open(); }
bool VletSpel::instellen() const { return b->instel.wat != InstelScherm::DICHT; }
bool VletSpel::vraagt_toets() const { return b->instel.vraagt_toets(); }
bool VletSpel::lessen_open() const { return b->bezig() || oefent() || scherm_open(); }
bool VletSpel::scherm_open() const { return instellen() || eigen_open() || b->ponton_scherm.open || b->samen->scherm.wat != SamenScherm::DICHT || b->scherm.wat != LesScherm::VAART || b->baan_scherm.wat != BaanScherm::VAART; }
bool VletSpel::in_les() const { return b->bezig(); }
bool VletSpel::begin_les(const std::string& id, bool voordoen) {
	b->neem_vlet();
	if (b->baan.bezig()) b->baan.stop();      // er kan er maar een tegelijk open zijn
	b->baan_scherm.wat = BaanScherm::VAART;
	return b->scherm.begin(id, voordoen);
}
bool VletSpel::begin_parkoers(const std::string& id, bool voordoen) {
	b->neem_vlet();
	if (b->les.bezig()) b->les.stop();
	b->scherm.wat = LesScherm::VAART;
	return b->baan_scherm.begin(id, voordoen);
}
bool VletSpel::vrij_verder() const { return b->baan.vrij_verder && !b->bezig(); }
void VletSpel::laat_voordoen() {
	if (b->les.bezig()) b->les.voordoen = b->les.telt_mee = true;
	else b->baan.voordoen = true;
}

void VletSpel::pauzeer_les() {
	if (scherm_open()) return;
	if (oefent()) return open_oefenen();
	if (samen()) return b->samen->scherm.open();
	if (b->les.bezig()) b->scherm.pauze();
	else if (b->baan.bezig()) b->baan_scherm.pauze();
}
const std::vector<MeterDing>& VletSpel::scherm(double breed, double dt, const SchermInvoer& in, bool controller, double kijk_x, double kijk_z) {
	if (instellen()) return b->instel.beeld(breed, in);
	if (b->eigen->scherm.wat != VletScherm::DICHT) return b->eigen->scherm.beeld(breed, dt, in);
	if (b->eigen->zeiler.wat != ZeilerScherm::DICHT) return b->eigen->zeiler.beeld(breed, dt, in);
	if (b->samen->scherm.wat != SamenScherm::DICHT) return b->samen->scherm.beeld(breed, dt, in);
	if (b->ponton_scherm.open || (oefent() && !b->bezig())) return b->ponton_scherm.beeld(breed, in, controller, kijk_x, kijk_z);
	const bool parkoers = b->baan.bezig() || b->baan_scherm.wat != BaanScherm::VAART;
	const std::vector<MeterDing>& uit = parkoers ? b->baan_scherm.beeld(breed, dt, in, controller, kijk_x, kijk_z) : b->scherm.beeld(breed, dt, in, controller, kijk_x, kijk_z);
	const std::string les = std::exchange(b->baan_scherm.naar_les, ""), baan = std::exchange(b->scherm.naar_baan, "");
	if (!les.empty()) {      // van een parkoers naar de les die erbij hoort, of andersom; er kan er maar een tegelijk open zijn
		b->baan.stop();
		b->baan_scherm.wat = BaanScherm::VAART;
		b->scherm.open(les);
	} else if (!baan.empty()) {
		if (b->les.bezig()) b->les.stop();
		b->scherm.wat = LesScherm::VAART;
		b->baan_scherm.open(baan);
	} else {
		return uit;
	}
	return scherm(breed, 0.0, {}, controller, kijk_x, kijk_z);
}
std::string VletSpel::menu_stand(bool parkoersen) const { return parkoersen ? banen_stand(b->baan) : lessen_stand(b->les.lijn); }
const std::vector<Voorwerp>& VletSpel::voorwerpen(int& versie) const {
	versie = b->les.spullen_versie + b->baan.spullen_versie + b->ponton.spullen_versie;      // elk van de drie gaat alleen omhoog
	return b->baan.bezig() ? b->baan.spullen : oefent() ? b->ponton.spullen : b->les.spullen;
}
std::vector<Punt> VletSpel::keuzes() const {
	std::vector<Punt> uit;
	const Vector3 nu = b->voordek->paal().plek();
	if (b->voordek->heeft()) for (const Vastpunt& v : b->voordek->keus()) if (const Vector3& p = v.plek(); p.distance_to(nu) > 0.01) uit.push_back({p.x, p.y, p.z});
	return uit;
}
bool VletSpel::doel(Punt& waar) const {
	Vector2 p;
	if (b->voordek->heeft()) {      // de paal waar de tros omheen gaat
		const Vector3 p = b->voordek->paal().plek();
		waar = {p.x, p.y, p.z};
		return b->voordek->paal().er;
	}
	if (b->baan.doel(p)) {
		waar = {p.x, 0.0, p.y};
		return true;
	}
	for (const Voorwerp& v : oefent() ? b->ponton.spullen : b->les.spullen) {
		if (!v.nu) continue;
		waar = v.plek;
		return true;
	}
	return false;
}
std::string VletSpel::voortgang() const { return b->les.lijn.voortgang() + "|" + b->baan.voortgang(); }
void VletSpel::zet_voortgang(const std::string& regel) {
	const size_t i = regel.find('|');
	b->les.lijn.lees_voortgang(regel.substr(0, i));
	b->baan.lees_voortgang(i == std::string::npos ? "" : regel.substr(i + 1));
}

}  // namespace vletspel
