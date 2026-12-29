// Het actiewiel met toetsenbord en muis. Tekenen en de knoppen zelf zijn hetzelfde als met de controller (wiel_beeld.cpp, wiel_bladen.cpp).
#include <cmath>

#include "pad.h"
#include "toetsen.h"

namespace vletspel {

namespace {
constexpr double NA = 0.2;              // s: korter is een tik, voor het kaartje
constexpr double MIDDEN = 45.0;         // zo ver uit het midden wijs je iets aan; dichterbij is niets kiezen
constexpr double VERST = 130.0;         // verder loopt de onzichtbare muis niet weg, dan ben je zo aan de andere kant
constexpr double TAU = 6.283185307179586;
}  // namespace

void Pad::met_toets(double dt, const WielMuis& w, const Meters& m, const std::string& camera, Invoer& in, PadUit& uit) {
	const bool begint = w.neer && !toets_was;
	toets_was = w.neer;
	if (m.klus || kaart || l3) {      // in de loods is de toets voor de spullen; met L3 is het wiel van de controller
		if (muis) open = false;
		muis = toets = false;
		return;
	}
	if (begint) {
		toets = true;
		toets_t = 0.0;
	}
	if (!toets) return;
	toets_t += dt;
	if (!muis && w.neer && toets_t > NA) {
		muis = open = true;
		blad_nr = 0;
		keuze = gedaan = -1;
		wiel_x = -1.0;
		wijs_x = wijs_y = 0.0;
		muis_x = w.x;
		muis_y = w.y;
		bewoog = false;
	}
	if (muis && w.neer) {
		lijst = wiel_bladen(m, camera);
		const int bladen = static_cast<int>(lijst.size());
		if (w.blad != 0) {
			blad_nr += w.blad;
			gedaan = -1;
			wijs_x = wijs_y = 0.0;
			muis_x = w.x;
			muis_y = w.y;
			bewoog = false;
		}
		blad_nr = ((blad_nr % bladen) + bladen) % bladen;
		if (w.wijzer) {
			bewoog = bewoog || std::hypot(w.x - muis_x, w.y - muis_y) > 4.0;      // waar hij toevallig al stond is nog geen keuze
			if (bewoog && wiel_x >= 0.0) {
				wijs_x = w.x - wiel_x;
				wijs_y = w.y - wiel_y;
			}
		} else {
			wijs_x += w.dx;
			wijs_y += w.dy;
			const double ver = std::hypot(wijs_x, wijs_y);
			if (ver > VERST) {
				wijs_x *= VERST / ver;
				wijs_y *= VERST / ver;
			}
		}
		const std::vector<WielKnop>& knoppen = lijst[static_cast<size_t>(blad_nr)].knoppen;
		const int n = static_cast<int>(knoppen.size());
		keuze = n == 0 || std::hypot(wijs_x, wijs_y) < MIDDEN ? -1 : (static_cast<int>(std::lround(std::atan2(wijs_x, -wijs_y) / (TAU / n))) % n + n) % n;
		if (keuze != gedaan) gedaan = -1;
		if (keuze >= 0 && knoppen[static_cast<size_t>(keuze)].trek) {
			if (w.links != w.rechts) knoppen[static_cast<size_t>(keuze)].trek(in, w.links ? 1.0 : -1.0);
		} else if (keuze >= 0 && w.klik) {
			doe(in, uit);
			gedaan = keuze;
		}
	}
	if (w.neer) return;
	toets = false;
	if (muis) {
		if (keuze != gedaan) doe(in, uit);
		muis = open = false;
	} else if (toets_van(WIEL_TOETS) == toets_van(KAART_TOETS)) in.kaart = true;
}

}  // namespace vletspel
