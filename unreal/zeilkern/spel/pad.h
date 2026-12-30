// De controller: van knoppen en sticks naar wat de speler doet, met het actiewiel (L3 vasthouden), de knoppenkaart en trillen.
// Welke knop wat doet staat in pad.cpp, wat er in het wiel zit in wiel_bladen.cpp. Unreal geeft alleen door wat er ingedrukt is.
#pragma once
#include <functional>
#include <string>
#include <vector>

#include "pad_namen.h"
#include "tekenlijst.h"
#include "vlet_spel.h"

namespace vletspel {

/// Wat er nu op de controller ingedrukt is. Sticks -1..1 met omhoog en rechts als plus, triggers 0..1.
struct PadStand {
	bool knop[PAD_KNOPPEN] = {};
	double lx = 0.0, ly = 0.0, rx = 0.0, ry = 0.0, lt = 0.0, rt = 0.0;
};

/// Wat Unreal ermee moet doen, naast de Invoer voor de boot.
struct PadUit {
	double kijk_x = 0.0, kijk_y = 0.0;      // rondkijken, -1..1
	bool camera = false, zoom = false, menu = false, hoorn = false;
	double tril_zwak = 0.0, tril_sterk = 0.0, tril_s = 0.0;      // de kleine en de grote motor 0..1, en hoe lang
};

/// Het actiewiel met toetsenbord en muis: de toets vasthouden, aanwijzen met de muis, loslaten = doen (wiel_muis.cpp).
struct WielMuis {
	bool neer = false;                      // de toets WIEL_TOETS
	bool wijzer = false;                    // de muis is te zien: dan telt x en y, anders hoe ver hij bewoog
	double x = 0.0, y = 0.0;                // in de maten van de tekenlijst
	double dx = 0.0, dy = 0.0;              // + is rechts en omlaag
	bool klik = false, links = false, rechts = false;      // de linkerknop net ingedrukt; de knoppen vastgehouden
	int blad = 0;                           // muiswiel: 1 verder, -1 terug
};

/// Een vak van het actiewiel.
struct WielKnop {
	std::string icoon, naam, stand;      // stand: de kleine tekst eronder
	bool aan = false;                    // geel randje
	std::function<void(Invoer&, PadUit&)> doe;
	std::function<void(Invoer&, double)> trek;      // alleen bij trimmen: met de triggers, -1..1
	double deel = 0.0;                   // hoe ver hij getrimd is, 0..1
};
struct WielBlad {
	std::string titel;
	std::vector<WielKnop> knoppen;
};
std::vector<WielBlad> wiel_bladen(const Meters& m, const std::string& camera);      // wiel_bladen.cpp
void wiel_icoon(Doek& d, const std::string& icoon, double x, double y, double straal);      // wiel_iconen.cpp
bool heeft_icoon(const std::string& icoon);

class Pad {
public:
	/// Een beeld verder: vult in en uit aan met wat de controller doet. camera: naam van de camera van nu, voor in het wiel.
	void volg(double dt, const PadStand& nu, const Meters& m, const std::string& camera, Invoer& in, PadUit& uit);
	/// Hetzelfde wiel met toetsenbord en muis, voor volg. Zit het kaartje op dezelfde toets, dan is een korte tik voor het kaartje.
	void met_toets(double dt, const WielMuis& w, const Meters& m, const std::string& camera, Invoer& in, PadUit& uit);
	/// Alles loslaten: er ligt een ander scherm over het spel.
	void los(const PadStand& nu);
	bool wiel_open() const { return open; }
	bool wiel_met_muis() const { return muis; }
	bool kaart_open() const { return kaart; }
	/// Het wiel of de knoppenkaart. boot_x en boot_y: waar de boot in beeld is, in de maten van de tekenlijst.
	std::vector<MeterDing> beeld(double breed, double boot_x, double boot_y, const Meters& m);

	// voor het tekenen (wiel_beeld.cpp) en de test
	const std::vector<WielBlad>& bladen() const { return lijst; }
	int blad() const { return blad_nr; }
	int gekozen() const { return keuze; }

private:
	std::vector<WielBlad> lijst;
	int blad_nr = 0, keuze = -1;
	bool was[PAD_KNOPPEN] = {}, open = false, kaart = false, l3 = false, rennen = false;
	bool muis = false, toets = false, toets_was = false, bewoog = false;      // wiel_muis.cpp
	double toets_t = 0.0, wijs_x = 0.0, wijs_y = 0.0, muis_x = 0.0, muis_y = 0.0;
	int gedaan = -1;                                    // deze knop is al aangeklikt: loslaten doet hem niet nog eens
	double l3_t = 0.0, hoorn_t = 0.0, vloog = 0.0, wiel_x = -1.0, wiel_y = 0.0;

	void wiel(double dt, const PadStand& nu, const Meters& m, const std::string& camera, Invoer& in, PadUit& uit, bool tik_dicht);
	void doe(Invoer& in, PadUit& uit);
	void varen(const PadStand& nu, const Meters& m, Invoer& in, PadUit& uit);
	void motorboot(const PadStand& nu, const Meters& m, Invoer& in, PadUit& uit);
	void lopen(const PadStand& nu, const Meters& m, Invoer& in);
	void klussen(double dt, const PadStand& nu, Invoer& in, PadUit& uit);
	void tril(const Meters& m, PadUit& uit);
	bool tik(const PadStand& nu, PadKnop k) const { return nu.knop[k] && !was[k]; }
	void teken_wiel(Doek& d, double breed, double boot_x, double boot_y);
	void teken_kaart(Doek& d, double breed, const Meters& m) const;
};

/// De volgende stand van R3: steeds verder weg, en dan weer dichtbij.
double pad_zoom(double afstand);

}  // namespace vletspel
